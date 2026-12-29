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
            ? Color(red: 0.058, green: 0.075, blue: 0.105)
            : Color(red: 0.953, green: 0.965, blue: 0.982)
    }

    public static func headerBackground(for scheme: ColorScheme) -> Color {
        scheme == .dark
            ? Color(red: 0.075, green: 0.095, blue: 0.132).opacity(0.92)
            : Color(red: 0.978, green: 0.985, blue: 0.996).opacity(0.92)
    }

    public static func cardSurface(for scheme: ColorScheme) -> Color {
        scheme == .dark
            ? Color(red: 0.098, green: 0.120, blue: 0.162)
            : Color.white
    }

    public static func hairlineBorder(for scheme: ColorScheme, emphasized: Bool = false) -> Color {
        scheme == .dark
            ? Color.white.opacity(emphasized ? 0.16 : 0.085)
            : Color(red: 0.05, green: 0.14, blue: 0.30).opacity(emphasized ? 0.13 : 0.07)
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
