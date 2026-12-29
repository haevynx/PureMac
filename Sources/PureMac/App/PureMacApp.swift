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
        .defaultSize(width: 1120, height: 720)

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

/// Ensures macOS titlebar is 100% transparent & edge-to-edge full-size across both sidebar and detail pane.
private struct WindowChromeConfigurator: NSViewRepresentable {
    func makeNSView(context: Context) -> NSView {
        let view = NSView()
        DispatchQueue.main.async {
            if let window = view.window {
                window.titleVisibility = .hidden
                window.titlebarAppearsTransparent = true
                window.isMovableByWindowBackground = true
                window.styleMask.insert(.fullSizeContentView)
                window.backgroundColor = .clear
            }
        }
        return view
    }

    func updateNSView(_ nsView: NSView, context: Context) {}
}
