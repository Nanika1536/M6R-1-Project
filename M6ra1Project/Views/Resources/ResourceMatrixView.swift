//
//  Untitled.swift
//  M6ra1Project
//
//  Created by M6RA1 on 22/12/2026.
//
import SwiftUI

struct ResourceAllocationRow: Identifiable, Hashable {
    let id: UUID
    let resourceName: String
    let role: String
    let capacityPercent: Double
    /// Charge en pourcentage par période (ex. jour ou semaine)
    let loadsByPeriod: [Double]

    var peakLoad: Double {
        loadsByPeriod.max() ?? 0
    }

    var isOverloaded: Bool {
        peakLoad > capacityPercent
    }
}

struct ResourceMatrixView: View {
    let periodLabels: [String]
    let rows: [ResourceAllocationRow]
    var onSelectResource: ((UUID) -> Void)?

    @Environment(\.colorScheme) private var colorScheme
    @State private var onlyOverloaded: Bool = false
    @State private var selectedRowID: UUID?

    private var visibleRows: [ResourceAllocationRow] {
        onlyOverloaded ? rows.filter(\.isOverloaded) : rows
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            headerBar

            ScrollView([.horizontal, .vertical]) {
                VStack(spacing: 0) {
                    matrixHeader
                    Divider().opacity(0.25)

                    ForEach(visibleRows) { row in
                        matrixRow(row)
                        Divider().opacity(0.12)
                    }
                }
                .padding(.bottom, 8)
            }
            .modifier(LiquidGlassCardModifier(radius: 16, elevated: false))
        }
    }

    private var headerBar: some View {
        HStack(spacing: 12) {
            VStack(alignment: .leading, spacing: 2) {
                Text("Matrice des ressources")
                    .font(.headline)
                    .foregroundStyle(Theme.inkPrimary(for: colorScheme))
                Text("\(rows.filter(\.isOverloaded).count) surcharge(s) détectée(s)")
                    .font(.caption)
                    .foregroundStyle(Theme.inkSecondary(for: colorScheme))
            }

            Spacer()

            Button {
                onlyOverloaded.toggle()
            } label: {
                Label(
                    onlyOverloaded ? "Surcharges uniquement" : "Toutes les ressources",
                    systemImage: onlyOverloaded ? "exclamationmark.triangle.fill" : "square.grid.2x2"
                )
                .font(.subheadline.weight(.medium))
                .foregroundStyle(onlyOverloaded ? Theme.overloadRed : Theme.inkPrimary(for: colorScheme))
                .padding(.horizontal, 12)
                .padding(.vertical, 7)
                .background(
                    (onlyOverloaded ? Theme.overloadRed : Theme.accentBlue).opacity(0.14),
                    in: Capsule()
                )
            }
            .buttonStyle(.plain)
        }
    }

    private var matrixHeader: some View {
        HStack(spacing: 0) {
            Text("Ressource")
                .font(.caption.weight(.semibold))
                .foregroundStyle(Theme.inkSecondary(for: colorScheme))
                .frame(width: 220, alignment: .leading)
                .padding(.horizontal, 12)
                .padding(.vertical, 10)

            ForEach(Array(periodLabels.enumerated()), id: \.offset) { _, label in
                Text(label)
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(Theme.inkSecondary(for: colorScheme))
                    .frame(width: 76)
                    .padding(.vertical, 10)
            }
        }
    }

    private func matrixRow(_ row: ResourceAllocationRow) -> some View {
        let isSelected = selectedRowID == row.id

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
                        if row.isOverloaded {
                            Text("\(Int(row.peakLoad))%")
                                .font(.caption2.bold())
                                .padding(.horizontal, 6)
                                .padding(.vertical, 2)
                                .background(Theme.overloadRed.opacity(0.18), in: Capsule())
                                .foregroundStyle(Theme.overloadRed)
                        }
                    }
                    Text(row.role)
                        .font(.caption2)
                        .foregroundStyle(Theme.inkSecondary(for: colorScheme))
                }
                .frame(width: 220, alignment: .leading)
                .padding(.horizontal, 12)
                .padding(.vertical, 8)
            }
            .buttonStyle(.plain)

            ForEach(Array(row.loadsByPeriod.enumerated()), id: \.offset) { _, load in
                loadCell(load: load, capacity: row.capacityPercent)
            }
        }
        .background(isSelected ? Theme.accentBlue.opacity(0.08) : Color.clear)
    }

    private func loadCell(load: Double, capacity: Double) -> some View {
        let overloaded = load > capacity
        let fillColor: Color = overloaded
            ? Theme.overloadRed.opacity(0.22)
            : (load > 0 ? Theme.accentBlue.opacity(0.14) : .clear)

        return Text(load > 0 ? "\(Int(load))%" : "—")
            .font(.caption.monospacedDigit().weight(overloaded ? .semibold : .regular))
            .foregroundStyle(overloaded ? Theme.overloadRed : Theme.inkPrimary(for: colorScheme))
            .frame(width: 76, height: 42)
            .background(fillColor)
            .overlay(
                RoundedRectangle(cornerRadius: 6)
                    .stroke(overloaded ? Theme.overloadRed.opacity(0.55) : Color.clear, lineWidth: 1)
            )
            .padding(.horizontal, 3)
            .padding(.vertical, 4)
    }
}
