//
//  CommandPaletteView.swift
//  M6ra1Project
//
//  Created by M6RA1 on 22/12/2026.
//
import SwiftUI

struct CommandPaletteView: View {
    @Binding var isPresented: Bool
    let onSelectCommand: (String) -> Void
    @State private var query: String = ""

    private let commands: [(String, String)] = [
        ("+ Tâche", "Gantt"),
        ("+ Jalon", "Gantt"),
        ("Lier", "Gantt"),
        ("Abaisser →", "Gantt"),
        ("← Hausser", "Gantt"),
        ("Planif. auto", "Gantt"),
        ("Référence", "Gantt"),
        ("Annuler ⌘Z", "Historique"),
        ("Exporter PDF", "Rapports"),
        ("Exporter Excel", "Rapports"),
        ("Imprimer", "Rapports")
    ]

    private var filtered: [(String, String)] {
        let trimmed = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return commands }
        return commands.filter {
            $0.0.localizedCaseInsensitiveContains(trimmed) || $0.1.localizedCaseInsensitiveContains(trimmed)
        }
    }

    var body: some View {
        VStack(spacing: 12) {
            HStack {
                Image(systemName: "magnifyingglass")
                    .foregroundStyle(.secondary)
                TextField("Rechercher une commande…", text: $query)
                    .textFieldStyle(.plain)
                Button("Fermer") { isPresented = false }
                    .buttonStyle(.plain)
            }
            .padding(10)
            .background(.quaternary.opacity(0.5), in: RoundedRectangle(cornerRadius: 10))

            List(filtered, id: \.0) { title, category in
                Button {
                    isPresented = false
                    onSelectCommand(title)
                } label: {
                    HStack {
                        Text(title)
                        Spacer()
                        Text(category)
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                }
                .buttonStyle(.plain)
            }
        }
        .padding(16)
        .frame(width: 460, height: 340)
    }
}

