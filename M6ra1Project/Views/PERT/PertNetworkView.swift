//
//  PertNetworkView.swift
//  M6ra1Project
//

import SwiftUI

struct PertNetworkView: View {
    @Binding var project: ProjectModel
    @Binding var selectedTaskID: UUID?
    @Binding var zoomPercent: Double

    @Environment(\.colorScheme) private var colorScheme
    @State private var criticalOnly: Bool = false
    @State private var linkDragMode: Bool = false
    @State private var draggingSourceID: UUID? = nil
    @State private var hoveredTargetID: UUID? = nil
    @State private var dragStartCenter: CGPoint = .zero
    @State private var dragCurrentPoint: CGPoint = .zero
    @State private var nodeCenters: [UUID: CGPoint] = [:]
    @State private var statusBanner: String? = nil

    private let baseCardWidth: CGFloat = 240
    private let baseCardHeight: CGFloat = 132
    private let spacing: CGFloat = 14
    private let coordinateSpaceName = "pertCanvasSpace"

    private var palette: M6Palette {
        M6Palette.current(scheme: colorScheme)
    }

    private var zoomScale: CGFloat {
        CGFloat(max(50, min(200, zoomPercent)) / 100.0)
    }

    private var displayedTasks: [TaskItem] {
        criticalOnly ? project.tasks.filter(\.isCritical) : project.tasks
    }

    private func predecessorLabels(for taskID: UUID) -> [String] {
        project.dependencies
            .filter { $0.successorId == taskID }
            .compactMap { dep in
                guard let idx = project.tasks.firstIndex(where: { $0.id == dep.predecessorId }) else {
                    return nil
                }
                return "\(idx + 1)"
            }
    }

    var body: some View {
        let p = palette

        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 12) {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Réseau de tâches (PERT)")
                        .font(.title2.bold())
                        .foregroundStyle(p.textPrimary)
                    Text("\(displayedTasks.count) nœud(s) · \(project.dependencies.count) lien(s) · \(Int(zoomPercent)) %")
                        .font(.caption)
                        .foregroundStyle(p.textSecondary)
                }

                Spacer()

                Toggle(isOn: $linkDragMode) {
                    Label("Lier (Glisser)", systemImage: "arrow.triangle.branch")
                        .font(.callout.weight(.medium))
                }
                .toggleStyle(.button)
                .tint(p.accentBlue)

                Toggle("Chemin critique", isOn: $criticalOnly)
                    .toggleStyle(.switch)
            }
            .padding(.horizontal, 20)
            .padding(.top, 20)
            .padding(.bottom, 12)

            if let banner = statusBanner {
                HStack(spacing: 8) {
                    Image(systemName: "hand.draw")
                        .foregroundStyle(p.accentBlue)
                    Text(banner)
                        .font(.caption)
                        .foregroundStyle(p.textSecondary)
                    Spacer()
                    Button("OK") { statusBanner = nil }
                        .font(.caption2)
                        .buttonStyle(.plain)
                        .foregroundStyle(p.accentBlue)
                }
                .padding(.horizontal, 20)
                .padding(.bottom, 8)
            }

            Divider()

            if displayedTasks.isEmpty {
                ContentUnavailableView(
                    "Aucune tâche à afficher",
                    systemImage: "point.3.connected.trianglepath.dotted",
                    description: Text("Ajoute des tâches dans le Gantt ou désactive le filtre chemin critique.")
                )
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                GeometryReader { proxy in
                    let availableWidth = max(baseCardWidth, proxy.size.width - 40)
                    let columnsCount = max(1, Int((availableWidth + spacing) / (baseCardWidth + spacing)))
                    let rowsCount = max(1, Int(ceil(Double(displayedTasks.count) / Double(columnsCount))))

                    let unscaledWidth = CGFloat(columnsCount) * baseCardWidth + CGFloat(max(0, columnsCount - 1)) * spacing
                    let unscaledHeight = CGFloat(rowsCount) * baseCardHeight + CGFloat(max(0, rowsCount - 1)) * spacing

                    ScrollView(linkDragMode ? [] : [.horizontal, .vertical]) {
                        let gridColumns = Array(
                            repeating: GridItem(.fixed(baseCardWidth), spacing: spacing),
                            count: columnsCount
                        )

                        ZStack(alignment: .topLeading) {
                            dependencyOverlay(palette: p)

                            LazyVGrid(columns: gridColumns, alignment: .leading, spacing: spacing) {
                                ForEach(displayedTasks) { task in
                                    nodeCard(task: task, palette: p)
                                }
                            }
                            .frame(width: unscaledWidth, height: unscaledHeight, alignment: .topLeading)

                            if let sourceID = draggingSourceID,
                               let start = nodeCenters[sourceID] ?? (dragStartCenter == .zero ? nil : dragStartCenter) {
                                Path { path in
                                    path.move(to: start)
                                    path.addLine(to: dragCurrentPoint)
                                }
                                .stroke(
                                    p.accentBlue,
                                    style: StrokeStyle(lineWidth: 2.5, dash: [6, 4])
                                )
                            }
                        }
                        .coordinateSpace(name: coordinateSpaceName)
                        .frame(width: unscaledWidth, height: unscaledHeight, alignment: .topLeading)
                        .scaleEffect(zoomScale, anchor: .topLeading)
                        .frame(
                            width: unscaledWidth * zoomScale,
                            height: unscaledHeight * zoomScale,
                            alignment: .topLeading
                        )
                        .padding(20)
                    }
                }
            }
        }
    }

    private func dependencyOverlay(palette p: M6Palette) -> some View {
        Canvas { context, _ in
            for dep in project.dependencies {
                guard let from = nodeCenters[dep.predecessorId],
                      let to = nodeCenters[dep.successorId] else { continue }

                let isCriticalLink =
                    project.tasks.first(where: { $0.id == dep.predecessorId })?.isCritical == true &&
                    project.tasks.first(where: { $0.id == dep.successorId })?.isCritical == true

                var path = Path()
                path.move(to: from)
                let midX = (from.x + to.x) * 0.5
                path.addCurve(
                    to: to,
                    control1: CGPoint(x: midX, y: from.y),
                    control2: CGPoint(x: midX, y: to.y)
                )

                context.stroke(
                    path,
                    with: .color((isCriticalLink ? p.criticalRed : p.accentBlue).opacity(0.65)),
                    lineWidth: isCriticalLink ? 2.2 : 1.5
                )
            }
        }
        .allowsHitTesting(false)
    }

    private func nodeCard(task: TaskItem, palette p: M6Palette) -> some View {
        let isSelected = task.id == selectedTaskID
        let isSource = task.id == draggingSourceID
        let isTargetHover = task.id == hoveredTargetID && task.id != draggingSourceID
        let preds = predecessorLabels(for: task.id)

        let strokeColor: Color = {
            if isTargetHover { return .green }
            if isSource { return p.accentBlue }
            if isSelected { return p.accentBlue }
            if task.isCritical { return p.criticalRed.opacity(0.75) }
            return Color.clear
        }()

        return VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 6) {
                Text(task.outlineNumber.isEmpty ? "Tâche" : task.outlineNumber)
                    .font(.caption.bold())
                    .foregroundStyle(p.textSecondary)

                if task.isMilestone {
                    badge("JALON", tint: p.accentBlue)
                }

                Spacer()

                if linkDragMode {
                    Image(systemName: "arrow.right.circle.fill")
                        .font(.caption)
                        .foregroundStyle(p.accentBlue)
                } else if task.isCritical {
                    badge("CRITIQUE", tint: p.criticalRed)
                }
            }

            Text(task.name)
                .font(.headline)
                .foregroundStyle(p.textPrimary)
                .lineLimit(2)

            HStack {
                Text("Durée : \(task.durationDays) j")
                Spacer()
                Text("Marge : \(task.totalSlackDays) j")
                    .foregroundStyle(task.isCritical ? p.criticalRed : p.textSecondary)
            }
            .font(.caption.monospacedDigit())
            .foregroundStyle(p.textSecondary)

            HStack {
                Text("Avancement : \(Int(task.percentComplete.rounded())) %")
                Spacer()
                if !preds.isEmpty {
                    Text("Préd. : \(preds.joined(separator: ", "))")
                }
            }
            .font(.caption2)
            .foregroundStyle(p.textSecondary)
        }
        .padding(14)
        .frame(width: baseCardWidth, height: baseCardHeight, alignment: .topLeading)
        .background(
            GeometryReader { geo in
                Color.clear.onAppear {
                    let frame = geo.frame(in: .named(coordinateSpaceName))
                    nodeCenters[task.id] = CGPoint(x: frame.midX, y: frame.midY)
                }
                .onChange(of: geo.frame(in: .named(coordinateSpaceName))) { _, frame in
                    nodeCenters[task.id] = CGPoint(x: frame.midX, y: frame.midY)
                }
            }
        )
        .background(isTargetHover ? p.accentBlue.opacity(0.14) : p.elevatedBg)
        .overlay(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .stroke(strokeColor, lineWidth: (isSelected || isSource || isTargetHover) ? 2.5 : 1)
        )
        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
        .contentShape(Rectangle())
        .onTapGesture {
            selectedTaskID = task.id
        }
        .gesture(
            linkDragMode
                ? DragGesture(minimumDistance: 6, coordinateSpace: .named(coordinateSpaceName))
                    .onChanged { value in
                        if draggingSourceID == nil {
                            draggingSourceID = task.id
                            dragStartCenter = nodeCenters[task.id] ?? value.startLocation
                        }
                        dragCurrentPoint = value.location
                        hoveredTargetID = findNode(at: value.location, excluding: task.id)
                    }
                    .onEnded { value in
                        let targetID = findNode(at: value.location, excluding: task.id)
                        if let targetID {
                            toggleDependency(from: task.id, to: targetID)
                        }
                        draggingSourceID = nil
                        hoveredTargetID = nil
                        dragStartCenter = .zero
                        dragCurrentPoint = .zero
                    }
                : nil
        )
    }

    private func findNode(at point: CGPoint, excluding sourceID: UUID) -> UUID? {
        let halfW = baseCardWidth * 0.5 + 10
        let halfH = baseCardHeight * 0.5 + 10
        return displayedTasks.first(where: { candidate in
            guard candidate.id != sourceID, let center = nodeCenters[candidate.id] else { return false }
            return abs(point.x - center.x) <= halfW && abs(point.y - center.y) <= halfH
        })?.id
    }

    private func toggleDependency(from sourceID: UUID, to targetID: UUID) {
        guard sourceID != targetID else { return }

        if let existingIndex = project.dependencies.firstIndex(where: {
            $0.predecessorId == sourceID && $0.successorId == targetID
        }) {
            project.dependencies.remove(at: existingIndex)
            ScheduleEngine.recalculate(project: &project)
            statusBanner = "Lien supprimé entre deux tâches."
            return
        }

        let dep = TaskDependency(
            predecessorId: sourceID,
            successorId: targetID,
            type: .finishToStart
        )
        project.dependencies.append(dep)
        ScheduleEngine.recalculate(project: &project)
        selectedTaskID = targetID
        statusBanner = "Lien Fin-Début créé par glisser-déposer."
    }

    private func badge(_ text: String, tint: Color) -> some View {
        Text(text)
            .font(.caption2.bold())
            .padding(.horizontal, 6)
            .padding(.vertical, 2)
            .background(tint.opacity(0.16), in: Capsule())
            .foregroundStyle(tint)
    }
}
