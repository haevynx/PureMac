import AppKit
import PureMacCore
import SwiftUI

public struct MenuBarPopoverView: View {
    @Bindable var appState: AppState
    @Environment(\.openWindow) private var openWindow

    private static let cachedBrandIcon: NSImage? = {
        let url = Bundle.main.url(forResource: "AppIcon", withExtension: "png")
            ?? Bundle.module.url(forResource: "AppIcon", withExtension: "png", subdirectory: "Resources")
            ?? Bundle.module.url(forResource: "AppIcon", withExtension: "png")
        return url.flatMap { NSImage(contentsOf: $0) }
    }()

    public init(appState: AppState) {
        self.appState = appState
    }

    public var body: some View {
        let mem = appState.snapshot.memory
        let cpu = appState.snapshot.cpu
        let disk = appState.snapshot.disk
        let net = appState.snapshot.network

        VStack(spacing: 14) {
            // Header
            HStack {
                if let img = Self.cachedBrandIcon {
                    Image(nsImage: img)
                        .resizable()
                        .frame(width: 24, height: 24)
                }
                Text("PureMac")
                    .font(.system(size: 15, weight: .bold, design: .rounded))
                Spacer()
                PillBadge(
                    mem.pressureLevel == .normal ? appState.l10n.t("ram.pressure.normal")
                    : (mem.pressureLevel == .warning ? appState.l10n.t("ram.pressure.warning") : appState.l10n.t("ram.pressure.critical")),
                    color: mem.pressureLevel == .normal ? PureMacTheme.emerald : (mem.pressureLevel == .warning ? PureMacTheme.amber : PureMacTheme.coral)
                )
            }

            // RAM Hero Block
            GlassCard(padding: 14, cornerRadius: 14) {
                HStack(spacing: 14) {
                    CircularGauge(
                        progress: mem.usedPercentage / 100.0,
                        lineWidth: 9,
                        size: 76,
                        gradient: PureMacTheme.ramGradient,
                        title: String(format: "%.0f%%", mem.usedPercentage),
                        subtitle: "RAM",
                        isScanning: appState.isPurgingRAM
                    )

                    VStack(alignment: .leading, spacing: 5) {
                        Text("\(ByteFormatting.formatMemory(mem.usedBytes)) / \(ByteFormatting.formatMemory(mem.totalBytes))")
                            .font(.system(size: 13, weight: .bold, design: .rounded))
                            .monospacedDigit()
                        Text("\(appState.l10n.t("ram.free")): \(ByteFormatting.formatMemory(mem.freeBytes))")
                            .font(.system(size: 11.5))
                            .foregroundStyle(.secondary)
                        Text("Cache: \(ByteFormatting.formatMemory(mem.cachedBytes)) • Swap: \(ByteFormatting.formatMemory(mem.swapUsedBytes))")
                            .font(.system(size: 11))
                            .foregroundStyle(.secondary)
                    }
                    Spacer(minLength: 0)
                }
            }

            // 1-Click Free RAM CTA
            Button {
                Task { await appState.purgeRAMNow(includeIdleDaemons: true) }
            } label: {
                HStack(spacing: 7) {
                    if appState.isPurgingRAM {
                        ProgressView().controlSize(.small).tint(.white)
                    } else {
                        SolarIconView(.boltCircle, size: 16, color: .white)
                    }
                    Text(appState.isPurgingRAM ? appState.l10n.t("ram.purging") : appState.l10n.t("menu.free_ram"))
                }
                .frame(maxWidth: .infinity)
            }
            .buttonStyle(PrimaryGlassButtonStyle(gradient: PureMacTheme.ramGradient))
            .disabled(appState.isPurgingRAM)

            if let res = appState.lastPurgeResult {
                HStack(spacing: 6) {
                    SolarIconView(.checkCircle, size: 14, color: PureMacTheme.emerald)
                    Text("\(appState.l10n.t("common.reclaimed")): \(ByteFormatting.formatMemory(UInt64(max(0, res.reclaimedBytes))))")
                        .font(.system(size: 11.5, weight: .semibold))
                        .foregroundStyle(PureMacTheme.emerald)
                    Spacer()
                }
            }

            // Compact 3-tile grid: CPU, Disk, Net
            HStack(spacing: 8) {
                miniTile(icon: .cpuBolt, color: PureMacTheme.accentStart, label: "CPU", value: String(format: "%.0f%%", cpu.totalPercent))
                miniTile(icon: .ssdRound, color: PureMacTheme.emerald, label: "Disk Free", value: ByteFormatting.format(disk.availableBytes))
                miniTile(icon: .wifiRouter, color: PureMacTheme.cyan, label: "Net ↓", value: ByteFormatting.formatSpeed(net.downloadBytesPerSec))
            }

            Divider().opacity(0.45)

            // Footer actions
            HStack(spacing: 8) {
                Button {
                    appState.selectedSection = .dashboard
                    openWindow(id: "main")
                    NSApp.activate(ignoringOtherApps: true)
                    Task { await appState.runSmartScan() }
                } label: {
                    HStack(spacing: 5) {
                        SolarIconView(.starsMinimalistic, size: 14, color: PureMacTheme.accentStart)
                        Text(appState.l10n.t("menu.quick_scan"))
                    }
                    .font(.system(size: 12, weight: .semibold))
                    .padding(.horizontal, 10)
                    .padding(.vertical, 6)
                    .background(PureMacTheme.accentStart.opacity(0.12), in: Capsule())
                }
                .buttonStyle(.plain)

                Button {
                    openWindow(id: "main")
                    NSApp.activate(ignoringOtherApps: true)
                } label: {
                    Text(appState.l10n.t("menu.open_app"))
                        .font(.system(size: 12, weight: .medium))
                        .padding(.horizontal, 10)
                        .padding(.vertical, 6)
                        .background(Color.primary.opacity(0.07), in: Capsule())
                }
                .buttonStyle(.plain)

                Spacer()

                Button {
                    NSApp.terminate(nil)
                } label: {
                    SolarIconView(.power, size: 15, color: .secondary)
                        .padding(6)
                        .background(Color.primary.opacity(0.06), in: Circle())
                }
                .buttonStyle(.plain)
                .help(appState.l10n.t("menu.quit"))
            }
        }
        .padding(16)
        .frame(width: 344)
    }

    private func miniTile(icon: SolarIconName, color: Color, label: String, value: String) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack(spacing: 4) {
                SolarIconView(icon, size: 13, color: color)
                Text(label).font(.system(size: 10.5)).foregroundStyle(.secondary)
            }
            Text(value)
                .font(.system(size: 12, weight: .bold, design: .rounded))
                .monospacedDigit()
                .lineLimit(1)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(9)
        .background(Color.primary.opacity(0.05), in: RoundedRectangle(cornerRadius: 10, style: .continuous))
    }
}
