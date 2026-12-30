import AppKit
import Observation
import SwiftUI

private final class DesktopWidgetPanel: NSPanel {
    override var canBecomeKey: Bool { false }
    override var canBecomeMain: Bool { false }
}

/// Manages PureMac's live Apple Liquid Glass Desktop Widget window — draggable anywhere on macOS
/// wallpaper, pinned cleanly behind normal windows (or optionally floating on top), remembering
/// position & size across app restarts with zero Apple Developer provisioning requirements.
@MainActor
public final class DesktopWidgetController: NSObject, NSWindowDelegate {
    private let appState: AppState
    private var panel: DesktopWidgetPanel?
    private var isObserving = false

    private let originXKey = "puremac.widgetOriginX"
    private let originYKey = "puremac.widgetOriginY"

    public init(appState: AppState) {
        self.appState = appState
        super.init()
    }

    public func start() {
        syncWidgetState()
        guard !isObserving else { return }
        isObserving = true
        observeChanges()
    }

    private func observeChanges() {
        withObservationTracking {
            _ = appState.desktopWidgetEnabled
            _ = appState.desktopWidgetSize
            _ = appState.desktopWidgetAlwaysOnTop
        } onChange: { [weak self] in
            Task { @MainActor [weak self] in
                guard let self else { return }
                self.syncWidgetState()
                self.observeChanges()
            }
        }
    }

    private func syncWidgetState() {
        if appState.desktopWidgetEnabled {
            showOrUpdatePanel()
        } else {
            panel?.orderOut(nil)
        }
    }

    private func showOrUpdatePanel() {
        let targetSize = appState.desktopWidgetSize.dimensions

        if let panel {
            applyWindowLevel(to: panel)
            let oldFrame = panel.frame
            // Keep top-right corner anchored when changing size
            let newOrigin = NSPoint(
                x: oldFrame.maxX - targetSize.width,
                y: oldFrame.maxY - targetSize.height
            )
            let clamped = clampOrigin(newOrigin, size: targetSize)
            let newFrame = NSRect(origin: clamped, size: targetSize)
            if abs(oldFrame.width - targetSize.width) > 0.5 || abs(oldFrame.height - targetSize.height) > 0.5 {
                NSAnimationContext.runAnimationGroup { ctx in
                    ctx.duration = 0.22
                    ctx.timingFunction = CAMediaTimingFunction(name: .easeInEaseOut)
                    panel.animator().setFrame(newFrame, display: true)
                } completionHandler: {
                    Task { @MainActor in
                        panel.invalidateShadow()
                    }
                }
            }
            if !panel.isVisible {
                panel.orderFrontRegardless()
                panel.invalidateShadow()
            }
            return
        }

        let host = NSHostingView(rootView: DesktopWidgetView(appState: appState))
        host.wantsLayer = true
        host.layer?.backgroundColor = NSColor.clear.cgColor

        let initialOrigin = savedOrDefaultOrigin(for: targetSize)
        let p = DesktopWidgetPanel(
            contentRect: NSRect(origin: initialOrigin, size: targetSize),
            styleMask: [.borderless, .nonactivatingPanel],
            backing: .buffered,
            defer: false
        )
        p.isOpaque = false
        p.backgroundColor = .clear
        p.hasShadow = true
        p.isMovableByWindowBackground = true
        p.hidesOnDeactivate = false
        p.delegate = self
        p.contentView = host
        applyWindowLevel(to: p)

        p.alphaValue = 0
        p.orderFrontRegardless()
        p.invalidateShadow()
        NSAnimationContext.runAnimationGroup { ctx in
            ctx.duration = 0.24
            ctx.timingFunction = CAMediaTimingFunction(name: .easeOut)
            p.animator().alphaValue = 1.0
        }

        self.panel = p
    }

    private func applyWindowLevel(to panel: NSPanel) {
        if appState.desktopWidgetAlwaysOnTop {
            panel.level = .floating
            panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .ignoresCycle]
        } else {
            // Sits directly on the macOS Desktop wallpaper behind normal app windows (like native Sonoma/Sequoia widgets)
            panel.level = NSWindow.Level(rawValue: Int(CGWindowLevelForKey(.desktopIconWindow)) + 1)
            panel.collectionBehavior = [.canJoinAllSpaces, .stationary, .ignoresCycle]
        }
    }

    private func savedOrDefaultOrigin(for size: CGSize) -> NSPoint {
        let defaults = UserDefaults.standard
        if defaults.object(forKey: originXKey) != nil && defaults.object(forKey: originYKey) != nil {
            let x = CGFloat(defaults.double(forKey: originXKey))
            let y = CGFloat(defaults.double(forKey: originYKey))
            return clampOrigin(NSPoint(x: x, y: y), size: size)
        }
        let frame = NSScreen.main?.visibleFrame ?? NSRect(x: 0, y: 0, width: 1440, height: 900)
        return NSPoint(
            x: frame.maxX - size.width - 24,
            y: frame.maxY - size.height - 24
        )
    }

    private func clampOrigin(_ origin: NSPoint, size: CGSize) -> NSPoint {
        let frame = NSScreen.main?.visibleFrame ?? NSRect(x: 0, y: 0, width: 1440, height: 900)
        let x = min(max(origin.x, frame.minX + 12), frame.maxX - size.width - 12)
        let y = min(max(origin.y, frame.minY + 12), frame.maxY - size.height - 12)
        return NSPoint(x: round(x), y: round(y))
    }

    public func windowDidMove(_ notification: Notification) {
        guard let panel else { return }
        UserDefaults.standard.set(Double(panel.frame.origin.x), forKey: originXKey)
        UserDefaults.standard.set(Double(panel.frame.origin.y), forKey: originYKey)
    }
}
