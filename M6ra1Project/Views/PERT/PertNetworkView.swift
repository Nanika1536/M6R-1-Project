//
//  PertNetworkView.swift
//  M6ra1Project
//

import SwiftUI

struct PertNetworkView: View {
    let project: ProjectModel
    @Binding var selectedTaskID: UUID?
    @Binding var zoomPercent: Double

    @Environment(\.colorScheme) private var colorScheme
    @State private var criticalOnly: Bool = false

    private let baseCardWidth: CGFloat = 240
    private let baseCardHeight: CGFloat = 132
    private let spacing: CGFloat = 14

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
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Réseau de tâches (PERT)")
                        .font(.title2.bold())
                        .foregroundStyle(p.textPrimary)
                    Text("\(displayedTasks.count) nœud(s) · \(project.dependencies.count) lien(s) · \(Int(zoomPercent)) %")
                        .font(.caption)
                        .foregroundStyle(p.textSecondary)
                }

                Spacer()

                Toggle("Chemin critique", isOn: $criticalOnly)
                    .toggleStyle(.switch)
            }
            .padding(.horizontal, 20)
            .padding(.top, 20)
            .padding(.bottom, 12)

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

                    ScrollView([.horizontal, .vertical]) {
                        let gridColumns = Array(
                            repeating: GridItem(.fixed(baseCardWidth), spacing: spacing),
                            count: columnsCount
                        )

                        LazyVGrid(columns: gridColumns, alignment: .leading, spacing: spacing) {
                            ForEach(displayedTasks) { task in
                                nodeCard(task: task, palette: p)
                            }
                        }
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

    private func nodeCard(task: TaskItem, palette p: M6Palette) -> some View {
        let isSelected = task.id == selectedTaskID
        let preds = predecessorLabels(for: task.id)

        return VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 6) {
                Text(task.outlineNumber.isEmpty ? "Tâche" : task.outlineNumber)
                    .font(.caption.bold())
                    .foregroundStyle(p.textSecondary)

                if task.isMilestone {
                    badge("JALON", tint: p.accentBlue)
                }

                Spacer()

                if task.isCritical {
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
        .background(p.elevatedBg)
        .overlay(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .stroke(
                    isSelected
                        ? p.accentBlue
                        : (task.isCritical ? p.criticalRed.opacity(0.75) : Color.clear),
                    lineWidth: isSelected ? 2 : 1
                )
        )
        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
        .contentShape(Rectangle())
        .onTapGesture {
            selectedTaskID = task.id
        }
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
