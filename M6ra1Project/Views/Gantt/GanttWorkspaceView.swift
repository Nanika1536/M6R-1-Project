//
//  GanttWorkspaceView.swift
//  M6ra1Project
//
//  Created by M6RA1 on 22/12/2026.
//
import SwiftUI

struct GanttWorkspaceView: View {
    @Binding var project: ProjectModel
    @Binding var selectedTaskID: UUID?

    @Environment(\.colorScheme) private var colorScheme
    @State private var dayWidth: CGFloat = 18
    private let rowHeight: CGFloat = 38
    private let headerHeight: CGFloat = 36

    private var visibleTasks: [TaskItem] {
        var result: [TaskItem] = []
        var collapsedLevel: Int? = nil

        for task in project.tasks {
            if let level = collapsedLevel {
                if task.level > level { continue }
                collapsedLevel = nil
            }
            result.append(task)
            if task.isSummary && !task.isExpanded {
                collapsedLevel = task.level
            }
        }
        return result
    }

    private func predecessorsLabel(for taskID: UUID) -> String {
        let deps = project.dependencies.filter { $0.successorId == taskID }
        guard !deps.isEmpty else { return "" }
        let labels = deps.compactMap { dep -> String? in
            guard let idx = project.tasks.firstIndex(where: { $0.id == dep.predecessorId }) else { return nil }
            let base = "\(idx + 1)"
            if dep.type == .finishToStart && dep.lagDays == 0 { return base }
            let lag = dep.lagDays == 0 ? "" : (dep.lagDays > 0 ? "+\(dep.lagDays)j" : "\(dep.lagDays)j")
            return "\(base)\(dep.type.rawValue)\(lag)"
        }
        return labels.joined(separator: ", ")
    }

    var body: some View {
        let primaryInk = Theme.inkPrimary(for: colorScheme)
        let secondaryInk = Theme.inkSecondary(for: colorScheme)

        VStack(alignment: .leading, spacing: 12) {
            // En-tête + Zoom pilules
            HStack {
                Text("Diagramme de Gantt")
                    .font(.title2.bold())
                    .foregroundStyle(primaryInk)
                Spacer()
                Button("Zoom −") { dayWidth = max(10, dayWidth - 4) }
                    .buttonStyle(LiquidGlassPillButtonStyle(isActive: false))
                Button("Zoom +") { dayWidth = min(40, dayWidth + 4) }
                    .buttonStyle(LiquidGlassPillButtonStyle(isActive: true))
            }

            // Zone principale : défilement vertical partagé + défilement horizontal du Gantt
            ScrollView(.vertical) {
                HStack(alignment: .top, spacing: 0) {
                    // Table WBS à gauche
                    VStack(spacing: 0) {
                        HStack {
                            Text("ID").frame(width: 34, alignment: .leading)
                            Text("Nom de la tâche").frame(maxWidth: .infinity, alignment: .leading)
                            Text("Durée").frame(width: 56, alignment: .trailing)
                            Text("Préd.").frame(width: 56, alignment: .trailing)
                        }
                        .font(.caption.bold())
                        .foregroundStyle(secondaryInk)
                        .padding(.horizontal, 10)
                        .frame(height: headerHeight)

                        Divider()

                        ForEach(Array(visibleTasks.enumerated()), id: \.element.id) { index, task in
                            let isSelected = task.id == selectedTaskID
                            HStack(spacing: 6) {
                                Text("\(index + 1)")
                                    .foregroundStyle(secondaryInk)
                                    .frame(width: 34, alignment: .leading)

                                HStack(spacing: 4) {
                                    if task.isSummary {
                                        Button {
                                            toggleExpand(taskID: task.id)
                                        } label: {
                                            Image(systemName: task.isExpanded ? "chevron.down" : "chevron.right")
                                                .font(.caption2)
                                        }
                                        .buttonStyle(.plain)
                                    }
                                    Text(task.name)
                                        .fontWeight(task.isSummary ? .semibold : .regular)
                                        .foregroundStyle(primaryInk)
                                        .lineLimit(1)
                                }
                                .padding(.leading, CGFloat(task.level) * 12)
                                .frame(maxWidth: .infinity, alignment: .leading)

                                Text("\(task.durationDays) j")
                                    .foregroundStyle(secondaryInk)
                                    .frame(width: 56, alignment: .trailing)

                                Text(predecessorsLabel(for: task.id))
                                    .foregroundStyle(secondaryInk)
                                    .frame(width: 56, alignment: .trailing)
                            }
                            .font(.callout)
                            .padding(.horizontal, 10)
                            .frame(height: rowHeight)
                            .background(isSelected ? Theme.accentBlue.opacity(colorScheme == .dark ? 0.20 : 0.12) : Color.clear)
                            .contentShape(Rectangle())
                            .onTapGesture { selectedTaskID = task.id }

                            Divider().opacity(0.35)
                        }
                    }
                    .frame(minWidth: 340, idealWidth: 390, maxWidth: 460)

                    Divider()

                    // Frise Gantt en Canvas alignée sur le même axe vertical
                    ScrollView(.horizontal) {
                        GanttCanvasView(
                            tasks: visibleTasks,
                            dependencies: project.dependencies,
                            projectStart: project.startDate,
                            selectedTaskID: selectedTaskID,
                            dayWidth: dayWidth,
                            rowHeight: rowHeight,
                            headerHeight: headerHeight,
                            onSelectTask: { selectedTaskID = $0 }
                        )
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(Theme.innerCardTint(for: colorScheme).opacity(0.55))
            .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))

            // Légende
            Text("Rouge : chemin critique · Bleu : tâche avec marge · Violet : jalon")
                .font(.caption)
                .foregroundStyle(secondaryInk)

            // Fiche tâche du bas (responsive)
            if let idx = project.tasks.firstIndex(where: { $0.id == selectedTaskID }) ?? project.tasks.indices.first {
                let task = project.tasks[idx]
                VStack(alignment: .leading, spacing: 8) {
                    ViewThatFits(in: .horizontal) {
                        HStack {
                            ficheTitle(task, color: primaryInk)
                            Spacer()
                            modePicker(for: idx)
                        }
                        VStack(alignment: .leading, spacing: 6) {
                            ficheTitle(task, color: primaryInk)
                            modePicker(for: idx)
                        }
                    }

                    HStack(spacing: 14) {
                        Text("Avancement : \(Int(project.tasks[idx].percentComplete)) %")
                            .font(.subheadline)
                            .foregroundStyle(secondaryInk)
                            .monospacedDigit()
                        Slider(value: $project.tasks[idx].percentComplete, in: 0...100, step: 5)
                            .frame(minWidth: 120, maxWidth: 220)
                        Spacer(minLength: 8)
                        Text("Marge : \(task.totalSlackDays) j")
                            .font(.subheadline)
                            .foregroundStyle(task.isCritical ? Theme.criticalRed : secondaryInk)
                            .monospacedDigit()
                    }
                }
                .padding(14)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(Theme.innerCardTint(for: colorScheme).opacity(0.85))
                .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
            }
        }
        .padding(20)
    }

    private func ficheTitle(_ task: TaskItem, color: Color) -> some View {
        Text("Fiche tâche : \(task.name)")
            .font(.headline)
            .foregroundStyle(color)
            .lineLimit(1)
    }

    private func modePicker(for idx: Int) -> some View {
        Picker("Mode", selection: $project.tasks[idx].schedulingMode) {
            ForEach(TaskSchedulingMode.allCases, id: \.self) { mode in
                Text(mode.rawValue).tag(mode)
            }
        }
        .pickerStyle(.segmented)
        .fixedSize(horizontal: true, vertical: false)
        .onChange(of: project.tasks[idx].schedulingMode) { _, _ in
            ScheduleEngine.recalculate(project: &project)
        }
    }

    private func toggleExpand(taskID: UUID) {
        guard let idx = project.tasks.firstIndex(where: { $0.id == taskID }) else { return }
        project.tasks[idx].isExpanded.toggle()
    }
}
