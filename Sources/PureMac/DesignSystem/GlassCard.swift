import AppKit
import SwiftUI

public struct GlassCard<Content: View>: View {
    @Environment(\.colorScheme) private var colorScheme
    @State private var isHovered = false
    private let padding: CGFloat
    private let cornerRadius: CGFloat
    private let interactive: Bool
    private let content: Content

    public init(
        padding: CGFloat = 20,
        cornerRadius: CGFloat = PureMacRadius.card,
        interactive: Bool = false,
        @ViewBuilder content: () -> Content
    ) {
        self.padding = padding
        self.cornerRadius = cornerRadius
        self.interactive = interactive
        self.content = content()
    }

    public var body: some View {
        content
            .padding(padding)
            .background {
                RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                    .fill(PureMacTheme.cardSurface(for: colorScheme))
                    .overlay {
                        RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                            .strokeBorder(
                                isHovered && interactive
                                    ? AnyShapeStyle(PureMacTheme.logoBlue.opacity(0.36))
                                    : AnyShapeStyle(PureMacTheme.cardBevelBorder(for: colorScheme)),
                                lineWidth: isHovered && interactive ? 1.0 : 0.85
                            )
                    }
                    // Crisp two-tier Apple elevation shadow (contact + soft ambient lift; zero layout-shifting scale!)
                    .shadow(
                        color: Color(red: 0.03, green: 0.09, blue: 0.24).opacity(
                            colorScheme == .dark ? (isHovered ? 0.42 : 0.26) : (isHovered ? 0.095 : 0.05)
                        ),
                        radius: isHovered ? 16 : 10,
                        x: 0,
                        y: isHovered ? 6 : 3
                    )
                    .shadow(
                        color: Color(red: 0.03, green: 0.09, blue: 0.24).opacity(
                            colorScheme == .dark ? 0.24 : 0.035
                        ),
                        radius: 2,
                        x: 0,
                        y: 1
                    )
            }
            .animation(PureMacMotion.snappy, value: isHovered)
            .onHover { hovering in
                if interactive {
                    if hovering && !isHovered {
                        NSCursor.pointingHand.push()
                    } else if !hovering && isHovered {
                        NSCursor.pop()
                    }
                    isHovered = hovering
                }
            }
            .onDisappear {
                if isHovered {
                    isHovered = false
                    NSCursor.pop()
                }
            }
    }
}

/// Circular soft icon medallion for consistent Apple card headers.
public struct IconMedallion: View {
    private let icon: SolarIconName
    private let color: Color
    private let size: CGFloat

    public init(_ icon: SolarIconName, color: Color = PureMacTheme.logoBlue, size: CGFloat = 40) {
        self.icon = icon
        self.color = color
        self.size = size
    }

    public var body: some View {
        ZStack {
            Circle()
                .fill(color.opacity(0.12))
            SolarIconView(icon, size: size * 0.52, color: color)
        }
        .frame(width: size, height: size)
    }
}

/// Consistent full-pill Capsule badge across the entire app.
public struct PillBadge: View {
    private let text: String
    private let color: Color
    private let icon: SolarIconName?

    public init(_ text: String, color: Color, icon: SolarIconName? = nil) {
        self.text = text
        self.color = color
        self.icon = icon
    }

    public var body: some View {
        HStack(spacing: 4) {
            if let icon {
                SolarIconView(icon, size: 12, color: color)
            }
            Text(text)
                .font(.system(size: 11, weight: .semibold))
                .foregroundStyle(color)
                .lineLimit(1)
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 4.5)
        .background(color.opacity(0.12), in: Capsule())
    }
}

/// Unified Apple Design Primary CTA — smooth full Capsule with Logo Sapphire -> Sky -> Aqua gradient.
public struct PrimaryGlassButtonStyle: ButtonStyle {
    private let gradient: LinearGradient

    public init(gradient: LinearGradient = PureMacTheme.primaryGradient) {
        self.gradient = gradient
    }

    public func makeBody(configuration: Configuration) -> some View {
        PrimaryButtonBody(configuration: configuration, gradient: gradient)
    }

    private struct PrimaryButtonBody: View {
        let configuration: Configuration
        let gradient: LinearGradient
        @State private var isHovered = false

        var body: some View {
            configuration.label
                .font(.system(size: 13, weight: .semibold))
                .foregroundStyle(.white)
                .padding(.horizontal, 18)
                .padding(.vertical, 9.5)
                .background {
                    Capsule()
                        .fill(gradient)
                        .overlay(
                            Capsule()
                                .fill(Color.white.opacity(isHovered ? 0.13 : 0.0))
                        )
                        .shadow(
                            color: PureMacTheme.logoBlue.opacity(configuration.isPressed ? 0.14 : (isHovered ? 0.34 : 0.22)),
                            radius: isHovered ? 12 : 7,
                            y: configuration.isPressed ? 1.5 : 3
                        )
                }
                .scaleEffect(configuration.isPressed ? 0.97 : 1.0)
                .animation(PureMacMotion.tactile, value: configuration.isPressed)
                .animation(PureMacMotion.snappy, value: isHovered)
                .onHover { hovering in
                    if hovering && !isHovered {
                        NSCursor.pointingHand.push()
                    } else if !hovering && isHovered {
                        NSCursor.pop()
                    }
                    isHovered = hovering
                }
                .onDisappear {
                    if isHovered {
                        isHovered = false
                        NSCursor.pop()
                    }
                }
        }
    }
}

/// Unified Apple Design Secondary CTA — crisp full Capsule matching primary buttons seamlessly.
public struct SecondaryGlassButtonStyle: ButtonStyle {
    @Environment(\.colorScheme) private var colorScheme

    public init() {}

    public func makeBody(configuration: Configuration) -> some View {
        SecondaryButtonBody(configuration: configuration, colorScheme: colorScheme)
    }

    private struct SecondaryButtonBody: View {
        let configuration: Configuration
        let colorScheme: ColorScheme
        @State private var isHovered = false

        var body: some View {
            configuration.label
                .font(.system(size: 13, weight: .medium))
                .foregroundStyle(.primary)
                .padding(.horizontal, 16)
                .padding(.vertical, 9)
                .background {
                    Capsule()
                        .fill(
                            isHovered
                                ? PureMacTheme.logoBlue.opacity(colorScheme == .dark ? 0.18 : 0.09)
                                : PureMacTheme.cardSurface(for: colorScheme)
                        )
                        .overlay(
                            Capsule()
                                .strokeBorder(
                                    isHovered
                                        ? PureMacTheme.logoBlue.opacity(0.38)
                                        : PureMacTheme.hairlineBorder(for: colorScheme, emphasized: true),
                                    lineWidth: 0.75
                                )
                        )
                        .shadow(
                            color: Color.black.opacity(colorScheme == .dark ? 0.18 : 0.03),
                            radius: 4,
                            y: 1.5
                        )
                }
                .scaleEffect(configuration.isPressed ? 0.97 : 1.0)
                .animation(PureMacMotion.tactile, value: configuration.isPressed)
                .animation(PureMacMotion.snappy, value: isHovered)
                .onHover { hovering in
                    if hovering && !isHovered {
                        NSCursor.pointingHand.push()
                    } else if !hovering && isHovered {
                        NSCursor.pop()
                    }
                    isHovered = hovering
                }
                .onDisappear {
                    if isHovered {
                        isHovered = false
                        NSCursor.pop()
                    }
                }
        }
    }
}

/// Compact inline action pill — full Capsule for small buttons (`Dừng`, filter chips, breadcrumbs).
public struct CompactGlassButtonStyle: ButtonStyle {
    private let isActive: Bool
    private let tint: Color
    @Environment(\.colorScheme) private var colorScheme

    public init(isActive: Bool = false, tint: Color = PureMacTheme.logoBlue) {
        self.isActive = isActive
        self.tint = tint
    }

    public func makeBody(configuration: Configuration) -> some View {
        CompactButtonBody(configuration: configuration, isActive: isActive, tint: tint, colorScheme: colorScheme)
    }

    private struct CompactButtonBody: View {
        let configuration: Configuration
        let isActive: Bool
        let tint: Color
        let colorScheme: ColorScheme
        @State private var isHovered = false

        var body: some View {
            configuration.label
                .font(.system(size: 12, weight: isActive ? .semibold : .medium))
                .foregroundStyle(isActive ? .white : .primary)
                .padding(.horizontal, 12)
                .padding(.vertical, 5.5)
                .background {
                    Capsule()
                        .fill(
                            isActive
                                ? AnyShapeStyle(PureMacTheme.primaryGradient)
                                : AnyShapeStyle(isHovered ? tint.opacity(0.11) : Color.primary.opacity(colorScheme == .dark ? 0.08 : 0.05))
                        )
                        .overlay(
                            Capsule()
                                .strokeBorder(
                                    isActive ? Color.clear : PureMacTheme.hairlineBorder(for: colorScheme),
                                    lineWidth: 0.6
                                )
                        )
                }
                .scaleEffect(configuration.isPressed ? 0.96 : 1.0)
                .animation(PureMacMotion.tactile, value: configuration.isPressed)
                .animation(PureMacMotion.snappy, value: isHovered)
                .onHover { hovering in
                    if hovering && !isHovered {
                        NSCursor.pointingHand.push()
                    } else if !hovering && isHovered {
                        NSCursor.pop()
                    }
                    isHovered = hovering
                }
                .onDisappear {
                    if isHovered {
                        isHovered = false
                        NSCursor.pop()
                    }
                }
        }
    }
}
