//
//  PertNetworkView.swift
//  M6ra1Project
//

import SwiftUI

struct PertNetworkView: View {
    let project: ProjectModel
    @Binding var selectedTaskID: UUID?

    @Environment(\.colorScheme) private var colorScheme
    @State private var zoomScale: CGFloat = 1.0
    @State private var criticalOnly: Bool = false

    private var palette: M6Palette {
        M6Palette.current(scheme: colorScheme)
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

        VStack(alignment: .leading, spacing: 12) {
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Réseau de tâches (PERT)")
                        .font(.title2.bold())
                        .foregroundStyle(p.textPrimary)
                    Text("\(displayedTasks.count) nœud(s) · \(project.dependencies.count) lien(s)")
                        .font(.caption)
                        .foregroundStyle(p.textSecondary)
                }

                Spacer()

                Toggle("Chemin critique", isOn: $criticalOnly)
                    .toggleStyle(.switch)

                Button("Zoom −") {
                    zoomScale = max(0.75, zoomScale - 0.15)
                }
                .buttonStyle(.bordered)

                Button("Zoom +") {
                    zoomScale = min(1.5, zoomScale + 0.15)
                }
                .buttonStyle(.borderedProminent)
            }

            if displayedTasks.isEmpty {
                ContentUnavailableView(
                    "Aucune tâche à afficher",
                    systemImage: "point.3.connected.trianglepath.dotted",
                    description: Text("Ajoute des tâches dans le Gantt ou désactive le filtre chemin critique.")
                )
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                ScrollView([.horizontal, .vertical]) {
                    LazyVGrid(
                        columns: [GridItem(.adaptive(minimum: 230 * zoomScale), spacing: 14)],
                        spacing: 14
                    ) {
                        ForEach(displayedTasks) { task in
                            let isSelected = task.id == selectedTaskID
                            let preds = predecessorLabels(for: task.id)

                            VStack(alignment: .leading, spacing: 8) {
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
                            .frame(maxWidth: .infinity, alignment: .leading)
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
                    }
                    .padding(4)
                }
            }
        }
        .padding(20)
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
