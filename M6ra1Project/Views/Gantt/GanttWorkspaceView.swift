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
    private let ganttRowHeight: CGFloat = 34
    private let tableWidth: CGFloat = 340

    private var selectedTask: TaskItem? {
        guard let id = selectedTaskID else { return project.tasks.first }
        return project.tasks.first(where: { $0.id == id })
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

    private func workspaceHeader(palette p: M6Palette) -> some View {
        HStack(spacing: 12) {
            Text("Diagramme de Gantt")
                .font(.headline)
                .foregroundStyle(p.textPrimary)

            Text("\(project.tasks.count) tâche(s)")
                .font(.caption)
                .foregroundStyle(p.textSecondary)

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
                    wbsColumn(palette: p)
                        .frame(width: tableWidth)

                    Divider().overlay(p.border)

                    ScrollView(.horizontal, showsIndicators: true) {
                        ganttCanvas(startDate: bounds.startDate, totalDays: totalDays, width: timelineWidth, palette: p)
                    }
                }
            }
        }
    }

    private func wbsColumn(palette p: M6Palette) -> some View {
        LazyVStack(spacing: 0) {
            ForEach(Array(project.tasks.enumerated()), id: \.element.id) { index, task in
                let isSelected = task.id == selectedTaskID

                HStack(spacing: 8) {
                    Text(task.outlineNumber.isEmpty ? "\(index + 1)" : task.outlineNumber)
                        .font(.caption.monospacedDigit())
                        .foregroundStyle(p.textSecondary)
                        .frame(width: 34, alignment: .leading)

                    Text(task.name)
                        .font(.callout.weight(isSelected ? .semibold : .regular))
                        .foregroundStyle(p.textPrimary)
                        .lineLimit(1)
                        .padding(.leading, CGFloat(max(0, task.level - 1)) * 12)
                        .frame(maxWidth: .infinity, alignment: .leading)

                    Text(task.durationDays == 0 ? "Jalon" : "\(task.durationDays) j")
                        .font(.caption.monospacedDigit())
                        .foregroundStyle(p.textSecondary)
                        .frame(width: 56, alignment: .trailing)
                }
                .padding(.horizontal, 10)
                .frame(height: ganttRowHeight)
                .background(
                    isSelected
                        ? p.accentBlue.opacity(0.24)
                        : (index.isMultiple(of: 2) ? Color.clear : p.elevatedBg.opacity(0.28))
                )
                .contentShape(Rectangle())
                .onTapGesture {
                    selectedTaskID = task.id
                }
                .contextMenu {
                    Button("Sélectionner") { selectedTaskID = task.id }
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
        startDate: Date,
        totalDays: Int,
        width: CGFloat,
        palette p: M6Palette
    ) -> some View {
        let cal = Calendar.current
        let totalHeight = CGFloat(project.tasks.count) * ganttRowHeight

        let indexByID: [UUID: Int] = Dictionary(
            uniqueKeysWithValues: project.tasks.enumerated().map { ($0.element.id, $0.offset) }
        )

        func barRect(for task: TaskItem, rowIndex: Int) -> CGRect {
            let startOffset = max(0, cal.dateComponents([.day], from: startDate, to: task.startDate).day ?? 0)
            let spanDays = max(1, task.durationDays)
            let x = CGFloat(startOffset) * dayWidth + 2
            let w = task.durationDays == 0 ? 14 : max(16, CGFloat(spanDays) * dayWidth - 4)
            let y = CGFloat(rowIndex) * ganttRowHeight + (ganttRowHeight - 18) / 2
            return CGRect(x: x, y: y, width: w, height: 18)
        }

        return ZStack(alignment: .topLeading) {
            // Grille verticale continue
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

            // Surbrillance de ligne sélectionnée + séparateurs horizontaux
            VStack(spacing: 0) {
                ForEach(Array(project.tasks.enumerated()), id: \.element.id) { index, task in
                    let isSelected = task.id == selectedTaskID
                    Rectangle()
                        .fill(isSelected ? p.accentBlue.opacity(0.12) : Color.clear)
                        .frame(width: width, height: ganttRowHeight)
                        .contentShape(Rectangle())
                        .onTapGesture {
                            selectedTaskID = task.id
                        }
                        .overlay(alignment: .bottom) {
                            Rectangle()
                                .fill(p.border.opacity(0.25))
                                .frame(height: 1)
                        }
                }
            }

            // Liaisons (dépendances) dessinées au-dessus de la grille
            Canvas { context, _ in
                let linkColor = p.textSecondary.opacity(0.85)
                for dep in project.dependencies {
                    guard let predIdx = indexByID[dep.predecessorId],
                          let succIdx = indexByID[dep.successorId],
                          project.tasks.indices.contains(predIdx),
                          project.tasks.indices.contains(succIdx) else {
                        continue
                    }

                    let predRect = barRect(for: project.tasks[predIdx], rowIndex: predIdx)
                    let succRect = barRect(for: project.tasks[succIdx], rowIndex: succIdx)

                    let startPt = CGPoint(x: predRect.maxX, y: predRect.midY)
                    let endPt = CGPoint(x: succRect.minX, y: succRect.midY)
                    let midX = max(startPt.x + 8, endPt.x - 8)

                    var path = Path()
                    path.move(to: startPt)
                    path.addLine(to: CGPoint(x: midX, y: startPt.y))
                    path.addLine(to: CGPoint(x: midX, y: endPt.y))
                    path.addLine(to: endPt)

                    context.stroke(path, with: .color(linkColor), lineWidth: 1.5)

                    // Petite flèche vers le successeur
                    var arrow = Path()
                    arrow.move(to: endPt)
                    arrow.addLine(to: CGPoint(x: endPt.x - 5, y: endPt.y - 4))
                    arrow.addLine(to: CGPoint(x: endPt.x - 5, y: endPt.y + 4))
                    arrow.closeSubpath()
                    context.fill(arrow, with: .color(linkColor))
                }
            }
            .allowsHitTesting(false)

            // Barres et jalons (toujours visibles même quand sélectionnés)
            ForEach(Array(project.tasks.enumerated()), id: \.element.id) { index, task in
                let isSelected = task.id == selectedTaskID
                let rect = barRect(for: task, rowIndex: index)
                let baseColor = task.isCritical ? p.criticalRed : p.accentBlue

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
            Text("Rouge : chemin critique · Bleu : tâche avec marge · Violet : jalon")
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
