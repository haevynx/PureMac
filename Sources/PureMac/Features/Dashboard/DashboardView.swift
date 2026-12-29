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
            VStack(alignment: .leading, spacing: 20) {
                headerSection
                heroCard
                threeMetricCards
                quickActionsRow
                if let report = appState.smartCareReport {
                    completionSummaryCard(report)
                }
            }
            .frame(maxWidth: 980, alignment: .leading)
            .frame(maxWidth: .infinity)
            .padding(.horizontal, 28)
            .padding(.top, 24)
            .padding(.bottom, 28)
        }
        .sheet(isPresented: $showingReviewSheet) {
            smartCareReviewSheet
        }
    }

    private var headerSection: some View {
        HStack(alignment: .center) {
            VStack(alignment: .leading, spacing: 4) {
                Text(appState.l10n.t("dash.title"))
                    .font(.system(size: 28, weight: .bold, design: .rounded))
                Text(appState.l10n.t("dash.subtitle"))
                    .font(.system(size: 13.5))
                    .foregroundStyle(.secondary)
            }
            Spacer()
            if !appState.hasFullDiskAccess {
                Button {
                    appState.selectedSection = .settings
                } label: {
                    PillBadge(
                        appState.l10n.language == .vietnamese ? "Chưa cấp Full Disk Access" : "Full Disk Access Missing",
                        color: PureMacTheme.amber,
                        icon: .shieldCheck
                    )
                }
                .buttonStyle(.plain)
            }
        }
    }

    private var heroCard: some View {
        GlassCard(padding: 24) {
            HStack(spacing: 28) {
                // Interactive 120Hz 3D Gyroscopic Orbital & Vortex Stage
                let diskPct = appState.snapshot.disk.usedPercentage / 100.0
                let stageMode: Cleaning3DMode = {
                    if appState.isSmartCleaning || appState.isPurgingRAM { return .cleaning }
                    if appState.isSmartScanning { return .scanning }
                    if appState.smartCareReport != nil { return .completed }
                    return .idle
                }()
                let ringTitle: String = {
                    if appState.isSmartCleaning { return appState.l10n.language == .vietnamese ? "Đang dọn" : "Cleaning" }
                    if appState.isPurgingRAM { return "Purge" }
                    if appState.isSmartScanning { return appState.l10n.language == .vietnamese ? "Đang quét" : "Scanning" }
                    if let report = appState.smartCareReport {
                        return ByteFormatting.format(report.freedDiskBytes)
                    }
                    if let plan = appState.smartCarePlan {
                        return ByteFormatting.format(plan.totalReclaimableDiskBytes)
                    }
                    return String(format: "%.0f%%", appState.snapshot.disk.usedPercentage)
                }()
                let ringSub: String = {
                    if appState.isSmartCleaning || appState.isPurgingRAM {
                        return appState.l10n.language == .vietnamese ? "Đang thanh lọc" : "Purifying"
                    }
                    if appState.isSmartScanning { return "3D Scan" }
                    if appState.smartCareReport != nil {
                        return appState.l10n.language == .vietnamese ? "Đã dọn sạch" : "Cleaned"
                    }
                    if appState.smartCarePlan != nil {
                        return appState.l10n.language == .vietnamese ? "Có thể dọn ngay" : "Ready to clean"
                    }
                    return appState.l10n.language == .vietnamese ? "Ổ đĩa đã dùng" : "Disk Used"
                }()

                Cleaning3DAnimationView(
                    mode: stageMode,
                    progress: diskPct,
                    size: 164,
                    title: ringTitle,
                    subtitle: ringSub
                )

                VStack(alignment: .leading, spacing: 12) {
                    HStack(spacing: 8) {
                        SolarIconView(.starsMinimalistic, size: 22, color: PureMacTheme.accentStart)
                        Text(heroHeadline)
                            .font(.system(size: 20, weight: .bold, design: .rounded))
                    }

                    Text(heroDescription)
                        .font(.system(size: 13.5))
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)

                    HStack(spacing: 12) {
                        if let plan = appState.smartCarePlan {
                            Button {
                                Task { await appState.executeSmartCare() }
                            } label: {
                                HStack(spacing: 8) {
                                    if appState.isSmartCleaning {
                                        ProgressView().controlSize(.small).tint(.white)
                                    } else {
                                        SolarIconView(.rocket, size: 17, color: .white)
                                    }
                                    Text(appState.isSmartCleaning ? appState.l10n.t("dash.cleaning") : appState.l10n.t("dash.clean_all"))
                                }
                            }
                            .buttonStyle(PrimaryGlassButtonStyle(gradient: PureMacTheme.cleanGradient))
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
                            let _ = plan
                        } else {
                            Button {
                                Task { await appState.runSmartScan() }
                            } label: {
                                HStack(spacing: 8) {
                                    if appState.isSmartScanning {
                                        ProgressView().controlSize(.small).tint(.white)
                                    } else {
                                        SolarIconView(.starsMinimalistic, size: 17, color: .white)
                                    }
                                    Text(appState.isSmartScanning ? appState.l10n.t("dash.scanning") : appState.l10n.t("dash.scan"))
                                }
                            }
                            .buttonStyle(PrimaryGlassButtonStyle())
                            .disabled(appState.isSmartScanning)

                            Button {
                                Task { await appState.purgeRAMNow(includeIdleDaemons: true) }
                            } label: {
                                HStack(spacing: 6) {
                                    SolarIconView(.boltCircle, size: 15, color: PureMacTheme.accentStart)
                                    Text(appState.l10n.t("ram.purge_now"))
                                }
                            }
                            .buttonStyle(SecondaryGlassButtonStyle())
                            .focusEffectDisabled()
                            .disabled(appState.isPurgingRAM)
                        }
                    }
                    .padding(.top, 4)
                }
                Spacer(minLength: 0)
            }
        }
    }

    private var threeMetricCards: some View {
        let mem = appState.snapshot.memory
        let disk = appState.snapshot.disk
        return LazyVGrid(columns: [GridItem(.flexible(), spacing: 16), GridItem(.flexible(), spacing: 16), GridItem(.flexible(), spacing: 16)], spacing: 16) {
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
                                .font(.system(size: 13.5, weight: .semibold))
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
                                .font(.system(size: 13.5, weight: .semibold))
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
                                .font(.system(size: 13.5, weight: .semibold))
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

    private var quickActionsRow: some View {
        let isVi = appState.l10n.language == .vietnamese
        return LazyVGrid(
            columns: [GridItem(.flexible(), spacing: 14), GridItem(.flexible(), spacing: 14), GridItem(.flexible(), spacing: 14), GridItem(.flexible(), spacing: 14)],
            spacing: 14
        ) {
            quickActionTile(
                icon: .broom,
                color: PureMacTheme.logoBlue,
                title: isVi ? "Dọn rác Dev & Build" : "Dev & Build Junk",
                subtitle: "Gradle · RN · Xcode"
            ) {
                withAnimation(PureMacMotion.snappy) { appState.selectedSection = .deepClean }
            }
            quickActionTile(
                icon: .boltCircle,
                color: PureMacTheme.logoSky,
                title: isVi ? "Săn Dev Daemons" : "Dev Daemons",
                subtitle: isVi ? "Tắt tiến trình ngầm" : "Stop idle hogs"
            ) {
                withAnimation(PureMacMotion.snappy) { appState.selectedSection = .ramBooster }
            }
            quickActionTile(
                icon: .pieChart,
                color: PureMacTheme.logoAqua,
                title: isVi ? "Bản đồ ổ đĩa" : "Disk Lens",
                subtitle: isVi ? "Tìm thư mục lớn" : "Visualize storage"
            ) {
                withAnimation(PureMacMotion.snappy) { appState.selectedSection = .diskLens }
            }
            quickActionTile(
                icon: .boxMinimalistic,
                color: PureMacTheme.logoBlue,
                title: isVi ? "Gỡ ứng dụng sạch" : "App Uninstaller",
                subtitle: isVi ? "Xóa tận gốc file dư" : "Clean leftovers"
            ) {
                withAnimation(PureMacMotion.snappy) { appState.selectedSection = .uninstaller }
            }
        }
    }

    private func quickActionTile(
        icon: SolarIconName,
        color: Color,
        title: String,
        subtitle: String,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            GlassCard(padding: 16, interactive: true) {
                HStack(spacing: 12) {
                    IconMedallion(icon, color: color, size: 36)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(title)
                            .font(.system(size: 13, weight: .semibold))
                            .foregroundStyle(.primary)
                            .lineLimit(1)
                        Text(subtitle)
                            .font(.system(size: 11.5))
                            .foregroundStyle(.secondary)
                            .lineLimit(1)
                    }
                    Spacer(minLength: 0)
                }
            }
        }
        .buttonStyle(.plain)
        .focusEffectDisabled()
    }

    private func completionSummaryCard(_ report: SmartCareReport) -> some View {
        let hasFailures = !report.failedItems.isEmpty
        return GlassCard {
            HStack(spacing: 20) {
                SolarIconView(hasFailures ? .dangerTriangle : .checkCircle, size: 40, color: hasFailures ? PureMacTheme.amber : PureMacTheme.emerald)
                VStack(alignment: .leading, spacing: 4) {
                    Text(hasFailures
                         ? (appState.l10n.language == .vietnamese ? "Hoàn tất kèm \(report.failedItems.count) mục bỏ qua/lỗi" : "Completed with \(report.failedItems.count) failed items")
                         : appState.l10n.t("dash.done_title"))
                        .font(.system(size: 16, weight: .bold, design: .rounded))
                    HStack(spacing: 20) {
                        Label(
                            "\(appState.l10n.t("dash.freed_disk")): \(ByteFormatting.format(report.freedDiskBytes))",
                            systemImage: "internaldrive"
                        )
                        Label(
                            "\(appState.l10n.t("dash.freed_ram")): \(ByteFormatting.formatMemory(UInt64(max(0, report.reclaimedRAMBytes))))",
                            systemImage: "memorychip"
                        )
                        Label(
                            "\(appState.l10n.t("dash.stopped_daemons")): \(report.daemonsStopped)",
                            systemImage: "bolt.slash"
                        )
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
                SolarIconView(.shieldCheck, size: 22, color: PureMacTheme.accentStart)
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
                                Text("\(daemon.name) (PID \(daemon.pid))")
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
        if appState.isSmartScanning {
            return appState.l10n.t("dash.scanning")
        }
        if let plan = appState.smartCarePlan {
            return appState.l10n.language == .vietnamese
                ? "Phát hiện \(ByteFormatting.format(plan.totalReclaimableDiskBytes)) rác an toàn & \(ByteFormatting.formatMemory(plan.estimatedReclaimableRAMBytes)) RAM có thể giải phóng"
                : "Found \(ByteFormatting.format(plan.totalReclaimableDiskBytes)) safe junk & \(ByteFormatting.formatMemory(plan.estimatedReclaimableRAMBytes)) reclaimable RAM"
        }
        return appState.l10n.language == .vietnamese
            ? "Sẵn sàng quét sâu & tăng tốc máy Mac"
            : "Ready to deep-clean & boost your Mac"
    }

    private var heroDescription: String {
        if appState.smartCarePlan != nil {
            return appState.l10n.language == .vietnamese
                ? "Mọi thao tác cần quyền hệ thống (Purge RAM, DNS, System Logs) sẽ được gom vào đúng 1 lần xác thực Touch ID. Bạn có thể bấm 'Xem chi tiết' trước khi dọn."
                : "All elevated actions (RAM Purge, DNS Flush, System Logs) are batched into one Touch ID prompt. Click 'Review Details' to inspect every path first."
        }
        return appState.l10n.language == .vietnamese
            ? "Quét thông minh kiểm tra đồng thời cache hệ thống, thư mục build React Native/Gradle/Xcode, bộ nhớ đệm RAM, Dev Daemons nhàn rỗi và bảo trì DNS/QuickLook."
            : "Smart Scan checks system caches, React Native/Gradle/Xcode build outputs, purgeable RAM cache, idle Dev Daemons, and safe maintenance tasks."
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
