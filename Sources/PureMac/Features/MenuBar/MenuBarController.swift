import AppKit
import Observation
import PureMacCore
import SwiftUI

private final class BorderlessMenuPanel: NSPanel {
    override var canBecomeKey: Bool { true }
    override var canBecomeMain: Bool { false }
}

/// Native AppKit Status Bar controller with a pure borderless transparent NSPanel,
/// eliminating SwiftUI MenuBarExtra's hardcoded 10pt outer window bezel so PureMac's
/// 24pt continuous rounded modal floats cleanly with a native Apple drop shadow.
@MainActor
public final class MenuBarController: NSObject {
    private let appState: AppState
    private var statusItem: NSStatusItem?
    private var panel: BorderlessMenuPanel?
    private var hostingView: NSHostingView<MenuBarPopoverView>?
    private var globalMonitor: Any?
    private var localMonitor: Any?
    private var isShown = false
    private var anchoredTopY: CGFloat = 0
    private var anchoredButtonMidX: CGFloat = 0
    private var isObserving = false

    public init(appState: AppState) {
        self.appState = appState
        super.init()
    }

    public func start() {
        guard statusItem == nil else { return }
        let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        if let button = item.button {
            button.imagePosition = .imageOnly
            button.target = self
            button.action = #selector(handleStatusBarClick(_:))
            button.sendAction(on: [.leftMouseDown, .rightMouseUp])
            button.setAccessibilityLabel("PureMac")
        }
        statusItem = item
        updateStatusItemImage()
        startObservingMetrics()
    }

    private func startObservingMetrics() {
        guard !isObserving else { return }
        isObserving = true
        observeNextChange()
    }

    private func observeNextChange() {
        withObservationTracking {
            _ = appState.menuBarDisplayMode
            _ = appState.snapshot.memory.usedPercentage
            _ = appState.snapshot.memory.freeBytes
            _ = appState.lastPurgeResult?.reclaimedBytes
            _ = appState.isPurgingRAM
        } onChange: { [weak self] in
            Task { @MainActor [weak self] in
                guard let self else { return }
                self.updateStatusItemImage()
                if self.isShown {
                    self.resizePanelKeepingTopAnchor()
                }
                self.observeNextChange()
            }
        }
    }

    private func updateStatusItemImage() {
        guard let button = statusItem?.button else { return }
        let mem = appState.snapshot.memory
        button.image = MenuBarStatusRenderer.render(
            mode: appState.menuBarDisplayMode,
            usedPercent: mem.usedPercentage,
            freeBytes: mem.freeBytes
        )
    }

    @objc private func handleStatusBarClick(_ sender: Any?) {
        if isShown {
            closePanel()
        } else {
            showPanel()
        }
    }

    private func ensurePanel() -> (BorderlessMenuPanel, NSHostingView<MenuBarPopoverView>) {
        if let panel, let hostingView {
            return (panel, hostingView)
        }

        let rootView = MenuBarPopoverView(appState: appState) { [weak self] in
            self?.closePanel()
        }
        let host = NSHostingView(rootView: rootView)
        host.wantsLayer = true
        host.layer?.backgroundColor = NSColor.clear.cgColor

        let p = BorderlessMenuPanel(
            contentRect: NSRect(x: 0, y: 0, width: 378, height: 390),
            styleMask: [.borderless, .nonactivatingPanel],
            backing: .buffered,
            defer: false
        )
        p.isOpaque = false
        p.backgroundColor = .clear
        p.hasShadow = true
        p.level = .statusBar
        p.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .transient]
        p.isMovableByWindowBackground = false
        p.hidesOnDeactivate = false
        p.contentView = host

        self.panel = p
        self.hostingView = host
        return (p, host)
    }

    private func showPanel() {
        guard let button = statusItem?.button, let buttonWindow = button.window else { return }
        let (panel, host) = ensurePanel()

        host.layoutSubtreeIfNeeded()
        let fitting = host.fittingSize
        let width = max(378, ceil(fitting.width))
        let height = max(340, ceil(fitting.height))

        let buttonRectInWindow = button.convert(button.bounds, to: nil)
        let buttonRectOnScreen = buttonWindow.convertToScreen(buttonRectInWindow)
        let screenFrame = (buttonWindow.screen ?? NSScreen.main)?.visibleFrame
            ?? NSRect(x: 0, y: 0, width: 1440, height: 900)

        let gapBelowBar: CGFloat = 6
        let topY = min(buttonRectOnScreen.minY - gapBelowBar, screenFrame.maxY - gapBelowBar)
        let originX = clampedOriginX(midX: buttonRectOnScreen.midX, width: width, screenFrame: screenFrame)

        anchoredTopY = topY
        anchoredButtonMidX = buttonRectOnScreen.midX

        let finalFrame = NSRect(x: originX, y: topY - height, width: width, height: height)
        let startFrame = NSRect(x: originX, y: topY - height + 5, width: width, height: height)

        panel.setFrame(startFrame, display: true)
        panel.alphaValue = 0
        panel.orderFrontRegardless()
        panel.makeKey()
        panel.invalidateShadow()

        NSAnimationContext.runAnimationGroup { ctx in
            ctx.duration = 0.16
            ctx.timingFunction = CAMediaTimingFunction(name: .easeOut)
            panel.animator().setFrame(finalFrame, display: true)
            panel.animator().alphaValue = 1.0
        }

        button.highlight(true)
        isShown = true
        installDismissMonitors()
    }

    private func resizePanelKeepingTopAnchor() {
        guard isShown, let panel, let host = hostingView else { return }
        DispatchQueue.main.async { [weak self] in
            guard let self, self.isShown else { return }
            host.layoutSubtreeIfNeeded()
            let fitting = host.fittingSize
            let width = max(378, ceil(fitting.width))
            let height = max(340, ceil(fitting.height))
            let screenFrame = (self.statusItem?.button?.window?.screen ?? NSScreen.main)?.visibleFrame
                ?? NSRect(x: 0, y: 0, width: 1440, height: 900)
            let originX = self.clampedOriginX(midX: self.anchoredButtonMidX, width: width, screenFrame: screenFrame)
            let newFrame = NSRect(x: originX, y: self.anchoredTopY - height, width: width, height: height)
            if abs(panel.frame.height - height) > 1 || abs(panel.frame.width - width) > 1 {
                NSAnimationContext.runAnimationGroup { ctx in
                    ctx.duration = 0.18
                    ctx.timingFunction = CAMediaTimingFunction(name: .easeInEaseOut)
                    panel.animator().setFrame(newFrame, display: true)
                } completionHandler: {
                    Task { @MainActor in
                        panel.invalidateShadow()
                    }
                }
            }
        }
    }

    private func clampedOriginX(midX: CGFloat, width: CGFloat, screenFrame: NSRect) -> CGFloat {
        let margin: CGFloat = 10
        let ideal = round(midX - width * 0.5)
        return min(max(ideal, screenFrame.minX + margin), screenFrame.maxX - width - margin)
    }

    public func closePanel() {
        guard isShown else { return }
        removeDismissMonitors()
        statusItem?.button?.highlight(false)
        panel?.orderOut(nil)
        isShown = false
    }

    private func installDismissMonitors() {
        removeDismissMonitors()

        globalMonitor = NSEvent.addGlobalMonitorForEvents(matching: [.leftMouseDown, .rightMouseDown]) { [weak self] _ in
            Task { @MainActor [weak self] in
                self?.closePanel()
            }
        }

        localMonitor = NSEvent.addLocalMonitorForEvents(matching: [.leftMouseDown, .rightMouseDown, .keyDown]) { [weak self] event in
            guard let self, self.isShown else { return event }
            if event.type == .keyDown {
                if event.keyCode == 53 { // Escape
                    self.closePanel()
                    return nil
                }
                return event
            }
            if let eventWindow = event.window {
                if eventWindow === self.panel || eventWindow === self.statusItem?.button?.window {
                    return event
                }
            }
            self.closePanel()
            return event
        }
    }

    private func removeDismissMonitors() {
        if let globalMonitor {
            NSEvent.removeMonitor(globalMonitor)
            self.globalMonitor = nil
        }
        if let localMonitor {
            NSEvent.removeMonitor(localMonitor)
            self.localMonitor = nil
        }
    }
}

/// Renders PureMac's signature minimalist open-ring brand mark + optically centered single-line
/// macOS HIG telemetry (`83%` or `2.7 GB`), matching native Apple Menu Bar items (Battery / Clock).
public enum MenuBarStatusRenderer {
    public static func render(mode: MenuBarDisplayMode, usedPercent: Double, freeBytes: UInt64) -> NSImage? {
        let height: CGFloat = 22
        let iconDiameter: CGFloat = 14.5
        let clampedPct = min(100, max(0, usedPercent))

        let metricText: String
        switch mode {
        case .iconOnly:
            metricText = ""
        case .ramPercent:
            metricText = String(format: "%.0f%%", clampedPct)
        case .freeRAM:
            let gb = Double(freeBytes) / 1_073_741_824.0
            metricText = gb >= 10 ? String(format: "%.0f GB", gb) : String(format: "%.1f GB", gb)
        }

        let font = NSFont.monospacedDigitSystemFont(ofSize: 12.0, weight: .medium)
        let textAttrs: [NSAttributedString.Key: Any] = [
            .font: font,
            .foregroundColor: NSColor.black
        ]
        let attrStr = NSAttributedString(string: metricText, attributes: textAttrs)
        let textSize = attrStr.size()

        let horizontalPad: CGFloat = 2
        let spacing: CGFloat = 5.5
        let totalWidth: CGFloat = mode == .iconOnly
            ? 22
            : ceil(horizontalPad + iconDiameter + spacing + textSize.width + horizontalPad)

        let image = NSImage(size: NSSize(width: totalWidth, height: height), flipped: false) { _ in
            guard let ctx = NSGraphicsContext.current?.cgContext else { return false }
            ctx.setAllowsAntialiasing(true)
            ctx.setShouldAntialias(true)

            let iconCenter = CGPoint(
                x: mode == .iconOnly ? totalWidth * 0.5 : horizontalPad + iconDiameter * 0.5,
                y: height * 0.5
            )
            let ringRadius: CGFloat = 5.9

            // PureMac signature minimalist open-ring mark (matches AppIcon geometry 1:1)
            let gapHalfAngle: CGFloat = 0.62 // ~71° opening on right side
            ctx.setStrokeColor(NSColor.black.cgColor)
            ctx.setLineWidth(1.85)
            ctx.setLineCap(.round)
            ctx.addArc(
                center: iconCenter,
                radius: ringRadius,
                startAngle: gapHalfAngle,
                endAngle: CGFloat.pi * 2 - gapHalfAngle,
                clockwise: false
            )
            ctx.strokePath()

            // Crisp orbital node dot nestled inside the open gap on the right
            let dotCenter = CGPoint(x: iconCenter.x + ringRadius, y: iconCenter.y)
            let dotRadius: CGFloat = 1.45
            ctx.setFillColor(NSColor.black.cgColor)
            ctx.fillEllipse(in: CGRect(
                x: dotCenter.x - dotRadius,
                y: dotCenter.y - dotRadius,
                width: dotRadius * 2,
                height: dotRadius * 2
            ))

            // Single-line optically centered metric text (exact capHeight center == height / 2)
            if mode != .iconOnly {
                let textX = horizontalPad + iconDiameter + spacing
                let textY = (height - font.capHeight) * 0.5 + font.descender
                attrStr.draw(at: CGPoint(x: textX, y: textY))
            }

            return true
        }

        image.isTemplate = true
        return image
    }
}
