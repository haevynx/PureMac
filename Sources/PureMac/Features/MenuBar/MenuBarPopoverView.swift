import AppKit
import PureMacCore
import SwiftUI

public struct MenuBarPopoverView: View {
    @Bindable var appState: AppState
    private let onDismiss: (() -> Void)?
    @Environment(\.colorScheme) private var colorScheme

    private static let cachedBrandIcon: NSImage? = {
        let url = Bundle.main.url(forResource: "AppIcon", withExtension: "png")
            ?? Bundle.module.url(forResource: "AppIcon", withExtension: "png", subdirectory: "Resources")
            ?? Bundle.module.url(forResource: "AppIcon", withExtension: "png")
        return url.flatMap { NSImage(contentsOf: $0) }
    }()

    public init(appState: AppState, onDismiss: (() -> Void)? = nil) {
        self.appState = appState
        self.onDismiss = onDismiss
    }

    public var body: some View {
        let mem = appState.snapshot.memory
        let cpu = appState.snapshot.cpu
        let disk = appState.snapshot.disk
        let net = appState.snapshot.network
        let isVI = appState.l10n.language == .vietnamese
        let memTotal = max(1.0, Double(mem.totalBytes))
        let outerShape = RoundedRectangle(cornerRadius: 24, style: .continuous)

        VStack(spacing: 12) {
            // Header
            HStack(spacing: 8) {
                if let img = Self.cachedBrandIcon {
                    Image(nsImage: img)
                        .resizable()
                        .interpolation(.high)
                        .frame(width: 22, height: 22)
                }
                Text("PureMac")
                    .font(.system(size: 14.5, weight: .bold, design: .rounded))
                Spacer()
                PillBadge(
                    pressureLabel(mem.pressureLevel),
                    color: pressureColor(mem.pressureLevel)
                )
            }

            // Hero 3D Liquid RAM Bento Card
            GlassCard(padding: 15, cornerRadius: 18) {
                VStack(spacing: 13) {
                    HStack(spacing: 15) {
                        RamMemory3DCoreView(
                            memory: mem,
                            isPurging: appState.isPurgingRAM,
                            size: 86
                        )

                        VStack(alignment: .leading, spacing: 7) {
                            HStack(alignment: .firstTextBaseline, spacing: 4) {
                                Text(ByteFormatting.formatMemory(mem.usedBytes))
                                    .font(.system(size: 16.5, weight: .bold, design: .rounded))
                                    .monospacedDigit()
                                Text("/ \(ByteFormatting.formatMemory(mem.totalBytes))")
                                    .font(.system(size: 11.5, weight: .medium, design: .rounded))
                                    .foregroundStyle(.secondary)
                                    .monospacedDigit()
                            }

                            // Live 4-segment Unified Memory Capsule bar
                            GeometryReader { g in
                                HStack(spacing: 1.5) {
                                    Capsule().fill(PureMacTheme.logoBlue).frame(width: max(3, g.size.width * Double(mem.activeBytes) / memTotal))
                                    Capsule().fill(PureMacTheme.amber).frame(width: max(3, g.size.width * Double(mem.wiredBytes) / memTotal))
                                    Capsule().fill(PureMacTheme.violet).frame(width: max(3, g.size.width * Double(mem.compressedBytes) / memTotal))
                                    Capsule().fill(PureMacTheme.logoAqua).frame(width: max(3, g.size.width * Double(mem.cachedBytes) / memTotal))
                                    Spacer(minLength: 0)
                                }
                                .frame(height: 5.5)
                                .background(Color.primary.opacity(0.065), in: Capsule())
                            }
                            .frame(height: 5.5)

                            HStack(spacing: 6) {
                                Text("\(isVI ? "Trống" : "Free"): \(ByteFormatting.formatMemory(mem.freeBytes))")
                                Text("•")
                                    .opacity(0.45)
                                Text("Cache: \(ByteFormatting.formatMemory(mem.cachedBytes))")
                            }
                            .font(.system(size: 11, weight: .medium))
                            .foregroundStyle(.secondary)
                            .lineLimit(1)
                            .minimumScaleFactor(0.86)
                            .monospacedDigit()
                        }
                        Spacer(minLength: 0)
                    }

                    // 1-Click Free RAM Capsule CTA
                    Button {
                        Task { await appState.purgeRAMNow(includeIdleDaemons: true) }
                    } label: {
                        HStack(spacing: 7) {
                            if appState.isPurgingRAM {
                                WhiteSpinnerView(size: 14)
                            } else {
                                SolarIconView(.boltCircle, size: 15, color: .white)
                            }
                            Text(appState.isPurgingRAM ? appState.l10n.t("ram.purging") : appState.l10n.t("menu.free_ram"))
                        }
                        .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(PrimaryGlassButtonStyle(gradient: PureMacTheme.primaryGradient))
                    .focusEffectDisabled()
                    .disabled(appState.isPurgingRAM)

                    if let res = appState.lastPurgeResult {
                        HStack(spacing: 6) {
                            SolarIconView(.checkCircle, size: 13.5, color: PureMacTheme.emerald)
                            Text("\(appState.l10n.t("common.reclaimed")): \(ByteFormatting.formatMemory(UInt64(max(0, res.reclaimedBytes))))")
                                .font(.system(size: 11.5, weight: .semibold, design: .rounded))
                                .foregroundStyle(PureMacTheme.emerald)
                            Spacer()
                        }
                    }
                }
            }

            // 3 Uniform-Height Apple Bento Telemetry Mini-Cards
            HStack(alignment: .top, spacing: 10) {
                bentoMiniTile(
                    icon: .cpuBolt,
                    color: PureMacTheme.logoBlue,
                    label: "CPU",
                    value: String(format: "%.0f%%", cpu.totalPercent),
                    progress: min(1.0, max(0.0, cpu.totalPercent / 100.0)),
                    footnote: nil
                )
                bentoMiniTile(
                    icon: .ssdRound,
                    color: PureMacTheme.emerald,
                    label: isVI ? "Ổ đĩa" : "Disk",
                    value: ByteFormatting.format(disk.availableBytes),
                    progress: min(1.0, max(0.0, disk.usedPercentage / 100.0)),
                    footnote: nil
                )
                bentoMiniTile(
                    icon: .wifiRouter,
                    color: PureMacTheme.logoAqua,
                    label: isVI ? "Mạng" : "Network",
                    value: "↓ \(ByteFormatting.formatSpeed(net.downloadBytesPerSec))",
                    progress: nil,
                    footnote: "↑ \(ByteFormatting.formatSpeed(net.uploadBytesPerSec))"
                )
            }
            .fixedSize(horizontal: false, vertical: true)

            // Footer Capsule Action Row
            HStack(spacing: 8) {
                Button {
                    appState.selectedSection = .dashboard
                    onDismiss?()
                    appState.presentMainWindow()
                    Task { await appState.runSmartScan() }
                } label: {
                    HStack(spacing: 5) {
                        SolarIconView(.search, size: 13, color: PureMacTheme.logoBlue)
                        Text(appState.l10n.t("menu.quick_scan"))
                    }
                    .frame(maxWidth: .infinity)
                }
                .buttonStyle(SecondaryGlassButtonStyle())
                .focusEffectDisabled()

                Button {
                    onDismiss?()
                    appState.presentMainWindow()
                } label: {
                    Text(appState.l10n.t("menu.open_app"))
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(SecondaryGlassButtonStyle())
                .focusEffectDisabled()

                Button {
                    NSApp.terminate(nil)
                } label: {
                    SolarIconView(.power, size: 14, color: .secondary)
                        .frame(width: 34, height: 34)
                        .background {
                            Circle()
                                .fill(PureMacTheme.cardSurface(for: colorScheme))
                                .overlay(
                                    Circle()
                                        .strokeBorder(PureMacTheme.hairlineBorder(for: colorScheme, emphasized: true), lineWidth: 0.75)
                                )
                                .shadow(color: Color.black.opacity(colorScheme == .dark ? 0.18 : 0.04), radius: 3, y: 1)
                        }
                }
                .buttonStyle(.plain)
                .focusEffectDisabled()
                .help(appState.l10n.t("menu.quit"))
            }
        }
        .padding(16)
        .frame(width: 378)
        .background(PureMacTheme.atmosphericCanvas(for: colorScheme))
        .clipShape(outerShape)
        .overlay(
            outerShape
                .strokeBorder(
                    LinearGradient(
                        colors: colorScheme == .dark
                            ? [Color.white.opacity(0.22), Color.white.opacity(0.06)]
                            : [Color.white.opacity(0.95), Color.black.opacity(0.08)],
                        startPoint: .top,
                        endPoint: .bottom
                    ),
                    lineWidth: 0.9
                )
        )
    }

    private func bentoMiniTile(
        icon: SolarIconName,
        color: Color,
        label: String,
        value: String,
        progress: Double?,
        footnote: String?
    ) -> some View {
        GlassCard(padding: 11, cornerRadius: 16) {
            VStack(alignment: .leading, spacing: 7) {
                HStack(spacing: 5) {
                    IconMedallion(icon, color: color, size: 22)
                    Text(label)
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }

                Text(value)
                    .font(.system(size: 14, weight: .bold, design: .rounded))
                    .monospacedDigit()
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)

                // Uniform 14pt bottom slot keeps all 3 Bento cards identical in height
                Group {
                    if let progress {
                        GeometryReader { g in
                            ZStack(alignment: .leading) {
                                Capsule().fill(Color.primary.opacity(0.065))
                                Capsule()
                                    .fill(color)
                                    .frame(width: max(4, g.size.width * progress))
                            }
                            .frame(height: 4.5)
                            .frame(maxHeight: .infinity, alignment: .center)
                        }
                    } else if let footnote {
                        Text(footnote)
                            .font(.system(size: 10.5, weight: .medium, design: .rounded))
                            .foregroundStyle(.secondary)
                            .monospacedDigit()
                            .lineLimit(1)
                            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
                    }
                }
                .frame(height: 14)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private func pressureLabel(_ level: MemoryPressureLevel) -> String {
        switch level {
        case .normal: return appState.l10n.t("ram.pressure.normal")
        case .warning: return appState.l10n.t("ram.pressure.warning")
        case .critical: return appState.l10n.t("ram.pressure.critical")
        }
    }

    private func pressureColor(_ level: MemoryPressureLevel) -> Color {
        switch level {
        case .normal: return PureMacTheme.emerald
        case .warning: return PureMacTheme.amber
        case .critical: return PureMacTheme.coral
        }
    }
}
