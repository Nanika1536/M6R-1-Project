//
//  ResourceMatrixView.swift
//  M6ra1Project
//

import SwiftUI

struct ResourceMatrixView: View {
    let rows: [ResourceAllocationRow]
    let periodLabels: [String]
    var onSelectResource: ((UUID) -> Void)? = nil

    @Environment(\.colorScheme) private var colorScheme
    @State private var selectedRowID: UUID?
    @State private var searchText: String = ""
    @State private var onlyOverloaded: Bool = false

    private var palette: M6Palette {
        M6Palette.current(scheme: colorScheme)
    }

    private var filteredRows: [ResourceAllocationRow] {
        rows.filter { row in
            let matchesSearch = searchText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
                || row.resourceName.localizedCaseInsensitiveContains(searchText)
                || row.kind.rawValue.localizedCaseInsensitiveContains(searchText)
            let matchesOverload = !onlyOverloaded || row.isOverloaded
            return matchesSearch && matchesOverload
        }
    }

    var body: some View {
        VStack(spacing: 0) {
            toolbarHeader
            Divider()

            if filteredRows.isEmpty {
                emptyState
            } else {
                ScrollView([.horizontal, .vertical]) {
                    LazyVStack(alignment: .leading, spacing: 0) {
                        matrixHeader
                        Divider()

                        ForEach(filteredRows) { row in
                            matrixRow(row)
                            Divider()
                        }
                    }
                }
            }
        }
        .onChange(of: rows) { _, newRows in
            if let currentID = selectedRowID, !newRows.contains(where: { $0.id == currentID }) {
                selectedRowID = nil
            }
        }
    }

    private var toolbarHeader: some View {
        HStack(spacing: 12) {
            TextField("Filtrer les ressources…", text: $searchText)
                .textFieldStyle(.roundedBorder)
                .frame(maxWidth: 260)

            Toggle("Surcharges uniquement", isOn: $onlyOverloaded)
                .toggleStyle(.switch)

            Spacer()

            Text("\(filteredRows.count) ressource(s)")
                .font(.caption)
                .foregroundStyle(Theme.inkSecondary(for: colorScheme))
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
    }

    private var matrixHeader: some View {
        HStack(spacing: 0) {
            Text("Ressource")
                .font(.caption.weight(.semibold))
                .foregroundStyle(Theme.inkSecondary(for: colorScheme))
                .frame(width: 228, alignment: .leading)
                .padding(.horizontal, 12)
                .padding(.vertical, 8)

            ForEach(Array(periodLabels.enumerated()), id: \.offset) { _, label in
                Text(label)
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(Theme.inkSecondary(for: colorScheme))
                    .frame(width: 76, alignment: .center)
                    .padding(.vertical, 8)
            }
        }
    }

    private func matrixRow(_ row: ResourceAllocationRow) -> some View {
        let isSelected = selectedRowID == row.id
        let columnCount = max(periodLabels.count, row.loads.count)
        let p = palette

        return HStack(spacing: 0) {
            Button {
                selectedRowID = row.id
                onSelectResource?(row.id)
            } label: {
                VStack(alignment: .leading, spacing: 2) {
                    HStack(spacing: 6) {
                        Text(row.resourceName)
                            .font(.subheadline.weight(.medium))
                            .foregroundStyle(Theme.inkPrimary(for: colorScheme))
                            .lineLimit(1)

                        if row.isOverloaded {
                            Text("\(Int(row.peakLoadPercent.rounded()))%")
                                .font(.caption2.bold())
                                .padding(.horizontal, 6)
                                .padding(.vertical, 2)
                                .background(p.criticalRed.opacity(0.18), in: Capsule())
                                .foregroundStyle(p.criticalRed)
                        }
                    }

                    Text(row.kind.rawValue.capitalized)
                        .font(.caption2)
                        .foregroundStyle(Theme.inkSecondary(for: colorScheme))
                }
                .frame(width: 228, alignment: .leading)
                .padding(.horizontal, 12)
                .padding(.vertical, 8)
            }
            .buttonStyle(.plain)

            ForEach(0..<columnCount, id: \.self) { index in
                let periodLoad = index < row.loads.count ? row.loads[index].loadPercent : 0
                loadCell(load: periodLoad, capacity: row.capacityPercent)
            }
        }
        .background(isSelected ? p.accentBlue.opacity(0.08) : Color.clear)
    }

    private func loadCell(load: Double, capacity: Double) -> some View {
        let overloaded = load > capacity + 0.0001
        let p = palette
        let fillColor: Color = overloaded
            ? p.criticalRed.opacity(0.22)
            : (load > 0 ? p.accentBlue.opacity(0.14) : .clear)

        return Text(load > 0 ? "\(Int(load.rounded()))%" : "—")
            .font(.caption.monospacedDigit().weight(overloaded ? .semibold : .regular))
            .foregroundStyle(overloaded ? p.criticalRed : Theme.inkPrimary(for: colorScheme))
            .frame(width: 76, height: 34)
            .background(fillColor)
    }

    private var emptyState: some View {
        VStack(spacing: 6) {
            Text("Aucune affectation à afficher")
                .font(.subheadline.weight(.medium))
                .foregroundStyle(Theme.inkPrimary(for: colorScheme))
            Text("Ajuste le filtre ou vérifie les affectations du projet.")
                .font(.caption)
                .foregroundStyle(Theme.inkSecondary(for: colorScheme))
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .padding(24)
    }
}
