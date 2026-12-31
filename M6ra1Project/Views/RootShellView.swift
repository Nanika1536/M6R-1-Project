//
//  RootShellView.swift
//  M6ra1Project
//
//  Created by M6RA1 on 22/12/2026.
//
import SwiftUI

enum StartupAction {
    case newProject
    case openProject
    case loadSampleProject
}

struct RootShellView: View {
    @Binding var route: AppRoute
    @Binding var showCommandPalette: Bool
    @Binding var colorSchemePreference: ColorSchemePreference
    @Binding var currencyCode: String
    let projectTitle: String
    let hasActiveProject: Bool
    let onToolbarAction: (String) -> Void
    let onStartupAction: (StartupAction) -> Void
    @ViewBuilder let content: () -> AnyView

    @Environment(\.colorScheme) private var colorScheme

    private var pillActions: [String] {
        switch route {
        case .gantt:
            return ["+ Tâche", "+ Jalon", "Lier", "Abaisser →", "← Hausser", "Planif. auto", "Référence", "Annuler ⌘Z"]
        case .resources:
            return ["+ Ressource", "Affecter", "Niveler", "Calendriers", "Planificateur d'équipe"]
        case .pert:
            return ["Zoom +", "Zoom −", "Chemin critique", "Disposer automatiquement"]
        case .reports:
            return ["Valeur acquise", "Exporter PDF", "Exporter Excel", "Imprimer"]
        }
    }

    private var primaryActionLabel: String {
        switch route {
        case .gantt:     return "+ Tâche"
        case .resources: return "+ Ressource"
        case .pert:      return "Zoom +"
        case .reports:   return "Valeur acquise"
        }
    }

    var body: some View {
        ZStack {
            Theme.backgroundColor(for: colorScheme)
                .ignoresSafeArea()

            VStack(spacing: 14) {
                // Barre supérieure
                HStack(spacing: 14) {
                    HStack(spacing: 10) {
                        Image("Logo")
                            .resizable()
                            .scaledToFit()
                            .frame(width: 26, height: 26)
                            .clipShape(RoundedRectangle(cornerRadius: 6, style: .continuous))

                        Text(hasActiveProject ? projectTitle : "Aucun projet ouvert")
                            .font(.headline)
                            .foregroundStyle(Theme.inkPrimary(for: colorScheme))
                            .lineLimit(1)
                    }

                    Spacer()

                    HStack(spacing: 6) {
                        ForEach(AppRoute.allCases) { item in
                            Button(item.rawValue) {
                                route = item
                            }
                            .buttonStyle(LiquidGlassPillButtonStyle(isActive: route == item))
                        }
                    }

                    Spacer()

                    Button("Nouveau") {
                        onStartupAction(.newProject)
                    }
                    .buttonStyle(LiquidGlassPillButtonStyle(isActive: false))

                    Button("Ouvrir") {
                        onStartupAction(.openProject)
                    }
                    .buttonStyle(LiquidGlassPillButtonStyle(isActive: false))

                    Menu(currencyCode) {
                        ForEach(CurrencyCatalog.all.prefix(40)) { currency in
                            Button("\(currency.code) — \(currency.name)") {
                                currencyCode = currency.code
                            }
                        }
                    }
                    .buttonStyle(LiquidGlassPillButtonStyle(isActive: false))

                    Picker("", selection: $colorSchemePreference) {
                        ForEach(ColorSchemePreference.allCases) { pref in
                            Text(pref.rawValue).tag(pref)
                        }
                    }
                    .pickerStyle(.segmented)
                    .labelsHidden()
                    .frame(width: 165)

                    Button("⌘K Rechercher une commande") {
                        showCommandPalette = true
                    }
                    .buttonStyle(LiquidGlassPillButtonStyle(isActive: false))
                }
                .padding(.horizontal, 18)
                .padding(.vertical, 11)
                .floatingCard(radius: 20, elevated: true)

                // Barre d'actions contextuelle
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 10) {
                        ForEach(pillActions, id: \.self) { label in
                            Button(label) {
                                onToolbarAction(label)
                            }
                            .buttonStyle(LiquidGlassPillButtonStyle(isActive: label == primaryActionLabel))
                            .disabled(!hasActiveProject)
                        }
                    }
                    .padding(.vertical, 2)
                }
                .padding(.horizontal, 14)
                .padding(.vertical, 9)
                .floatingCard(radius: 20)

                // Rail latéral + carte principale
                HStack(alignment: .top, spacing: 14) {
                    VStack(alignment: .leading, spacing: 6) {
                        Text("Affichages")
                            .font(.subheadline.bold())
                            .foregroundStyle(Theme.inkSecondary(for: colorScheme))
                            .padding(.horizontal, 10)
                            .padding(.top, 8)

                        sidebarRow("Diagramme de Gantt", target: .gantt)
                        sidebarRow("Réseau de tâches", target: .pert)
                        sidebarRow("Tableau des ressources", target: .resources)
                        sidebarRow("Rapports", target: .reports)

                        Spacer()
                    }
                    .padding(10)
                    .frame(width: 215)
                    .floatingCard(radius: 22)

                    if hasActiveProject {
                        content()
                            .frame(maxWidth: .infinity, maxHeight: .infinity)
                            .floatingCard(radius: 22)
                    } else {
                        StartupChoiceView(onStartupAction: onStartupAction)
                            .frame(maxWidth: .infinity, maxHeight: .infinity)
                            .floatingCard(radius: 22)
                    }
                }
            }
            .padding(16)
        }
    }

    private func sidebarRow(_ title: String, target: AppRoute) -> some View {
        let isSelected = route == target
        return Button {
            route = target
        } label: {
            HStack {
                Text(title)
                    .font(.callout.weight(isSelected ? .semibold : .regular))
                    .foregroundStyle(Theme.inkPrimary(for: colorScheme))
                Spacer()
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 9)
            .background(
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .fill(
                        colorScheme == .dark
                            ? Color.white.opacity(isSelected ? 0.14 : 0.0)
                            : Color.white.opacity(isSelected ? 0.72 : 0.0)
                    )
            )
            .overlay(
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .stroke(
                        isSelected
                            ? Color.white.opacity(colorScheme == .dark ? 0.20 : 0.85)
                            : Color.clear,
                        lineWidth: 0.8
                    )
            )
        }
        .buttonStyle(.plain)
    }
}

private struct StartupChoiceView: View {
    let onStartupAction: (StartupAction) -> Void

    var body: some View {
        VStack(spacing: 18) {
            Image("Logo")
                .resizable()
                .scaledToFit()
                .frame(width: 72, height: 72)
                .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))

            Text("Bienvenue dans M6ra1Project")
                .font(.title2.bold())

            Text("Choisis comment démarrer : créer un nouveau projet ou ouvrir un projet existant.")
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
                .frame(maxWidth: 420)

            HStack(spacing: 12) {
                Button("Nouveau projet") {
                    onStartupAction(.newProject)
                }
                .buttonStyle(.borderedProminent)

                Button("Ouvrir un projet existant…") {
                    onStartupAction(.openProject)
                }
                .buttonStyle(.bordered)

                Button("Charger l'exemple Alpha") {
                    onStartupAction(.loadSampleProject)
                }
                .buttonStyle(.plain)
                .foregroundStyle(.secondary)
            }
        }
        .padding(32)
    }
}
