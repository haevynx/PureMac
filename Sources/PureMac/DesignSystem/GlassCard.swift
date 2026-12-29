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
            ? Color.white.opacity(isHovered ? 0.085 : 0.055)
            : Color.white.opacity(isHovered ? 0.94 : 0.82)

        content
            .padding(padding)
            .background {
                RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                    .fill(surfaceFill)
                    .overlay {
                        RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                            .strokeBorder(
                                LinearGradient(
                                    colors: [
                                        Color.white.opacity(colorScheme == .dark ? (isHovered ? 0.22 : 0.14) : 0.95),
                                        Color.primary.opacity(colorScheme == .dark ? 0.06 : 0.07)
                                    ],
                                    startPoint: .top,
                                    endPoint: .bottom
                                ),
                                lineWidth: 0.75
                            )
                    }
                    .shadow(
                        color: Color.black.opacity(colorScheme == .dark ? (isHovered ? 0.26 : 0.16) : (isHovered ? 0.08 : 0.045)),
                        radius: isHovered ? 14 : 8,
                        x: 0,
                        y: isHovered ? 5 : 2
                    )
            }
            .scaleEffect(interactive && isHovered ? 1.01 : 1.0)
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
                            color: PureMacTheme.accentStart.opacity(configuration.isPressed ? 0.16 : (isHovered ? 0.38 : 0.25)),
                            radius: isHovered ? 12 : 8,
                            y: configuration.isPressed ? 2 : 3
                        )
                }
                .scaleEffect(configuration.isPressed ? 0.965 : (isHovered ? 1.015 : 1.0))
                .animation(PureMacMotion.tactile, value: configuration.isPressed)
                .animation(PureMacMotion.snappy, value: isHovered)
                .onHover { isHovered = $0 }
        }
    }
}
