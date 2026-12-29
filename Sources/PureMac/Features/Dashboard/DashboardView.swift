import PureMacCore
import SwiftUI

public struct DashboardView: View {
    @Bindable var appState: AppState
    @State private var showingReviewSheet = false
    @Environment(\.colorScheme) private var colorScheme

    public init(appState: AppState) {
        self.appState = appState
    }

    public var body: some View {
        ScrollView {
            VStack(spacing: 20) {
                // Iconic CleanMyMac / Apple Liquid Glass Centered Hero Stage (clean rhythm, zero empty sky!)
                centeredHeroStage(orbSize: 192)

                // 3 Rich Apple Bento Telemetry Cards (balanced proportions, live bars)
                threeMetricCards

                if let report = appState.smartCareReport {
                    completionSummaryCard(report)
                        .transition(.opacity.combined(with: .offset(y: 6)))
                }

                // Unified Bottom Quick-Access Bento Dock (anchors visual weight cleanly)
                quickAccessBentoStrip

                if !appState.hasFullDiskAccess {
                    fdaFooterNotice
                }
            }
            .frame(maxWidth: 1160)
            .padding(.horizontal, 28)
            .padding(.top, 14)
            .padding(.bottom, 22)
            .frame(maxWidth: .infinity)
        }
        .sheet(isPresented: $showingReviewSheet) {
            smartCareReviewSheet
        }
    }

    private func centeredHeroStage(orbSize: CGFloat) -> some View {
        let diskPct = appState.snapshot.disk.usedPercentage / 100.0
        let stageMode: Cleaning3DMode = {
            if appState.isSmartCleaning || appState.isPurgingRAM { return .cleaning }
            if appState.isSmartScanning { return .scanning }
            if appState.smartCareReport != nil { return .completed }
            if appState.smartCarePlan != nil { return .ready }
            return .idle
        }()

        return VStack(spacing: 16) {
            // Pure sculptural 3D Liquid Crystal Sphere (uninterrupted 3D glass — zero ugly icons inside!)
            Cleaning3DAnimationView(
                mode: stageMode,
                progress: diskPct,
                size: orbSize
            )

            // State-aware Apple Typography Hierarchy
            VStack(spacing: 8) {
                if let plan = appState.smartCarePlan, !appState.isSmartScanning, !appState.isSmartCleaning, appState.smartCareReport == nil {
                    // Ready state: Crisp big gradient hero metric + RAM pill
                    HStack(alignment: .firstTextBaseline, spacing: 10) {
                        Text(ByteFormatting.format(plan.totalReclaimableDiskBytes))
                            .font(.system(size: 38, weight: .bold, design: .rounded))
                            .foregroundStyle(PureMacTheme.primaryGradient)
                            .monospacedDigit()
                            .contentTransition(.numericText())

                        HStack(spacing: 5) {
                            SolarIconView(.boltCircle, size: 13, color: PureMacTheme.logoSky)
                            Text("+ \(ByteFormatting.formatMemory(plan.estimatedReclaimableRAMBytes)) RAM")
                                .font(.system(size: 13, weight: .semibold, design: .rounded))
                                .foregroundStyle(PureMacTheme.logoBlue)
                                .monospacedDigit()
                        }
                        .padding(.horizontal, 11)
                        .padding(.vertical, 5)
                        .background(
                            Capsule()
                                .fill(PureMacTheme.logoBlue.opacity(colorScheme == .dark ? 0.18 : 0.09))
                                .overlay(
                                    Capsule()
                                        .strokeBorder(PureMacTheme.logoBlue.opacity(0.22), lineWidth: 0.7)
                                )
                        )
                        .alignmentGuide(.firstTextBaseline) { d in d[VerticalAlignment.center] + 6 }
                    }

                    Text(
                        appState.l10n.language == .vietnamese
                            ? "\(plan.selectedDiskItemCount) mục rác an toàn & \(plan.idleDaemons.count) Dev Daemons sẵn sàng dọn trong 1 lần xác thực Touch ID."
                            : "\(plan.selectedDiskItemCount) safe junk items & \(plan.idleDaemons.count) Dev Daemons ready to clean with one Touch ID prompt."
                    )
                    .font(.system(size: 13.5))
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
                    .frame(maxWidth: 540)
                } else {
                    Text(heroHeadline)
                        .font(.system(size: 27, weight: .bold, design: .rounded))
                        .multilineTextAlignment(.center)

                    if appState.isSmartScanning {
                        HStack(spacing: 8) {
                            scanStepChip(appState.l10n.language == .vietnamese ? "Rác hệ thống" : "System Cache", icon: .broom, tint: PureMacTheme.logoBlue)
                            scanStepChip("Dev & Build", icon: .codeSquare, tint: PureMacTheme.logoSky)
                            scanStepChip("RAM & Daemons", icon: .boltCircle, tint: PureMacTheme.logoAqua)
                        }
                        .padding(.top, 2)
                    } else {
                        Text(heroDescription)
                            .font(.system(size: 13.5))
                            .foregroundStyle(.secondary)
                            .multilineTextAlignment(.center)
                            .frame(maxWidth: 520)
                    }
                }
            }

            // Centered Capsule Action Pills
            HStack(spacing: 12) {
                if appState.smartCarePlan != nil && !appState.isSmartScanning {
                    Button {
                        Task { await appState.executeSmartCare() }
                    } label: {
                        HStack(spacing: 8) {
                            if appState.isSmartCleaning {
                                WhiteSpinnerView(size: 15)
                            } else {
                                SolarIconView(.broom, size: 16, color: .white)
                            }
                            Text(appState.isSmartCleaning ? appState.l10n.t("dash.cleaning") : appState.l10n.t("dash.clean_all"))
                        }
                    }
                    .buttonStyle(PrimaryGlassButtonStyle())
                    .focusEffectDisabled()
                    .disabled(appState.isSmartCleaning)

                    Button {
                        showingReviewSheet = true
                    } label: {
                        HStack(spacing: 6) {
                            SolarIconView(.tuning, size: 15, color: .primary)
                            Text(appState.l10n.t("dash.review_details"))
                        }
                    }
                    .buttonStyle(SecondaryGlassButtonStyle())
                    .focusEffectDisabled()

                    Button {
                        Task { await appState.runSmartScan() }
                    } label: {
                        SolarIconView(.refresh, size: 15, color: .secondary)
                    }
                    .buttonStyle(SecondaryGlassButtonStyle())
                    .focusEffectDisabled()
                    .disabled(appState.isSmartScanning || appState.isSmartCleaning)
                    .help(appState.l10n.t("common.refresh"))
                } else {
                    Button {
                        Task { await appState.runSmartScan() }
                    } label: {
                        HStack(spacing: 8) {
                            if appState.isSmartScanning {
                                WhiteSpinnerView(size: 15)
                            } else {
                                SolarIconView(.search, size: 15, color: .white)
                            }
                            Text(appState.isSmartScanning ? appState.l10n.t("dash.scanning") : appState.l10n.t("dash.scan"))
                        }
                    }
                    .buttonStyle(PrimaryGlassButtonStyle())
                    .focusEffectDisabled()
                    .disabled(appState.isSmartScanning || appState.isPurgingRAM)

                    Button {
                        Task { await appState.purgeRAMNow(includeIdleDaemons: true) }
                    } label: {
                        HStack(spacing: 6) {
                            if appState.isPurgingRAM {
                                ProgressView().controlSize(.small)
                            } else {
                                SolarIconView(.boltCircle, size: 15, color: PureMacTheme.logoBlue)
                            }
                            Text(appState.isPurgingRAM ? appState.l10n.t("ram.purging") : appState.l10n.t("ram.purge_now"))
                        }
                    }
                    .buttonStyle(SecondaryGlassButtonStyle())
                    .focusEffectDisabled()
                    .disabled(appState.isPurgingRAM || appState.isSmartScanning)
                }
            }
            .padding(.top, 2)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 4)
    }

    private func scanStepChip(_ title: String, icon: SolarIconName, tint: Color) -> some View {
        HStack(spacing: 5) {
            SolarIconView(icon, size: 13, color: tint)
            Text(title)
                .font(.system(size: 12, weight: .medium))
                .foregroundStyle(.secondary)
        }
        .padding(.horizontal, 11)
        .padding(.vertical, 5)
        .background(
            Capsule()
                .fill(PureMacTheme.cardSurface(for: colorScheme))
                .overlay(
                    Capsule()
                        .strokeBorder(PureMacTheme.hairlineBorder(for: colorScheme), lineWidth: 0.65)
                )
        )
    }

    private var threeMetricCards: some View {
        let mem = appState.snapshot.memory
        let disk = appState.snapshot.disk
        let diskUsedPct = min(1.0, max(0.0, disk.usedPercentage / 100.0))
        let memTotal = max(1.0, Double(mem.totalBytes))
        let cpuPct = min(1.0, max(0.0, appState.snapshot.cpu.totalPercent / 100.0))

        return LazyVGrid(
            columns: [GridItem(.flexible(), spacing: 16), GridItem(.flexible(), spacing: 16), GridItem(.flexible(), spacing: 16)],
            spacing: 16
        ) {
            // Card 1: Disk Junk & Capacity (Logo Blue)
            Button {
                withAnimation(PureMacMotion.snappy) { appState.selectedSection = .deepClean }
            } label: {
                GlassCard(padding: 18, interactive: true) {
                    VStack(alignment: .leading, spacing: 12) {
                        HStack {
                            IconMedallion(.broom, color: PureMacTheme.logoBlue, size: 36)
                            Text(appState.l10n.t("dash.card.disk"))
                                .font(.system(size: 13, weight: .semibold, design: .rounded))
                                .foregroundStyle(.secondary)
                            Spacer()
                            SolarIconView(.chevronRight, size: 13, color: .secondary)
                        }

                        if let plan = appState.smartCarePlan {
                            AnimatedBytesText(bytes: plan.totalReclaimableDiskBytes, font: .system(size: 24, weight: .bold, design: .rounded))
                                .foregroundStyle(PureMacTheme.logoBlue)
                        } else {
                            AnimatedBytesText(bytes: disk.availableBytes, font: .system(size: 24, weight: .bold, design: .rounded))
                        }

                        GeometryReader { g in
                            ZStack(alignment: .leading) {
                                Capsule().fill(Color.primary.opacity(0.065))
                                Capsule()
                                    .fill(PureMacTheme.primaryGradient)
                                    .frame(width: max(6, g.size.width * diskUsedPct))
                            }
                        }
                        .frame(height: 6)

                        if let plan = appState.smartCarePlan {
                            Text("\(plan.selectedDiskItemCount) " + (appState.l10n.language == .vietnamese ? "mục an toàn sẵn sàng dọn" : "safe items ready"))
                                .font(.system(size: 11.5, weight: .medium))
                                .foregroundStyle(.secondary)
                                .lineLimit(1)
                        } else {
                            Text((appState.l10n.language == .vietnamese ? "Trống trên " : "Free of ") + ByteFormatting.format(disk.totalBytes))
                                .font(.system(size: 11.5, weight: .medium))
                                .foregroundStyle(.secondary)
                                .lineLimit(1)
                        }
                    }
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
                }
            }
            .buttonStyle(.plain)
            .focusEffectDisabled()

            // Card 2: RAM & Daemons (Logo Sky)
            Button {
                withAnimation(PureMacMotion.snappy) { appState.selectedSection = .ramBooster }
            } label: {
                GlassCard(padding: 18, interactive: true) {
                    VStack(alignment: .leading, spacing: 12) {
                        HStack {
                            IconMedallion(.boltCircle, color: PureMacTheme.logoSky, size: 36)
                            Text(appState.l10n.t("dash.card.ram"))
                                .font(.system(size: 13, weight: .semibold, design: .rounded))
                                .foregroundStyle(.secondary)
                                .lineLimit(1)
                            Spacer()
                            PillBadge(pressureTitle(mem.pressureLevel), color: pressureColor(mem.pressureLevel))
                        }

                        Text(ByteFormatting.formatMemory(mem.usedBytes) + " / " + ByteFormatting.formatMemory(mem.totalBytes))
                            .font(.system(size: 22, weight: .bold, design: .rounded))
                            .monospacedDigit()
                            .lineLimit(1)
                            .minimumScaleFactor(0.82)

                        GeometryReader { g in
                            HStack(spacing: 1.5) {
                                Capsule().fill(PureMacTheme.logoBlue).frame(width: max(4, g.size.width * Double(mem.activeBytes) / memTotal))
                                Capsule().fill(PureMacTheme.amber).frame(width: max(4, g.size.width * Double(mem.wiredBytes) / memTotal))
                                Capsule().fill(PureMacTheme.violet).frame(width: max(4, g.size.width * Double(mem.compressedBytes) / memTotal))
                                Capsule().fill(PureMacTheme.logoAqua).frame(width: max(4, g.size.width * Double(mem.cachedBytes) / memTotal))
                                Spacer(minLength: 0)
                            }
                            .frame(height: 6)
                            .background(Color.primary.opacity(0.065), in: Capsule())
                        }
                        .frame(height: 6)

                        Text((appState.l10n.language == .vietnamese ? "Cache có thể xả: " : "Purgeable cache: ") + ByteFormatting.formatMemory(mem.cachedBytes))
                            .font(.system(size: 11.5, weight: .medium))
                            .foregroundStyle(.secondary)
                            .lineLimit(1)
                    }
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
                }
            }
            .buttonStyle(.plain)
            .focusEffectDisabled()

            // Card 3: Speed & Maintenance (Logo Aqua)
            Button {
                withAnimation(PureMacMotion.snappy) { appState.selectedSection = .monitor }
            } label: {
                GlassCard(padding: 18, interactive: true) {
                    VStack(alignment: .leading, spacing: 12) {
                        HStack {
                            IconMedallion(.cpuBolt, color: PureMacTheme.logoAqua, size: 36)
                            Text(appState.l10n.t("dash.card.speed"))
                                .font(.system(size: 13, weight: .semibold, design: .rounded))
                                .foregroundStyle(.secondary)
                            Spacer()
                            SolarIconView(.chevronRight, size: 13, color: .secondary)
                        }

                        Text(String(format: "CPU %.1f%%", appState.snapshot.cpu.totalPercent))
                            .font(.system(size: 24, weight: .bold, design: .rounded))
                            .monospacedDigit()
                            .lineLimit(1)

                        GeometryReader { g in
                            ZStack(alignment: .leading) {
                                Capsule().fill(Color.primary.opacity(0.065))
                                Capsule()
                                    .fill(LinearGradient(colors: [PureMacTheme.logoAqua, PureMacTheme.emerald], startPoint: .leading, endPoint: .trailing))
                                    .frame(width: max(6, g.size.width * cpuPct))
                            }
                        }
                        .frame(height: 6)

                        if let plan = appState.smartCarePlan {
                            Text("\(plan.selectedMaintenanceCount) " + (appState.l10n.language == .vietnamese ? "tác vụ tối ưu + " : "tasks + ") + "\(plan.idleDaemons.count) daemons")
                                .font(.system(size: 11.5, weight: .medium))
                                .foregroundStyle(.secondary)
                                .lineLimit(1)
                        } else {
                            Text("Swap: " + ByteFormatting.formatMemory(mem.swapUsedBytes) + " • \(appState.snapshot.cpu.perCorePercents.count) cores")
                                .font(.system(size: 11.5, weight: .medium))
                                .foregroundStyle(.secondary)
                                .lineLimit(1)
                        }
                    }
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
                }
            }
            .buttonStyle(.plain)
            .focusEffectDisabled()
        }
    }

    private var quickAccessBentoStrip: some View {
        let isVI = appState.l10n.language == .vietnamese
        return GlassCard(padding: 12) {
            HStack(spacing: 0) {
                quickAccessCell(
                    icon: .codeSquare,
                    color: PureMacTheme.logoBlue,
                    title: isVI ? "Dọn rác Dev & Build" : "Dev & Build Clean",
                    subtitle: "Gradle · RN · Xcode"
                ) {
                    withAnimation(PureMacMotion.snappy) { appState.selectedSection = .deepClean }
                }

                Divider().frame(height: 30).opacity(0.4)

                quickAccessCell(
                    icon: .boltCircle,
                    color: PureMacTheme.logoSky,
                    title: isVI ? "Săn Dev Daemons" : "Daemon Hunter",
                    subtitle: isVI ? "Tắt tiến trình nền" : "Stop idle daemons"
                ) {
                    withAnimation(PureMacMotion.snappy) { appState.selectedSection = .ramBooster }
                }

                Divider().frame(height: 30).opacity(0.4)

                quickAccessCell(
                    icon: .pieChart,
                    color: PureMacTheme.logoAqua,
                    title: isVI ? "Bản đồ ổ đĩa" : "Disk Lens",
                    subtitle: isVI ? "Sunburst & tệp lớn" : "Sunburst & large files"
                ) {
                    withAnimation(PureMacMotion.snappy) { appState.selectedSection = .diskLens }
                }

                Divider().frame(height: 30).opacity(0.4)

                quickAccessCell(
                    icon: .boxMinimalistic,
                    color: PureMacTheme.emerald,
                    title: isVI ? "Gỡ ứng dụng sạch" : "App Uninstaller",
                    subtitle: isVI ? "Xóa sạch file dư" : "Remove leftovers"
                ) {
                    withAnimation(PureMacMotion.snappy) { appState.selectedSection = .uninstaller }
                }
            }
        }
    }

    private func quickAccessCell(
        icon: SolarIconName,
        color: Color,
        title: String,
        subtitle: String,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            HStack(spacing: 11) {
                IconMedallion(icon, color: color, size: 34)
                VStack(alignment: .leading, spacing: 2) {
                    Text(title)
                        .font(.system(size: 12.5, weight: .semibold, design: .rounded))
                        .foregroundStyle(.primary)
                        .lineLimit(1)
                    Text(subtitle)
                        .font(.system(size: 11))
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }
                Spacer(minLength: 0)
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 6)
            .hoverRow(cornerRadius: 12)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .focusEffectDisabled()
        .frame(maxWidth: .infinity)
    }

    private var fdaFooterNotice: some View {
        Button {
            withAnimation(PureMacMotion.snappy) {
                appState.selectedSection = .settings
            }
        } label: {
            HStack(spacing: 8) {
                SolarIconView(.shieldCheck, size: 14, color: PureMacTheme.amber)
                Text(
                    appState.l10n.language == .vietnamese
                        ? "Chưa cấp Full Disk Access — Cấp quyền trong Cài đặt để quét sâu hơn"
                        : "Full Disk Access not granted — Enable in Settings for deeper system scans"
                )
                .font(.system(size: 12, weight: .medium))
                .foregroundStyle(.secondary)
                SolarIconView(.chevronRight, size: 12, color: .secondary)
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 7)
            .background(
                Capsule()
                    .fill(PureMacTheme.amber.opacity(colorScheme == .dark ? 0.14 : 0.08))
                    .overlay(
                        Capsule()
                            .strokeBorder(PureMacTheme.amber.opacity(0.24), lineWidth: 0.65)
                    )
            )
        }
        .buttonStyle(.plain)
        .focusEffectDisabled()
    }

    private func completionSummaryCard(_ report: SmartCareReport) -> some View {
        let hasFailures = !report.failedItems.isEmpty
        return GlassCard {
            HStack(spacing: 18) {
                IconMedallion(hasFailures ? .dangerTriangle : .checkCircle, color: hasFailures ? PureMacTheme.amber : PureMacTheme.emerald, size: 44)
                VStack(alignment: .leading, spacing: 4) {
                    Text(hasFailures
                         ? (appState.l10n.language == .vietnamese ? "Hoàn tất kèm \(report.failedItems.count) mục bỏ qua/lỗi" : "Completed with \(report.failedItems.count) failed items")
                         : appState.l10n.t("dash.done_title"))
                        .font(.system(size: 15.5, weight: .bold, design: .rounded))
                    HStack(spacing: 20) {
                        Label("\(appState.l10n.t("dash.freed_disk")): \(ByteFormatting.format(report.freedDiskBytes))", systemImage: "internaldrive")
                        Label("\(appState.l10n.t("dash.freed_ram")): \(ByteFormatting.formatMemory(UInt64(max(0, report.reclaimedRAMBytes))))", systemImage: "memorychip")
                        Label("\(appState.l10n.t("dash.stopped_daemons")): \(report.daemonsStopped)", systemImage: "bolt.slash")
                    }
                    .font(.system(size: 12.5, weight: .medium))
                    .foregroundStyle(.secondary)
                }
                Spacer()
            }
        }
    }

    private var smartCareReviewSheet: some View {
        VStack(spacing: 0) {
            HStack {
                SolarIconView(.shieldCheck, size: 22, color: PureMacTheme.logoBlue)
                Text(appState.l10n.t("dash.review_details"))
                    .font(.system(size: 17, weight: .bold, design: .rounded))
                Spacer()
                Button(appState.l10n.t("common.confirm")) {
                    showingReviewSheet = false
                }
                .buttonStyle(PrimaryGlassButtonStyle())
                .focusEffectDisabled()
            }
            .padding(18)

            Divider()

            if let plan = appState.smartCarePlan {
                List {
                    Section(appState.l10n.t("dash.card.disk")) {
                        let items = plan.diskCategories.flatMap(\.items).filter(\.isSelected)
                        if items.isEmpty {
                            Text(appState.l10n.t("common.empty")).foregroundStyle(.secondary)
                        } else {
                            ForEach(items) { item in
                                HStack {
                                    VStack(alignment: .leading, spacing: 2) {
                                        Text(item.title).font(.system(size: 13, weight: .medium))
                                        Text(item.path.path).font(.system(size: 11)).foregroundStyle(.secondary).lineLimit(1)
                                    }
                                    Spacer()
                                    Text(ByteFormatting.format(item.sizeBytes))
                                        .font(.system(size: 12.5, weight: .semibold, design: .rounded))
                                        .monospacedDigit()
                                }
                            }
                        }
                    }

                    Section(appState.l10n.t("dash.card.ram")) {
                        Toggle(
                            appState.l10n.t("ram.purge_now") + " (" + ByteFormatting.formatMemory(plan.memory.cachedBytes) + ")",
                            isOn: Binding(
                                get: { appState.smartCarePlan?.includeRAMPurge ?? true },
                                set: { appState.smartCarePlan?.includeRAMPurge = $0 }
                            )
                        )
                        ForEach(plan.idleDaemons) { daemon in
                            HStack {
                                Text("\(daemon.name) (PID \(String(daemon.pid)))")
                                Spacer()
                                Text(ByteFormatting.formatMemory(daemon.residentMemoryBytes)).monospacedDigit().foregroundStyle(.secondary)
                            }
                        }
                    }

                    Section(appState.l10n.t("dash.card.speed")) {
                        ForEach(plan.maintenanceTasks.filter(\.isSelected)) { task in
                            HStack {
                                Text(task.title(for: appState.l10n.language))
                                Spacer()
                                if task.requiresAdmin {
                                    PillBadge(appState.l10n.t("clean.admin_required"), color: PureMacTheme.amber)
                                }
                            }
                        }
                    }
                }
            }
        }
        .frame(width: 640, height: 500)
    }

    private var heroHeadline: String {
        if appState.isSmartCleaning {
            return appState.l10n.t("dash.cleaning")
        }
        if appState.isPurgingRAM {
            return appState.l10n.t("ram.purging")
        }
        if appState.isSmartScanning {
            return appState.l10n.t("dash.scanning")
        }
        if appState.smartCareReport != nil {
            return appState.l10n.t("dash.done_title")
        }
        return appState.l10n.t("dash.title")
    }

    private var heroDescription: String {
        if appState.isSmartCleaning || appState.isPurgingRAM {
            return appState.l10n.language == .vietnamese
                ? "Đang dọn sạch rác an toàn, xả bộ nhớ đệm RAM thật và giải phóng tiến trình nền..."
                : "Safely removing junk caches, purging real RAM file cache, and sweeping idle daemons..."
        }
        return appState.l10n.language == .vietnamese
            ? "Quét sâu rác hệ thống, thư mục build Developer, xả bộ nhớ đệm RAM thật và tối ưu tốc độ Mac chỉ trong một chạm."
            : "Deep-clean system & developer build junk, purge real RAM file cache, and optimize macOS performance in one click."
    }

    private func pressureTitle(_ level: MemoryPressureLevel) -> String {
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
