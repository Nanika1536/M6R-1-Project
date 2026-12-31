//
//  TeamPlannerView.swift
//  M6ra1Project
//

import SwiftUI

struct TeamPlannerView: View {
    @Binding var project: ProjectModel
    @Binding var selectedTaskID: UUID?

    @Environment(\.colorScheme) private var colorScheme
    @State private var searchText: String = ""
    @State private var showUnassignedOnly: Bool = false

    private var palette: M6Palette {
        M6Palette.current(scheme: colorScheme)
    }

    private var filteredResources: [ResourceItem] {
        let query = searchText.trimmingCharacters(in: .whitespacesAndNewlines)
        return project.resources.filter { res in
            let matchesQuery = query.isEmpty || res.name.localizedCaseInsensitiveContains(query)
            let hasAssignments = project.assignments.contains { $0.resourceId == res.id }
            let matchesFilter = !showUnassignedOnly || !hasAssignments
            return matchesQuery && matchesFilter
        }
    }

    private var unassignedTasks: [TaskItem] {
        let assignedIDs = Set(project.assignments.map(\.taskId))
        return project.tasks.filter { !assignedIDs.contains($0.id) }
    }

    var body: some View {
        let primaryInk = Theme.inkPrimary(for: colorScheme)
        let secondaryInk = Theme.inkSecondary(for: colorScheme)
        let p = palette

        VStack(alignment: .leading, spacing: 14) {
            HStack(spacing: 12) {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Planificateur d'équipe")
                        .font(.title2.bold())
                        .foregroundStyle(primaryInk)
                    Text("\(project.resources.count) ressource(s) · \(unassignedTasks.count) tâche(s) non affectée(s)")
                        .font(.caption)
                        .foregroundStyle(secondaryInk)
                }

                Spacer()

                TextField("Rechercher une ressource…", text: $searchText)
                    .textFieldStyle(.roundedBorder)
                    .frame(width: 220)

                Toggle("Sans affectation", isOn: $showUnassignedOnly)
                    .toggleStyle(.switch)
            }

            // Bandeau des tâches non affectées
            if !unassignedTasks.isEmpty {
                VStack(alignment: .leading, spacing: 8) {
                    Text("Tâches non affectées")
                        .font(.caption.bold())
                        .foregroundStyle(secondaryInk)

                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 8) {
                            ForEach(unassignedTasks, id: \.id) { task in
                                let isSelected = task.id == selectedTaskID
                                HStack(spacing: 6) {
                                    Circle()
                                        .fill(task.isCritical ? p.criticalRed : p.accentBlue)
                                        .frame(width: 7, height: 7)
                                    Text(task.name)
                                        .font(.caption.weight(.medium))
                                        .foregroundStyle(primaryInk)
                                    Text("\(task.durationDays)j")
                                        .font(.caption2.monospacedDigit())
                                        .foregroundStyle(secondaryInk)
                                }
                                .padding(.horizontal, 10)
                                .padding(.vertical, 6)
                                .background(Theme.innerCardTint(for: colorScheme))
                                .overlay(
                                    Capsule()
                                        .stroke(isSelected ? p.accentBlue : Color.clear, lineWidth: 1.5)
                                )
                                .clipShape(Capsule())
                                .onTapGesture {
                                    selectedTaskID = task.id
                                }
                            }
                        }
                    }
                }
            }

            // Lignes par ressource
            ScrollView {
                LazyVStack(spacing: 10) {
                    ForEach(filteredResources) { resource in
                        resourceLane(for: resource, primaryInk: primaryInk, secondaryInk: secondaryInk, palette: p)
                    }
                }
            }
        }
        .padding(20)
    }

    private func resourceLane(
        for resource: ResourceItem,
        primaryInk: Color,
        secondaryInk: Color,
        palette p: M6Palette
    ) -> some View {
        let assignments = project.assignments.filter { $0.resourceId == resource.id }
        let totalUnitsPercent = assignments.reduce(0.0) { acc, assign in
            acc + (assign.units <= 2.0 ? assign.units * 100.0 : assign.units)
        }
        let capacityPercent = max(100.0, resource.maxUnits <= 2.0 ? resource.maxUnits * 100.0 : resource.maxUnits)
        let isOverloaded = totalUnitsPercent > capacityPercent + 0.0001

        return VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text(resource.name)
                    .font(.headline)
                    .foregroundStyle(primaryInk)

                Text(resource.kind.rawValue.capitalized)
                    .font(.caption)
                    .foregroundStyle(secondaryInk)

                Spacer()

                Text("Charge : \(Int(totalUnitsPercent.rounded()))% / \(Int(capacityPercent.rounded()))%")
                    .font(.caption.bold().monospacedDigit())
                    .padding(.horizontal, 8)
                    .padding(.vertical, 3)
                    .background(
                        (isOverloaded ? p.criticalRed : p.accentBlue).opacity(0.16),
                        in: Capsule()
                    )
                    .foregroundStyle(isOverloaded ? p.criticalRed : p.accentBlue)
            }

            if assignments.isEmpty {
                Text("Aucune tâche affectée")
                    .font(.caption)
                    .foregroundStyle(secondaryInk)
            } else {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 8) {
                        ForEach(assignments) { assign in
                            if let task = project.tasks.first(where: { $0.id == assign.taskId }) {
                                let isSelected = task.id == selectedTaskID
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(task.name)
                                        .font(.caption.weight(.semibold))
                                        .foregroundStyle(primaryInk)
                                        .lineLimit(1)
                                    Text("\(task.durationDays) j · \(Int((assign.units <= 2.0 ? assign.units * 100 : assign.units).rounded()))%")
                                        .font(.caption2.monospacedDigit())
                                        .foregroundStyle(secondaryInk)
                                }
                                .padding(.horizontal, 10)
                                .padding(.vertical, 6)
                                .background(
                                    (task.isCritical ? p.criticalRed : p.accentBlue).opacity(0.14),
                                    in: RoundedRectangle(cornerRadius: 8, style: .continuous)
                                )
                                .overlay(
                                    RoundedRectangle(cornerRadius: 8, style: .continuous)
                                        .stroke(isSelected ? p.accentBlue : Color.clear, lineWidth: 1.5)
                                )
                                .onTapGesture {
                                    selectedTaskID = task.id
                                }
                            }
                        }
                    }
                }
            }
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Theme.innerCardTint(for: colorScheme))
        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
    }
}
