//
//  ThemeTokens.swift.swift
//  M6ra1Project
//
//  Created by M6RA1 on 22/12/2026.
//
import SwiftUI

enum AppRoute: String, CaseIterable, Identifiable {
    case gantt = "Tâche"
    case resources = "Ressource"
    case pert = "Réseau"
    case reports = "Rapport"
    var id: String { rawValue }
}

enum ColorSchemePreference: String, CaseIterable, Identifiable {
    case system = "Auto"
    case light  = "Clair"
    case dark   = "Sombre"
    var id: String { rawValue }

    var colorScheme: ColorScheme? {
        switch self {
        case .system: return nil
        case .light:  return .light
        case .dark:   return .dark
        }
    }
}

enum Theme {
    // Fonds neutres "Pro" (remplace le pastel saturé)
    static func backgroundColor(for scheme: ColorScheme) -> Color {
        scheme == .dark
            ? Color(red: 0.06, green: 0.08, blue: 0.11)
            : Color(red: 0.94, green: 0.96, blue: 0.99)
    }

    static func surfaceTint(for scheme: ColorScheme) -> Color {
        scheme == .dark
            ? Color(red: 0.11, green: 0.14, blue: 0.19)
            : Color.white.opacity(0.78)
    }

    static func innerCardTint(for scheme: ColorScheme) -> Color {
        scheme == .dark
            ? Color(red: 0.14, green: 0.17, blue: 0.23)
            : Color(red: 0.96, green: 0.97, blue: 0.99)
    }

    // Typographie à fort contraste dans les deux modes
    static func inkPrimary(for scheme: ColorScheme) -> Color {
        scheme == .dark
            ? Color(red: 0.95, green: 0.96, blue: 0.98)
            : Color(red: 0.09, green: 0.12, blue: 0.18)
    }

    static func inkSecondary(for scheme: ColorScheme) -> Color {
        scheme == .dark
            ? Color(red: 0.64, green: 0.69, blue: 0.77)
            : Color(red: 0.36, green: 0.41, blue: 0.50)
    }

    // Accents métier
    static let accentBlue      = Color(red: 0.11, green: 0.42, blue: 0.88)
    static let criticalRed     = Color(red: 0.80, green: 0.20, blue: 0.22)
    static let slackBlue       = Color(red: 0.13, green: 0.44, blue: 0.86)
    static let milestonePurple = Color(red: 0.43, green: 0.29, blue: 0.82)
    static let overloadRed     = Color(red: 0.74, green: 0.15, blue: 0.18)
}

// MARK: - Carte Liquid Glass (clair & sombre)

struct LiquidGlassCardModifier: ViewModifier {
    @Environment(\.colorScheme) private var colorScheme
    var radius: CGFloat = 20
    var elevated: Bool = false

    func body(content: Content) -> some View {
        let borderTop = colorScheme == .dark
            ? Color.white.opacity(elevated ? 0.26 : 0.16)
            : Color.white.opacity(elevated ? 0.95 : 0.78)
        let borderBottom = colorScheme == .dark
            ? Color.white.opacity(0.05)
            : Color.black.opacity(0.06)

        content
            .background(
                ZStack {
                    RoundedRectangle(cornerRadius: radius, style: .continuous)
                        .fill(colorScheme == .dark ? .ultraThinMaterial : .regularMaterial)
                    RoundedRectangle(cornerRadius: radius, style: .continuous)
                        .fill(Theme.surfaceTint(for: colorScheme).opacity(colorScheme == .dark ? 0.55 : 0.72))
                }
            )
            .clipShape(RoundedRectangle(cornerRadius: radius, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: radius, style: .continuous)
                    .stroke(
                        LinearGradient(
                            colors: [borderTop, borderBottom],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        ),
                        lineWidth: 1
                    )
            )
            .shadow(
                color: Color.black.opacity(colorScheme == .dark ? 0.35 : 0.06),
                radius: elevated ? 14 : 10,
                x: 0,
                y: elevated ? 6 : 4
            )
    }
}

extension View {
    func floatingCard(radius: CGFloat = 20, elevated: Bool = false) -> some View {
        modifier(LiquidGlassCardModifier(radius: radius, elevated: elevated))
    }
}

// MARK: - Bouton pilule Liquid Glass (actif / repos)

struct LiquidGlassPillButtonStyle: ButtonStyle {
    @Environment(\.colorScheme) private var colorScheme
    var isActive: Bool = false

    func makeBody(configuration: Configuration) -> some View {
        let pressed = configuration.isPressed
        let fill: AnyShapeStyle = isActive
            ? AnyShapeStyle(
                LinearGradient(
                    colors: [
                        Theme.accentBlue.opacity(pressed ? 0.85 : 1.0),
                        Theme.accentBlue.opacity(pressed ? 0.75 : 0.88)
                    ],
                    startPoint: .top,
                    endPoint: .bottom
                )
            )
            : AnyShapeStyle(
                colorScheme == .dark
                    ? Color.white.opacity(pressed ? 0.18 : 0.09)
                    : Color.white.opacity(pressed ? 0.65 : 0.85)
            )

        configuration.label
            .font(.callout.weight(isActive ? .semibold : .medium))
            .foregroundStyle(isActive ? .white : Theme.inkPrimary(for: colorScheme))
            .padding(.horizontal, 14)
            .padding(.vertical, 7)
            .background(
                Capsule()
                    .fill(fill)
                    .overlay(
                        Capsule()
                            .stroke(
                                isActive
                                    ? Color.white.opacity(0.35)
                                    : (colorScheme == .dark ? Color.white.opacity(0.14) : Color.black.opacity(0.08)),
                                lineWidth: 0.8
                            )
                    )
            )
            .shadow(
                color: isActive
                    ? Theme.accentBlue.opacity(colorScheme == .dark ? 0.45 : 0.25)
                    : Color.black.opacity(colorScheme == .dark ? 0.22 : 0.04),
                radius: isActive ? 8 : 4,
                y: 2
            )
            .scaleEffect(pressed ? 0.97 : 1.0)
            .animation(.easeOut(duration: 0.12), value: pressed)
    }
}
