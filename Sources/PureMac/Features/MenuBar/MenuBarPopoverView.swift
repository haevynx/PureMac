import AppKit
import PureMacCore
import SwiftUI

public struct MenuBarPopoverView: View {
    @Bindable var appState: AppState
    private let onDismiss: (() -> Void)?
    @Environment(\.colorScheme) private var colorScheme
    @State private var isSweepingDaemons = false
    @State private var stoppingPID: pid_t?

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
        let thermal = appState.snapshot.thermalBattery
        let isVI = appState.l10n.language == .vietnamese
        let memTotal = max(1.0, Double(mem.totalBytes))
        let idleDaemonsCount = appState.processes.filter { $0.tier == .headlessDaemon && !$0.isProtected }.count
        let topProcesses = Array(appState.processes.prefix(3))
        let outerShape = RoundedRectangle(cornerRadius: 24, style: .continuous)

        let heroMode: Cleaning3DMode = {
            if appState.isSmartCleaning { return .cleaning }
            if appState.isSmartScanning { return .scanning }
            if appState.smartCarePlan != nil { return .ready }
            if appState.smartCareReport != nil { return .completed }
            return .idle
        }()

        let diskFreeColor: Color = {
            if disk.usedPercentage >= 90 { return PureMacTheme.coral }
            if disk.usedPercentage >= 78 { return PureMacTheme.amber }
            return PureMacTheme.emerald
        }()

        VStack(spacing: 11) {
            // 1. Header Bar: Brand + Disk Health Badge + Quick Refresh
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
                    isVI ? "Trống \(ByteFormatting.format(disk.availableBytes))" : "\(ByteFormatting.format(disk.availableBytes)) free",
                    color: diskFreeColor
                )

                Button {
                    Task {
                        appState.snapshot = await appState.metricsService.sample()
                        await appState.refreshProcesses()
                    }
                } label: {
                    SolarIconView(.refresh, size: 13, color: .secondary)
                        .frame(width: 26, height: 26)
                        .background {
                            Circle()
                                .fill(PureMacTheme.cardSurface(for: colorScheme))
                                .overlay(
                                    Circle()
                                        .strokeBorder(PureMacTheme.hairlineBorder(for: colorScheme), lineWidth: 0.65)
                                )
                        }
                }
                .buttonStyle(.plain)
                .focusEffectDisabled()
                .help(appState.l10n.t("common.refresh"))
            }

            // 2. Hero Card — Smart Junk Cleaning & Storage Health (Primary Feature of PureMac)
            GlassCard(padding: 14, cornerRadius: 18) {
                VStack(spacing: 12) {
                    HStack(spacing: 14) {
                        Cleaning3DAnimationView(
                            mode: heroMode,
                            size: 86
                        )

                        VStack(alignment: .leading, spacing: 6) {
                            if let plan = appState.smartCarePlan {
                                Text(ByteFormatting.format(plan.totalReclaimableDiskBytes))
                                    .font(.system(size: 18, weight: .bold, design: .rounded))
                                    .foregroundStyle(PureMacTheme.logoBlue)
                                    .monospacedDigit()
                                Text(isVI
                                     ? "Phát hiện \(plan.selectedDiskItemCount) mục rác có thể dọn"
                                     : "\(plan.selectedDiskItemCount) safe junk items found")
                                    .font(.system(size: 11, weight: .semibold))
                                    .foregroundStyle(.secondary)
                                    .lineLimit(1)
                            } else if let report = appState.smartCareReport {
                                Text("+\(ByteFormatting.format(report.freedDiskBytes))")
                                    .font(.system(size: 18, weight: .bold, design: .rounded))
                                    .foregroundStyle(PureMacTheme.emerald)
                                    .monospacedDigit()
                                Text(isVI ? "Đã dọn sạch rác hệ thống & Dev" : "System & Dev junk cleaned")
                                    .font(.system(size: 11, weight: .semibold))
                                    .foregroundStyle(PureMacTheme.emerald)
                                    .lineLimit(1)
                            } else {
                                HStack(alignment: .firstTextBaseline, spacing: 4) {
                                    Text(ByteFormatting.format(disk.availableBytes))
                                        .font(.system(size: 16.5, weight: .bold, design: .rounded))
                                        .monospacedDigit()
                                    Text(isVI ? "trống" : "free")
                                        .font(.system(size: 11.5, weight: .medium, design: .rounded))
                                        .foregroundStyle(.secondary)
                                }
                                Text(isVI ? "Dọn rác hệ thống & thư mục Dev" : "System & Developer Junk Clean")
                                    .font(.system(size: 11, weight: .medium))
                                    .foregroundStyle(.secondary)
                                    .lineLimit(1)
                            }

                            // Storage capacity bar
                            GeometryReader { g in
                                ZStack(alignment: .leading) {
                                    Capsule().fill(Color.primary.opacity(0.065))
                                    Capsule()
                                        .fill(PureMacTheme.primaryGradient)
                                        .frame(width: max(6, g.size.width * min(1, max(0, disk.usedPercentage / 100.0))))
                                }
                            }
                            .frame(height: 5.5)

                            // Storage details + live Disk I/O
                            HStack(spacing: 6) {
                                Text(String(format: "%.0f%% %@", disk.usedPercentage, isVI ? "đã dùng" : "used"))
                                Text("·").opacity(0.4)
                                Text("R \(compactIO(disk.readBytesPerSec)) · W \(compactIO(disk.writeBytesPerSec))")
                            }
                            .font(.system(size: 10.5, weight: .medium))
                            .foregroundStyle(.secondary)
                            .lineLimit(1)
                            .monospacedDigit()
                        }
                        Spacer(minLength: 0)
                    }

                    // Dual Hero Action Row: Smart Scan / Clean Junk + Quick RAM Purge
                    HStack(spacing: 8) {
                        if let plan = appState.smartCarePlan, plan.totalReclaimableDiskBytes > 0, !appState.isSmartScanning {
                            Button {
                                Task { await appState.executeSmartCare() }
                            } label: {
                                HStack(spacing: 6) {
                                    if appState.isSmartCleaning {
                                        WhiteSpinnerView(size: 13.5)
                                    } else {
                                        SolarIconView(.broom, size: 14.5, color: .white)
                                    }
                                    Text(appState.isSmartCleaning
                                         ? (isVI ? "Đang dọn..." : "Cleaning...")
                                         : (isVI ? "Dọn \(ByteFormatting.format(plan.totalReclaimableDiskBytes))" : "Clean \(ByteFormatting.format(plan.totalReclaimableDiskBytes))"))
                                        .lineLimit(1)
                                }
                                .frame(maxWidth: .infinity)
                            }
                            .buttonStyle(PrimaryGlassButtonStyle(gradient: PureMacTheme.primaryGradient))
                            .focusEffectDisabled()
                            .disabled(appState.isSmartCleaning)
                        } else {
                            Button {
                                Task { await appState.runSmartScan() }
                            } label: {
                                HStack(spacing: 6) {
                                    if appState.isSmartScanning {
                                        WhiteSpinnerView(size: 13.5)
                                    } else {
                                        SolarIconView(.search, size: 14, color: .white)
                                    }
                                    Text(appState.isSmartScanning
                                         ? (isVI ? "Đang quét rác..." : "Scanning...")
                                         : (isVI ? "Quét rác ngay" : "Scan Junk"))
                                        .lineLimit(1)
                                }
                                .frame(maxWidth: .infinity)
                            }
                            .buttonStyle(PrimaryGlassButtonStyle(gradient: PureMacTheme.primaryGradient))
                            .focusEffectDisabled()
                            .disabled(appState.isSmartScanning || appState.isSmartCleaning)
                        }

                        Button {
                            Task { await appState.purgeRAMNow(includeIdleDaemons: true) }
                        } label: {
                            HStack(spacing: 5) {
                                if appState.isPurgingRAM {
                                    ProgressView()
                                        .controlSize(.mini)
                                        .scaleEffect(0.85)
                                } else {
                                    SolarIconView(.boltCircle, size: 13.5, color: PureMacTheme.logoBlue)
                                }
                                Text(isVI ? "Xả RAM" : "Free RAM")
                                    .lineLimit(1)
                            }
                        }
                        .buttonStyle(SecondaryGlassButtonStyle())
                        .focusEffectDisabled()
                        .disabled(appState.isPurgingRAM)
                    }

                    if let res = appState.lastPurgeResult, res.reclaimedBytes > 0 {
                        HStack(spacing: 6) {
                            SolarIconView(.checkCircle, size: 13, color: PureMacTheme.emerald)
                            Text("\(isVI ? "Đã xả RAM" : "RAM reclaimed"): \(ByteFormatting.formatMemory(UInt64(res.reclaimedBytes)))")
                                .font(.system(size: 11, weight: .semibold, design: .rounded))
                                .foregroundStyle(PureMacTheme.emerald)
                            Spacer()
                        }
                    }
                }
            }

            // 3. 2x2 Balanced Apple Bento Telemetry Grid (RAM, CPU, Network, Battery & Thermal)
            VStack(spacing: 9) {
                HStack(alignment: .top, spacing: 9) {
                    // RAM Card (4-segment Unified Memory bar + Swap)
                    clickableBentoTile(section: .ramBooster) {
                        VStack(alignment: .leading, spacing: 6) {
                            HStack(spacing: 6) {
                                IconMedallion(.boltCircle, color: pressureColor(mem.pressureLevel), size: 22)
                                Text("RAM")
                                    .font(.system(size: 11, weight: .semibold))
                                    .foregroundStyle(.secondary)
                                Spacer()
                                Text(String(format: "%.0f%%", mem.usedPercentage))
                                    .font(.system(size: 14, weight: .bold, design: .rounded))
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
                                .frame(height: 5.5)
                                .background(Color.primary.opacity(0.065), in: Capsule())
                                .frame(maxHeight: .infinity, alignment: .center)
                            }
                            .frame(height: 18)

                            Text("\(isVI ? "Trống" : "Free") \(ByteFormatting.formatMemory(mem.freeBytes)) · Swap \(ByteFormatting.formatMemory(mem.swapUsedBytes))")
                                .font(.system(size: 10, weight: .medium))
                                .foregroundStyle(.secondary)
                                .monospacedDigit()
                                .lineLimit(1)
                                .minimumScaleFactor(0.84)
                        }
                    }

                    // CPU Card with live Sparkline
                    clickableBentoTile(section: .monitor) {
                        VStack(alignment: .leading, spacing: 6) {
                            HStack(spacing: 6) {
                                IconMedallion(.cpuBolt, color: PureMacTheme.logoBlue, size: 22)
                                Text("CPU")
                                    .font(.system(size: 11, weight: .semibold))
                                    .foregroundStyle(.secondary)
                                Spacer()
                                Text(String(format: "%.0f%%", cpu.totalPercent))
                                    .font(.system(size: 14, weight: .bold, design: .rounded))
                                    .monospacedDigit()
                            }

                            MenuMiniSparkline(
                                values: appState.history.suffix(24).map(\.cpuPercent),
                                maxValue: 100,
                                color: PureMacTheme.logoBlue
                            )
                            .frame(height: 18)

                            Text(String(format: "User %.0f%% · Sys %.0f%%", cpu.userPercent, cpu.systemPercent))
                                .font(.system(size: 10, weight: .medium))
                                .foregroundStyle(.secondary)
                                .monospacedDigit()
                                .lineLimit(1)
                        }
                    }
                }
                .fixedSize(horizontal: false, vertical: true)

                HStack(alignment: .top, spacing: 9) {
                    // Network Card with live Sparkline
                    clickableBentoTile(section: .monitor) {
                        VStack(alignment: .leading, spacing: 6) {
                            HStack(spacing: 6) {
                                IconMedallion(.wifiRouter, color: PureMacTheme.logoAqua, size: 22)
                                Text(isVI ? "Mạng" : "Network")
                                    .font(.system(size: 11, weight: .semibold))
                                    .foregroundStyle(.secondary)
                                Spacer()
                                Text("↓ \(ByteFormatting.formatSpeed(net.downloadBytesPerSec))")
                                    .font(.system(size: 12.5, weight: .bold, design: .rounded))
                                    .monospacedDigit()
                                    .lineLimit(1)
                                    .minimumScaleFactor(0.8)
                            }

                            MenuMiniSparkline(
                                values: appState.history.suffix(24).map(\.netDownMBs),
                                maxValue: max(0.5, (appState.history.suffix(24).map(\.netDownMBs).max() ?? 0.5)),
                                color: PureMacTheme.logoAqua
                            )
                            .frame(height: 18)

                            Text("↑ \(ByteFormatting.formatSpeed(net.uploadBytesPerSec))")
                                .font(.system(size: 10, weight: .medium))
                                .foregroundStyle(.secondary)
                                .monospacedDigit()
                                .lineLimit(1)
                        }
                    }

                    // Battery & Thermal Card
                    clickableBentoTile(section: .monitor) {
                        let tColor = thermalColor(thermal.thermalState)
                        let tText = thermalLabel(thermal.thermalState, isVI: isVI)
                        VStack(alignment: .leading, spacing: 6) {
                            HStack(spacing: 6) {
                                IconMedallion(
                                    thermal.batteryPercent != nil ? .batteryCharge : .flame,
                                    color: tColor,
                                    size: 22
                                )
                                Text(thermal.batteryPercent != nil ? (isVI ? "Pin" : "Battery") : (isVI ? "Nhiệt độ" : "Thermal"))
                                    .font(.system(size: 11, weight: .semibold))
                                    .foregroundStyle(.secondary)
                                Spacer()
                                if let pct = thermal.batteryPercent {
                                    Text("\(pct)%")
                                        .font(.system(size: 14, weight: .bold, design: .rounded))
                                        .monospacedDigit()
                                } else {
                                    Text(tText)
                                        .font(.system(size: 12.5, weight: .bold, design: .rounded))
                                        .foregroundStyle(tColor)
                                }
                            }

                            if let pct = thermal.batteryPercent {
                                GeometryReader { g in
                                    ZStack(alignment: .leading) {
                                        Capsule().fill(Color.primary.opacity(0.065))
                                        Capsule()
                                            .fill(pct <= 20 ? PureMacTheme.coral : PureMacTheme.emerald)
                                            .frame(width: max(5, g.size.width * Double(pct) / 100.0))
                                    }
                                    .frame(height: 5.5)
                                    .frame(maxHeight: .infinity, alignment: .center)
                                }
                                .frame(height: 18)
                            } else {
                                HStack(spacing: 4) {
                                    Circle().fill(tColor).frame(width: 6, height: 6)
                                    Text("\(max(1, cpu.perCorePercents.count)) cores")
                                        .font(.system(size: 10.5, weight: .semibold, design: .rounded))
                                        .foregroundStyle(.secondary)
                                }
                                .frame(height: 18, alignment: .leading)
                            }

                            HStack(spacing: 5) {
                                Circle().fill(tColor).frame(width: 5.5, height: 5.5)
                                if let charging = thermal.isCharging, thermal.batteryPercent != nil {
                                    Text("\(tText) · \(charging ? (isVI ? "Đang sạc" : "Charging") : (isVI ? "Dùng pin" : "Battery"))")
                                } else {
                                    Text(tText)
                                }
                            }
                            .font(.system(size: 10, weight: .medium))
                            .foregroundStyle(.secondary)
                            .lineLimit(1)
                        }
                    }
                }
                .fixedSize(horizontal: false, vertical: true)
            }

            // 4. Top Memory Processes + 1-Click Sweep Dev Daemons
            GlassCard(padding: 12, cornerRadius: 16) {
                VStack(alignment: .leading, spacing: 8) {
                    HStack(spacing: 6) {
                        SolarIconView(.serverSquare, size: 13.5, color: PureMacTheme.logoBlue)
                        Text(isVI ? "Tiến trình nặng" : "Heavy Processes")
                            .font(.system(size: 11.5, weight: .semibold))
                        Spacer()

                        if idleDaemonsCount > 0 {
                            Button {
                                Task {
                                    isSweepingDaemons = true
                                    await appState.sweepHeadlessDaemons()
                                    isSweepingDaemons = false
                                }
                            } label: {
                                HStack(spacing: 4) {
                                    SolarIconView(.broom, size: 10.5, color: PureMacTheme.logoBlue)
                                    Text(isVI ? "Dọn \(idleDaemonsCount) Daemon" : "Sweep \(idleDaemonsCount)")
                                        .font(.system(size: 10, weight: .semibold))
                                }
                                .foregroundStyle(PureMacTheme.logoBlue)
                                .padding(.horizontal, 7)
                                .padding(.vertical, 3)
                                .background(PureMacTheme.logoBlue.opacity(0.11), in: Capsule())
                            }
                            .buttonStyle(.plain)
                            .focusEffectDisabled()
                            .disabled(isSweepingDaemons)
                        }

                        Button {
                            navigateTo(.ramBooster)
                        } label: {
                            HStack(spacing: 2) {
                                Text(isVI ? "Tất cả" : "All")
                                    .font(.system(size: 10.5, weight: .semibold))
                                SolarIconView(.chevronRight, size: 10, color: .secondary)
                            }
                            .foregroundStyle(.secondary)
                        }
                        .buttonStyle(.plain)
                        .focusEffectDisabled()
                    }

                    if topProcesses.isEmpty {
                        Text(isVI ? "Đang quét tiến trình..." : "Scanning processes...")
                            .font(.system(size: 11))
                            .foregroundStyle(.secondary)
                            .frame(maxWidth: .infinity, alignment: .center)
                            .padding(.vertical, 6)
                    } else {
                        VStack(spacing: 5) {
                            ForEach(topProcesses) { proc in
                                HStack(spacing: 8) {
                                    Text(proc.name)
                                        .font(.system(size: 11.5, weight: .medium))
                                        .lineLimit(1)
                                        .truncationMode(.tail)

                                    if proc.tier == .headlessDaemon {
                                        Text("Daemon")
                                            .font(.system(size: 9, weight: .semibold))
                                            .foregroundStyle(PureMacTheme.logoBlue)
                                            .padding(.horizontal, 5)
                                            .padding(.vertical, 1.5)
                                            .background(PureMacTheme.logoBlue.opacity(0.12), in: Capsule())
                                    }

                                    Spacer(minLength: 4)

                                    Text(ByteFormatting.formatMemory(proc.residentMemoryBytes))
                                        .font(.system(size: 11.5, weight: .semibold, design: .rounded))
                                        .foregroundStyle(.primary.opacity(0.85))
                                        .monospacedDigit()

                                    if !proc.isProtected {
                                        Button {
                                            Task {
                                                stoppingPID = proc.pid
                                                await appState.stopProcess(proc)
                                                stoppingPID = nil
                                            }
                                        } label: {
                                            SolarIconView(.closeCircle, size: 13.5, color: stoppingPID == proc.pid ? PureMacTheme.coral : .secondary)
                                        }
                                        .buttonStyle(.plain)
                                        .focusEffectDisabled()
                                        .help(isVI ? "Dừng tiến trình" : "Stop process")
                                    }
                                }
                                .padding(.horizontal, 8)
                                .padding(.vertical, 5)
                                .background(
                                    Color.primary.opacity(colorScheme == .dark ? 0.045 : 0.028),
                                    in: RoundedRectangle(cornerRadius: 9, style: .continuous)
                                )
                            }
                        }
                    }
                }
            }

            // 5. 4-Button Quick Tools Strip
            HStack(spacing: 7) {
                quickToolChip(icon: .broom, color: PureMacTheme.logoBlue, label: isVI ? "Dọn rác sâu" : "Deep Clean") {
                    navigateTo(.deepClean)
                }
                quickToolChip(icon: .pieChart, color: PureMacTheme.logoSky, label: isVI ? "Phân tích ổ" : "Disk Lens") {
                    navigateTo(.diskLens)
                }
                quickToolChip(icon: .boltCircle, color: PureMacTheme.logoAqua, label: isVI ? "Dọn RAM" : "RAM Boost") {
                    navigateTo(.ramBooster)
                }
                quickToolChip(icon: .boxMinimalistic, color: PureMacTheme.emerald, label: isVI ? "Gỡ app" : "Uninstaller") {
                    navigateTo(.uninstaller)
                }
            }

            // 6. Footer Row: Open App + Settings + Quit
            HStack(spacing: 8) {
                Button {
                    onDismiss?()
                    appState.presentMainWindow()
                } label: {
                    HStack(spacing: 6) {
                        SolarIconView(.widget5, size: 13, color: PureMacTheme.logoBlue)
                        Text(appState.l10n.t("menu.open_app"))
                    }
                    .frame(maxWidth: .infinity)
                }
                .buttonStyle(SecondaryGlassButtonStyle())
                .focusEffectDisabled()

                Button {
                    withAnimation(PureMacMotion.snappy) {
                        appState.desktopWidgetEnabled.toggle()
                    }
                } label: {
                    SolarIconView(.layers, size: 14, color: appState.desktopWidgetEnabled ? .white : .secondary)
                        .frame(width: 34, height: 34)
                        .background {
                            if appState.desktopWidgetEnabled {
                                Circle()
                                    .fill(PureMacTheme.primaryGradient)
                                    .shadow(color: PureMacTheme.logoBlue.opacity(0.28), radius: 5, y: 2)
                            } else {
                                Circle()
                                    .fill(PureMacTheme.cardSurface(for: colorScheme))
                                    .overlay(
                                        Circle()
                                            .strokeBorder(PureMacTheme.hairlineBorder(for: colorScheme, emphasized: true), lineWidth: 0.75)
                                    )
                                    .shadow(color: Color.black.opacity(colorScheme == .dark ? 0.18 : 0.04), radius: 3, y: 1)
                            }
                        }
                }
                .buttonStyle(.plain)
                .focusEffectDisabled()
                .help(appState.l10n.t("set.widget"))

                circleFooterButton(icon: .settings, helpText: appState.l10n.t("nav.settings")) {
                    navigateTo(.settings)
                }

                circleFooterButton(icon: .power, helpText: appState.l10n.t("menu.quit")) {
                    NSApp.terminate(nil)
                }
            }
        }
        .padding(15)
        .frame(width: 396)
        .overlay(alignment: .bottom) {
            if let toast = appState.currentToast {
                ToastBannerView(toast: toast, compact: true) {
                    appState.dismissToast()
                }
                .padding(.horizontal, 12)
                .padding(.bottom, 56)
                .transition(.move(edge: .bottom).combined(with: .opacity))
            }
        }
        .animation(PureMacMotion.snappy, value: appState.currentToast?.id)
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

    // MARK: - Subcomponents

    private func navigateTo(_ section: SidebarSection) {
        appState.selectedSection = section
        onDismiss?()
        appState.presentMainWindow()
    }

    private func clickableBentoTile<Content: View>(
        section: SidebarSection,
        @ViewBuilder content: @escaping () -> Content
    ) -> some View {
        Button {
            navigateTo(section)
        } label: {
            GlassCard(padding: 11, cornerRadius: 16, interactive: true) {
                content()
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .buttonStyle(.plain)
        .focusEffectDisabled()
    }

    private func quickToolChip(
        icon: SolarIconName,
        color: Color,
        label: String,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            VStack(spacing: 4) {
                SolarIconView(icon, size: 15, color: color)
                Text(label)
                    .font(.system(size: 10.5, weight: .semibold))
                    .foregroundStyle(.primary.opacity(0.86))
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 8)
            .background {
                RoundedRectangle(cornerRadius: 13, style: .continuous)
                    .fill(PureMacTheme.cardSurface(for: colorScheme))
                    .overlay(
                        RoundedRectangle(cornerRadius: 13, style: .continuous)
                            .strokeBorder(PureMacTheme.hairlineBorder(for: colorScheme), lineWidth: 0.65)
                    )
                    .shadow(color: Color.black.opacity(colorScheme == .dark ? 0.16 : 0.035), radius: 4, y: 1.5)
            }
        }
        .buttonStyle(.plain)
        .focusEffectDisabled()
    }

    private func circleFooterButton(
        icon: SolarIconName,
        helpText: String,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            SolarIconView(icon, size: 14, color: .secondary)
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
        .help(helpText)
    }

    private func compactIO(_ bytesPerSec: Double) -> String {
        if bytesPerSec >= 1_048_576 {
            return String(format: "%.1fM", bytesPerSec / 1_048_576)
        } else if bytesPerSec >= 1024 {
            return String(format: "%.0fK", bytesPerSec / 1024)
        } else {
            return "0K"
        }
    }

    private func pressureColor(_ level: MemoryPressureLevel) -> Color {
        switch level {
        case .normal: return PureMacTheme.emerald
        case .warning: return PureMacTheme.amber
        case .critical: return PureMacTheme.coral
        }
    }

    private func thermalLabel(_ state: ProcessInfo.ThermalState, isVI: Bool) -> String {
        switch state {
        case .nominal: return isVI ? "Mát mẻ" : "Cool"
        case .fair: return isVI ? "Ấm nhẹ" : "Warm"
        case .serious: return isVI ? "Nóng" : "Hot"
        case .critical: return isVI ? "Quá nhiệt" : "Critical"
        @unknown default: return isVI ? "Ổn định" : "Normal"
        }
    }

    private func thermalColor(_ state: ProcessInfo.ThermalState) -> Color {
        switch state {
        case .nominal: return PureMacTheme.emerald
        case .fair: return PureMacTheme.amber
        case .serious, .critical: return PureMacTheme.coral
        @unknown default: return PureMacTheme.emerald
        }
    }
}

/// Lightweight smooth mini area sparkline for Menu Bar Bento telemetry tiles.
private struct MenuMiniSparkline: View {
    let values: [Double]
    let maxValue: Double
    let color: Color

    var body: some View {
        GeometryReader { geo in
            let w = geo.size.width
            let h = geo.size.height
            let samples = values.count >= 2 ? values : [0, values.first ?? 0]
            let ceiling = max(0.01, maxValue)
            let pts: [CGPoint] = samples.enumerated().map { idx, val in
                let x = w * CGFloat(idx) / CGFloat(max(1, samples.count - 1))
                let norm = min(1.0, max(0.04, val / ceiling))
                let y = h * (1.0 - CGFloat(norm))
                return CGPoint(x: x, y: y)
            }

            let linePath = Path { p in
                guard let first = pts.first else { return }
                p.move(to: first)
                for i in 1..<pts.count {
                    let prev = pts[i - 1]
                    let curr = pts[i]
                    let mid = CGPoint(x: (prev.x + curr.x) * 0.5, y: (prev.y + curr.y) * 0.5)
                    p.addQuadCurve(to: mid, control: prev)
                }
                if let last = pts.last {
                    p.addLine(to: last)
                }
            }

            let fillPath = Path { p in
                p.addPath(linePath)
                if let last = pts.last, let first = pts.first {
                    p.addLine(to: CGPoint(x: last.x, y: h))
                    p.addLine(to: CGPoint(x: first.x, y: h))
                    p.closeSubpath()
                }
            }

            ZStack {
                fillPath
                    .fill(
                        LinearGradient(
                            colors: [color.opacity(0.24), color.opacity(0.0)],
                            startPoint: .top,
                            endPoint: .bottom
                        )
                    )
                linePath
                    .stroke(color, style: StrokeStyle(lineWidth: 1.5, lineCap: .round, lineJoin: .round))
            }
        }
    }
}
