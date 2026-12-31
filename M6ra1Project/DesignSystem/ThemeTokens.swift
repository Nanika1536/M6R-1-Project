//
//  ThemeTokens.swift
//  M6ra1Project
//

import SwiftUI

enum ColorSchemePreference: String, CaseIterable, Identifiable {
    case system = "Système"
    case light = "Clair"
    case dark = "Sombre"

    var id: String { rawValue }

    var colorScheme: ColorScheme? {
        switch self {
        case .system: return nil
        case .light: return .light
        case .dark: return .dark
        }
    }
}

enum RibbonTab: String, CaseIterable, Identifiable {
    case fichier = "Fichier"
    case tache = "Tâche"
    case ressource = "Ressource"
    case projet = "Projet"
    case affichage = "Affichage"
    case rapport = "Rapport"

    var id: String { rawValue }
}

enum AppRoute: String, CaseIterable, Identifiable {
    case gantt = "Gantt"
    case reseau = "Réseau PERT"
    case calendrier = "Calendrier"
    case chronologie = "Chronologie"
    case equipe = "Équipe"
    case ressources = "Ressources"
    case utilisation = "Utilisation"
    case couts = "Coûts"
    case suivi = "Suivi"
    case rapports = "Rapports"
    case tableaux = "Tableaux"
    case parametres = "Paramètres"

    var id: String { rawValue }
}

struct M6Palette {
    let isDark: Bool
    let shellBg: Color
    let surfaceBg: Color
    let elevatedBg: Color
    let headerBg: Color
    let border: Color
    let textPrimary: Color
    let textSecondary: Color
    let accentBlue: Color
    let accentGreen: Color
    let criticalRed: Color
    let milestonePurple: Color

    static let light = M6Palette(
        isDark: false,
        shellBg: Color(nsColor: .windowBackgroundColor),
        surfaceBg: Color(white: 0.985),
        elevatedBg: Color.white,
        headerBg: Color(white: 0.955),
        border: Color.black.opacity(0.10),
        textPrimary: Color(white: 0.11),
        textSecondary: Color(white: 0.42),
        accentBlue: Color(red: 0.12, green: 0.44, blue: 0.92),
        accentGreen: Color(red: 0.13, green: 0.58, blue: 0.36),
        criticalRed: Color(red: 0.86, green: 0.22, blue: 0.24),
        milestonePurple: Color(red: 0.47, green: 0.30, blue: 0.88)
    )

    static let dark = M6Palette(
        isDark: true,
        shellBg: Color(red: 0.08, green: 0.09, blue: 0.11),
        surfaceBg: Color(red: 0.11, green: 0.12, blue: 0.15),
        elevatedBg: Color(red: 0.15, green: 0.17, blue: 0.21),
        headerBg: Color(red: 0.13, green: 0.14, blue: 0.18),
        border: Color.white.opacity(0.11),
        textPrimary: Color(white: 0.95),
        textSecondary: Color(white: 0.66),
        accentBlue: Color(red: 0.34, green: 0.62, blue: 0.98),
        accentGreen: Color(red: 0.24, green: 0.76, blue: 0.50),
        criticalRed: Color(red: 0.95, green: 0.36, blue: 0.38),
        milestonePurple: Color(red: 0.66, green: 0.50, blue: 0.98)
    )

    static func current(scheme: ColorScheme) -> M6Palette {
        scheme == .dark ? .dark : .light
    }
}

enum Theme {
    static let accentBlue = M6Palette.light.accentBlue
    static let accentGreen = M6Palette.light.accentGreen
    static let criticalRed = M6Palette.light.criticalRed
    static let milestonePurple = M6Palette.light.milestonePurple
    static let slackBlue = M6Palette.light.accentBlue

    static func inkPrimary(for scheme: ColorScheme) -> Color {
        M6Palette.current(scheme: scheme).textPrimary
    }

    static func inkSecondary(for scheme: ColorScheme) -> Color {
        M6Palette.current(scheme: scheme).textSecondary
    }

    static func innerCardTint(for scheme: ColorScheme) -> Color {
        M6Palette.current(scheme: scheme).elevatedBg
    }
}
