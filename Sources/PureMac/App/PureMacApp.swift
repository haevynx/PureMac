import AppKit
import PureMacCore
import SwiftUI

@main
struct PureMacApp: App {
    @State private var appState = AppState()

    init() {
        NSApplication.shared.setActivationPolicy(.regular)
        if let iconURL = Self.resourceURL(name: "AppIcon", ext: "icns"),
           let icon = NSImage(contentsOf: iconURL) {
            NSApplication.shared.applicationIconImage = icon
        }
    }

    var body: some Scene {
        WindowGroup("PureMac", id: "main") {
            MainWindowView(appState: appState)
                .background(WindowChromeConfigurator())
        }
        .windowStyle(.hiddenTitleBar)
        .defaultSize(width: 1160, height: 760)

        MenuBarExtra {
            MenuBarPopoverView(appState: appState)
        } label: {
            menuBarLabel
        }
        .menuBarExtraStyle(.window)
    }

    @ViewBuilder
    private var menuBarLabel: some View {
        let mem = appState.snapshot.memory
        if let img = MenuBarStatusRenderer.render(
            mode: appState.menuBarDisplayMode,
            usedPercent: mem.usedPercentage,
            freeBytes: mem.freeBytes
        ) {
            Image(nsImage: img)
        } else {
            Image(systemName: "memorychip")
        }
    }

    private static func resourceURL(name: String, ext: String) -> URL? {
        if let url = Bundle.main.url(forResource: name, withExtension: ext) { return url }
        if let url = Bundle.main.url(forResource: name, withExtension: ext, subdirectory: "Resources") { return url }
        if let nestedURL = Bundle.main.resourceURL?.appendingPathComponent("PureMac_PureMac.bundle"),
           let nested = Bundle(url: nestedURL) {
            if let url = nested.url(forResource: name, withExtension: ext, subdirectory: "Resources") { return url }
            if let url = nested.url(forResource: name, withExtension: ext) { return url }
        }
        return Bundle.module.url(forResource: name, withExtension: ext, subdirectory: "Resources")
            ?? Bundle.module.url(forResource: name, withExtension: ext)
    }
}

/// Ensures macOS titlebar & entire window frame share the exact seamless PureMac canvas background (zero white bottom strip).
private struct WindowChromeConfigurator: NSViewRepresentable {
    func makeNSView(context: Context) -> NSView {
        let view = NSView()
        DispatchQueue.main.async {
            if let window = view.window {
                window.titleVisibility = .hidden
                window.titlebarAppearsTransparent = true
                window.isMovableByWindowBackground = true
                window.styleMask.insert(.fullSizeContentView)
                window.minSize = NSSize(width: 1020, height: 680)
                window.isOpaque = true
                window.backgroundColor = NSColor(name: nil) { appearance in
                    let isDark = appearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua
                    return isDark
                        ? NSColor(srgbRed: 0.045, green: 0.060, blue: 0.092, alpha: 1.0)
                        : NSColor(srgbRed: 0.933, green: 0.949, blue: 0.970, alpha: 1.0)
                }
            }
        }
        return view
    }

    func updateNSView(_ nsView: NSView, context: Context) {}
}

/// Renders a pixel-perfect Retina 2x native macOS Menu Bar template image (Stats / iStat Menus / Apple HIG style)
/// with a live circular RAM gauge icon and crisp optically-centered stacked micro-telemetry (`RAM / 84%`).
private enum MenuBarStatusRenderer {
    static func render(mode: MenuBarDisplayMode, usedPercent: Double, freeBytes: UInt64) -> NSImage? {
        let height: CGFloat = 22
        let iconSize: CGFloat = 15
        let clampedPct = min(100, max(0, usedPercent))

        let topLabel: String
        let bottomValue: String
        switch mode {
        case .iconOnly:
            topLabel = ""
            bottomValue = ""
        case .ramPercent:
            topLabel = "RAM"
            bottomValue = String(format: "%.0f%%", clampedPct)
        case .freeRAM:
            topLabel = "FREE"
            let gb = Double(freeBytes) / 1_073_741_824.0
            bottomValue = gb >= 10 ? String(format: "%.0fG", gb) : String(format: "%.1fG", gb)
        }

        let topAttrs: [NSAttributedString.Key: Any] = [
            .font: NSFont.systemFont(ofSize: 7.2, weight: .bold),
            .foregroundColor: NSColor.black.withAlphaComponent(0.72),
            .kern: 0.4
        ]
        let bottomAttrs: [NSAttributedString.Key: Any] = [
            .font: NSFont.monospacedDigitSystemFont(ofSize: 10.5, weight: .semibold),
            .foregroundColor: NSColor.black
        ]

        let topStr = NSAttributedString(string: topLabel, attributes: topAttrs)
        let bottomStr = NSAttributedString(string: bottomValue, attributes: bottomAttrs)

        let textWidth: CGFloat = mode == .iconOnly ? 0 : max(topStr.size().width, bottomStr.size().width)
        let totalWidth: CGFloat = mode == .iconOnly ? 20 : ceil(iconSize + 5 + textWidth + 2)

        let image = NSImage(size: NSSize(width: totalWidth, height: height), flipped: false) { _ in
            guard let ctx = NSGraphicsContext.current?.cgContext else { return false }
            ctx.setAllowsAntialiasing(true)
            ctx.setShouldAntialias(true)

            let iconCenter = CGPoint(x: (mode == .iconOnly ? totalWidth * 0.5 : iconSize * 0.5 + 1), y: height * 0.5)
            let ringR: CGFloat = 6.1

            // 1. Subtle circular track ring
            ctx.setStrokeColor(NSColor.black.withAlphaComponent(0.32).cgColor)
            ctx.setLineWidth(1.65)
            ctx.addArc(center: iconCenter, radius: ringR, startAngle: 0, endAngle: .pi * 2, clockwise: false)
            ctx.strokePath()

            // 2. Crisp live progress arc (or sleek PureMac open-ring signature in iconOnly mode)
            ctx.setStrokeColor(NSColor.black.cgColor)
            ctx.setLineWidth(1.85)
            ctx.setLineCap(.round)
            let startAngle = CGFloat.pi * 0.5
            let sweep = mode == .iconOnly ? (CGFloat.pi * 1.65) : max(0.18, CGFloat(clampedPct / 100.0) * CGFloat.pi * 2)
            ctx.addArc(center: iconCenter, radius: ringR, startAngle: startAngle, endAngle: startAngle - sweep, clockwise: true)
            ctx.strokePath()

            // 3. Clean minimalist center dot (zero fuzzy microscopic lightning strokes!)
            let dotR: CGFloat = 1.65
            ctx.setFillColor(NSColor.black.cgColor)
            ctx.fillEllipse(in: CGRect(x: iconCenter.x - dotR, y: iconCenter.y - dotR, width: dotR * 2, height: dotR * 2))

            // 4. Crisp optically-aligned stacked micro-telemetry (`RAM` over `84%`)
            if mode != .iconOnly {
                let textX = iconSize + 5.5
                let topSize = topStr.size()
                let bottomSize = bottomStr.size()
                // CoreGraphics flipped=false has y=0 at bottom
                let bottomY: CGFloat = 2.0
                let topY: CGFloat = height - topSize.height - 2.0
                topStr.draw(at: CGPoint(x: textX + (textWidth - topSize.width) * 0.5, y: topY))
                bottomStr.draw(at: CGPoint(x: textX + (textWidth - bottomSize.width) * 0.5, y: bottomY))
            }

            return true
        }

        image.isTemplate = true
        return image
    }
}
