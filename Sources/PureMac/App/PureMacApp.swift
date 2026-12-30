import AppKit
import PureMacCore
import SwiftUI

@main
struct PureMacApp: App {
    @State private var appState = AppState()
    @State private var menuBarController: MenuBarController?
    @State private var desktopWidgetController: DesktopWidgetController?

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
                .onAppear {
                    if menuBarController == nil {
                        let controller = MenuBarController(appState: appState)
                        controller.start()
                        menuBarController = controller
                    }
                    if desktopWidgetController == nil {
                        let widget = DesktopWidgetController(appState: appState)
                        widget.start()
                        desktopWidgetController = widget
                    }
                }
                .onOpenURL { url in
                    handleDeepLink(url)
                }
        }
        .windowStyle(.hiddenTitleBar)
        .defaultSize(width: 1160, height: 760)
    }

    private func handleDeepLink(_ url: URL) {
        guard url.scheme == "puremac" else { return }
        appState.presentMainWindow()
        switch url.host {
        case "scan":
            appState.selectedSection = .dashboard
            Task { await appState.runSmartScan() }
        case "purge":
            appState.selectedSection = .ramBooster
            Task { await appState.purgeRAMNow(includeIdleDaemons: true) }
        case "ram":
            appState.selectedSection = .ramBooster
        case "clean":
            appState.selectedSection = .deepClean
        case "disk":
            appState.selectedSection = .diskLens
        default:
            appState.selectedSection = .dashboard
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
