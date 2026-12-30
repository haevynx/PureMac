import AppKit
import PureMacCore
import SwiftUI

public enum DesktopWidgetSize: String, CaseIterable, Identifiable, Sendable {
    case small
    case medium
    case large

    public var id: String { rawValue }

    public var dimensions: CGSize {
        switch self {
        case .small: return CGSize(width: 204, height: 204)
        case .medium: return CGSize(width: 356, height: 174)
        case .large: return CGSize(width: 356, height: 312)
        }
    }

    public var titleKey: String {
        switch self {
        case .small: return "widget.size.small"
        case .medium: return "widget.size.medium"
        case .large: return "widget.size.large"
        }
    }
}

/// Live Apple Liquid Glass Desktop Widget supporting Small, Medium, and Large layouts,
/// live 3D Liquid RAM Sphere, real-time telemetry, and 1-click RAM Purge / Smart Scan.
public struct DesktopWidgetView: View {
    @Bindable var appState: AppState
    @Environment(\.colorScheme) private var colorScheme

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
        let dims = appState.desktopWidgetSize.dimensions
        let shape = RoundedRectangle(cornerRadius: 26, style: .continuous)

        Group {
            switch appState.desktopWidgetSize {
            case .small:
                smallLayout
            case .medium:
                mediumLayout
            case .large:
                largeLayout
            }
        }
        .frame(width: dims.width, height: dims.height)
        .background {
            ZStack {
                PureMacTheme.atmosphericCanvas(for: colorScheme)
                    .opacity(colorScheme == .dark ? 0.90 : 0.94)
                LinearGradient(
                    colors: colorScheme == .dark
                        ? [Color.white.opacity(0.06), Color.clear]
                        : [Color.white.opacity(0.70), Color.white.opacity(0.25)],
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                )
            }
        }
        .clipShape(shape)
        .overlay(
            shape
                .strokeBorder(
                    LinearGradient(
                        colors: colorScheme == .dark
                            ? [Color.white.opacity(0.24), Color.white.opacity(0.07)]
                            : [Color.white.opacity(0.96), Color.black.opacity(0.08)],
                        startPoint: .top,
                        endPoint: .bottom
                    ),
                    lineWidth: 1.0
                )
        )
        .contextMenu {
            let isVI = appState.l10n.language == .vietnamese
            Section(isVI ? "Kích thước Widget" : "Widget Size") {
                ForEach(DesktopWidgetSize.allCases) { sz in
                    Button {
                        appState.desktopWidgetSize = sz
                    } label: {
                        HStack {
                            Text(appState.l10n.t(sz.titleKey))
                            if appState.desktopWidgetSize == sz {
                                Image(systemName: "checkmark")
                            }
                        }
                    }
                }
            }
            Divider()
            Button(appState.desktopWidgetAlwaysOnTop
                   ? (isVI ? "Ghim trên nền Desktop" : "Pin to Desktop Wallpaper")
                   : (isVI ? "Luôn nổi trên cửa sổ" : "Always on Top")) {
                appState.desktopWidgetAlwaysOnTop.toggle()
            }
            Button(isVI ? "Mở PureMac" : "Open PureMac") {
                appState.presentMainWindow()
            }
            Divider()
            Button(isVI ? "Ẩn Widget" : "Hide Widget") {
                appState.desktopWidgetEnabled = false
            }
        }
    }

    // MARK: - Small Widget (204 x 204)

    private var smallLayout: some View {
        let mem = appState.snapshot.memory
        let disk = appState.snapshot.disk
        let isVI = appState.l10n.language == .vietnamese

        return VStack(spacing: 10) {
            HStack(spacing: 6) {
                brandBadge(size: 18)
                Text("PureMac")
                    .font(.system(size: 12.5, weight: .bold, design: .rounded))
                Spacer()
                Circle()
                    .fill(pressureColor(mem.pressureLevel))
                    .frame(width: 7, height: 7)
            }

            RamMemory3DCoreView(
                memory: mem,
                isPurging: appState.isPurgingRAM,
                size: 92
            )

            HStack(spacing: 6) {
                Text(isVI ? "Trống \(ByteFormatting.format(disk.availableBytes))" : "\(ByteFormatting.format(disk.availableBytes)) free")
                    .font(.system(size: 10.5, weight: .semibold, design: .rounded))
                    .foregroundStyle(.secondary)
                    .monospacedDigit()
                    .lineLimit(1)
                Spacer(minLength: 4)
                Button {
                    Task { await appState.purgeRAMNow(includeIdleDaemons: true) }
                } label: {
                    Group {
                        if appState.isPurgingRAM {
                            WhiteSpinnerView(size: 12)
                        } else {
                            SolarIconView(.boltCircle, size: 13, color: .white)
                        }
                    }
                    .frame(width: 26, height: 26)
                    .background(PureMacTheme.primaryGradient, in: Circle())
                    .shadow(color: PureMacTheme.logoBlue.opacity(0.32), radius: 5, y: 2)
                }
                .buttonStyle(.plain)
                .focusEffectDisabled()
                .disabled(appState.isPurgingRAM)
                .help(isVI ? "Xả RAM ngay" : "Purge RAM Now")
            }
        }
        .padding(14)
    }

    // MARK: - Medium Widget (356 x 174)

    private var mediumLayout: some View {
        let mem = appState.snapshot.memory
        let cpu = appState.snapshot.cpu
        let disk = appState.snapshot.disk
        let isVI = appState.l10n.language == .vietnamese
        let memTotal = max(1.0, Double(mem.totalBytes))

        return HStack(spacing: 14) {
            VStack(spacing: 6) {
                RamMemory3DCoreView(
                    memory: mem,
                    isPurging: appState.isPurgingRAM,
                    size: 98
                )
                Text("CPU \(Int(cpu.totalPercent.rounded()))%")
                    .font(.system(size: 10.5, weight: .semibold, design: .rounded))
                    .foregroundStyle(.secondary)
                    .monospacedDigit()
            }

            VStack(alignment: .leading, spacing: 8) {
                HStack(spacing: 6) {
                    brandBadge(size: 18)
                    Text("PureMac")
                        .font(.system(size: 13, weight: .bold, design: .rounded))
                    Spacer()
                    Text(ByteFormatting.format(disk.availableBytes))
                        .font(.system(size: 10.5, weight: .bold, design: .rounded))
                        .foregroundStyle(PureMacTheme.emerald)
                        .padding(.horizontal, 7)
                        .padding(.vertical, 3)
                        .background(PureMacTheme.emerald.opacity(0.13), in: Capsule())
                        .monospacedDigit()
                }

                VStack(alignment: .leading, spacing: 5) {
                    HStack(alignment: .firstTextBaseline, spacing: 4) {
                        Text(ByteFormatting.formatMemory(mem.usedBytes))
                            .font(.system(size: 15, weight: .bold, design: .rounded))
                            .monospacedDigit()
                        Text("/ \(ByteFormatting.formatMemory(mem.totalBytes))")
                            .font(.system(size: 11, weight: .medium, design: .rounded))
                            .foregroundStyle(.secondary)
                            .monospacedDigit()
                    }

                    // 4-segment Unified Memory bar
                    GeometryReader { g in
                        HStack(spacing: 1.5) {
                            Capsule().fill(PureMacTheme.logoBlue).frame(width: max(3, g.size.width * Double(mem.activeBytes) / memTotal))
                            Capsule().fill(PureMacTheme.amber).frame(width: max(3, g.size.width * Double(mem.wiredBytes) / memTotal))
                            Capsule().fill(PureMacTheme.violet).frame(width: max(3, g.size.width * Double(mem.compressedBytes) / memTotal))
                            Capsule().fill(PureMacTheme.logoAqua).frame(width: max(3, g.size.width * Double(mem.cachedBytes) / memTotal))
                            Spacer(minLength: 0)
                        }
                        .frame(height: 5)
                        .background(Color.primary.opacity(0.07), in: Capsule())
                    }
                    .frame(height: 5)

                    Text("\(isVI ? "Trống" : "Free") \(ByteFormatting.formatMemory(mem.freeBytes)) · Swap \(ByteFormatting.formatMemory(mem.swapUsedBytes))")
                        .font(.system(size: 10, weight: .medium))
                        .foregroundStyle(.secondary)
                        .monospacedDigit()
                        .lineLimit(1)
                }

                Spacer(minLength: 0)

                HStack(spacing: 7) {
                    Button {
                        Task { await appState.purgeRAMNow(includeIdleDaemons: true) }
                    } label: {
                        HStack(spacing: 5) {
                            if appState.isPurgingRAM {
                                WhiteSpinnerView(size: 11.5)
                            } else {
                                SolarIconView(.boltCircle, size: 12.5, color: .white)
                            }
                            Text(isVI ? "Xả RAM" : "Purge")
                                .font(.system(size: 11.5, weight: .semibold, design: .rounded))
                        }
                        .foregroundStyle(.white)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 7)
                        .background(PureMacTheme.primaryGradient, in: Capsule())
                        .shadow(color: PureMacTheme.logoBlue.opacity(0.24), radius: 6, y: 2)
                    }
                    .buttonStyle(.plain)
                    .focusEffectDisabled()
                    .disabled(appState.isPurgingRAM)

                    Button {
                        appState.selectedSection = .dashboard
                        appState.presentMainWindow()
                        Task { await appState.runSmartScan() }
                    } label: {
                        HStack(spacing: 4) {
                            SolarIconView(.broom, size: 12, color: PureMacTheme.logoBlue)
                            Text(isVI ? "Quét rác" : "Scan")
                                .font(.system(size: 11.5, weight: .semibold, design: .rounded))
                                .foregroundStyle(.primary.opacity(0.86))
                        }
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 7)
                        .background {
                            Capsule()
                                .fill(PureMacTheme.cardSurface(for: colorScheme))
                                .overlay(
                                    Capsule().strokeBorder(PureMacTheme.hairlineBorder(for: colorScheme), lineWidth: 0.7)
                                )
                        }
                    }
                    .buttonStyle(.plain)
                    .focusEffectDisabled()
                }
            }
        }
        .padding(15)
    }

    // MARK: - Large Widget (356 x 312)

    private var largeLayout: some View {
        let mem = appState.snapshot.memory
        let cpu = appState.snapshot.cpu
        let disk = appState.snapshot.disk
        let net = appState.snapshot.network
        let thermal = appState.snapshot.thermalBattery
        let isVI = appState.l10n.language == .vietnamese
        let memTotal = max(1.0, Double(mem.totalBytes))

        return VStack(spacing: 12) {
            // Header
            HStack(spacing: 7) {
                brandBadge(size: 20)
                Text("PureMac")
                    .font(.system(size: 13.5, weight: .bold, design: .rounded))
                Spacer()
                PillBadge(
                    isVI ? "Trống \(ByteFormatting.format(disk.availableBytes))" : "\(ByteFormatting.format(disk.availableBytes)) free",
                    color: PureMacTheme.emerald
                )
            }

            // Hero RAM + Disk card
            HStack(spacing: 14) {
                RamMemory3DCoreView(
                    memory: mem,
                    isPurging: appState.isPurgingRAM,
                    size: 86
                )
                VStack(alignment: .leading, spacing: 6) {
                    Text(isVI ? "Bộ nhớ & Ổ đĩa" : "Memory & Storage")
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundStyle(.secondary)
                    HStack(alignment: .firstTextBaseline, spacing: 4) {
                        Text(ByteFormatting.formatMemory(mem.usedBytes))
                            .font(.system(size: 15.5, weight: .bold, design: .rounded))
                            .monospacedDigit()
                        Text("/ \(ByteFormatting.formatMemory(mem.totalBytes))")
                            .font(.system(size: 11, weight: .medium))
                            .foregroundStyle(.secondary)
                            .monospacedDigit()
                    }
                    GeometryReader { g in
                        HStack(spacing: 1.5) {
                            Capsule().fill(PureMacTheme.logoBlue).frame(width: max(3, g.size.width * Double(mem.activeBytes) / memTotal))
                            Capsule().fill(PureMacTheme.amber).frame(width: max(3, g.size.width * Double(mem.wiredBytes) / memTotal))
                            Capsule().fill(PureMacTheme.violet).frame(width: max(3, g.size.width * Double(mem.compressedBytes) / memTotal))
                            Capsule().fill(PureMacTheme.logoAqua).frame(width: max(3, g.size.width * Double(mem.cachedBytes) / memTotal))
                            Spacer(minLength: 0)
                        }
                        .frame(height: 5)
                        .background(Color.primary.opacity(0.07), in: Capsule())
                    }
                    .frame(height: 5)

                    // Disk bar
                    GeometryReader { g in
                        ZStack(alignment: .leading) {
                            Capsule().fill(Color.primary.opacity(0.07))
                            Capsule()
                                .fill(PureMacTheme.primaryGradient)
                                .frame(width: max(5, g.size.width * min(1, max(0, disk.usedPercentage / 100.0))))
                        }
                    }
                    .frame(height: 5)

                    Text("SSD \(Int(disk.usedPercentage.rounded()))% · Swap \(ByteFormatting.formatMemory(mem.swapUsedBytes))")
                        .font(.system(size: 10, weight: .medium))
                        .foregroundStyle(.secondary)
                        .monospacedDigit()
                }
            }
            .padding(12)
            .background {
                RoundedRectangle(cornerRadius: 17, style: .continuous)
                    .fill(PureMacTheme.cardSurface(for: colorScheme))
                    .overlay(
                        RoundedRectangle(cornerRadius: 17, style: .continuous)
                            .strokeBorder(PureMacTheme.hairlineBorder(for: colorScheme), lineWidth: 0.7)
                    )
            }

            // 3 Compact Vital Chips
            HStack(spacing: 8) {
                miniVitalChip(icon: .cpuBolt, color: PureMacTheme.logoBlue, label: "CPU", value: "\(Int(cpu.totalPercent.rounded()))%")
                miniVitalChip(icon: .wifiRouter, color: PureMacTheme.logoAqua, label: isVI ? "Mạng" : "Net", value: "↓ \(ByteFormatting.formatSpeed(net.downloadBytesPerSec))")
                miniVitalChip(
                    icon: thermal.batteryPercent != nil ? .batteryCharge : .flame,
                    color: PureMacTheme.emerald,
                    label: thermal.batteryPercent != nil ? (isVI ? "Pin" : "Bat") : (isVI ? "Nhiệt" : "Temp"),
                    value: thermal.batteryPercent.map { "\($0)%" } ?? (isVI ? "Mát mẻ" : "Cool")
                )
            }

            // Action Row
            HStack(spacing: 8) {
                Button {
                    appState.selectedSection = .dashboard
                    appState.presentMainWindow()
                    Task { await appState.runSmartScan() }
                } label: {
                    HStack(spacing: 5) {
                        SolarIconView(.broom, size: 13, color: .white)
                        Text(isVI ? "Quét rác ngay" : "Smart Scan")
                            .font(.system(size: 12, weight: .semibold, design: .rounded))
                    }
                    .foregroundStyle(.white)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 8.5)
                    .background(PureMacTheme.primaryGradient, in: Capsule())
                    .shadow(color: PureMacTheme.logoBlue.opacity(0.24), radius: 6, y: 2)
                }
                .buttonStyle(.plain)
                .focusEffectDisabled()

                Button {
                    Task { await appState.purgeRAMNow(includeIdleDaemons: true) }
                } label: {
                    HStack(spacing: 5) {
                        if appState.isPurgingRAM {
                            ProgressView().controlSize(.mini).scaleEffect(0.8)
                        } else {
                            SolarIconView(.boltCircle, size: 13, color: PureMacTheme.logoBlue)
                        }
                        Text(isVI ? "Xả RAM" : "Free RAM")
                            .font(.system(size: 12, weight: .semibold, design: .rounded))
                            .foregroundStyle(.primary.opacity(0.88))
                    }
                    .padding(.horizontal, 14)
                    .padding(.vertical, 8.5)
                    .background {
                        Capsule()
                            .fill(PureMacTheme.cardSurface(for: colorScheme))
                            .overlay(Capsule().strokeBorder(PureMacTheme.hairlineBorder(for: colorScheme), lineWidth: 0.7))
                    }
                }
                .buttonStyle(.plain)
                .focusEffectDisabled()
                .disabled(appState.isPurgingRAM)

                Button {
                    appState.presentMainWindow()
                } label: {
                    SolarIconView(.arrowRightUp, size: 13.5, color: .secondary)
                        .frame(width: 34, height: 34)
                        .background {
                            Circle()
                                .fill(PureMacTheme.cardSurface(for: colorScheme))
                                .overlay(Circle().strokeBorder(PureMacTheme.hairlineBorder(for: colorScheme), lineWidth: 0.7))
                        }
                }
                .buttonStyle(.plain)
                .focusEffectDisabled()
                .help(isVI ? "Mở PureMac" : "Open PureMac")
            }
        }
        .padding(15)
    }

    private func miniVitalChip(icon: SolarIconName, color: Color, label: String, value: String) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack(spacing: 4) {
                SolarIconView(icon, size: 12.5, color: color)
                Text(label)
                    .font(.system(size: 10, weight: .semibold))
                    .foregroundStyle(.secondary)
            }
            Text(value)
                .font(.system(size: 12.5, weight: .bold, design: .rounded))
                .monospacedDigit()
                .lineLimit(1)
                .minimumScaleFactor(0.78)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, 10)
        .padding(.vertical, 8)
        .background {
            RoundedRectangle(cornerRadius: 13, style: .continuous)
                .fill(PureMacTheme.cardSurface(for: colorScheme))
                .overlay(
                    RoundedRectangle(cornerRadius: 13, style: .continuous)
                        .strokeBorder(PureMacTheme.hairlineBorder(for: colorScheme), lineWidth: 0.65)
                )
        }
    }

    @ViewBuilder
    private func brandBadge(size: CGFloat) -> some View {
        if let img = Self.cachedBrandIcon {
            Image(nsImage: img)
                .resizable()
                .interpolation(.high)
                .frame(width: size, height: size)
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
