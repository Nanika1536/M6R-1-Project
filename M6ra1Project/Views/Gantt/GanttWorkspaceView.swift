//
//  GanttWorkspaceView.swift
//  M6ra1Project
//
//  Created by M6RA1 on 31/12/2026.
//
import SwiftUI

struct GanttWorkspaceView: View {
    @Environment(\.colorScheme) private var colorScheme
    @Binding var project: ProjectModel
    @Binding var selectedTaskID: UUID?

    var onDeleteTask: ((UUID) -> Void)? = nil

    @State private var dayWidth: CGFloat = 28
    @State private var collapsedSummaryIDs: Set<UUID> = []
    private let ganttRowHeight: CGFloat = 34
    private let tableWidth: CGFloat = 340

    private var selectedTask: TaskItem? {
        guard let id = selectedTaskID else { return project.tasks.first }
        return project.tasks.first(where: { $0.id == id })
    }

    private var visibleTasks: [(index: Int, task: TaskItem)] {
        var result: [(index: Int, task: TaskItem)] = []
        var collapsedStack: [(level: Int, id: UUID)] = []

        for (index, task) in project.tasks.enumerated() {
            while let top = collapsedStack.last, task.level <= top.level {
                collapsedStack.removeLast()
            }

            let isHidden = !collapsedStack.isEmpty
            if !isHidden {
                result.append((index: index, task: task))
            }

            if isSummaryTask(at: index) && collapsedSummaryIDs.contains(task.id) {
                collapsedStack.append((level: task.level, id: task.id))
            }
        }

        return result
    }

    var body: some View {
        let p = M6Palette.current(scheme: colorScheme)

        VStack(spacing: 0) {
            workspaceHeader(palette: p)
            Divider().overlay(p.border)

            if project.tasks.isEmpty {
                emptyState(palette: p)
            } else {
                syncedGanttBody(palette: p)
            }

            Divider().overlay(p.border)
            legendAndInspector(palette: p)
        }
        .background(p.surfaceBg)
    }

    private func isSummaryTask(at index: Int) -> Bool {
        let task = project.tasks[index]
        if task.isSummary { return true }
        let nextIndex = index + 1
        guard project.tasks.indices.contains(nextIndex) else { return false }
        return project.tasks[nextIndex].level > task.level
    }

    private func toggleCollapse(for taskID: UUID) {
        withAnimation(.easeInOut(duration: 0.16)) {
            if collapsedSummaryIDs.contains(taskID) {
                collapsedSummaryIDs.remove(taskID)
            } else {
                collapsedSummaryIDs.insert(taskID)
            }
        }
    }

    private func workspaceHeader(palette p: M6Palette) -> some View {
        HStack(spacing: 12) {
            Text("Diagramme de Gantt")
                .font(.headline)
                .foregroundStyle(p.textPrimary)

            Text("\(visibleTasks.count) / \(project.tasks.count) tâche(s)")
                .font(.caption)
                .foregroundStyle(p.textSecondary)

            if !collapsedSummaryIDs.isEmpty {
                Button("Tout déplier") {
                    withAnimation(.easeInOut(duration: 0.16)) {
                        collapsedSummaryIDs.removeAll()
                    }
                }
                .buttonStyle(LiquidGlassPillButtonStyle(isActive: false))
            }

            Spacer()

            Button("Zoom −") {
                dayWidth = max(16, dayWidth - 4)
            }
            .buttonStyle(LiquidGlassPillButtonStyle(isActive: false))

            Button("Zoom +") {
                dayWidth = min(64, dayWidth + 4)
            }
            .buttonStyle(LiquidGlassPillButtonStyle(isActive: false))
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 10)
        .background(p.headerBg.opacity(0.6))
    }

    private func syncedGanttBody(palette p: M6Palette) -> some View {
        let bounds = timelineBounds()
        let totalDays = max(14, bounds.totalDays)
        let timelineWidth = CGFloat(totalDays) * dayWidth
        let rows = visibleTasks

        return VStack(spacing: 0) {
            HStack(spacing: 0) {
                HStack(spacing: 8) {
                    Text("#").frame(width: 34, alignment: .leading)
                    Text("Nom de la tâche").frame(maxWidth: .infinity, alignment: .leading)
                    Text("Durée").frame(width: 56, alignment: .trailing)
                }
                .font(.caption.weight(.semibold))
                .foregroundStyle(p.textSecondary)
                .padding(.horizontal, 10)
                .frame(width: tableWidth, height: ganttRowHeight)
                .background(p.elevatedBg.opacity(0.7))

                Divider().overlay(p.border)

                ScrollView(.horizontal, showsIndicators: false) {
                    timelineHeader(startDate: bounds.startDate, totalDays: totalDays, width: timelineWidth, palette: p)
                }
            }
            .frame(height: ganttRowHeight)

            Divider().overlay(p.border)

            ScrollView(.vertical, showsIndicators: true) {
                HStack(alignment: .top, spacing: 0) {
                    wbsColumn(rows: rows, palette: p)
                        .frame(width: tableWidth)

                    Divider().overlay(p.border)

                    ScrollView(.horizontal, showsIndicators: true) {
                        ganttCanvas(rows: rows, startDate: bounds.startDate, totalDays: totalDays, width: timelineWidth, palette: p)
                    }
                }
            }
        }
    }

    private func wbsColumn(rows: [(index: Int, task: TaskItem)], palette p: M6Palette) -> some View {
        LazyVStack(spacing: 0) {
            ForEach(rows, id: \.task.id) { item in
                let index = item.index
                let task = item.task
                let isSelected = task.id == selectedTaskID
                let isSummary = isSummaryTask(at: index)
                let isCollapsed = collapsedSummaryIDs.contains(task.id)
                let indentDepth = max(0, task.level - 1)
                let indentWidth = CGFloat(indentDepth) * 14

                HStack(spacing: 8) {
                    Text(task.outlineNumber.isEmpty ? "\(index + 1)" : task.outlineNumber)
                        .font(.caption.monospacedDigit())
                        .foregroundStyle(isSummary ? p.textPrimary : p.textSecondary)
                        .frame(width: 34, alignment: .leading)

                    HStack(spacing: 5) {
                        if isSummary {
                            Button {
                                toggleCollapse(for: task.id)
                            } label: {
                                Image(systemName: isCollapsed ? "chevron.right" : "chevron.down")
                                    .font(.caption2.weight(.semibold))
                                    .foregroundStyle(p.accentBlue)
                                    .frame(width: 16, height: 18)
                                    .contentShape(Rectangle())
                            }
                            .buttonStyle(.plain)
                        } else if indentDepth > 0 {
                            Image(systemName: "arrow.turn.down.right")
                                .font(.caption2)
                                .foregroundStyle(p.textSecondary.opacity(0.7))
                        }

                        Text(task.name)
                            .font(
                                isSummary
                                    ? .callout.weight(.semibold)
                                    : (isSelected ? .callout.weight(.medium) : .callout.weight(.regular))
                            )
                            .foregroundStyle(isSummary ? p.textPrimary : p.textPrimary.opacity(0.92))
                            .lineLimit(1)
                    }
                    .padding(.leading, indentWidth)
                    .frame(maxWidth: .infinity, alignment: .leading)

                    Text(task.durationDays == 0 ? "Jalon" : "\(task.durationDays) j")
                        .font(.caption.monospacedDigit())
                        .foregroundStyle(isSummary ? p.textPrimary.opacity(0.85) : p.textSecondary)
                        .frame(width: 56, alignment: .trailing)
                }
                .padding(.horizontal, 10)
                .frame(height: ganttRowHeight)
                .background(
                    isSelected
                        ? p.accentBlue.opacity(0.24)
                        : (isSummary ? p.elevatedBg.opacity(0.55) : (index.isMultiple(of: 2) ? Color.clear : p.elevatedBg.opacity(0.22)))
                )
                .overlay(alignment: .leading) {
                    if isSummary {
                        Rectangle()
                            .fill(p.accentBlue.opacity(0.75))
                            .frame(width: 3)
                    }
                }
                .contentShape(Rectangle())
                .onTapGesture {
                    selectedTaskID = task.id
                }
                .contextMenu {
                    Button("Sélectionner") { selectedTaskID = task.id }
                    if isSummary {
                        Button(isCollapsed ? "Déplier les sous-tâches" : "Replier les sous-tâches") {
                            toggleCollapse(for: task.id)
                        }
                    }
                    if let onDeleteTask {
                        Divider()
                        Button("Supprimer la tâche", role: .destructive) {
                            onDeleteTask(task.id)
                        }
                    }
                }
            }
        }
    }

    private func timelineHeader(
        startDate: Date,
        totalDays: Int,
        width: CGFloat,
        palette p: M6Palette
    ) -> some View {
        let cal = Calendar.current
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "fr_FR")
        formatter.dateFormat = "d MMM"

        return HStack(spacing: 0) {
            ForEach(0..<totalDays, id: \.self) { offset in
                let date = cal.date(byAdding: .day, value: offset, to: startDate) ?? startDate
                Text(formatter.string(from: date))
                    .font(.caption2.monospacedDigit())
                    .foregroundStyle(p.textSecondary)
                    .frame(width: dayWidth, height: ganttRowHeight)
                    .overlay(alignment: .trailing) {
                        Rectangle()
                            .fill(p.border.opacity(0.5))
                            .frame(width: 1)
                    }
            }
        }
        .frame(width: width, height: ganttRowHeight)
        .background(p.elevatedBg.opacity(0.45))
    }

    private func ganttCanvas(
        rows: [(index: Int, task: TaskItem)],
        startDate: Date,
        totalDays: Int,
        width: CGFloat,
        palette p: M6Palette
    ) -> some View {
        let cal = Calendar.current
        let totalHeight = CGFloat(rows.count) * ganttRowHeight

        let visibleRowByID: [UUID: Int] = Dictionary(
            uniqueKeysWithValues: rows.enumerated().map { ($0.element.task.id, $0.offset) }
        )

        func barRect(for task: TaskItem, taskIndex: Int, visibleRowIndex: Int) -> CGRect {
            let startOffset = max(0, cal.dateComponents([.day], from: startDate, to: task.startDate).day ?? 0)
            let spanDays = max(1, task.durationDays)
            let x = CGFloat(startOffset) * dayWidth + 2
            let w = task.durationDays == 0 ? 14 : max(16, CGFloat(spanDays) * dayWidth - 4)
            let h: CGFloat = isSummaryTask(at: taskIndex) ? 12 : 18
            let y = CGFloat(visibleRowIndex) * ganttRowHeight + (ganttRowHeight - h) / 2
            return CGRect(x: x, y: y, width: w, height: h)
        }

        return ZStack(alignment: .topLeading) {
            HStack(spacing: 0) {
                ForEach(0..<totalDays, id: \.self) { _ in
                    Rectangle()
                        .fill(Color.clear)
                        .frame(width: dayWidth, height: totalHeight)
                        .overlay(alignment: .trailing) {
                            Rectangle()
                                .fill(p.border.opacity(0.35))
                                .frame(width: 1)
                        }
                }
            }

            VStack(spacing: 0) {
                ForEach(rows, id: \.task.id) { item in
                    let isSelected = item.task.id == selectedTaskID
                    let isSummary = isSummaryTask(at: item.index)
                    Rectangle()
                        .fill(
                            isSelected
                                ? p.accentBlue.opacity(0.14)
                                : (isSummary ? p.elevatedBg.opacity(0.30) : Color.clear)
                        )
                        .frame(width: width, height: ganttRowHeight)
                        .contentShape(Rectangle())
                        .onTapGesture {
                            selectedTaskID = item.task.id
                        }
                        .overlay(alignment: .bottom) {
                            Rectangle()
                                .fill(p.border.opacity(0.25))
                                .frame(height: 1)
                        }
                }
            }

            Canvas { context, _ in
                let linkColor = p.textSecondary.opacity(0.85)
                for dep in project.dependencies {
                    guard let predRow = visibleRowByID[dep.predecessorId],
                          let succRow = visibleRowByID[dep.successorId],
                          rows.indices.contains(predRow),
                          rows.indices.contains(succRow) else {
                        continue
                    }

                    let predItem = rows[predRow]
                    let succItem = rows[succRow]
                    let predRect = barRect(for: predItem.task, taskIndex: predItem.index, visibleRowIndex: predRow)
                    let succRect = barRect(for: succItem.task, taskIndex: succItem.index, visibleRowIndex: succRow)

                    let startPt = CGPoint(x: predRect.maxX, y: predRect.midY)
                    let endPt = CGPoint(x: succRect.minX, y: succRect.midY)
                    let midX = max(startPt.x + 8, endPt.x - 8)

                    var path = Path()
                    path.move(to: startPt)
                    path.addLine(to: CGPoint(x: midX, y: startPt.y))
                    path.addLine(to: CGPoint(x: midX, y: endPt.y))
                    path.addLine(to: endPt)

                    context.stroke(path, with: .color(linkColor), lineWidth: 1.5)

                    var arrow = Path()
                    arrow.move(to: endPt)
                    arrow.addLine(to: CGPoint(x: endPt.x - 5, y: endPt.y - 4))
                    arrow.addLine(to: CGPoint(x: endPt.x - 5, y: endPt.y + 4))
                    arrow.closeSubpath()
                    context.fill(arrow, with: .color(linkColor))
                }
            }
            .allowsHitTesting(false)

            ForEach(Array(rows.enumerated()), id: \.element.task.id) { rowIndex, item in
                let index = item.index
                let task = item.task
                let isSelected = task.id == selectedTaskID
                let isSummary = isSummaryTask(at: index)
                let rect = barRect(for: task, taskIndex: index, visibleRowIndex: rowIndex)
                let baseColor = isSummary
                    ? p.textPrimary.opacity(0.75)
                    : (task.isCritical ? p.criticalRed : p.accentBlue)

                Group {
                    if task.durationDays == 0 {
                        Rectangle()
                            .fill(p.milestonePurple)
                            .frame(width: 12, height: 12)
                            .rotationEffect(.degrees(45))
                            .overlay(
                                Rectangle()
                                    .stroke(Color.white.opacity(isSelected ? 0.95 : 0), lineWidth: 1.5)
                                    .rotationEffect(.degrees(45))
                            )
                            .position(x: rect.midX, y: rect.midY)
                    } else if isSummary {
                        ZStack {
                            RoundedRectangle(cornerRadius: 3, style: .continuous)
                                .fill(baseColor)
                            HStack {
                                TriangleCap()
                                    .fill(baseColor)
                                    .frame(width: 7, height: rect.height + 4)
                                Spacer()
                                TriangleCap()
                                    .fill(baseColor)
                                    .rotationEffect(.degrees(180))
                                    .frame(width: 7, height: rect.height + 4)
                            }
                        }
                        .overlay(
                            RoundedRectangle(cornerRadius: 3, style: .continuous)
                                .stroke(Color.white.opacity(isSelected ? 0.95 : 0), lineWidth: 1.5)
                        )
                        .frame(width: rect.width, height: rect.height)
                        .position(x: rect.midX, y: rect.midY)
                    } else {
                        RoundedRectangle(cornerRadius: 5, style: .continuous)
                            .fill(baseColor)
                            .overlay(
                                RoundedRectangle(cornerRadius: 5, style: .continuous)
                                    .stroke(Color.white.opacity(isSelected ? 0.95 : 0), lineWidth: 1.5)
                            )
                            .frame(width: rect.width, height: rect.height)
                            .position(x: rect.midX, y: rect.midY)
                    }
                }
                .onTapGesture {
                    selectedTaskID = task.id
                }
            }
        }
        .frame(width: width, height: totalHeight)
    }

    private func legendAndInspector(palette p: M6Palette) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Rouge : chemin critique · Bleu : sous-tâche / tâche · Gris foncé : récapitulative · Violet : jalon")
                .font(.caption2)
                .foregroundStyle(p.textSecondary)

            if let task = selectedTask {
                HStack(spacing: 16) {
                    Text("Fiche tâche : \(task.name)")
                        .font(.callout.weight(.semibold))
                        .foregroundStyle(p.textPrimary)

                    Text("Avancement : \(Int(task.percentComplete)) %")
                        .font(.caption)
                        .foregroundStyle(p.textSecondary)

                    Spacer()

                    Text("Devise : \(project.currencyCode)")
                        .font(.caption.monospaced())
                        .foregroundStyle(p.textSecondary)
                }
            }
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 10)
        .background(p.headerBg.opacity(0.55))
    }

    private func emptyState(palette p: M6Palette) -> some View {
        VStack(spacing: 10) {
            Text("Aucune tâche dans ce projet")
                .font(.headline)
                .foregroundStyle(p.textPrimary)
            Text("Utilise « + Tâche » dans le ruban pour ajouter la première ligne.")
                .font(.caption)
                .foregroundStyle(p.textSecondary)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private func timelineBounds() -> (startDate: Date, totalDays: Int) {
        let cal = Calendar.current
        let minStart = project.tasks.map(\.startDate).min() ?? project.startDate
        let maxEnd = project.tasks.map(\.endDate).max() ?? cal.date(byAdding: .day, value: 21, to: minStart) ?? minStart
        let start = cal.startOfDay(for: minStart)
        let days = max(21, (cal.dateComponents([.day], from: start, to: maxEnd).day ?? 21) + 7)
        return (start, days)
    }
}

private struct TriangleCap: Shape {
    func path(in rect: CGRect) -> Path {
        var path = Path()
        path.move(to: CGPoint(x: rect.minX, y: rect.minY))
        path.addLine(to: CGPoint(x: rect.maxX, y: rect.minY))
        path.addLine(to: CGPoint(x: rect.minX, y: rect.maxY))
        path.closeSubpath()
        return path
    }
}
