//
//  M6ra1ProjectApp.swift
//  M6ra1Project
//
//  Created by M6RA1 on 22/12/2026.
//
import SwiftUI

@main
struct M6ra1ProjectApp: App {
    @AppStorage("colorSchemePref") private var colorSchemePrefRaw: String = ColorSchemePreference.system.rawValue

    @State private var route: AppRoute = .gantt
    @State private var showCommandPalette = false
    @State private var project = SampleProjectFactory.makeProjectAlpha()
    @State private var selectedTaskID: UUID?

    private var colorSchemePreference: Binding<ColorSchemePreference> {
        Binding(
            get: { ColorSchemePreference(rawValue: colorSchemePrefRaw) ?? .system },
            set: { colorSchemePrefRaw = $0.rawValue }
        )
    }

    var body: some Scene {
        WindowGroup {
            RootShellView(
                route: $route,
                showCommandPalette: $showCommandPalette,
                colorSchemePreference: colorSchemePreference,
                projectTitle: project.title,
                onToolbarAction: handleAction
            ) {
                AnyView(currentView)
            }
            .frame(minWidth: 1080, minHeight: 680)
            .preferredColorScheme(colorSchemePreference.wrappedValue.colorScheme)
        }
    }

    @ViewBuilder
    private var currentView: some View {
        switch route {
        case .gantt:
            GanttWorkspaceView(project: $project, selectedTaskID: $selectedTaskID)
        case .resources:
            Text("Tableau des ressources — étape suivante")
                .foregroundStyle(.secondary)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
        case .pert:
            Text("Réseau de tâches (PERT) — étape suivante")
                .foregroundStyle(.secondary)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
        case .reports:
            Text("Tableau de bord & rapports — étape suivante")
                .foregroundStyle(.secondary)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
    }

    private func handleAction(_ action: String) {
        switch action {
        case "+ Tâche":
            let nextIndex = project.tasks.count + 1
            let task = TaskItem(
                outlineNumber: "\(nextIndex)",
                level: 1,
                name: "Nouvelle tâche",
                durationDays: 3
            )
            project.tasks.append(task)
            selectedTaskID = task.id
            ScheduleEngine.recalculate(project: &project)

        case "+ Jalon":
            let nextIndex = project.tasks.count + 1
            let milestone = TaskItem(
                outlineNumber: "\(nextIndex)",
                level: 1,
                name: "Nouveau jalon",
                durationDays: 0
            )
            project.tasks.append(milestone)
            selectedTaskID = milestone.id
            ScheduleEngine.recalculate(project: &project)

        case "Planif. auto":
            ScheduleEngine.recalculate(project: &project)

        default:
            break
        }
    }
}
