//
//  FloatingChrome.swift
//  M6ra1Project
//

import SwiftUI

struct FloatingChromeCard<Content: View>: View {
    @Environment(\.colorScheme) private var colorScheme
    let cornerRadius: CGFloat
    let elevated: Bool
    let content: Content

    init(
        cornerRadius: CGFloat = 16,
        elevated: Bool = false,
        @ViewBuilder content: () -> Content
    ) {
        self.cornerRadius = cornerRadius
        self.elevated = elevated
        self.content = content()
    }

    var body: some View {
        let palette = M6Palette.current(scheme: colorScheme)
        let fillColor = elevated ? palette.elevatedBg : palette.surfaceBg

        content
            .background(fillColor.opacity(palette.isDark ? 0.94 : 0.92))
            .clipShape(RoundedRectangle(cornerRadius: cornerRadius, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                    .stroke(
                        palette.border,
                        lineWidth: elevated ? 1 : 0.8
                    )
            )
            .shadow(
                color: Color.black.opacity(elevated ? (palette.isDark ? 0.28 : 0.08) : 0),
                radius: elevated ? 12 : 0,
                x: 0,
                y: elevated ? 4 : 0
            )
    }
}

struct FloatingCardModifier: ViewModifier {
    let radius: CGFloat
    let elevated: Bool

    func body(content: Content) -> some View {
        FloatingChromeCard(cornerRadius: radius, elevated: elevated) {
            content
        }
    }
}

extension View {
    func floatingCard(radius: CGFloat = 16, elevated: Bool = false) -> some View {
        modifier(FloatingCardModifier(radius: radius, elevated: elevated))
    }
}

struct LiquidGlassPillButtonStyle: ButtonStyle {
    let isActive: Bool
    @Environment(\.colorScheme) private var colorScheme
    @State private var isHovered = false

    func makeBody(configuration: Configuration) -> some View {
        let palette = M6Palette.current(scheme: colorScheme)

        configuration.label
            .font(.callout.weight(isActive ? .semibold : .medium))
            .padding(.horizontal, 12)
            .padding(.vertical, 6)
            .foregroundStyle(isActive ? Color.white : palette.textPrimary)
            .background(
                Capsule()
                    .fill(
                        isActive
                            ? palette.accentBlue.opacity(configuration.isPressed ? 0.84 : (isHovered ? 0.95 : 1.0))
                            : palette.elevatedBg.opacity(configuration.isPressed ? 0.98 : (isHovered ? 0.92 : 0.80))
                    )
            )
            .overlay(
                Capsule()
                    .stroke(
                        isActive ? palette.accentBlue.opacity(0.65) : palette.border,
                        lineWidth: 0.9
                    )
            )
            .scaleEffect(configuration.isPressed ? 0.98 : 1.0)
            .onHover { hovering in
                isHovered = hovering
            }
    }
}
