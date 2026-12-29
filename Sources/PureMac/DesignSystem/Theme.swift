import SwiftUI

/// Apple Design concentric continuous radius scale:
/// - Cards: plush 22pt continuous squircle (Apple Health / macOS Tahoe Liquid Glass)
/// - Inner list tiles / sub-panels: 14pt continuous
/// - ALL buttons, tabs, nav bar, segmented controls, chips & badges: full Capsule() / Circle()
public enum PureMacRadius {
    public static let card: CGFloat = 22
    public static let panel: CGFloat = 16
    public static let control: CGFloat = 14
    public static let compact: CGFloat = 10
}

public enum PureMacTheme {
    // Exact color DNA from PureMac AppIcon (Sapphire -> Vibrant Sky -> Pure Aqua)
    public static let logoBlue = Color(red: 0.00, green: 0.44, blue: 1.00)     // #0070FF
    public static let logoSky  = Color(red: 0.04, green: 0.65, blue: 1.00)     // #0AA6FF
    public static let logoAqua = Color(red: 0.08, green: 0.83, blue: 0.76)     // #14D4C2

    public static let accentStart = logoBlue
    public static let accentEnd   = logoAqua

    public static let primaryGradient = LinearGradient(
        colors: [logoBlue, logoSky, logoAqua],
        startPoint: .topLeading,
        endPoint: .bottomTrailing
    )

    public static let ramGradient = LinearGradient(
        colors: [logoBlue, logoSky, logoAqua],
        startPoint: .leading,
        endPoint: .trailing
    )

    public static let cleanGradient = LinearGradient(
        colors: [logoBlue, logoSky, logoAqua],
        startPoint: .leading,
        endPoint: .trailing
    )

    public static let destructiveGradient = LinearGradient(
        colors: [Color(red: 0.96, green: 0.24, blue: 0.22), Color(red: 0.86, green: 0.16, blue: 0.18)],
        startPoint: .topLeading,
        endPoint: .bottomTrailing
    )

    // Semantic status accents harmonized with cool pearl-sapphire palette
    public static let emerald = Color(red: 0.08, green: 0.75, blue: 0.56)
    public static let amber   = Color(red: 0.95, green: 0.60, blue: 0.08)
    public static let coral   = Color(red: 0.96, green: 0.25, blue: 0.24)
    public static let violet  = Color(red: 0.36, green: 0.42, blue: 0.96)
    public static let cyan    = logoAqua

    public static let cardCornerRadius: CGFloat = PureMacRadius.card
    public static let smallCornerRadius: CGFloat = PureMacRadius.control

    public static func canvasBackground(for scheme: ColorScheme) -> Color {
        scheme == .dark
            ? Color(red: 0.045, green: 0.060, blue: 0.092)
            : Color(red: 0.933, green: 0.949, blue: 0.970)
    }

    /// Subtle spatial macOS canvas with whisper-soft top-center sapphire-aqua ambient illumination.
    @ViewBuilder
    public static func atmosphericCanvas(for scheme: ColorScheme) -> some View {
        ZStack {
            canvasBackground(for: scheme)
            RadialGradient(
                colors: scheme == .dark
                    ? [logoBlue.opacity(0.12), logoAqua.opacity(0.05), .clear]
                    : [logoSky.opacity(0.075), logoAqua.opacity(0.045), .clear],
                center: UnitPoint(x: 0.5, y: 0.0),
                startRadius: 20,
                endRadius: 640
            )
        }
    }

    public static func headerBackground(for scheme: ColorScheme) -> Color {
        scheme == .dark
            ? Color(red: 0.075, green: 0.095, blue: 0.132).opacity(0.92)
            : Color(red: 0.978, green: 0.985, blue: 0.996).opacity(0.92)
    }

    public static func cardSurface(for scheme: ColorScheme) -> Color {
        scheme == .dark
            ? Color(red: 0.086, green: 0.106, blue: 0.148)
            : Color.white
    }

    public static func hairlineBorder(for scheme: ColorScheme, emphasized: Bool = false) -> Color {
        scheme == .dark
            ? Color.white.opacity(emphasized ? 0.18 : 0.105)
            : Color(red: 0.06, green: 0.15, blue: 0.32).opacity(emphasized ? 0.15 : 0.095)
    }

    public static func cardBevelBorder(for scheme: ColorScheme) -> LinearGradient {
        LinearGradient(
            colors: scheme == .dark
                ? [Color.white.opacity(0.16), Color.white.opacity(0.07)]
                : [Color.white.opacity(0.95), Color(red: 0.06, green: 0.16, blue: 0.34).opacity(0.10)],
            startPoint: .top,
            endPoint: .bottom
        )
    }

    public static let chartPalette: [Color] = [
        logoBlue,                                          // Sapphire
        logoSky,                                           // Vivid Sky
        logoAqua,                                          // Pure Aqua
        Color(red: 0.14, green: 0.80, blue: 0.62),        // Soft Mint Emerald
        Color(red: 0.40, green: 0.48, blue: 0.96),        // Soft Periwinkle
        Color(red: 0.56, green: 0.44, blue: 0.95),        // Soft Lavender
        Color(red: 0.96, green: 0.64, blue: 0.24),        // Warm Soft Apricot
        Color(red: 0.95, green: 0.42, blue: 0.48)         // Soft Coral Rose
    ]
}
