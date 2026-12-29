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
        .windowResizability(.contentSize)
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
        HStack(spacing: 4) {
            if let img = Self.menuBarTemplateImage() {
                Image(nsImage: img)
            } else {
                Image(systemName: "sparkles")
            }
            switch appState.menuBarDisplayMode {
            case .iconOnly:
                EmptyView()
            case .ramPercent:
                Text(String(format: "%.0f%%", appState.snapshot.memory.usedPercentage))
                    .monospacedDigit()
            case .freeRAM:
                Text(ByteFormatting.formatMemory(appState.snapshot.memory.freeBytes))
                    .monospacedDigit()
            }
        }
    }

    private static func menuBarTemplateImage() -> NSImage? {
        guard let url = Self.resourceURL(name: "MenuBarIcon", ext: "svg"),
              let img = NSImage(contentsOf: url) else {
            return nil
        }
        img.isTemplate = true
        img.size = NSSize(width: 16, height: 16)
        return img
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
                // CleanMyMac / Apple System Settings golden window bounds (prevents 2K/4K dilution)
                let minSz = NSSize(width: 1060, height: 700)
                let maxSz = NSSize(width: 1340, height: 860)
                window.contentMinSize = minSz
                window.contentMaxSize = maxSz
                window.minSize = minSz
                window.maxSize = maxSz
                window.collectionBehavior.remove(.fullScreenPrimary)
                window.collectionBehavior.insert(.fullScreenNone)
                if window.frame.width > maxSz.width || window.frame.height > maxSz.height {
                    window.setContentSize(NSSize(width: 1160, height: 760))
                    window.center()
                }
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
