import SwiftUI

public enum PureMacTheme {
    // Unified Apple System Blue visual identity — crisp, cohesive, restrained across every screen
    public static let accentStart = Color(red: 0.0, green: 0.478, blue: 1.0)      // #007AFF Apple System Blue
    public static let accentEnd = Color(red: 0.055, green: 0.647, blue: 0.914)    // #0EA5E9 Refined Sky

    public static let primaryGradient = LinearGradient(
        colors: [accentStart, accentEnd],
        startPoint: .leading,
        endPoint: .trailing
    )

    // Unified primary action & gauge gradients (same cohesive Apple Blue family, never clashing purple/neon)
    public static let ramGradient = LinearGradient(
        colors: [accentStart, Color(red: 0.22, green: 0.64, blue: 1.0)],
        startPoint: .topLeading,
        endPoint: .bottomTrailing
    )

    public static let cleanGradient = LinearGradient(
        colors: [accentStart, accentEnd],
        startPoint: .leading,
        endPoint: .trailing
    )

    public static let destructiveGradient = LinearGradient(
        colors: [Color(red: 1.0, green: 0.23, blue: 0.19), Color(red: 0.92, green: 0.18, blue: 0.18)],
        startPoint: .leading,
        endPoint: .trailing
    )

    // Semantic status colors (Apple HIG)
    public static let emerald = Color(red: 0.16, green: 0.78, blue: 0.36)
    public static let amber = Color(red: 0.96, green: 0.58, blue: 0.04)
    public static let coral = Color(red: 1.0, green: 0.23, blue: 0.19)
    public static let violet = Color(red: 0.55, green: 0.36, blue: 0.96)
    public static let cyan = Color(red: 0.12, green: 0.76, blue: 0.78)

    public static let cardCornerRadius: CGFloat = 14
    public static let smallCornerRadius: CGFloat = 9

    public static func canvasBackground(for scheme: ColorScheme) -> Color {
        scheme == .dark
            ? Color(red: 0.095, green: 0.10, blue: 0.115)
            : Color(red: 0.961, green: 0.965, blue: 0.973) // #F5F6F8 Apple System Settings grouped canvas
    }

    public static func sidebarBackground(for scheme: ColorScheme) -> Color {
        scheme == .dark
            ? Color(red: 0.125, green: 0.13, blue: 0.145)
            : Color(red: 0.935, green: 0.942, blue: 0.955) // Clean cohesive macOS sidebar tint
    }

    public static let chartPalette: [Color] = [
        Color(red: 0.0, green: 0.478, blue: 1.0),
        Color(red: 0.055, green: 0.647, blue: 0.914),
        Color(red: 0.35, green: 0.34, blue: 0.84),
        Color(red: 0.16, green: 0.78, blue: 0.36),
        Color(red: 0.96, green: 0.58, blue: 0.04),
        Color(red: 1.0, green: 0.27, blue: 0.33),
        Color(red: 0.12, green: 0.76, blue: 0.78),
        Color(red: 0.68, green: 0.32, blue: 0.87)
    ]
}
