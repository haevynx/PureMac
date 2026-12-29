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
    private var animationTimer: Timer?
    private var wavePhase: CGFloat = 0
    private var smoothedFillLevel: CGFloat = 0.55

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
        smoothedFillLevel = targetVisualLevel(for: appState.snapshot.memory.usedPercentage)
        updateStatusItemImage()
        startObservingMetrics()
        startStatusAnimation()
    }

    private func startStatusAnimation() {
        animationTimer?.invalidate()
        let timer = Timer(timeInterval: 1.0 / 20.0, repeats: true) { [weak self] _ in
            Task { @MainActor [weak self] in
                self?.advanceAnimationFrame()
            }
        }
        timer.tolerance = 0.012
        RunLoop.main.add(timer, forMode: .common)
        animationTimer = timer
    }

    private func advanceAnimationFrame() {
        let isBusy = appState.isPurgingRAM || appState.isSmartScanning || appState.isSmartCleaning || appState.isDeepScanning || appState.isDeepCleaning
        let step: CGFloat = isBusy ? 0.25 : 0.105
        wavePhase += step
        if wavePhase > .pi * 200 {
            wavePhase -= .pi * 200
        }
        let target = targetVisualLevel(for: appState.snapshot.memory.usedPercentage)
        smoothedFillLevel += (target - smoothedFillLevel) * 0.12
        updateStatusItemImage()
    }

    private func targetVisualLevel(for usedPercent: Double) -> CGFloat {
        // Keep wave crest gracefully visible inside the 15pt orb even at very high or very low RAM %
        let normalized = CGFloat(min(100, max(0, usedPercent)) / 100.0)
        return 0.24 + normalized * 0.52
    }

    private func startObservingMetrics() {
        guard !isObserving else { return }
        isObserving = true
        observeNextChange()
    }

    private func observeNextChange() {
        withObservationTracking {
            _ = appState.menuBarMetrics
            _ = appState.snapshot.memory.usedPercentage
            _ = appState.snapshot.memory.freeBytes
            _ = appState.snapshot.cpu.totalPercent
            _ = appState.snapshot.disk.availableBytes
            _ = appState.snapshot.network.downloadBytesPerSec
            _ = appState.lastPurgeResult?.reclaimedBytes
            _ = appState.isPurgingRAM
            _ = appState.isSmartScanning
            _ = appState.isSmartCleaning
            _ = appState.smartCarePlan?.totalReclaimableDiskBytes
            _ = appState.smartCareReport?.freedDiskBytes
            _ = appState.processes.count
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
        let isBusy = appState.isPurgingRAM || appState.isSmartScanning || appState.isSmartCleaning || appState.isDeepScanning || appState.isDeepCleaning
        button.image = MenuBarStatusRenderer.render(
            metrics: appState.menuBarMetrics,
            snapshot: appState.snapshot,
            fillLevel: smoothedFillLevel,
            phase: wavePhase,
            isActive: isBusy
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
            contentRect: NSRect(x: 0, y: 0, width: 396, height: 560),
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
        let width = max(396, ceil(fitting.width))
        let height = max(460, ceil(fitting.height))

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
        appState.isMenuBarPopoverOpen = true
        installDismissMonitors()
        Task { [weak self] in
            await self?.appState.refreshProcesses()
            self?.resizePanelKeepingTopAnchor()
        }
    }

    private func resizePanelKeepingTopAnchor() {
        guard isShown, let panel, let host = hostingView else { return }
        DispatchQueue.main.async { [weak self] in
            guard let self, self.isShown else { return }
            host.layoutSubtreeIfNeeded()
            let fitting = host.fittingSize
            let width = max(396, ceil(fitting.width))
            let height = max(460, ceil(fitting.height))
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
        appState.isMenuBarPopoverOpen = false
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

/// Renders PureMac's live animated monochrome Liquid Orb (matching the in-app 3D Liquid RAM Sphere)
/// with dual-layer sloshing waves + customizable optically centered single-line macOS HIG telemetry.
public enum MenuBarStatusRenderer {
    private static let displayOrder: [MenuBarMetric] = [.cpu, .ramPercent, .freeRAM, .diskFree, .network]

    public static func render(
        metrics: Set<MenuBarMetric>,
        snapshot: SystemSnapshot,
        fillLevel: CGFloat = 0.62,
        phase: CGFloat = 0,
        isActive: Bool = false
    ) -> NSImage? {
        let height: CGFloat = 22
        let orbDiameter: CGFloat = 15.2
        let radius: CGFloat = orbDiameter * 0.5

        let activeList = displayOrder.filter { metrics.contains($0) }
        let isMulti = activeList.count > 1

        let font = NSFont.monospacedDigitSystemFont(ofSize: 12.0, weight: .medium)
        let labelAttrs: [NSAttributedString.Key: Any] = [
            .font: NSFont.systemFont(ofSize: 10.5, weight: .semibold),
            .foregroundColor: NSColor.black.withAlphaComponent(0.68)
        ]
        let valueAttrs: [NSAttributedString.Key: Any] = [
            .font: font,
            .foregroundColor: NSColor.black
        ]
        let sepAttrs: [NSAttributedString.Key: Any] = [
            .font: font,
            .foregroundColor: NSColor.black.withAlphaComponent(0.38)
        ]

        let attrStr = NSMutableAttributedString()
        for (idx, metric) in activeList.enumerated() {
            if idx > 0 {
                attrStr.append(NSAttributedString(string: " · ", attributes: sepAttrs))
            }
            let (prefix, value) = formattedSegment(for: metric, snapshot: snapshot, isMulti: isMulti)
            if let prefix {
                attrStr.append(NSAttributedString(string: "\(prefix) ", attributes: labelAttrs))
            }
            attrStr.append(NSAttributedString(string: value, attributes: valueAttrs))
        }

        let textSize = attrStr.size()
        let isIconOnly = activeList.isEmpty
        let horizontalPad: CGFloat = 2
        let spacing: CGFloat = 6.0
        let totalWidth: CGFloat = isIconOnly
            ? 22
            : ceil(horizontalPad + orbDiameter + spacing + textSize.width + horizontalPad)

        let image = NSImage(size: NSSize(width: totalWidth, height: height), flipped: false) { _ in
            guard let ctx = NSGraphicsContext.current?.cgContext else { return false }
            ctx.setAllowsAntialiasing(true)
            ctx.setShouldAntialias(true)

            let cx: CGFloat = isIconOnly ? totalWidth * 0.5 : horizontalPad + radius
            let cy: CGFloat = height * 0.5
            let orbRect = CGRect(x: cx - radius, y: cy - radius, width: orbDiameter, height: orbDiameter)
            let innerRadius = radius - 0.85
            let innerRect = CGRect(x: cx - innerRadius, y: cy - innerRadius, width: innerRadius * 2, height: innerRadius * 2)

            // 1. Clip to inner crystal sphere and render dual-layer sloshing monochrome liquid waves
            ctx.saveGState()
            ctx.addEllipse(in: innerRect)
            ctx.clip()

            let clampedLevel = min(0.82, max(0.18, fillLevel))
            let waterY = (cy - innerRadius) + (innerRadius * 2) * clampedLevel
            let frontAmp: CGFloat = isActive ? 1.85 : 1.35
            let backAmp: CGFloat = isActive ? 1.55 : 1.15
            let steps = 22

            // Back translucent wave
            let backWave = CGMutablePath()
            backWave.move(to: CGPoint(x: cx - radius, y: cy - radius))
            for i in 0...steps {
                let t = CGFloat(i) / CGFloat(steps)
                let px = (cx - radius) + t * orbDiameter
                let py = waterY + 0.65 + sin(t * .pi * 2.15 - phase * 1.15 + 1.1) * backAmp
                backWave.addLine(to: CGPoint(x: px, y: py))
            }
            backWave.addLine(to: CGPoint(x: cx + radius, y: cy - radius))
            backWave.closeSubpath()
            ctx.addPath(backWave)
            ctx.setFillColor(NSColor.black.withAlphaComponent(0.34).cgColor)
            ctx.fillPath()

            // Front crisp solid wave
            let frontWave = CGMutablePath()
            frontWave.move(to: CGPoint(x: cx - radius, y: cy - radius))
            for i in 0...steps {
                let t = CGFloat(i) / CGFloat(steps)
                let px = (cx - radius) + t * orbDiameter
                let py = waterY + sin(t * .pi * 2.0 + phase) * frontAmp
                frontWave.addLine(to: CGPoint(x: px, y: py))
            }
            frontWave.addLine(to: CGPoint(x: cx + radius, y: cy - radius))
            frontWave.closeSubpath()
            ctx.addPath(frontWave)
            ctx.setFillColor(NSColor.black.withAlphaComponent(0.92).cgColor)
            ctx.fillPath()

            // Subtle rising micro-bubble cutout when actively purging or scanning
            if isActive {
                let bubbleProgress = (phase * 0.22).truncatingRemainder(dividingBy: 1.0)
                let bx = cx + sin(phase * 0.9) * 2.6
                let by = (cy - innerRadius + 1.5) + bubbleProgress * max(2.0, (waterY - (cy - innerRadius) - 2.5))
                ctx.setBlendMode(.destinationOut)
                ctx.setFillColor(NSColor.black.withAlphaComponent(0.75).cgColor)
                ctx.fillEllipse(in: CGRect(x: bx - 1.05, y: by - 1.05, width: 2.1, height: 2.1))
                ctx.setBlendMode(.normal)
            }

            ctx.restoreGState()

            // 2. Crisp crystal sphere rim
            ctx.setStrokeColor(NSColor.black.withAlphaComponent(0.92).cgColor)
            ctx.setLineWidth(1.25)
            ctx.strokeEllipse(in: orbRect)

            // 3. Single-line optically centered metric text (exact capHeight center == height / 2)
            if !isIconOnly {
                let textX = horizontalPad + orbDiameter + spacing
                let textY = (height - font.capHeight) * 0.5 + font.descender
                attrStr.draw(at: CGPoint(x: textX, y: textY))
            }

            return true
        }

        image.isTemplate = true
        return image
    }

    private static func formattedSegment(
        for metric: MenuBarMetric,
        snapshot: SystemSnapshot,
        isMulti: Bool
    ) -> (prefix: String?, value: String) {
        switch metric {
        case .cpu:
            let pct = min(100, max(0, snapshot.cpu.totalPercent))
            return ("CPU", String(format: "%.0f%%", pct))
        case .ramPercent:
            let pct = min(100, max(0, snapshot.memory.usedPercentage))
            return (isMulti ? "RAM" : nil, String(format: "%.0f%%", pct))
        case .freeRAM:
            let gb = Double(snapshot.memory.freeBytes) / 1_073_741_824.0
            let val = gb >= 10 ? String(format: "%.0f GB", gb) : String(format: "%.1f GB", gb)
            return (isMulti ? "FREE" : nil, val)
        case .diskFree:
            let gb = Double(snapshot.disk.availableBytes) / 1_000_000_000.0
            let val = gb >= 10 ? String(format: "%.0f GB", gb) : String(format: "%.1f GB", gb)
            return ("SSD", val)
        case .network:
            let speed = formatCompactSpeed(snapshot.network.downloadBytesPerSec)
            return (nil, "↓\(speed)")
        }
    }

    private static func formatCompactSpeed(_ bytesPerSec: Double) -> String {
        if bytesPerSec >= 1_048_576 {
            return String(format: "%.1fM", bytesPerSec / 1_048_576)
        } else if bytesPerSec >= 1024 {
            return String(format: "%.0fK", bytesPerSec / 1024)
        } else {
            return String(format: "%.0fB", max(0, bytesPerSec))
        }
    }
}
