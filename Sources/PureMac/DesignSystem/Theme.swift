import SwiftUI

public enum PureMacTheme {
    // Signature Apple Liquid Glass sapphire -> aqua gradient
    public static let accentStart = Color(red: 0.04, green: 0.52, blue: 1.0)
    public static let accentEnd = Color(red: 0.16, green: 0.84, blue: 0.78)

    public static let primaryGradient = LinearGradient(
        colors: [accentStart, accentEnd],
        startPoint: .topLeading,
        endPoint: .bottomTrailing
    )

    public static let ramGradient = LinearGradient(
        colors: [Color(red: 0.20, green: 0.68, blue: 1.0), Color(red: 0.44, green: 0.42, blue: 1.0)],
        startPoint: .topLeading,
        endPoint: .bottomTrailing
    )

    public static let cleanGradient = LinearGradient(
        colors: [Color(red: 0.14, green: 0.82, blue: 0.56), Color(red: 0.06, green: 0.68, blue: 0.88)],
        startPoint: .topLeading,
        endPoint: .bottomTrailing
    )

    public static let emerald = Color(red: 0.19, green: 0.82, blue: 0.35)
    public static let amber = Color(red: 1.0, green: 0.62, blue: 0.04)
    public static let coral = Color(red: 1.0, green: 0.27, blue: 0.23)
    public static let violet = Color(red: 0.75, green: 0.35, blue: 0.95)
    public static let cyan = Color(red: 0.19, green: 0.84, blue: 0.78)

    public static let cardCornerRadius: CGFloat = 16
    public static let smallCornerRadius: CGFloat = 10

    public static let chartPalette: [Color] = [
        Color(red: 0.04, green: 0.52, blue: 1.0),
        Color(red: 0.16, green: 0.84, blue: 0.78),
        Color(red: 0.58, green: 0.38, blue: 0.98),
        Color(red: 0.19, green: 0.82, blue: 0.35),
        Color(red: 1.0, green: 0.62, blue: 0.04),
        Color(red: 1.0, green: 0.34, blue: 0.44),
        Color(red: 0.36, green: 0.72, blue: 1.0),
        Color(red: 0.96, green: 0.46, blue: 0.72)
    ]
}
