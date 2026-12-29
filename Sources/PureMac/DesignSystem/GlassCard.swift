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
        cornerRadius: CGFloat = PureMacTheme.cardCornerRadius,
        interactive: Bool = false,
        @ViewBuilder content: () -> Content
    ) {
        self.padding = padding
        self.cornerRadius = cornerRadius
        self.interactive = interactive
        self.content = content()
    }

    public var body: some View {
        let surfaceFill = colorScheme == .dark
            ? Color(red: 0.145, green: 0.152, blue: 0.168)
            : Color.white

        content
            .padding(padding)
            .background {
                RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                    .fill(surfaceFill)
                    .overlay {
                        RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                            .strokeBorder(
                                Color.primary.opacity(
                                    colorScheme == .dark
                                        ? (isHovered ? 0.16 : 0.09)
                                        : (isHovered ? 0.12 : 0.065)
                                ),
                                lineWidth: 0.75
                            )
                    }
                    .shadow(
                        color: Color.black.opacity(colorScheme == .dark ? (isHovered ? 0.28 : 0.18) : (isHovered ? 0.075 : 0.035)),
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
        .padding(.horizontal, 9)
        .padding(.vertical, 4)
        .background(color.opacity(0.11), in: Capsule())
    }
}

public struct PrimaryGlassButtonStyle: ButtonStyle {
    private let gradient: LinearGradient

    public init(gradient: LinearGradient = PureMacTheme.primaryGradient) {
        self.gradient = gradient
    }

    public func makeBody(configuration: Configuration) -> some View {
        PrimaryGlassButtonLabel(configuration: configuration, gradient: gradient)
    }

    private struct PrimaryGlassButtonLabel: View {
        let configuration: Configuration
        let gradient: LinearGradient
        @State private var isHovered = false

        var body: some View {
            configuration.label
                .font(.system(size: 13, weight: .semibold))
                .foregroundStyle(.white)
                .padding(.horizontal, 16)
                .padding(.vertical, 8.5)
                .background {
                    Capsule()
                        .fill(gradient)
                        .overlay(
                            Capsule()
                                .fill(Color.white.opacity(isHovered ? 0.10 : 0.0))
                        )
                        .shadow(
                            color: PureMacTheme.accentStart.opacity(configuration.isPressed ? 0.14 : (isHovered ? 0.30 : 0.20)),
                            radius: isHovered ? 10 : 6,
                            y: configuration.isPressed ? 1 : 2.5
                        )
                }
                .scaleEffect(configuration.isPressed ? 0.97 : 1.0)
                .animation(PureMacMotion.tactile, value: configuration.isPressed)
                .animation(PureMacMotion.snappy, value: isHovered)
                .onHover { isHovered = $0 }
        }
    }
}

public struct SecondaryGlassButtonStyle: ButtonStyle {
    @Environment(\.colorScheme) private var colorScheme

    public init() {}

    public func makeBody(configuration: Configuration) -> some View {
        SecondaryGlassButtonLabel(configuration: configuration, colorScheme: colorScheme)
    }

    private struct SecondaryGlassButtonLabel: View {
        let configuration: Configuration
        let colorScheme: ColorScheme
        @State private var isHovered = false

        var body: some View {
            configuration.label
                .font(.system(size: 13, weight: .medium))
                .foregroundStyle(.primary)
                .padding(.horizontal, 14)
                .padding(.vertical, 8)
                .background {
                    Capsule()
                        .fill(Color.primary.opacity(isHovered ? 0.095 : 0.055))
                        .overlay(
                            Capsule()
                                .strokeBorder(Color.primary.opacity(colorScheme == .dark ? 0.12 : 0.08), lineWidth: 0.6)
                        )
                }
                .scaleEffect(configuration.isPressed ? 0.975 : 1.0)
                .animation(PureMacMotion.tactile, value: configuration.isPressed)
                .animation(PureMacMotion.snappy, value: isHovered)
                .onHover { isHovered = $0 }
        }
    }
}
