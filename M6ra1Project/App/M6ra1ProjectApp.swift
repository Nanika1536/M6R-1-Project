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
    @AppStorage("colorSchemePref") private var colorSchemePrefRaw: String = ColorSchemePreference.system.rawValue

    @State private var route: AppRoute = .gantt
    @State private var showCommandPalette = false
    @State private var project: ProjectModel? = nil
    @State private var currencyCode: String = "MGA"
    @State private var selectedTaskID: UUID?
    @State private var alertMessage: String?
    @State private var undoStore = UndoHistoryStore(maxDepth: 30)

    private var colorSchemePreference: Binding<ColorSchemePreference> {
        Binding(
            get: { ColorSchemePreference(rawValue: colorSchemePrefRaw) ?? .system },
            set: { colorSchemePrefRaw = $0.rawValue }
        )
    }

    private var currencyBinding: Binding<String> {
        Binding(
            get: { project?.currencyCode ?? currencyCode },
            set: { newValue in
                currencyCode = newValue
                project?.currencyCode = newValue
            }
        )
    }

    private var activeProjectBinding: Binding<ProjectModel>? {
        guard project != nil else { return nil }
        return Binding(
            get: { project! },
            set: { project = $0 }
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
            RootShellView(
                route: $route,
                showCommandPalette: $showCommandPalette,
                colorSchemePreference: colorSchemePreference,
                currencyCode: currencyBinding,
                projectTitle: project?.title ?? "Aucun projet ouvert",
                hasActiveProject: project != nil,
                onToolbarAction: handleAction,
                onStartupAction: handleStartupAction
            ) {
                AnyView(currentView)
            }
            .frame(minWidth: 1080, minHeight: 680)
            .preferredColorScheme(colorSchemePreference.wrappedValue.colorScheme)
            .sheet(isPresented: $showCommandPalette) {
                CommandPaletteView(isPresented: $showCommandPalette) { command in
                    handleAction(command)
                }
            }
            .alert("M6ra1Project", isPresented: alertBinding) {
                Button("OK", role: .cancel) { alertMessage = nil }
            } message: {
                Text(alertMessage ?? "")
            }
        }
        .commands {
            CommandMenu("M6ra1Project") {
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
            }
        }
    }

    @ViewBuilder
    private var currentView: some View {
        if let projectBinding = activeProjectBinding {
            let currentProject = projectBinding.wrappedValue
            switch route {
            case .gantt:
                GanttWorkspaceView(project: projectBinding, selectedTaskID: $selectedTaskID)
            case .resources:
                let matrix = ResourceAllocationMapper.makeMatrix(project: currentProject)
                ResourceMatrixView(
                    rows: matrix.rows,
                    periodLabels: matrix.periodLabels
                ) { resourceID in
                    selectedTaskID = currentProject.assignments.first(where: { $0.resourceId == resourceID })?.taskId
                }
            case .pert:
                PertNetworkView(project: currentProject, selectedTaskID: $selectedTaskID)
            case .reports:
                DashboardReportView(project: currentProject)
            }
        } else {
            EmptyView()
        }
    }

    private func handleStartupAction(_ action: StartupAction) {
        switch action {
        case .newProject:
            undoStore.clear()
            var newProj = ProjectModel(
                title: "Nouveau projet",
                startDate: Date(),
                tasks: [],
                dependencies: [],
                resources: [],
                assignments: [],
                currencyCode: currencyCode,
                exchangeRateToBase: 1.0
            )
            ScheduleEngine.recalculate(project: &newProj)
            project = newProj
            selectedTaskID = nil
            route = .gantt

        case .openProject:
            openProjectPanel()

        case .loadSampleProject:
            undoStore.clear()
            var sample = SampleProjectFactory.makeProjectAlpha()
            sample.currencyCode = currencyCode
            ScheduleEngine.recalculate(project: &sample)
            project = sample
            selectedTaskID = sample.tasks.first?.id
            route = .gantt
        }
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
            var imported = try MSPDIImporter.importProject(from: data)
            if imported.currencyCode.isEmpty {
                imported.currencyCode = currencyCode
            }
            ScheduleEngine.recalculate(project: &imported)
            undoStore.clear()
            project = imported
            currencyCode = imported.currencyCode
            selectedTaskID = imported.tasks.first?.id
            route = .gantt
        } catch {
            alertMessage = "Impossible d'ouvrir le projet : \(error.localizedDescription)"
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
            alertMessage = "Ligne de base enregistrée sur \(current.tasks.count) tâche(s)."

        case "Annuler ⌘Z":
            guard let previous = undoStore.pop() else { return }
            project = previous
            selectedTaskID = previous.tasks.first?.id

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
            saveExportPanel(
                defaultName: "\(current.title).csv",
                allowedTypes: [.commaSeparatedText, .spreadsheet]
            ) { url in
                let data = try CSVExcelExporter.exportTasksCSVData(project: current, separator: ";")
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
