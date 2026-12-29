import PureMacCore
import SwiftUI

public struct DashboardView: View {
    @Bindable var appState: AppState
    @State private var showingReviewSheet = false

    public init(appState: AppState) {
        self.appState = appState
    }

    public var body: some View {
        ScrollView {
            VStack(spacing: 24) {
                // Optional subtle Full Disk Access pill tucked neatly top-right if missing
                if !appState.hasFullDiskAccess {
                    HStack {
                        Spacer()
                        Button {
                            withAnimation(PureMacMotion.snappy) {
                                appState.selectedSection = .settings
                            }
                        } label: {
                            PillBadge(
                                appState.l10n.language == .vietnamese ? "Chưa cấp Full Disk Access" : "Full Disk Access Missing",
                                color: PureMacTheme.amber,
                                icon: .shieldCheck
                            )
                        }
                        .buttonStyle(.plain)
                        .focusEffectDisabled()
                    }
                }

                // Iconic CleanMyMac / Mole-style Centered 3D Liquid Glass Hero Stage
                centeredHeroStage

                // 3 Balanced Metric Cards aligned symmetrically below the Hero Stage
                threeMetricCards

                if let report = appState.smartCareReport {
                    completionSummaryCard(report)
                        .transition(.opacity.combined(with: .offset(y: 6)))
                }
            }
            .frame(maxWidth: 940)
            .frame(maxWidth: .infinity)
            .padding(.horizontal, 28)
            .padding(.top, appState.hasFullDiskAccess ? 20 : 10)
            .padding(.bottom, 32)
        }
        .sheet(isPresented: $showingReviewSheet) {
            smartCareReviewSheet
        }
    }

    private var centeredHeroStage: some View {
        let diskPct = appState.snapshot.disk.usedPercentage / 100.0
        let stageMode: Cleaning3DMode = {
            if appState.isSmartCleaning || appState.isPurgingRAM { return .cleaning }
            if appState.isSmartScanning { return .scanning }
            if appState.smartCareReport != nil { return .completed }
            return .idle
        }()

        let centerVal: String? = {
            if stageMode != .idle { return nil }
            if let plan = appState.smartCarePlan {
                return ByteFormatting.format(plan.totalReclaimableDiskBytes)
            }
            return String(format: "%.0f%%", appState.snapshot.disk.usedPercentage)
        }()

        let centerCap: String? = {
            if stageMode != .idle { return nil }
            if appState.smartCarePlan != nil {
                return appState.l10n.language == .vietnamese ? "Có thể dọn" : "Reclaimable"
            }
            return appState.l10n.language == .vietnamese ? "Ổ đĩa dùng" : "Disk Used"
        }()

        return VStack(spacing: 14) {
            Cleaning3DAnimationView(
                mode: stageMode,
                progress: diskPct,
                size: 206,
                centerValue: centerVal,
                centerCaption: centerCap
            )

            VStack(spacing: 6) {
                Text(heroHeadline)
                    .font(.system(size: 25, weight: .bold, design: .rounded))
                    .multilineTextAlignment(.center)
                Text(heroDescription)
                    .font(.system(size: 13.5))
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
                    .frame(maxWidth: 560)
            }

            // Centered Capsule Action Pills
            HStack(spacing: 12) {
                if appState.smartCarePlan != nil {
                    Button {
                        Task { await appState.executeSmartCare() }
                    } label: {
                        HStack(spacing: 8) {
                            if appState.isSmartCleaning {
                                WhiteSpinnerView(size: 15)
                            } else {
                                SolarIconView(.rocket, size: 16, color: .white)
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
                } else {
                    Button {
                        Task { await appState.runSmartScan() }
                    } label: {
                        HStack(spacing: 8) {
                            if appState.isSmartScanning {
                                WhiteSpinnerView(size: 15)
                            } else {
                                SolarIconView(.starsMinimalistic, size: 16, color: .white)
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
            .padding(.top, 4)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 6)
    }

    private var threeMetricCards: some View {
        let mem = appState.snapshot.memory
        let disk = appState.snapshot.disk
        return LazyVGrid(
            columns: [GridItem(.flexible(), spacing: 16), GridItem(.flexible(), spacing: 16), GridItem(.flexible(), spacing: 16)],
            spacing: 16
        ) {
            // Card 1: Disk Junk (Logo Blue)
            Button {
                withAnimation(PureMacMotion.snappy) { appState.selectedSection = .deepClean }
            } label: {
                GlassCard(interactive: true) {
                    VStack(alignment: .leading, spacing: 14) {
                        HStack {
                            IconMedallion(.broom, color: PureMacTheme.logoBlue, size: 40)
                            Spacer()
                            SolarIconView(.chevronRight, size: 15, color: .secondary)
                        }
                        VStack(alignment: .leading, spacing: 4) {
                            Text(appState.l10n.t("dash.card.disk"))
                                .font(.system(size: 13, weight: .semibold))
                                .foregroundStyle(.secondary)
                            if let plan = appState.smartCarePlan {
                                AnimatedBytesText(bytes: plan.totalReclaimableDiskBytes, font: .system(size: 24, weight: .bold, design: .rounded))
                                    .foregroundStyle(PureMacTheme.logoBlue)
                                Text("\(plan.selectedDiskItemCount) " + (appState.l10n.language == .vietnamese ? "mục an toàn sẵn sàng dọn" : "safe items ready"))
                                    .font(.system(size: 12))
                                    .foregroundStyle(.secondary)
                            } else {
                                AnimatedBytesText(bytes: disk.availableBytes, font: .system(size: 24, weight: .bold, design: .rounded))
                                Text((appState.l10n.language == .vietnamese ? "Trống / " : "Free / ") + ByteFormatting.format(disk.totalBytes))
                                    .font(.system(size: 12))
                                    .foregroundStyle(.secondary)
                            }
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
            }
            .buttonStyle(.plain)
            .focusEffectDisabled()

            // Card 2: RAM & Daemons (Logo Sky)
            Button {
                withAnimation(PureMacMotion.snappy) { appState.selectedSection = .ramBooster }
            } label: {
                GlassCard(interactive: true) {
                    VStack(alignment: .leading, spacing: 14) {
                        HStack {
                            IconMedallion(.boltCircle, color: PureMacTheme.logoSky, size: 40)
                            Spacer()
                            PillBadge(pressureTitle(mem.pressureLevel), color: pressureColor(mem.pressureLevel))
                        }
                        VStack(alignment: .leading, spacing: 4) {
                            Text(appState.l10n.t("dash.card.ram"))
                                .font(.system(size: 13, weight: .semibold))
                                .foregroundStyle(.secondary)
                            Text(ByteFormatting.formatMemory(mem.usedBytes) + " / " + ByteFormatting.formatMemory(mem.totalBytes))
                                .font(.system(size: 20, weight: .bold, design: .rounded))
                                .monospacedDigit()
                            Text((appState.l10n.language == .vietnamese ? "Cache có thể xả: " : "Purgeable cache: ") + ByteFormatting.formatMemory(mem.cachedBytes))
                                .font(.system(size: 12))
                                .foregroundStyle(.secondary)
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
            }
            .buttonStyle(.plain)
            .focusEffectDisabled()

            // Card 3: Speed & Maintenance (Logo Aqua)
            Button {
                withAnimation(PureMacMotion.snappy) { appState.selectedSection = .monitor }
            } label: {
                GlassCard(interactive: true) {
                    VStack(alignment: .leading, spacing: 14) {
                        HStack {
                            IconMedallion(.cpuBolt, color: PureMacTheme.logoAqua, size: 40)
                            Spacer()
                            SolarIconView(.chevronRight, size: 15, color: .secondary)
                        }
                        VStack(alignment: .leading, spacing: 4) {
                            Text(appState.l10n.t("dash.card.speed"))
                                .font(.system(size: 13, weight: .semibold))
                                .foregroundStyle(.secondary)
                            Text(String(format: "CPU %.1f%%", appState.snapshot.cpu.totalPercent))
                                .font(.system(size: 24, weight: .bold, design: .rounded))
                                .monospacedDigit()
                            if let plan = appState.smartCarePlan {
                                Text("\(plan.selectedMaintenanceCount) " + (appState.l10n.language == .vietnamese ? "tác vụ tối ưu + " : "tasks + ") + "\(plan.idleDaemons.count) daemons")
                                    .font(.system(size: 12))
                                    .foregroundStyle(.secondary)
                            } else {
                                Text("Swap: " + ByteFormatting.formatMemory(mem.swapUsedBytes))
                                    .font(.system(size: 12))
                                    .foregroundStyle(.secondary)
                            }
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
            }
            .buttonStyle(.plain)
            .focusEffectDisabled()
        }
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
        if let plan = appState.smartCarePlan {
            return appState.l10n.language == .vietnamese
                ? "Sẵn sàng giải phóng \(ByteFormatting.format(plan.totalReclaimableDiskBytes)) & \(ByteFormatting.formatMemory(plan.estimatedReclaimableRAMBytes)) RAM"
                : "Ready to reclaim \(ByteFormatting.format(plan.totalReclaimableDiskBytes)) & \(ByteFormatting.formatMemory(plan.estimatedReclaimableRAMBytes)) RAM"
        }
        return appState.l10n.language == .vietnamese
            ? "Chăm sóc & tăng tốc máy Mac"
            : "Smart Care for your Mac"
    }

    private var heroDescription: String {
        if appState.isSmartScanning {
            return appState.l10n.language == .vietnamese
                ? "Đang phân tích cache ứng dụng, thư mục build React Native / Gradle / Xcode, RAM đệm và các Dev Daemons nhàn rỗi..."
                : "Analyzing app caches, React Native / Gradle / Xcode build outputs, purgeable RAM, and idle Dev Daemons..."
        }
        if appState.smartCarePlan != nil {
            return appState.l10n.language == .vietnamese
                ? "Mọi thao tác cần quyền hệ thống sẽ được gom vào đúng 1 lần xác thực Touch ID. Bấm 'Xem chi tiết' để kiểm tra trước khi dọn."
                : "All elevated operations batch into one Touch ID confirmation. Click 'Review Details' to inspect every path first."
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
