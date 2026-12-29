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
        GeometryReader { geo in
            let isWide = geo.size.width >= 1420
            let isTall = geo.size.height > 760

            ScrollView {
                if isWide {
                    // Widescreen 2-Column Apple Stage (edge-to-edge balanced on 2K/4K/Fullscreen)
                    HStack(alignment: .center, spacing: 28) {
                        GlassCard(padding: 36) {
                            centeredHeroStage(orbSize: min(280, max(236, geo.size.height * 0.28)))
                        }
                        .frame(minWidth: 460, maxWidth: geo.size.width * 0.44)

                        VStack(spacing: 18) {
                            threeMetricCards(verticalStack: true)

                            if let report = appState.smartCareReport {
                                completionSummaryCard(report)
                                    .transition(.opacity.combined(with: .offset(y: 6)))
                            }

                            if !appState.hasFullDiskAccess {
                                fdaFooterNotice
                            }
                        }
                        .frame(maxWidth: .infinity)
                    }
                    .padding(.horizontal, 32)
                    .padding(.vertical, 28)
                    .frame(maxWidth: .infinity, minHeight: geo.size.height)
                } else {
                    // Standard Window Centered Vertical Stage
                    VStack(spacing: isTall ? 28 : 22) {
                        Spacer(minLength: isTall ? 18 : 6)

                        centeredHeroStage(orbSize: isTall ? 236 : 208)

                        threeMetricCards(verticalStack: false)

                        if let report = appState.smartCareReport {
                            completionSummaryCard(report)
                                .transition(.opacity.combined(with: .offset(y: 6)))
                        }

                        if !appState.hasFullDiskAccess {
                            fdaFooterNotice
                        }

                        Spacer(minLength: isTall ? 36 : 14)
                    }
                    .padding(.horizontal, 28)
                    .frame(maxWidth: .infinity, minHeight: geo.size.height)
                }
            }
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

    @ViewBuilder
    private func threeMetricCards(verticalStack: Bool) -> some View {
        if verticalStack {
            VStack(spacing: 16) {
                diskMetricCard(expanded: true)
                ramMetricCard(expanded: true)
                speedMetricCard(expanded: true)
            }
        } else {
            LazyVGrid(
                columns: [GridItem(.flexible(), spacing: 16), GridItem(.flexible(), spacing: 16), GridItem(.flexible(), spacing: 16)],
                spacing: 16
            ) {
                diskMetricCard(expanded: false)
                ramMetricCard(expanded: false)
                speedMetricCard(expanded: false)
            }
        }
    }

    private func diskMetricCard(expanded: Bool) -> some View {
        let disk = appState.snapshot.disk
        let usedPct = min(1.0, max(0.0, disk.usedPercentage / 100.0))
        return Button {
            withAnimation(PureMacMotion.snappy) { appState.selectedSection = .deepClean }
        } label: {
            GlassCard(padding: expanded ? 22 : 18, interactive: true) {
                VStack(alignment: .leading, spacing: expanded ? 12 : 14) {
                    HStack {
                        IconMedallion(.broom, color: PureMacTheme.logoBlue, size: expanded ? 42 : 38)
                        if expanded {
                            VStack(alignment: .leading, spacing: 2) {
                                Text(appState.l10n.t("dash.card.disk"))
                                    .font(.system(size: 14, weight: .bold, design: .rounded))
                                Text((appState.l10n.language == .vietnamese ? "Trống / " : "Free / ") + ByteFormatting.format(disk.totalBytes))
                                    .font(.system(size: 12))
                                    .foregroundStyle(.secondary)
                            }
                        }
                        Spacer()
                        if expanded {
                            if let plan = appState.smartCarePlan {
                                AnimatedBytesText(bytes: plan.totalReclaimableDiskBytes, font: .system(size: 24, weight: .bold, design: .rounded))
                                    .foregroundStyle(PureMacTheme.logoBlue)
                            } else {
                                AnimatedBytesText(bytes: disk.availableBytes, font: .system(size: 24, weight: .bold, design: .rounded))
                            }
                        }
                        SolarIconView(.chevronRight, size: 14, color: .secondary)
                    }

                    if expanded {
                        GeometryReader { g in
                            ZStack(alignment: .leading) {
                                Capsule().fill(Color.primary.opacity(0.065))
                                Capsule().fill(PureMacTheme.primaryGradient).frame(width: max(8, g.size.width * usedPct))
                            }
                        }
                        .frame(height: 7)
                    } else {
                        VStack(alignment: .leading, spacing: 4) {
                            Text(appState.l10n.t("dash.card.disk"))
                                .font(.system(size: 12.5, weight: .semibold))
                                .foregroundStyle(.secondary)
                            if let plan = appState.smartCarePlan {
                                AnimatedBytesText(bytes: plan.totalReclaimableDiskBytes, font: .system(size: 22, weight: .bold, design: .rounded))
                                    .foregroundStyle(PureMacTheme.logoBlue)
                                Text("\(plan.selectedDiskItemCount) " + (appState.l10n.language == .vietnamese ? "mục an toàn sẵn sàng dọn" : "safe items ready"))
                                    .font(.system(size: 12))
                                    .foregroundStyle(.secondary)
                                    .lineLimit(1)
                            } else {
                                AnimatedBytesText(bytes: disk.availableBytes, font: .system(size: 22, weight: .bold, design: .rounded))
                                Text((appState.l10n.language == .vietnamese ? "Trống / " : "Free / ") + ByteFormatting.format(disk.totalBytes))
                                    .font(.system(size: 12))
                                    .foregroundStyle(.secondary)
                                    .lineLimit(1)
                            }
                        }
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
        .buttonStyle(.plain)
        .focusEffectDisabled()
    }

    private func ramMetricCard(expanded: Bool) -> some View {
        let mem = appState.snapshot.memory
        let total = max(1.0, Double(mem.totalBytes))
        return Button {
            withAnimation(PureMacMotion.snappy) { appState.selectedSection = .ramBooster }
        } label: {
            GlassCard(padding: expanded ? 22 : 18, interactive: true) {
                VStack(alignment: .leading, spacing: expanded ? 12 : 14) {
                    HStack {
                        IconMedallion(.boltCircle, color: PureMacTheme.logoSky, size: expanded ? 42 : 38)
                        if expanded {
                            VStack(alignment: .leading, spacing: 2) {
                                Text(appState.l10n.t("dash.card.ram"))
                                    .font(.system(size: 14, weight: .bold, design: .rounded))
                                Text((appState.l10n.language == .vietnamese ? "Cache có thể xả: " : "Purgeable cache: ") + ByteFormatting.formatMemory(mem.cachedBytes))
                                    .font(.system(size: 12))
                                    .foregroundStyle(.secondary)
                            }
                        }
                        Spacer()
                        if expanded {
                            Text(ByteFormatting.formatMemory(mem.usedBytes) + " / " + ByteFormatting.formatMemory(mem.totalBytes))
                                .font(.system(size: 20, weight: .bold, design: .rounded))
                                .monospacedDigit()
                        }
                        PillBadge(pressureTitle(mem.pressureLevel), color: pressureColor(mem.pressureLevel))
                    }

                    if expanded {
                        GeometryReader { g in
                            HStack(spacing: 2) {
                                Capsule().fill(PureMacTheme.accentStart).frame(width: max(4, g.size.width * Double(mem.activeBytes) / total))
                                Capsule().fill(PureMacTheme.amber).frame(width: max(4, g.size.width * Double(mem.wiredBytes) / total))
                                Capsule().fill(PureMacTheme.violet).frame(width: max(4, g.size.width * Double(mem.compressedBytes) / total))
                                Capsule().fill(PureMacTheme.cyan).frame(width: max(4, g.size.width * Double(mem.cachedBytes) / total))
                                Spacer(minLength: 0)
                            }
                            .frame(height: 7)
                            .padding(1)
                            .background(Color.primary.opacity(0.065), in: Capsule())
                        }
                        .frame(height: 9)
                    } else {
                        VStack(alignment: .leading, spacing: 4) {
                            Text(appState.l10n.t("dash.card.ram"))
                                .font(.system(size: 12.5, weight: .semibold))
                                .foregroundStyle(.secondary)
                            Text(ByteFormatting.formatMemory(mem.usedBytes) + " / " + ByteFormatting.formatMemory(mem.totalBytes))
                                .font(.system(size: 22, weight: .bold, design: .rounded))
                                .monospacedDigit()
                                .lineLimit(1)
                                .minimumScaleFactor(0.82)
                            Text((appState.l10n.language == .vietnamese ? "Cache có thể xả: " : "Purgeable cache: ") + ByteFormatting.formatMemory(mem.cachedBytes))
                                .font(.system(size: 12))
                                .foregroundStyle(.secondary)
                                .lineLimit(1)
                        }
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
        .buttonStyle(.plain)
        .focusEffectDisabled()
    }

    private func speedMetricCard(expanded: Bool) -> some View {
        let mem = appState.snapshot.memory
        let cpuPct = min(1.0, max(0.0, appState.snapshot.cpu.totalPercent / 100.0))
        return Button {
            withAnimation(PureMacMotion.snappy) { appState.selectedSection = .monitor }
        } label: {
            GlassCard(padding: expanded ? 22 : 18, interactive: true) {
                VStack(alignment: .leading, spacing: expanded ? 12 : 14) {
                    HStack {
                        IconMedallion(.cpuBolt, color: PureMacTheme.logoAqua, size: expanded ? 42 : 38)
                        if expanded {
                            VStack(alignment: .leading, spacing: 2) {
                                Text(appState.l10n.t("dash.card.speed"))
                                    .font(.system(size: 14, weight: .bold, design: .rounded))
                                Text("Swap: " + ByteFormatting.formatMemory(mem.swapUsedBytes) + " • \(appState.snapshot.cpu.perCorePercents.count) cores")
                                    .font(.system(size: 12))
                                    .foregroundStyle(.secondary)
                            }
                        }
                        Spacer()
                        if expanded {
                            Text(String(format: "CPU %.1f%%", appState.snapshot.cpu.totalPercent))
                                .font(.system(size: 22, weight: .bold, design: .rounded))
                                .monospacedDigit()
                        }
                        SolarIconView(.chevronRight, size: 14, color: .secondary)
                    }

                    if expanded {
                        GeometryReader { g in
                            ZStack(alignment: .leading) {
                                Capsule().fill(Color.primary.opacity(0.065))
                                Capsule().fill(LinearGradient(colors: [PureMacTheme.logoAqua, PureMacTheme.emerald], startPoint: .leading, endPoint: .trailing))
                                    .frame(width: max(8, g.size.width * cpuPct))
                            }
                        }
                        .frame(height: 7)
                    } else {
                        VStack(alignment: .leading, spacing: 4) {
                            Text(appState.l10n.t("dash.card.speed"))
                                .font(.system(size: 12.5, weight: .semibold))
                                .foregroundStyle(.secondary)
                            Text(String(format: "CPU %.1f%%", appState.snapshot.cpu.totalPercent))
                                .font(.system(size: 22, weight: .bold, design: .rounded))
                                .monospacedDigit()
                                .lineLimit(1)
                            if let plan = appState.smartCarePlan {
                                Text("\(plan.selectedMaintenanceCount) " + (appState.l10n.language == .vietnamese ? "tác vụ tối ưu + " : "tasks + ") + "\(plan.idleDaemons.count) daemons")
                                    .font(.system(size: 12))
                                    .foregroundStyle(.secondary)
                                    .lineLimit(1)
                            } else {
                                Text("Swap: " + ByteFormatting.formatMemory(mem.swapUsedBytes))
                                    .font(.system(size: 12))
                                    .foregroundStyle(.secondary)
                                    .lineLimit(1)
                            }
                        }
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
        .buttonStyle(.plain)
        .focusEffectDisabled()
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
