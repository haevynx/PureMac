import SwiftUI

public struct GlassCard<Content: View>: View {
    @Environment(\.colorScheme) private var colorScheme
    @State private var isHovered = false
    private let padding: CGFloat
    private let cornerRadius: CGFloat
    private let interactive: Bool
    private let content: Content

    public init(
        padding: CGFloat = 18,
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
                                    ? PureMacTheme.logoBlue.opacity(0.32)
                                    : PureMacTheme.hairlineBorder(for: colorScheme),
                                lineWidth: 0.75
                            )
                    }
                    .shadow(
                        color: Color(red: 0.02, green: 0.08, blue: 0.22).opacity(
                            colorScheme == .dark ? (isHovered ? 0.32 : 0.22) : (isHovered ? 0.08 : 0.04)
                        ),
                        radius: isHovered ? 12 : 6,
                        x: 0,
                        y: isHovered ? 4 : 2
                    )
            }
            .scaleEffect(interactive && isHovered ? 1.008 : 1.0)
            .animation(PureMacMotion.snappy, value: isHovered)
            .onHover { hovering in
                if interactive {
                    isHovered = hovering
                }
            }
    }
}

/// Consistent continuous-corner status badge (8pt squircle, matching all compact controls).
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
        .padding(.horizontal, 8)
        .padding(.vertical, 3.5)
        .background(
            RoundedRectangle(cornerRadius: PureMacRadius.compact, style: .continuous)
                .fill(color.opacity(0.12))
        )
    }
}

/// Unified Primary CTA button (10pt continuous squircle, Logo Sapphire -> Sky -> Aqua gradient).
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
                .padding(.horizontal, 16)
                .padding(.vertical, 9)
                .background {
                    RoundedRectangle(cornerRadius: PureMacRadius.control, style: .continuous)
                        .fill(gradient)
                        .overlay(
                            RoundedRectangle(cornerRadius: PureMacRadius.control, style: .continuous)
                                .fill(Color.white.opacity(isHovered ? 0.12 : 0.0))
                        )
                        .shadow(
                            color: PureMacTheme.logoBlue.opacity(configuration.isPressed ? 0.14 : (isHovered ? 0.30 : 0.20)),
                            radius: isHovered ? 10 : 6,
                            y: configuration.isPressed ? 1 : 2.5
                        )
                }
                .scaleEffect(configuration.isPressed ? 0.975 : 1.0)
                .animation(PureMacMotion.tactile, value: configuration.isPressed)
                .animation(PureMacMotion.snappy, value: isHovered)
                .onHover { isHovered = $0 }
        }
    }
}

/// Unified Secondary button (10pt continuous squircle, matching exact card/control geometry).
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
                .padding(.horizontal, 14)
                .padding(.vertical, 8.5)
                .background {
                    RoundedRectangle(cornerRadius: PureMacRadius.control, style: .continuous)
                        .fill(
                            isHovered
                                ? PureMacTheme.logoBlue.opacity(colorScheme == .dark ? 0.16 : 0.09)
                                : PureMacTheme.cardSurface(for: colorScheme).opacity(colorScheme == .dark ? 0.9 : 0.95)
                        )
                        .overlay(
                            RoundedRectangle(cornerRadius: PureMacRadius.control, style: .continuous)
                                .strokeBorder(
                                    isHovered
                                        ? PureMacTheme.logoBlue.opacity(0.35)
                                        : PureMacTheme.hairlineBorder(for: colorScheme, emphasized: true),
                                    lineWidth: 0.75
                                )
                        )
                }
                .scaleEffect(configuration.isPressed ? 0.975 : 1.0)
                .animation(PureMacMotion.tactile, value: configuration.isPressed)
                .animation(PureMacMotion.snappy, value: isHovered)
                .onHover { isHovered = $0 }
        }
    }
}

/// Compact inline action button (8pt continuous squircle — replaces inconsistent system `.bordered` buttons!).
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
                .padding(.horizontal, 10)
                .padding(.vertical, 5)
                .background {
                    RoundedRectangle(cornerRadius: PureMacRadius.compact, style: .continuous)
                        .fill(
                            isActive
                                ? AnyShapeStyle(PureMacTheme.primaryGradient)
                                : AnyShapeStyle(isHovered ? tint.opacity(0.11) : Color.primary.opacity(colorScheme == .dark ? 0.08 : 0.05))
                        )
                        .overlay(
                            RoundedRectangle(cornerRadius: PureMacRadius.compact, style: .continuous)
                                .strokeBorder(
                                    isActive ? Color.clear : PureMacTheme.hairlineBorder(for: colorScheme),
                                    lineWidth: 0.6
                                )
                        )
                }
                .scaleEffect(configuration.isPressed ? 0.96 : 1.0)
                .animation(PureMacMotion.tactile, value: configuration.isPressed)
                .animation(PureMacMotion.snappy, value: isHovered)
                .onHover { isHovered = $0 }
        }
    }
}
