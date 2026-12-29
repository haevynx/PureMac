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
        content
            .padding(padding)
            .background {
                RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                    .fill(.regularMaterial)
                    .overlay {
                        RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                            .fill(
                                LinearGradient(
                                    colors: [
                                        Color.white.opacity(colorScheme == .dark ? (isHovered ? 0.12 : 0.07) : (isHovered ? 0.65 : 0.45)),
                                        Color.clear
                                    ],
                                    startPoint: .topLeading,
                                    endPoint: .bottomTrailing
                                )
                            )
                    }
                    .overlay {
                        RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                            .strokeBorder(
                                Color.primary.opacity(
                                    colorScheme == .dark
                                        ? (isHovered ? 0.20 : 0.10)
                                        : (isHovered ? 0.14 : 0.07)
                                ),
                                lineWidth: 0.75
                            )
                    }
                    .shadow(
                        color: Color.black.opacity(colorScheme == .dark ? (isHovered ? 0.30 : 0.20) : (isHovered ? 0.10 : 0.05)),
                        radius: isHovered ? 16 : 11,
                        x: 0,
                        y: isHovered ? 6 : 4
                    )
            }
            .scaleEffect(interactive && isHovered ? 1.012 : 1.0)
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
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 3.5)
        .background(color.opacity(0.13), in: Capsule())
        .overlay(Capsule().strokeBorder(color.opacity(0.22), lineWidth: 0.5))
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
                .font(.system(size: 13.5, weight: .semibold))
                .foregroundStyle(.white)
                .padding(.horizontal, 18)
                .padding(.vertical, 10)
                .background {
                    Capsule()
                        .fill(gradient)
                        .overlay(
                            Capsule()
                                .fill(Color.white.opacity(isHovered ? 0.12 : 0.0))
                        )
                        .overlay(
                            Capsule()
                                .strokeBorder(Color.white.opacity(0.25), lineWidth: 0.6)
                        )
                        .shadow(
                            color: PureMacTheme.accentStart.opacity(configuration.isPressed ? 0.16 : (isHovered ? 0.42 : 0.28)),
                            radius: isHovered ? 13 : 9,
                            y: configuration.isPressed ? 2 : 4
                        )
                }
                .scaleEffect(configuration.isPressed ? 0.965 : (isHovered ? 1.018 : 1.0))
                .animation(PureMacMotion.tactile, value: configuration.isPressed)
                .animation(PureMacMotion.snappy, value: isHovered)
                .onHover { isHovered = $0 }
        }
    }
}
