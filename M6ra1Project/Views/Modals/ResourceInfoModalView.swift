//
//  ResourceInfoModalView.swift
//  M6ra1Project
//
//  Created by M6RA1 on 31/12/2026.
//
import SwiftUI

struct ResourceInfoModalView: View {
    @Environment(\.dismiss) private var dismiss

    @Binding var resource: ResourceItem
    let currencyCode: String
    let loadSummary: ResourceLoadSummary?
    var onDelete: (() -> Void)? = nil

    @State private var draftName: String
    @State private var draftKind: ResourceKind
    @State private var draftHourlyRate: Double

    init(
        resource: Binding<ResourceItem>,
        currencyCode: String = "MGA",
        loadSummary: ResourceLoadSummary? = nil,
        onDelete: (() -> Void)? = nil
    ) {
        self._resource = resource
        self.currencyCode = currencyCode
        self.loadSummary = loadSummary
        self.onDelete = onDelete
        self._draftName = State(initialValue: resource.wrappedValue.name)
        self._draftKind = State(initialValue: resource.wrappedValue.kind)
        self._draftHourlyRate = State(initialValue: resource.wrappedValue.hourlyRate)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            HStack {
                Text("Propriétés de la ressource")
                    .font(.title3.bold())
                Spacer()
                if let onDelete {
                    Button("Supprimer", role: .destructive) {
                        onDelete()
                        dismiss()
                    }
                }
            }

            if let summary = loadSummary {
                HStack(spacing: 12) {
                    Label(
                        summary.isOverallocated ? "Surchargée" : "Capacité OK",
                        systemImage: summary.isOverallocated ? "exclamationmark.triangle.fill" : "checkmark.circle.fill"
                    )
                    .foregroundStyle(summary.isOverallocated ? .orange : .green)

                    Text("Pic : \(Int(summary.peakUnits * 100)) % / \(Int(summary.maxUnits * 100)) %")
                        .font(.caption.monospacedDigit())
                        .foregroundStyle(.secondary)

                    Spacer()

                    Text("Coût est. : \(Int(summary.estimatedCost)) \(currencyCode)")
                        .font(.caption.monospacedDigit())
                        .foregroundStyle(.secondary)
                }
                .padding(10)
                .background(.quaternary.opacity(0.45))
                .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
            }

            Form {
                TextField("Nom", text: $draftName)

                Picker("Type", selection: $draftKind) {
                    Text("Travail").tag(ResourceKind.work)
                    Text("Matériel").tag(ResourceKind.material)
                    Text("Coût").tag(ResourceKind.cost)
                }

                HStack {
                    TextField("Taux horaire", value: $draftHourlyRate, format: .number)
                    Text(currencyCode)
                        .foregroundStyle(.secondary)
                }
            }
            .formStyle(.grouped)

            HStack {
                Spacer()
                Button("Annuler") {
                    dismiss()
                }
                Button("Enregistrer") {
                    let trimmed = draftName.trimmingCharacters(in: .whitespacesAndNewlines)
                    resource.name = trimmed.isEmpty ? resource.name : trimmed
                    resource.kind = draftKind
                    resource.hourlyRate = max(0, draftHourlyRate)
                    dismiss()
                }
                .buttonStyle(.borderedProminent)
            }
        }
        .padding(22)
        .frame(width: 470, height: 350)
    }
}
