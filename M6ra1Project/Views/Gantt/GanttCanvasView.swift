//
//  GanttCanvasView.swift
//  M6ra1Project
//
//  Created by M6RA1 on 22/12/2026.
//
import SwiftUI

struct GanttCanvasView: View {
    let tasks: [TaskItem]
    let dependencies: [TaskDependency]
    let projectStart: Date
    let selectedTaskID: UUID?
    let dayWidth: CGFloat
    let rowHeight: CGFloat
    let headerHeight: CGFloat
    let onSelectTask: (UUID) -> Void

    @Environment(\.colorScheme) private var colorScheme
    private let calendar = Calendar.current

    private var originDate: Date {
        calendar.startOfDay(for: projectStart)
    }

    private var totalDays: Int {
        let maxEnd = tasks.map(\.endDate).max() ?? originDate
        let span = calendar.dateComponents([.day], from: originDate, to: maxEnd).day ?? 30
        return max(56, span + 21)
    }

    var body: some View {
        let totalWidth = CGFloat(totalDays) * dayWidth
        let totalHeight = headerHeight + CGFloat(tasks.count) * rowHeight

        let palette = M6Palette.current(scheme: colorScheme)
        let primaryInk = Theme.inkPrimary(for: colorScheme)
        let secondaryInk = Theme.inkSecondary(for: colorScheme)
        let gridMajorColor = colorScheme == .dark ? Color.white.opacity(0.14) : Color.black.opacity(0.14)
        let gridMinorColor = colorScheme == .dark ? Color.white.opacity(0.05) : Color.black.opacity(0.05)
        let rowLineColor = colorScheme == .dark ? Color.white.opacity(0.08) : Color.black.opacity(0.06)
        let headerLineColor = colorScheme == .dark ? Color.white.opacity(0.16) : Color.black.opacity(0.14)
        let linkColor = colorScheme == .dark ? Color.white.opacity(0.45) : Color.black.opacity(0.40)
        let milestoneColor = Color.purple

        ZStack(alignment: .topLeading) {
            Canvas { context, size in
                // 1. En-tête des semaines & grille verticale
                var day = 0
                while day < totalDays {
                    let x = CGFloat(day) * dayWidth
                    let date = calendar.date(byAdding: .day, value: day, to: originDate) ?? originDate
                    let weekOfYear = calendar.component(.weekOfYear, from: date)

                    let weekLine = Path { p in
                        p.move(to: CGPoint(x: x, y: 0))
                        p.addLine(to: CGPoint(x: x, y: size.height))
                    }
                    context.stroke(
                        weekLine,
                        with: .color(day % 7 == 0 ? gridMajorColor : gridMinorColor),
                        lineWidth: day % 7 == 0 ? 1 : 0.5
                    )

                    if day % 7 == 0 {
                        let label = Text("Sem. \(weekOfYear)")
                            .font(.caption.weight(.medium))
                            .foregroundColor(secondaryInk)
                        context.draw(label, at: CGPoint(x: x + 8, y: headerHeight / 2), anchor: .leading)
                    }
                    day += 7
                }

                // Ligne sous l'en-tête
                let headerSep = Path { p in
                    p.move(to: CGPoint(x: 0, y: headerHeight))
                    p.addLine(to: CGPoint(x: totalWidth, y: headerHeight))
                }
                context.stroke(headerSep, with: .color(headerLineColor), lineWidth: 1)

                // 2. Lignes horizontales et barres / jalons
                var rectByTaskID: [UUID: CGRect] = [:]

                for (index, task) in tasks.enumerated() {
                    let yTop = headerHeight + CGFloat(index) * rowHeight
                    let rowLine = Path { p in
                        p.move(to: CGPoint(x: 0, y: yTop + rowHeight))
                        p.addLine(to: CGPoint(x: totalWidth, y: yTop + rowHeight))
                    }
                    context.stroke(rowLine, with: .color(rowLineColor), lineWidth: 0.75)

                    if task.id == selectedTaskID {
                        let highlight = CGRect(x: 0, y: yTop, width: totalWidth, height: rowHeight)
                        context.fill(
                            Path(highlight),
                            with: .color(palette.accentBlue.opacity(colorScheme == .dark ? 0.16 : 0.08))
                        )
                    }

                    let startOffset = max(0, calendar.dateComponents([.day], from: originDate, to: task.startDate).day ?? 0)
                    let xStart = CGFloat(startOffset) * dayWidth
                    let centerY = yTop + rowHeight / 2

                    if task.isMilestone {
                        let sizeDiamond: CGFloat = 14
                        let rect = CGRect(
                            x: xStart - sizeDiamond / 2,
                            y: centerY - sizeDiamond / 2,
                            width: sizeDiamond,
                            height: sizeDiamond
                        )
                        var diamond = Path()
                        diamond.move(to: CGPoint(x: rect.midX, y: rect.minY))
                        diamond.addLine(to: CGPoint(x: rect.maxX, y: rect.midY))
                        diamond.addLine(to: CGPoint(x: rect.midX, y: rect.maxY))
                        diamond.addLine(to: CGPoint(x: rect.minX, y: rect.midY))
                        diamond.closeSubpath()

                        context.fill(diamond, with: .color(milestoneColor))
                        rectByTaskID[task.id] = rect
                    } else {
                        let durationDays = max(
                            1,
                            calendar.dateComponents([.day], from: task.startDate, to: task.endDate).day ?? task.durationDays
                        )
                        let width = max(dayWidth * 0.8, CGFloat(durationDays) * dayWidth)
                        let barHeight: CGFloat = task.isSummary ? 8 : 20
                        let rect = CGRect(x: xStart, y: centerY - barHeight / 2, width: width, height: barHeight)

                        let color: Color = task.isSummary
                            ? primaryInk
                            : (task.isCritical ? palette.criticalRed : palette.accentBlue)

                        context.fill(
                            Path(roundedRect: rect, cornerRadius: task.isSummary ? 3 : 6),
                            with: .color(color.opacity(task.isSummary ? 0.95 : 0.90))
                        )

                        if !task.isSummary && task.percentComplete > 0 {
                            let progressW = rect.width * min(1, max(0, task.percentComplete / 100))
                            let progressRect = CGRect(x: rect.minX, y: rect.minY, width: progressW, height: rect.height)
                            context.fill(
                                Path(roundedRect: progressRect, cornerRadius: 6),
                                with: .color(Color.white.opacity(colorScheme == .dark ? 0.22 : 0.30))
                            )
                        }
                        rectByTaskID[task.id] = rect
                    }
                }

                // 3. Flèches de dépendance
                for dep in dependencies {
                    guard let predRect = rectByTaskID[dep.predecessorId],
                          let succRect = rectByTaskID[dep.successorId] else { continue }

                    let startPt = CGPoint(x: predRect.maxX, y: predRect.midY)
                    let endPt = CGPoint(x: succRect.minX, y: succRect.midY)
                    let midX = max(startPt.x + 10, (startPt.x + endPt.x) / 2)

                    var path = Path()
                    path.move(to: startPt)
                    path.addLine(to: CGPoint(x: midX, y: startPt.y))
                    path.addLine(to: CGPoint(x: midX, y: endPt.y))
                    path.addLine(to: endPt)

                    context.stroke(path, with: .color(linkColor), lineWidth: 1.4)

                    var arrow = Path()
                    arrow.move(to: endPt)
                    arrow.addLine(to: CGPoint(x: endPt.x - 6, y: endPt.y - 4))
                    arrow.addLine(to: CGPoint(x: endPt.x - 6, y: endPt.y + 4))
                    arrow.closeSubpath()
                    context.fill(arrow, with: .color(linkColor))
                }
            }
            .frame(width: totalWidth, height: totalHeight)

            // Zones de clic alignées exactement sous l'en-tête
            VStack(spacing: 0) {
                Color.clear.frame(height: headerHeight)
                ForEach(tasks) { task in
                    Color.clear
                        .frame(height: rowHeight)
                        .contentShape(Rectangle())
                        .onTapGesture { onSelectTask(task.id) }
                }
            }
            .frame(width: totalWidth, height: totalHeight, alignment: .topLeading)
        }
        .frame(width: totalWidth, height: totalHeight, alignment: .topLeading)
    }
}
