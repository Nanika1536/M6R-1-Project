//
//  RootShellView.swift
//  M6ra1Project
//
//  Created by M6RA1 on 31/12/2026.
//
import SwiftUI

struct M6RootShellView<Content: View>: View {
    @Environment(\.colorScheme) private var colorScheme
    @Binding var selectedTab: RibbonTab
    @Binding var selectedRoute: AppRoute
    @Binding var searchText: String
    @Binding var zoomPercent: Double
    let projectTitle: String
    let autoScheduleEnabled: Bool
    let hasOpenProject: Bool
    let hasUnsavedChanges: Bool
    let onOpenProjectInfo: () -> Void
    let onOpenWorkTime: () -> Void
    let onOpenAssign: () -> Void
    let onExportPDF: () -> Void
    let onExportCSV: () -> Void
    let onAutoSchedule: () -> Void

    // Actions câblables depuis M6ra1ProjectApp.swift
    var onSaveProject: (() -> Void)? = nil
    var onSaveProjectAs: (() -> Void)? = nil
    var onExportMSPDIXML: (() -> Void)? = nil
    var onAddTask: (() -> Void)? = nil
    var onAddSubtask: (() -> Void)? = nil
    var onAddMilestone: (() -> Void)? = nil
    var onDeleteTask: (() -> Void)? = nil
    var onLinkTasks: (() -> Void)? = nil
    var onAddResource: (() -> Void)? = nil
    var onAddMaterial: (() -> Void)? = nil
    var onAddCost: (() -> Void)? = nil
    var onDeleteResource: (() -> Void)? = nil
    var onOpenSharedPool: (() -> Void)? = nil
    var onLevelSelection: (() -> Void)? = nil
    var onLevelAll: (() -> Void)? = nil
    var onLevelOptions: (() -> Void)? = nil
    var onClearLeveling: (() -> Void)? = nil
    var onOpenTaskInfo: (() -> Void)? = nil
    var onOpenResourceInfo: (() -> Void)? = nil
    var onOpenNotes: (() -> Void)? = nil
    var onOpenDetails: (() -> Void)? = nil
    var onOpenPlanner: (() -> Void)? = nil

    @ViewBuilder let content: () -> Content

    @FocusState private var isSearchFocused: Bool
    @State private var statusNotice: String? = nil

    init(
        selectedTab: Binding<RibbonTab>,
        selectedRoute: Binding<AppRoute>,
        searchText: Binding<String>,
        zoomPercent: Binding<Double>,
        projectTitle: String,
        autoScheduleEnabled: Bool,
        hasOpenProject: Bool = true,
        hasUnsavedChanges: Bool = false,
        onOpenProjectInfo: @escaping () -> Void,
        onOpenWorkTime: @escaping () -> Void,
        onOpenAssign: @escaping () -> Void,
        onExportPDF: @escaping () -> Void,
        onExportCSV: @escaping () -> Void,
        onAutoSchedule: @escaping () -> Void,
        onSaveProject: (() -> Void)? = nil,
        onSaveProjectAs: (() -> Void)? = nil,
        onExportMSPDIXML: (() -> Void)? = nil,
        onAddTask: (() -> Void)? = nil,
        onAddSubtask: (() -> Void)? = nil,
        onAddMilestone: (() -> Void)? = nil,
        onDeleteTask: (() -> Void)? = nil,
        onLinkTasks: (() -> Void)? = nil,
        onAddResource: (() -> Void)? = nil,
        onAddMaterial: (() -> Void)? = nil,
        onAddCost: (() -> Void)? = nil,
        onDeleteResource: (() -> Void)? = nil,
        onOpenSharedPool: (() -> Void)? = nil,
        onLevelSelection: (() -> Void)? = nil,
        onLevelAll: (() -> Void)? = nil,
        onLevelOptions: (() -> Void)? = nil,
        onClearLeveling: (() -> Void)? = nil,
        onOpenTaskInfo: (() -> Void)? = nil,
        onOpenResourceInfo: (() -> Void)? = nil,
        onOpenNotes: (() -> Void)? = nil,
        onOpenDetails: (() -> Void)? = nil,
        onOpenPlanner: (() -> Void)? = nil,
        @ViewBuilder content: @escaping () -> Content
    ) {
        self._selectedTab = selectedTab
        self._selectedRoute = selectedRoute
        self._searchText = searchText
        self._zoomPercent = zoomPercent
        self.projectTitle = projectTitle
        self.autoScheduleEnabled = autoScheduleEnabled
        self.hasOpenProject = hasOpenProject
        self.hasUnsavedChanges = hasUnsavedChanges
        self.onOpenProjectInfo = onOpenProjectInfo
        self.onOpenWorkTime = onOpenWorkTime
        self.onOpenAssign = onOpenAssign
        self.onExportPDF = onExportPDF
        self.onExportCSV = onExportCSV
        self.onAutoSchedule = onAutoSchedule
        self.onSaveProject = onSaveProject
        self.onSaveProjectAs = onSaveProjectAs
        self.onExportMSPDIXML = onExportMSPDIXML
        self.onAddTask = onAddTask
        self.onAddSubtask = onAddSubtask
        self.onAddMilestone = onAddMilestone
        self.onDeleteTask = onDeleteTask
        self.onLinkTasks = onLinkTasks
        self.onAddResource = onAddResource
        self.onAddMaterial = onAddMaterial
        self.onAddCost = onAddCost
        self.onDeleteResource = onDeleteResource
        self.onOpenSharedPool = onOpenSharedPool
        self.onLevelSelection = onLevelSelection
        self.onLevelAll = onLevelAll
        self.onLevelOptions = onLevelOptions
        self.onClearLeveling = onClearLeveling
        self.onOpenTaskInfo = onOpenTaskInfo
        self.onOpenResourceInfo = onOpenResourceInfo
        self.onOpenNotes = onOpenNotes
        self.onOpenDetails = onOpenDetails
        self.onOpenPlanner = onOpenPlanner
        self.content = content
    }

    var body: some View {
        let p = M6Palette.current(scheme: colorScheme)

        ZStack {
            shellBackdrop(palette: p)

            VStack(spacing: 10) {
                ribbonBar(palette: p)

                HStack(spacing: 10) {
                    sidebarCard(palette: p)
                        .frame(width: 224)

                    contentCard(palette: p)
                        .trackpadZoom(zoomPercent: $zoomPercent)
                }

                statusBarCard(palette: p)
            }
            .padding(12)
        }
        .background {
            Button("") { isSearchFocused = true }
                .keyboardShortcut("k", modifiers: .command)
                .hidden()
        }
    }

    private func shellBackdrop(palette p: M6Palette) -> some View {
        let colors: [Color] = p.isDark
            ? [
                Color(red: 0.05, green: 0.18, blue: 0.42),
                Color(red: 0.06, green: 0.11, blue: 0.22),
                Color(red: 0.03, green: 0.05, blue: 0.09)
            ]
            : [
                Color(red: 0.28, green: 0.60, blue: 0.96),
                Color(red: 0.62, green: 0.82, blue: 0.99),
                Color(red: 0.87, green: 0.93, blue: 0.99)
            ]

        return LinearGradient(colors: colors, startPoint: .topLeading, endPoint: .bottomTrailing)
            .ignoresSafeArea()
    }

    private func ribbonBar(palette p: M6Palette) -> some View {
        let shape = RoundedRectangle(cornerRadius: 18, style: .continuous)
        let strokeColor = Color.white.opacity(p.isDark ? 0.14 : 0.45)

        return VStack(spacing: 10) {
            HStack(spacing: 12) {
                ribbonProjectMenu(palette: p)
                Spacer(minLength: 4)
                ribbonTabsBar(palette: p)
                Spacer(minLength: 4)
                ribbonSearchBar(palette: p)
            }

            contextualToolbar(palette: p)
        }
        .padding(10)
        .background(p.headerBg.opacity(p.isDark ? 0.84 : 0.78))
        .clipShape(shape)
        .overlay(shape.stroke(strokeColor, lineWidth: 0.8))
        .shadow(color: Color.black.opacity(p.isDark ? 0.32 : 0.08), radius: 14, x: 0, y: 6)
    }

    private func ribbonProjectMenu(palette p: M6Palette) -> some View {
        Menu {
            Text(hasUnsavedChanges ? "\(projectTitle) •" : projectTitle)
            Divider()
            Button("Enregistrer", action: { trigger(onSaveProject, fallback: "Enregistrer projet") })
                .disabled(!hasOpenProject)
            Button("Enregistrer sous…", action: { trigger(onSaveProjectAs, fallback: "Enregistrer sous") })
                .disabled(!hasOpenProject)
            Divider()
            Button("Informations sur le projet…", action: onOpenProjectInfo)
            Button("Modifier le temps de travail…", action: onOpenWorkTime)
        } label: {
            HStack(spacing: 6) {
                Image(systemName: "folder.fill")
                Text(hasUnsavedChanges ? "\(projectTitle) •" : projectTitle)
                    .fontWeight(.semibold)
                    .lineLimit(1)
                Image(systemName: "chevron.down").font(.caption2)
            }
            .foregroundStyle(p.isDark ? Color.white : p.textPrimary)
        }
        .menuStyle(.borderlessButton)
        .frame(maxWidth: 235, alignment: .leading)
    }

    private func ribbonTabsBar(palette p: M6Palette) -> some View {
        HStack(spacing: 2) {
            ForEach(RibbonTab.allCases) { tab in
                let isSelected = selectedTab == tab
                Button(tab.rawValue) { selectedTab = tab }
                    .buttonStyle(.plain)
                    .font(.callout.weight(isSelected ? .semibold : .medium))
                    .lineLimit(1)
                    .fixedSize(horizontal: true, vertical: false)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 6)
                    .background(
                        Capsule().fill(isSelected ? p.accentBlue : Color.clear)
                    )
                    .foregroundStyle(isSelected ? Color.white : p.textPrimary)
            }
        }
        .padding(4)
        .background(p.elevatedBg.opacity(p.isDark ? 0.72 : 0.86))
        .clipShape(Capsule())
        .overlay(Capsule().stroke(p.border, lineWidth: 0.8))
    }

    private func ribbonSearchBar(palette p: M6Palette) -> some View {
        let borderColor = isSearchFocused ? p.accentBlue : p.border
        let lineWidth: CGFloat = isSearchFocused ? 1.2 : 0.8

        return HStack(spacing: 6) {
            Image(systemName: "magnifyingglass").foregroundStyle(p.textSecondary)
            TextField("Rechercher", text: $searchText)
                .textFieldStyle(.plain)
                .focused($isSearchFocused)
                .frame(width: 115)
            if !searchText.isEmpty {
                Button {
                    searchText = ""
                } label: {
                    Image(systemName: "xmark.circle.fill")
                        .font(.caption)
                        .foregroundStyle(p.textSecondary)
                }
                .buttonStyle(.plain)
            }
            Text("⌘K")
                .font(.caption2.monospaced())
                .foregroundStyle(p.textSecondary)
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 6)
        .background(p.elevatedBg.opacity(p.isDark ? 0.72 : 0.90))
        .clipShape(Capsule())
        .overlay(Capsule().stroke(borderColor, lineWidth: lineWidth))
    }

    @ViewBuilder
    private func contextualToolbar(palette p: M6Palette) -> some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(alignment: .top, spacing: 10) {
                switch selectedTab {
                case .fichier:
                    ribbonGroup(title: "Enregistrer", palette: p) {
                        pillButton("Enregistrer", active: true, enabled: hasOpenProject, action: { trigger(onSaveProject, fallback: "Enregistrer projet") }, palette: p)
                        pillButton("Enregistrer sous…", active: false, enabled: hasOpenProject, action: { trigger(onSaveProjectAs, fallback: "Enregistrer sous") }, palette: p)
                        pillButton("Export MS Project (.xml)", active: false, enabled: hasOpenProject, action: { trigger(onExportMSPDIXML, fallback: "Export XML MSPDI") }, palette: p)
                    }
                    ribbonGroup(title: "Export", palette: p) {
                        pillButton("Exporter PDF", active: false, enabled: hasOpenProject, action: onExportPDF, palette: p)
                        pillButton("Exporter Excel (.csv)", active: false, enabled: hasOpenProject, action: onExportCSV, palette: p)
                    }
                    ribbonGroup(title: "Projet", palette: p) {
                        pillButton("Infos projet…", active: false, enabled: hasOpenProject, action: onOpenProjectInfo, palette: p)
                        pillButton("Temps de travail…", active: false, enabled: hasOpenProject, action: onOpenWorkTime, palette: p)
                    }

                case .tache:
                    ribbonGroup(title: "Insérer", palette: p) {
                        pillButton("+ Tâche", active: true, enabled: hasOpenProject, action: { trigger(onAddTask, fallback: "Ajout tâche") }, palette: p)
                        pillButton("Sous-tâche", active: false, enabled: hasOpenProject, action: { trigger(onAddSubtask, fallback: "Ajout sous-tâche") }, palette: p)
                        pillButton("◆ Jalon", active: false, enabled: hasOpenProject, action: { trigger(onAddMilestone, fallback: "Ajout jalon") }, palette: p)
                        pillButton("Supprimer", active: false, enabled: hasOpenProject, action: { trigger(onDeleteTask, fallback: "Suppression tâche") }, palette: p)
                    }
                    ribbonGroup(title: "Lien", palette: p) {
                        pillButton("Lier", active: false, enabled: hasOpenProject, action: { trigger(onLinkTasks, fallback: "Liaison tâches") }, palette: p)
                        pillButton("Planifier auto", active: autoScheduleEnabled, enabled: hasOpenProject, action: onAutoSchedule, palette: p)
                    }
                    ribbonGroup(title: "Affectations", palette: p) {
                        pillButton("Affecter…", active: false, enabled: hasOpenProject, action: onOpenAssign, palette: p)
                    }
                    ribbonGroup(title: "Propriétés", palette: p) {
                        pillButton("Informations", active: false, enabled: hasOpenProject, action: onOpenTaskInfo ?? onOpenProjectInfo, palette: p)
                        pillButton("Notes", active: false, enabled: hasOpenProject, action: { trigger(onOpenNotes, fallback: "Notes de tâche") }, palette: p)
                    }

                case .ressource:
                    ribbonGroup(title: "Affichage", palette: p) {
                        pillButton("Équipe", active: selectedRoute == .equipe, enabled: true, action: { selectedRoute = .equipe }, palette: p)
                        pillButton("Feuille", active: selectedRoute == .ressources, enabled: true, action: { selectedRoute = .ressources }, palette: p)
                    }
                    ribbonGroup(title: "Insérer", palette: p) {
                        pillButton("+ Ressource", active: false, enabled: hasOpenProject, action: { trigger(onAddResource, fallback: "Ajout ressource") }, palette: p)
                        pillButton("Matériel", active: false, enabled: hasOpenProject, action: { trigger(onAddMaterial, fallback: "Ajout matériel") }, palette: p)
                        pillButton("Coût", active: false, enabled: hasOpenProject, action: { trigger(onAddCost, fallback: "Ajout coût") }, palette: p)
                        pillButton("Supprimer", active: false, enabled: hasOpenProject, action: { trigger(onDeleteResource, fallback: "Suppression ressource") }, palette: p)
                    }
                    ribbonGroup(title: "Affectations", palette: p) {
                        pillButton("Affecter", active: false, enabled: hasOpenProject, action: onOpenAssign, palette: p)
                        pillButton("Pool partagé", active: false, enabled: hasOpenProject, action: { trigger(onOpenSharedPool, fallback: "Pool partagé") }, palette: p)
                    }
                    ribbonGroup(title: "Niveau", palette: p) {
                        pillButton("Niveler sélection", active: false, enabled: hasOpenProject, action: { trigger(onLevelSelection, fallback: "Nivelage sélection") }, palette: p)
                        pillButton("Niveler tout", active: false, enabled: hasOpenProject, action: { trigger(onLevelAll, fallback: "Nivelage global") }, palette: p)
                        pillButton("Options", active: false, enabled: hasOpenProject, action: { trigger(onLevelOptions, fallback: "Options nivelage") }, palette: p)
                        pillButton("Effacer", active: false, enabled: hasOpenProject, action: { trigger(onClearLeveling, fallback: "Réinitialiser nivelage") }, palette: p)
                    }
                    ribbonGroup(title: "Propriétés", palette: p) {
                        pillButton("Informations", active: false, enabled: hasOpenProject, action: onOpenResourceInfo ?? onOpenTaskInfo ?? onOpenProjectInfo, palette: p)
                        pillButton("Notes", active: false, enabled: hasOpenProject, action: onOpenResourceInfo ?? { trigger(onOpenNotes, fallback: "Notes") }, palette: p)
                        pillButton("Détails", active: false, enabled: hasOpenProject, action: onOpenResourceInfo ?? { trigger(onOpenDetails, fallback: "Détails") }, palette: p)
                        pillButton("Planificateur", active: false, enabled: true, action: onOpenPlanner ?? { selectedRoute = .equipe }, palette: p)
                    }

                case .projet:
                    ribbonGroup(title: "Propriétés", palette: p) {
                        pillButton("Infos projet…", active: false, enabled: hasOpenProject, action: onOpenProjectInfo, palette: p)
                        pillButton("Temps de travail…", active: false, enabled: hasOpenProject, action: onOpenWorkTime, palette: p)
                    }
                    ribbonGroup(title: "Planification", palette: p) {
                        pillButton("Planifier auto", active: autoScheduleEnabled, enabled: hasOpenProject, action: onAutoSchedule, palette: p)
                    }

                case .affichage:
                    ribbonGroup(title: "Vues", palette: p) {
                        Picker("Vue", selection: $selectedRoute) {
                            ForEach(AppRoute.allCases) { r in
                                Text(r.rawValue).tag(r)
                            }
                        }
                        .frame(width: 210)
                    }

                case .rapport:
                    ribbonGroup(title: "Rapports", palette: p) {
                        pillButton("PDF", active: false, enabled: hasOpenProject, action: onExportPDF, palette: p)
                        pillButton("Excel", active: false, enabled: hasOpenProject, action: onExportCSV, palette: p)
                    }
                }
            }
        }
        .frame(height: 80)
    }

    private func trigger(_ action: (() -> Void)?, fallback: String) {
        if let action {
            action()
        } else {
            withAnimation(.easeInOut(duration: 0.2)) {
                statusNotice = "\(fallback) : à brancher dans M6ra1ProjectApp"
            }
        }
    }

    private func ribbonGroup<ButtonsContent: View>(
        title: String,
        palette p: M6Palette,
        @ViewBuilder buttons: () -> ButtonsContent
    ) -> some View {
        VStack(spacing: 6) {
            HStack(spacing: 6) {
                buttons()
            }
            .frame(height: 36, alignment: .center)

            Text(title)
                .font(.caption2)
                .foregroundStyle(p.textSecondary)
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
        .frame(height: 76)
        .background(p.elevatedBg.opacity(p.isDark ? 0.62 : 0.80))
        .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .stroke(p.border, lineWidth: 0.75)
        )
    }

    private func pillButton(
        _ title: String,
        active: Bool,
        enabled: Bool,
        action: @escaping () -> Void,
        palette p: M6Palette
    ) -> some View {
        Button(action: action) {
            Text(title)
                .font(.caption.weight(active ? .semibold : .medium))
                .lineLimit(1)
                .fixedSize(horizontal: true, vertical: false)
                .padding(.horizontal, 11)
                .padding(.vertical, 5)
                .foregroundStyle(active ? Color.white : p.textPrimary)
                .background(
                    Capsule()
                        .fill(active ? p.accentBlue : p.surfaceBg.opacity(p.isDark ? 0.78 : 0.94))
                )
                .overlay(
                    Capsule()
                        .stroke(active ? p.accentBlue.opacity(0.6) : p.border, lineWidth: 0.7)
                )
        }
        .buttonStyle(.plain)
        .disabled(!enabled)
        .opacity(enabled ? 1.0 : 0.45)
    }

    private func sidebarCard(palette p: M6Palette) -> some View {
        ScrollView {
            LazyVStack(spacing: 4) {
                ForEach(AppRoute.allCases) { route in
                    let isSelected = selectedRoute == route
                    Button {
                        selectedRoute = route
                    } label: {
                        HStack(spacing: 10) {
                            Image(systemName: icon(for: route))
                                .frame(width: 18)
                            Text(route.rawValue)
                                .lineLimit(1)
                            Spacer()
                        }
                        .font(.callout.weight(isSelected ? .semibold : .regular))
                        .padding(.horizontal, 12)
                        .padding(.vertical, 8)
                        .foregroundStyle(isSelected ? Color.white : p.textPrimary)
                        .background(
                            RoundedRectangle(cornerRadius: 11, style: .continuous)
                                .fill(isSelected ? p.accentBlue : Color.clear)
                        )
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(10)
        }
        .frame(maxHeight: .infinity)
        .background(
            LinearGradient(
                colors: p.isDark
                    ? [Color(red: 0.09, green: 0.20, blue: 0.39).opacity(0.88), Color(red: 0.05, green: 0.08, blue: 0.15).opacity(0.94)]
                    : [Color(red: 0.48, green: 0.72, blue: 0.96).opacity(0.82), Color(red: 0.76, green: 0.88, blue: 0.99).opacity(0.86)],
                startPoint: .top,
                endPoint: .bottom
            )
        )
        .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 20, style: .continuous)
                .stroke(Color.white.opacity(p.isDark ? 0.12 : 0.45), lineWidth: 0.8)
        )
        .shadow(color: Color.black.opacity(p.isDark ? 0.28 : 0.06), radius: 12, x: 0, y: 4)
    }

    private func contentCard(palette p: M6Palette) -> some View {
        content()
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(p.surfaceBg)
            .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 20, style: .continuous)
                    .stroke(p.border, lineWidth: 0.9)
            )
            .shadow(color: Color.black.opacity(p.isDark ? 0.30 : 0.07), radius: 14, x: 0, y: 5)
    }

    private func statusBarCard(palette p: M6Palette) -> some View {
        let manualColor = Color(red: 0.92, green: 0.62, blue: 0.14)
        let baseStatus = autoScheduleEnabled ? "Prêt · Planification automatique" : "Prêt · Planification manuelle"
        let dirtySuffix = hasUnsavedChanges ? " · Modifications non enregistrées" : ""
        let statusMessage = statusNotice ?? (baseStatus + dirtySuffix)

        return HStack(spacing: 12) {
            Circle()
                .fill(statusNotice != nil ? p.accentBlue : (hasUnsavedChanges ? manualColor : (autoScheduleEnabled ? p.accentGreen : manualColor)))
                .frame(width: 7, height: 7)
            Text(statusMessage)
                .font(.caption)
                .foregroundStyle(statusNotice != nil ? p.textPrimary : p.textSecondary)
                .lineLimit(1)

            if statusNotice != nil {
                Button("Effacer") { statusNotice = nil }
                    .font(.caption2)
                    .buttonStyle(.plain)
                    .foregroundStyle(p.accentBlue)
            }

            Spacer()

            Text("Trackpad : pincer = zoom")
                .font(.caption2)
                .foregroundStyle(p.textSecondary)

            Button("−") { zoomPercent = max(50, zoomPercent - 10) }
                .buttonStyle(.plain)
                .foregroundStyle(p.textSecondary)

            Slider(value: $zoomPercent, in: 50...200, step: 10)
                .frame(width: 110)

            Button("+") { zoomPercent = min(200, zoomPercent + 10) }
                .buttonStyle(.plain)
                .foregroundStyle(p.textSecondary)

            Text("\(Int(zoomPercent)) %")
                .font(.caption.monospacedDigit())
                .foregroundStyle(p.textPrimary)
                .frame(width: 46, alignment: .trailing)
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 8)
        .background(p.headerBg.opacity(p.isDark ? 0.84 : 0.82))
        .clipShape(Capsule())
        .overlay(Capsule().stroke(Color.white.opacity(p.isDark ? 0.12 : 0.45), lineWidth: 0.8))
    }

    private func icon(for route: AppRoute) -> String {
        switch route {
        case .gantt: return "chart.bar.xaxis"
        case .reseau: return "point.3.connected.trianglepath.dotted"
        case .calendrier: return "calendar"
        case .chronologie: return "timeline.selection"
        case .equipe: return "person.3.sequence"
        case .ressources: return "person.2.crop.square.stack"
        case .utilisation: return "tablecells"
        case .couts: return "banknote"
        case .suivi: return "checkmark.shield"
        case .rapports: return "doc.richtext"
        case .tableaux: return "square.grid.2x2"
        case .parametres: return "gearshape"
        }
    }
}
