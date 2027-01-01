//
//  M6ra1ProjectApp.swift
//  M6ra1Project
//
//  Created by M6RA1 on 22/12/2026.
//
import SwiftUI
import AppKit
import UniformTypeIdentifiers

@main
struct M6ra1ProjectApp: App {
    @NSApplicationDelegateAdaptor(AppTerminationDelegate.self) private var appDelegate
    @AppStorage("colorSchemePref") private var colorSchemePrefRaw: String = ColorSchemePreference.system.rawValue

    @State private var selectedTab: RibbonTab = .tache
    @State private var route: AppRoute = .gantt
    @State private var searchText: String = ""
    @State private var zoomPercent: Double = 100
    @State private var autoScheduleEnabled: Bool = true

    @State private var showCommandPalette = false
    @State private var showNewProjectSheet = false
    @State private var draftProjectTitle: String = "Nouveau projet"
    @State private var draftProjectStartDate: Date = Date()
    @State private var draftProjectCurrency: String = "MGA"

    @State private var showProjectInfoModal = false
    @State private var showTaskInfoModal = false
    @State private var showResourceInfoModal = false
    @State private var showAssignResourcesModal = false
    @State private var showWorkTimeModal = false

    @State private var project: ProjectModel? = nil
    @State private var currentProjectURL: URL? = nil
    @State private var hasUnsavedChanges: Bool = false
    @State private var pendingActionAfterSavePrompt: (() -> Void)? = nil
    @State private var showUnsavedDialog: Bool = false

    @State private var currencyCode: String = "MGA"
    @State private var selectedTaskID: UUID?
    @State private var selectedResourceID: UUID?
    @State private var selectedResourceIDs: Set<UUID> = []
    @State private var alertMessage: String?
    @State private var undoStore = UndoHistoryStore(maxDepth: 30)

    private var colorSchemePreference: Binding<ColorSchemePreference> {
        Binding(
            get: { ColorSchemePreference(rawValue: colorSchemePrefRaw) ?? .system },
            set: { colorSchemePrefRaw = $0.rawValue }
        )
    }

    private var activeProjectBinding: Binding<ProjectModel>? {
        guard project != nil else { return nil }
        return Binding(
            get: { project! },
            set: {
                project = $0
                hasUnsavedChanges = true
            }
        )
    }

    private var selectedTaskBinding: Binding<TaskItem>? {
        guard let selectedID = selectedTaskID,
              project != nil,
              project!.tasks.contains(where: { $0.id == selectedID }) else {
            return nil
        }
        return Binding(
            get: {
                project?.tasks.first(where: { $0.id == selectedID })
                    ?? TaskItem(outlineNumber: "1", level: 1, name: "Tâche", durationDays: 1)
            },
            set: { updated in
                guard var current = project,
                      let idx = current.tasks.firstIndex(where: { $0.id == selectedID }) else { return }
                current.tasks[idx] = updated
                project = current
                hasUnsavedChanges = true
            }
        )
    }

    private var selectedResourceBinding: Binding<ResourceItem>? {
        guard let current = project, !current.resources.isEmpty else { return nil }
        let targetID = selectedResourceID ?? current.resources.first?.id
        guard let id = targetID, current.resources.contains(where: { $0.id == id }) else { return nil }

        return Binding(
            get: {
                project?.resources.first(where: { $0.id == id })
                    ?? ResourceItem(name: "Ressource", kind: .work, hourlyRate: 0)
            },
            set: { updated in
                guard var proj = project,
                      let idx = proj.resources.firstIndex(where: { $0.id == id }) else { return }
                proj.resources[idx] = updated
                project = proj
                hasUnsavedChanges = true
            }
        )
    }

    private var alertBinding: Binding<Bool> {
        Binding(
            get: { alertMessage != nil },
            set: { if !$0 { alertMessage = nil } }
        )
    }

    var body: some Scene {
        WindowGroup {
            M6RootShellView(
                selectedTab: $selectedTab,
                selectedRoute: $route,
                searchText: $searchText,
                zoomPercent: $zoomPercent,
                projectTitle: project?.title ?? "Aucun projet ouvert",
                autoScheduleEnabled: autoScheduleEnabled,
                hasOpenProject: project != nil,
                hasUnsavedChanges: hasUnsavedChanges,
                onOpenProjectInfo: {
                    if project != nil { showProjectInfoModal = true }
                },
                onOpenWorkTime: {
                    showWorkTimeModal = true
                },
                onOpenAssign: {
                    guard let current = project else { return }
                    if let selectedID = selectedTaskID {
                        selectedResourceIDs = Set(
                            current.assignments.filter { $0.taskId == selectedID }.map(\.resourceId)
                        )
                    } else {
                        selectedResourceIDs = []
                    }
                    showAssignResourcesModal = true
                },
                onExportPDF: { handleAction("Exporter PDF") },
                onExportCSV: { handleAction("Exporter Excel") },
                onAutoSchedule: { handleAction("Planif. auto") },
                onSaveProject: { _ = saveProject(forceSaveAs: false) },
                onSaveProjectAs: { _ = saveProject(forceSaveAs: true) },
                onExportMSPDIXML: { exportMSPDIXML() },
                onAddTask: { handleAction("+ Tâche") },
                onAddSubtask: { handleAction("+ Sous-tâche") },
                onAddMilestone: { handleAction("+ Jalon") },
                onDeleteTask: { handleAction("Supprimer tâche") },
                onLinkTasks: { handleAction("Lier") },
                onAddResource: { handleAction("+ Ressource") },
                onDeleteResource: { handleAction("Supprimer ressource") },
                onLevelAll: { handleAction("Niveler tout") },
                onClearLeveling: { handleAction("Effacer nivelage") },
                onOpenTaskInfo: {
                    if selectedTaskBinding != nil {
                        showTaskInfoModal = true
                    } else if project != nil {
                        showProjectInfoModal = true
                    }
                },
                onOpenResourceInfo: {
                    openSelectedResourceEditor()
                },
                onOpenPlanner: {
                    route = .equipe
                }
            ) {
                if project != nil {
                    currentView
                } else {
                    startupChoiceView
                }
            }
            .background(
                WindowCloseGuard(
                    hasUnsavedChanges: hasUnsavedChanges && project != nil,
                    projectTitle: project?.title ?? "Projet",
                    onSave: { saveProject(forceSaveAs: false) },
                    onDiscard: { hasUnsavedChanges = false }
                )
            )
            .onAppear {
                configureTerminationDelegate()
            }
            .onChange(of: hasUnsavedChanges) { _, _ in
                configureTerminationDelegate()
            }
            .onChange(of: project?.title) { _, _ in
                configureTerminationDelegate()
            }
            .onChange(of: route) { _, newRoute in
                syncRibbonTab(for: newRoute)
            }
            .frame(minWidth: 1080, minHeight: 680)
            .preferredColorScheme(colorSchemePreference.wrappedValue.colorScheme)
            .sheet(isPresented: $showNewProjectSheet) {
                newProjectDialog
            }
            .sheet(isPresented: $showCommandPalette) {
                CommandPaletteView(isPresented: $showCommandPalette) { command in
                    handleAction(command)
                }
            }
            .sheet(isPresented: $showProjectInfoModal) {
                if let projBinding = activeProjectBinding {
                    ProjectInfoModalView(project: projBinding)
                }
            }
            .sheet(isPresented: $showTaskInfoModal) {
                if let taskBinding = selectedTaskBinding {
                    TaskInfoModalView(task: taskBinding)
                }
            }
            .sheet(isPresented: $showResourceInfoModal) {
                if let resourceBinding = selectedResourceBinding, let current = project {
                    let summary = ResourceLevelingEngine.computeLoad(project: current).first {
                        $0.id == resourceBinding.wrappedValue.id
                    }
                    ResourceInfoModalView(
                        resource: resourceBinding,
                        currencyCode: current.currencyCode,
                        loadSummary: summary,
                        onDelete: {
                            handleAction("Supprimer ressource")
                        }
                    )
                }
            }
            .sheet(isPresented: $showAssignResourcesModal) {
                if let current = project {
                    AssignResourcesModalView(
                        resources: current.resources,
                        selectedIDs: $selectedResourceIDs
                    )
                }
            }
            .sheet(isPresented: $showWorkTimeModal) {
                WorkTimeModalView()
            }
            .confirmationDialog(
                "Modifications non enregistrées",
                isPresented: $showUnsavedDialog,
                titleVisibility: .visible
            ) {
                Button("Enregistrer") {
                    let saved = saveProject(forceSaveAs: false)
                    if saved {
                        let next = pendingActionAfterSavePrompt
                        pendingActionAfterSavePrompt = nil
                        next?()
                    }
                }
                Button("Ignorer les modifications", role: .destructive) {
                    hasUnsavedChanges = false
                    let next = pendingActionAfterSavePrompt
                    pendingActionAfterSavePrompt = nil
                    next?()
                }
                Button("Annuler", role: .cancel) {
                    pendingActionAfterSavePrompt = nil
                }
            } message: {
                Text("Le projet contient des changements non enregistrés. Veux-tu les sauvegarder avant de continuer ?")
            }
            .alert("M6ra1Project", isPresented: alertBinding) {
                Button("OK", role: .cancel) { alertMessage = nil }
            } message: {
                Text(alertMessage ?? "")
            }
        }
        .commands {
            CommandMenu("M6ra1Project") {
                Button("Nouveau projet") { confirmDiscardIfNeeded { presentNewProjectSheet() } }
                Button("Ouvrir un projet…") { confirmDiscardIfNeeded { openProjectPanel() } }

                Divider()

                Button("Enregistrer") { _ = saveProject(forceSaveAs: false) }
                    .keyboardShortcut("s", modifiers: .command)
                    .disabled(project == nil)

                Button("Enregistrer sous…") { _ = saveProject(forceSaveAs: true) }
                    .keyboardShortcut("s", modifiers: [.command, .shift])
                    .disabled(project == nil)

                Button("Exporter MS Project (.xml)") { exportMSPDIXML() }
                    .disabled(project == nil)

                Divider()

                Button("Palette de commandes") {
                    showCommandPalette = true
                }
                .keyboardShortcut("k", modifiers: .command)

                Button("Annuler") {
                    handleAction("Annuler ⌘Z")
                }
                .keyboardShortcut("z", modifiers: .command)
                .disabled(project == nil || !undoStore.canUndo)

                Divider()

                Button("Nouvelle tâche") {
                    handleAction("+ Tâche")
                }
                .keyboardShortcut("t", modifiers: [.command, .shift])
                .disabled(project == nil)

                Button("Nouveau jalon") {
                    handleAction("+ Jalon")
                }
                .disabled(project == nil)

                Button("Supprimer la tâche sélectionnée") {
                    handleAction("Supprimer tâche")
                }
                .keyboardShortcut(.delete, modifiers: .command)
                .disabled(selectedTaskBinding == nil)

                Button("Modifier la ressource sélectionnée…") {
                    openSelectedResourceEditor()
                }
                .disabled(selectedResourceBinding == nil)

                Button("Niveler tout") {
                    handleAction("Niveler tout")
                }
                .disabled(project == nil)

                Button("Effacer le nivelage") {
                    handleAction("Effacer nivelage")
                }
                .disabled(project == nil)

                Button("Informations sur le projet…") {
                    showProjectInfoModal = true
                }
                .disabled(project == nil)

                Button("Informations sur la tâche…") {
                    showTaskInfoModal = true
                }
                .disabled(selectedTaskBinding == nil)

                Button("Planification auto") {
                    handleAction("Planif. auto")
                }
                .keyboardShortcut("r", modifiers: [.command, .shift])
                .disabled(project == nil)

                Divider()

                Button("Exporter PDF") {
                    handleAction("Exporter PDF")
                }
                .keyboardShortcut("e", modifiers: [.command, .shift])
                .disabled(project == nil)

                Button("Exporter Excel (.csv)") {
                    handleAction("Exporter Excel")
                }
                .disabled(project == nil)
            }
        }
    }

    private func configureTerminationDelegate() {
        let isDirty = hasUnsavedChanges && project != nil
        let title = project?.title ?? "Projet"
        appDelegate.hasUnsavedChangesProvider = { isDirty }
        appDelegate.projectTitleProvider = { title }
        appDelegate.saveAction = { saveProject(forceSaveAs: false) }
        appDelegate.discardAction = { hasUnsavedChanges = false }
    }

    private var newProjectDialog: some View {
        VStack(alignment: .leading, spacing: 18) {
            Text("Nouveau projet")
                .font(.title3.bold())

            Form {
                TextField("Nom du projet", text: $draftProjectTitle)
                DatePicker(
                    "Date de début",
                    selection: $draftProjectStartDate,
                    displayedComponents: [.date]
                )
                Picker("Devise", selection: $draftProjectCurrency) {
                    ForEach(CurrencyCatalog.all) { c in
                        Text("\(c.code) — \(c.name)").tag(c.code)
                    }
                }
            }
            .formStyle(.grouped)

            HStack {
                Spacer()
                Button("Annuler") {
                    showNewProjectSheet = false
                }
                Button("Créer") {
                    createNewProject(
                        title: draftProjectTitle,
                        startDate: draftProjectStartDate,
                        currency: draftProjectCurrency
                    )
                    showNewProjectSheet = false
                }
                .buttonStyle(.borderedProminent)
            }
        }
        .padding(22)
        .frame(width: 440, height: 305)
    }

    private var startupChoiceView: some View {
        VStack(spacing: 18) {
            Text("Bienvenue dans M6ra1Project")
                .font(.title2.bold())

            Text("Choisis comment démarrer : créer un nouveau projet (date de début et devise) ou ouvrir un fichier projet existant.")
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
                .frame(maxWidth: 480)

            HStack(spacing: 12) {
                Button("Nouveau projet") {
                    confirmDiscardIfNeeded { presentNewProjectSheet() }
                }
                .buttonStyle(LiquidGlassPillButtonStyle(isActive: true))

                Button("Ouvrir un projet…") {
                    confirmDiscardIfNeeded { openProjectPanel() }
                }
                .buttonStyle(LiquidGlassPillButtonStyle(isActive: false))
            }
        }
        .padding(32)
        .floatingCard(radius: 20, elevated: true)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    @ViewBuilder
    private var currentView: some View {
        if let projectBinding = activeProjectBinding {
            let currentProject = projectBinding.wrappedValue
            switch route {
            case .gantt:
                GanttWorkspaceView(project: projectBinding, selectedTaskID: $selectedTaskID)
            case .reseau:
                PertNetworkView(
                    project: projectBinding,
                    selectedTaskID: $selectedTaskID,
                    zoomPercent: $zoomPercent
                )
            case .calendrier:
                ProjectCalendarView(project: projectBinding, selectedTaskID: $selectedTaskID)
            case .chronologie:
                TimelineMockupView(project: currentProject)
            case .equipe:
                TeamPlannerView(project: projectBinding, selectedTaskID: $selectedTaskID)
            case .ressources:
                let matrix = ResourceAllocationMapper.makeMatrix(project: currentProject)
                ResourceMatrixView(
                    rows: matrix.rows,
                    periodLabels: matrix.periodLabels
                ) { resourceID in
                    selectedResourceID = resourceID
                    selectedTaskID = currentProject.assignments.first(where: { $0.resourceId == resourceID })?.taskId
                    showResourceInfoModal = true
                }
            case .utilisation:
                ResourceUsageMockupView(resources: currentProject.resources)
            case .couts:
                CostSheetMockupView(project: currentProject)
            case .suivi:
                TrackingSheetMockupView(tasks: currentProject.tasks)
            case .rapports, .tableaux:
                DashboardReportView(project: currentProject)
            case .parametres:
                Form {
                    Picker("Apparence", selection: colorSchemePreference) {
                        ForEach(ColorSchemePreference.allCases) { pref in
                            Text(pref.rawValue).tag(pref)
                        }
                    }
                    Picker("Devise par défaut", selection: $currencyCode) {
                        ForEach(CurrencyCatalog.all) { c in
                            Text("\(c.code) — \(c.name)").tag(c.code)
                        }
                    }
                    Toggle("Planification automatique", isOn: $autoScheduleEnabled)
                }
                .padding(20)
            }
        } else {
            EmptyView()
        }
    }

    private func syncRibbonTab(for newRoute: AppRoute) {
        switch newRoute {
        case .gantt, .reseau, .calendrier, .chronologie, .suivi:
            selectedTab = .tache
        case .equipe, .ressources, .utilisation, .couts:
            selectedTab = .ressource
        case .rapports, .tableaux:
            selectedTab = .rapport
        case .parametres:
            selectedTab = .fichier
        }
    }

    private func presentNewProjectSheet() {
        draftProjectTitle = "Nouveau projet"
        draftProjectStartDate = Calendar.current.startOfDay(for: Date())
        draftProjectCurrency = CurrencyCatalog.all.contains(where: { $0.code == currencyCode })
            ? currencyCode
            : "MGA"
        showNewProjectSheet = true
    }

    private func openSelectedResourceEditor() {
        guard let current = project, !current.resources.isEmpty else {
            alertMessage = "Ajoute d'abord une ressource pour modifier ses propriétés."
            return
        }
        if selectedResourceID == nil || !current.resources.contains(where: { $0.id == selectedResourceID }) {
            selectedResourceID = current.resources.first?.id
        }
        showResourceInfoModal = true
    }

    private func confirmDiscardIfNeeded(proceed: @escaping () -> Void) {
        guard hasUnsavedChanges else {
            proceed()
            return
        }
        pendingActionAfterSavePrompt = proceed
        showUnsavedDialog = true
    }

    private func createNewProject(title: String, startDate: Date, currency: String) {
        undoStore.clear()
        currentProjectURL = nil
        let cleanTitle = title.trimmingCharacters(in: .whitespacesAndNewlines)
        currencyCode = currency
        var newProj = ProjectModel(
            title: cleanTitle.isEmpty ? "Nouveau projet" : cleanTitle,
            startDate: Calendar.current.startOfDay(for: startDate),
            tasks: [],
            dependencies: [],
            resources: [],
            assignments: [],
            currencyCode: currency,
            exchangeRateToBase: 1.0
        )
        ScheduleEngine.recalculate(project: &newProj)
        project = newProj
        hasUnsavedChanges = false
        selectedTaskID = nil
        selectedResourceID = nil
        route = .gantt
        selectedTab = .tache
    }

    private func openProjectPanel() {
        let panel = NSOpenPanel()
        panel.canChooseFiles = true
        panel.canChooseDirectories = false
        panel.allowsMultipleSelection = false
        panel.allowedContentTypes = [.xml, .json]

        guard panel.runModal() == .OK, let url = panel.url else { return }

        do {
            let data = try Data(contentsOf: url)
            var imported: ProjectModel

            if url.pathExtension.lowercased() == "json" {
                imported = try ProjectPersistenceService.decodeNativeProject(from: data)
            } else {
                imported = try MSPDIImporter.importProject(from: data)
            }

            if imported.currencyCode.isEmpty {
                imported.currencyCode = currencyCode
            }
            ScheduleEngine.recalculate(project: &imported)
            undoStore.clear()
            currentProjectURL = url
            project = imported
            hasUnsavedChanges = false
            currencyCode = imported.currencyCode
            selectedTaskID = imported.tasks.first?.id
            selectedResourceID = imported.resources.first?.id
            route = .gantt
            selectedTab = .tache
        } catch {
            alertMessage = "Impossible d'ouvrir le projet : \(error.localizedDescription)"
        }
    }

    @discardableResult
    private func saveProject(forceSaveAs: Bool) -> Bool {
        guard let current = project else { return false }

        do {
            let data = try ProjectPersistenceService.encodeNativeProject(current)
            if !forceSaveAs,
               let existingURL = currentProjectURL,
               existingURL.pathExtension.lowercased() == "json" {
                try data.write(to: existingURL, options: .atomic)
                hasUnsavedChanges = false
                alertMessage = "Projet enregistré : \(existingURL.lastPathComponent)"
                return true
            }

            var didSave = false
            saveExportPanel(
                defaultName: "\(current.title).m6proj.json",
                allowedTypes: [.json]
            ) { url in
                try data.write(to: url, options: .atomic)
                currentProjectURL = url
                hasUnsavedChanges = false
                didSave = true
            }
            return didSave
        } catch {
            alertMessage = "Échec de l'enregistrement : \(error.localizedDescription)"
            return false
        }
    }

    private func exportMSPDIXML() {
        guard let current = project else { return }

        saveExportPanel(
            defaultName: "\(current.title).xml",
            allowedTypes: [.xml]
        ) { url in
            let data = try ProjectPersistenceService.exportMSPDIXMLData(for: current)
            try data.write(to: url, options: .atomic)
        }
    }

    @MainActor
    private func handleAction(_ action: String) {
        guard var current = project else { return }

        switch action {
        case "+ Tâche":
            undoStore.push(current)
            let nextIndex = current.tasks.count + 1
            let task = TaskItem(
                outlineNumber: "\(nextIndex)",
                level: 1,
                name: "Nouvelle tâche",
                durationDays: 3
            )
            current.tasks.append(task)
            selectedTaskID = task.id
            recalculateAndCommit(&current)

        case "+ Sous-tâche":
            undoStore.push(current)
            let anchorIdx = selectedTaskID.flatMap { id in current.tasks.firstIndex(where: { $0.id == id }) }
            let parentLevel = anchorIdx.map { current.tasks[$0].level } ?? 0
            let nextIndex = current.tasks.count + 1
            let subtask = TaskItem(
                outlineNumber: "\(nextIndex)",
                level: parentLevel + 1,
                name: "Nouvelle sous-tâche",
                durationDays: 2
            )
            if let anchorIdx {
                current.tasks[anchorIdx].isSummary = true
                current.tasks.insert(subtask, at: anchorIdx + 1)
            } else {
                current.tasks.append(subtask)
            }
            refreshOutlineNumbers(&current)
            selectedTaskID = subtask.id
            recalculateAndCommit(&current)

        case "+ Jalon":
            undoStore.push(current)
            let nextIndex = current.tasks.count + 1
            let milestone = TaskItem(
                outlineNumber: "\(nextIndex)",
                level: 1,
                name: "Nouveau jalon",
                durationDays: 0
            )
            current.tasks.append(milestone)
            selectedTaskID = milestone.id
            recalculateAndCommit(&current)

        case "Supprimer tâche":
            guard let selectedID = selectedTaskID,
                  let idx = current.tasks.firstIndex(where: { $0.id == selectedID }) else {
                alertMessage = "Sélectionne d'abord une tâche à supprimer."
                return
            }
            undoStore.push(current)
            let removed = current.tasks.remove(at: idx)
            current.dependencies.removeAll { $0.predecessorId == selectedID || $0.successorId == selectedID }
            current.assignments.removeAll { $0.taskId == selectedID }
            refreshOutlineNumbers(&current)
            selectedTaskID = current.tasks.indices.contains(idx)
                ? current.tasks[idx].id
                : current.tasks.last?.id
            recalculateAndCommit(&current)
            alertMessage = "Tâche supprimée : \(removed.name)."

        case "+ Ressource":
            undoStore.push(current)
            let index = current.resources.count + 1
            let resource = ResourceItem(
                name: "Ressource \(index)",
                kind: .work,
                hourlyRate: 0
            )
            current.resources.append(resource)
            selectedResourceID = resource.id
            project = current
            hasUnsavedChanges = true
            alertMessage = "Ressource ajoutée : \(resource.name)."

        case "Supprimer ressource":
            let targetID = selectedResourceID ?? current.resources.first?.id
            guard let resourceID = targetID,
                  let idx = current.resources.firstIndex(where: { $0.id == resourceID }) else {
                alertMessage = "Aucune ressource à supprimer."
                return
            }
            undoStore.push(current)
            let removed = current.resources.remove(at: idx)
            current.assignments.removeAll { $0.resourceId == resourceID }
            selectedResourceID = current.resources.indices.contains(idx)
                ? current.resources[idx].id
                : current.resources.last?.id
            project = current
            hasUnsavedChanges = true
            alertMessage = "Ressource supprimée : \(removed.name)."

        case "Lier":
            guard let selectedID = selectedTaskID,
                  let idx = current.tasks.firstIndex(where: { $0.id == selectedID }),
                  idx > 0 else {
                alertMessage = "Sélectionne une tâche qui a un prédécesseur pour créer un lien."
                return
            }
            let predID = current.tasks[idx - 1].id
            let alreadyLinked = current.dependencies.contains {
                $0.predecessorId == predID && $0.successorId == selectedID
            }
            guard !alreadyLinked else { return }
            undoStore.push(current)
            current.dependencies.append(
                TaskDependency(predecessorId: predID, successorId: selectedID, type: .finishToStart)
            )
            recalculateAndCommit(&current)

        case "Abaisser →":
            guard let selectedID = selectedTaskID,
                  let idx = current.tasks.firstIndex(where: { $0.id == selectedID }),
                  idx > 0 else { return }
            undoStore.push(current)
            current.tasks[idx].level += 1
            current.tasks[idx - 1].isSummary = true
            refreshOutlineNumbers(&current)
            recalculateAndCommit(&current)

        case "← Hausser":
            guard let selectedID = selectedTaskID,
                  let idx = current.tasks.firstIndex(where: { $0.id == selectedID }),
                  current.tasks[idx].level > 0 else { return }
            undoStore.push(current)
            current.tasks[idx].level -= 1
            refreshOutlineNumbers(&current)
            recalculateAndCommit(&current)

        case "Planif. auto":
            undoStore.push(current)
            recalculateAndCommit(&current)

        case "Niveler tout":
            undoStore.push(current)
            let report = ResourceLevelingEngine.levelAll(project: &current)
            project = current
            hasUnsavedChanges = true
            alertMessage = "Nivelage terminé : \(report.shiftedTasksCount) tâche(s) décalée(s), \(report.overloadedResourcesCount) ressource(s) encore en surcharge."

        case "Effacer nivelage":
            undoStore.push(current)
            ResourceLevelingEngine.clearLevelingDelays(project: &current)
            project = current
            hasUnsavedChanges = true
            alertMessage = "Retards de nivelage effacés et planning recalculé."

        case "Référence":
            undoStore.push(current)
            for i in current.tasks.indices {
                let task = current.tasks[i]
                let plannedCost = task.actualCost > 0 ? task.actualCost : Double(max(task.durationDays, 1)) * 100
                current.tasks[i].baseline = TaskBaseline(
                    startDate: task.startDate,
                    endDate: task.endDate,
                    plannedCost: plannedCost
                )
            }
            project = current
            hasUnsavedChanges = true
            alertMessage = "Ligne de base enregistrée sur \(current.tasks.count) tâche(s)."

        case "Annuler ⌘Z":
            guard let previous = undoStore.pop() else { return }
            project = previous
            hasUnsavedChanges = true
            selectedTaskID = previous.tasks.first?.id
            selectedResourceID = previous.resources.first?.id

        case "Exporter PDF":
            let metrics = EarnedValueEngine.compute(project: current, asOf: Date())
            saveExportPanel(
                defaultName: "\(current.title).pdf",
                allowedTypes: [.pdf]
            ) { url in
                let data = try PDFReportExporter.exportReportPDFData(project: current, metrics: metrics)
                try data.write(to: url)
            }

        case "Exporter Excel":
            let metrics = EarnedValueEngine.compute(project: current, asOf: Date())
            saveExportPanel(
                defaultName: "\(current.title).csv",
                allowedTypes: [.commaSeparatedText]
            ) { url in
                let data = try CSVExcelExporter.exportTasksCSVData(project: current, metrics: metrics, separator: ";")
                try data.write(to: url)
            }

        case "Imprimer":
            let metrics = EarnedValueEngine.compute(project: current, asOf: Date())
            do {
                try PDFReportExporter.printReport(project: current, metrics: metrics)
            } catch {
                alertMessage = "Impossible d'imprimer le rapport : \(error.localizedDescription)"
            }

        default:
            break
        }
    }

    private func recalculateAndCommit(_ current: inout ProjectModel) {
        ScheduleEngine.recalculate(project: &current)
        project = current
        hasUnsavedChanges = true
    }

    private func refreshOutlineNumbers(_ current: inout ProjectModel) {
        var topCounter = 0
        var subCounter = 0
        for i in current.tasks.indices {
            if current.tasks[i].level == 0 {
                topCounter += 1
                subCounter = 0
                current.tasks[i].outlineNumber = "\(topCounter)"
            } else {
                subCounter += 1
                let prefix = topCounter > 0 ? "\(topCounter)." : ""
                current.tasks[i].outlineNumber = "\(prefix)\(subCounter)"
            }
        }
    }

    private func saveExportPanel(
        defaultName: String,
        allowedTypes: [UTType],
        write: (URL) throws -> Void
    ) {
        let panel = NSSavePanel()
        panel.nameFieldStringValue = defaultName
        panel.allowedContentTypes = allowedTypes
        panel.canCreateDirectories = true

        guard panel.runModal() == .OK, let url = panel.url else { return }

        do {
            try write(url)
            alertMessage = "Export terminé : \(url.lastPathComponent)"
        } catch {
            alertMessage = "Échec de l'export : \(error.localizedDescription)"
        }
    }
}
