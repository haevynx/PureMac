import AppKit
import PureMacCore
import SwiftUI

public struct RamBoosterView: View {
    @Bindable var appState: AppState
    @State private var selectedTab: RamTab = .processes
    @State private var processToForceKill: RunningProcessItem?

    enum RamTab: String, CaseIterable, Identifiable {
        case processes
        case maintenance
        case launchAgents
        var id: String { rawValue }
    }

    public init(appState: AppState) {
        self.appState = appState
    }

    public var body: some View {
        GeometryReader { geo in
            let isWide = geo.size.width >= 1420
            ScrollView {
                VStack(alignment: .leading, spacing: 20) {
                    header
                    RamLiveOverviewCard(appState: appState)
                    if let result = appState.lastPurgeResult {
                        purgeResultBanner(result)
                    }

                    FluidSegmentedControl(
                        options: RamTab.allCases,
                        selection: $selectedTab
                    ) { tab in
                        switch tab {
                        case .processes: return appState.l10n.t("ram.tab.processes")
                        case .maintenance: return appState.l10n.t("ram.tab.maintenance")
                        case .launchAgents: return appState.l10n.t("ram.tab.launch")
                        }
                    }

                    Group {
                        switch selectedTab {
                        case .processes:
                            processesSection(isWide: isWide)
                        case .maintenance:
                            maintenanceSection
                        case .launchAgents:
                            launchAgentsSection
                        }
                    }
                    .id(selectedTab)
                    .transition(.opacity.combined(with: .offset(y: 4)))
                }
                .padding(.horizontal, 28)
                .padding(.top, 22)
                .padding(.bottom, 28)
                .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
        .task {
            if appState.processes.isEmpty || appState.maintenanceTasks.isEmpty {
                try? await Task.sleep(for: .milliseconds(220))
                if appState.processes.isEmpty {
                    await appState.refreshProcesses()
                }
                if appState.maintenanceTasks.isEmpty {
                    await appState.loadMaintenanceAndLaunchAgents()
                }
            }
        }
        .confirmationDialog(
            appState.l10n.language == .vietnamese ? "Buộc dừng tiến trình?" : "Force quit process?",
            isPresented: Binding(
                get: { processToForceKill != nil },
                set: { if !$0 { processToForceKill = nil } }
            ),
            presenting: processToForceKill
        ) { proc in
            Button("\(appState.l10n.t("ram.force_kill")) \(proc.name)", role: .destructive) {
                Task { await appState.stopProcess(proc, forceKill: true) }
            }
            Button(appState.l10n.t("common.cancel"), role: .cancel) {}
        } message: { proc in
            Text("PID \(proc.pid) — \(ByteFormatting.formatMemory(proc.residentMemoryBytes))")
        }
    }

    private var header: some View {
        HStack {
            VStack(alignment: .leading, spacing: 4) {
                Text(appState.l10n.t("ram.title"))
                    .font(.system(size: 28, weight: .bold, design: .rounded))
                Text(appState.l10n.t("ram.subtitle"))
                    .font(.system(size: 13.5))
                    .foregroundStyle(.secondary)
            }
            Spacer()
            Button {
                Task {
                    await appState.refreshProcesses()
                    await appState.loadMaintenanceAndLaunchAgents()
                }
            } label: {
                HStack(spacing: 6) {
                    SolarIconView(.refresh, size: 14, color: .primary)
                    Text(appState.l10n.t("common.refresh"))
                }
            }
            .buttonStyle(SecondaryGlassButtonStyle())
            .focusEffectDisabled()
        }
    }

    private func purgeResultBanner(_ result: RAMPurgeResult) -> some View {
        GlassCard(padding: 14) {
            HStack(spacing: 12) {
                SolarIconView(.checkCircle, size: 24, color: PureMacTheme.emerald)
                Text(
                    appState.l10n.language == .vietnamese
                    ? "Đã xả \(ByteFormatting.formatMemory(UInt64(max(0, result.reclaimedBytes)))) bộ nhớ đệm • RAM trống: \(ByteFormatting.formatMemory(result.before.freeBytes)) → \(ByteFormatting.formatMemory(result.after.freeBytes)) • Dừng \(result.daemonsStopped) dev daemon"
                    : "Reclaimed \(ByteFormatting.formatMemory(UInt64(max(0, result.reclaimedBytes)))) • Free RAM: \(ByteFormatting.formatMemory(result.before.freeBytes)) → \(ByteFormatting.formatMemory(result.after.freeBytes)) • Stopped \(result.daemonsStopped) daemons"
                )
                .font(.system(size: 13, weight: .medium))
                Spacer()
            }
        }
    }

    @ViewBuilder
    private func processesSection(isWide: Bool) -> some View {
        let tierA = Array(appState.processes.filter { $0.tier == .headlessDaemon && !$0.isProtected }.prefix(15))
        let tierB = Array(appState.processes.filter { $0.tier == .interactiveRuntime && !$0.isProtected }.prefix(15))
        let tierC = Array(appState.processes.filter { ($0.tier == .heavyApp || $0.tier == .regular) && !$0.isProtected }.prefix(15))

        if isWide {
            HStack(alignment: .top, spacing: 18) {
                VStack(alignment: .leading, spacing: 16) {
                    processGroupCard(title: appState.l10n.t("ram.tier.headless"), icon: .codeSquare, tint: PureMacTheme.emerald, items: tierA)
                    processGroupCard(title: appState.l10n.t("ram.tier.interactive"), icon: .smartphone, tint: PureMacTheme.violet, items: tierB)
                }
                .frame(maxWidth: .infinity)

                processGroupCard(title: appState.l10n.t("ram.tier.heavy"), icon: .serverSquare, tint: PureMacTheme.accentStart, items: tierC)
                    .frame(maxWidth: .infinity)
            }
        } else {
            VStack(alignment: .leading, spacing: 16) {
                processGroupCard(title: appState.l10n.t("ram.tier.headless"), icon: .codeSquare, tint: PureMacTheme.emerald, items: tierA)
                processGroupCard(title: appState.l10n.t("ram.tier.interactive"), icon: .smartphone, tint: PureMacTheme.violet, items: tierB)
                processGroupCard(title: appState.l10n.t("ram.tier.heavy"), icon: .serverSquare, tint: PureMacTheme.accentStart, items: tierC)
            }
        }
    }

    private func processGroupCard(title: String, icon: SolarIconName, tint: Color, items: [RunningProcessItem]) -> some View {
        GlassCard(padding: 16) {
            VStack(alignment: .leading, spacing: 12) {
                HStack {
                    SolarIconView(icon, size: 20, color: tint)
                    Text(title)
                        .font(.system(size: 15, weight: .semibold, design: .rounded))
                    Spacer()
                    let sum = items.reduce(UInt64(0)) { $0 + $1.residentMemoryBytes }
                    Text("\(items.count) • \(ByteFormatting.formatMemory(sum))")
                        .font(.system(size: 12.5, weight: .semibold, design: .rounded))
                        .monospacedDigit()
                        .foregroundStyle(.secondary)
                }

                if items.isEmpty {
                    Text(appState.l10n.t("common.empty"))
                        .font(.system(size: 12.5))
                        .foregroundStyle(.secondary)
                        .padding(.vertical, 6)
                } else {
                    ForEach(items) { proc in
                        HStack(spacing: 12) {
                            VStack(alignment: .leading, spacing: 2) {
                                HStack(spacing: 6) {
                                    Text(proc.name)
                                        .font(.system(size: 13, weight: .semibold))
                                    Text("PID \(String(proc.pid))")
                                        .font(.system(size: 11, design: .monospaced))
                                        .foregroundStyle(.secondary)
                                }
                                Text(proc.argumentsSummary)
                                    .font(.system(size: 11))
                                    .foregroundStyle(.secondary)
                                    .lineLimit(1)
                            }
                            Spacer()
                            Text(ByteFormatting.formatMemory(proc.residentMemoryBytes))
                                .font(.system(size: 13, weight: .bold, design: .rounded))
                                .monospacedDigit()
                                .frame(width: 78, alignment: .trailing)

                            Button(appState.l10n.t("ram.stop")) {
                                Task { await appState.stopProcess(proc, forceKill: false) }
                            }
                            .buttonStyle(CompactGlassButtonStyle())
                            .focusEffectDisabled()

                            Button {
                                processToForceKill = proc
                            } label: {
                                SolarIconView(.closeCircle, size: 15, color: PureMacTheme.coral)
                            }
                            .buttonStyle(.plain)
                            .focusEffectDisabled()
                            .help(appState.l10n.t("ram.force_kill"))
                        }
                        .padding(.vertical, 4)
                        if proc.id != items.last?.id {
                            Divider().opacity(0.45)
                        }
                    }
                }
            }
        }
    }

    private var maintenanceSection: some View {
        GlassCard(padding: 18) {
            VStack(alignment: .leading, spacing: 14) {
                ForEach($appState.maintenanceTasks) { $task in
                    HStack(spacing: 12) {
                        Toggle("", isOn: $task.isSelected)
                            .labelsHidden()
                            .toggleStyle(.checkbox)
                        VStack(alignment: .leading, spacing: 2) {
                            HStack(spacing: 8) {
                                Text(task.title(for: appState.l10n.language))
                                    .font(.system(size: 13.5, weight: .semibold))
                                PillBadge(
                                    task.tier == .safe ? appState.l10n.t("clean.tier.safe") : appState.l10n.t("clean.tier.review"),
                                    color: task.tier == .safe ? PureMacTheme.emerald : PureMacTheme.amber
                                )
                                if task.requiresAdmin {
                                    PillBadge(appState.l10n.t("clean.admin_required"), color: PureMacTheme.accentStart, icon: .lockKeyhole)
                                }
                            }
                            Text(task.detail(for: appState.l10n.language))
                                .font(.system(size: 12))
                                .foregroundStyle(.secondary)
                        }
                        Spacer()
                    }
                    Divider().opacity(0.4)
                }

                HStack {
                    Button {
                        Task { await appState.runSelectedMaintenance() }
                    } label: {
                        HStack(spacing: 8) {
                            if appState.isRunningMaintenance {
                                WhiteSpinnerView(size: 15)
                            } else {
                                SolarIconView(.boltCircle, size: 16, color: .white)
                            }
                            Text(appState.l10n.t("ram.run_maintenance"))
                        }
                    }
                    .buttonStyle(PrimaryGlassButtonStyle())
                    .disabled(appState.isRunningMaintenance || appState.maintenanceTasks.filter(\.isSelected).isEmpty)

                    if let msg = appState.maintenanceStatusMessage {
                        Text(msg).font(.system(size: 12.5, weight: .medium)).foregroundStyle(PureMacTheme.emerald)
                    }
                    Spacer()
                }
            }
        }
    }

    private var launchAgentsSection: some View {
        VStack(alignment: .leading, spacing: 14) {
            GlassCard(padding: 14) {
                HStack(spacing: 12) {
                    SolarIconView(.infoCircle, size: 20, color: PureMacTheme.accentStart)
                    Text(appState.l10n.t("ram.smapp_banner"))
                        .font(.system(size: 12.5))
                        .foregroundStyle(.secondary)
                    Spacer()
                    Button {
                        let url = URL(string: "x-apple.systempreferences:com.apple.LoginItems-Settings.extension")!
                        NSWorkspace.shared.open(url)
                    } label: {
                        HStack(spacing: 5) {
                            Text(appState.l10n.t("ram.open_login_items"))
                            SolarIconView(.arrowRightUp, size: 14, color: PureMacTheme.accentStart)
                        }
                        .font(.system(size: 12.5, weight: .semibold))
                        .foregroundStyle(PureMacTheme.accentStart)
                    }
                    .buttonStyle(.plain)
                }
            }

            GlassCard(padding: 16) {
                VStack(alignment: .leading, spacing: 10) {
                    if appState.launchAgents.isEmpty {
                        Text(appState.l10n.t("common.empty")).foregroundStyle(.secondary)
                    } else {
                        ForEach(appState.launchAgents) { agent in
                            HStack(spacing: 12) {
                                VStack(alignment: .leading, spacing: 2) {
                                    HStack(spacing: 6) {
                                        Text(agent.label).font(.system(size: 13, weight: .semibold))
                                        if agent.scope.requiresAdmin {
                                            PillBadge(appState.l10n.t("clean.admin_required"), color: PureMacTheme.amber)
                                        }
                                        if agent.isProtected {
                                            PillBadge("Apple / Protected", color: .secondary, icon: .lockKeyhole)
                                        }
                                    }
                                    Text(agent.programPath.isEmpty ? agent.plistURL.path : agent.programPath)
                                        .font(.system(size: 11))
                                        .foregroundStyle(.secondary)
                                        .lineLimit(1)
                                }
                                Spacer()
                                Toggle("", isOn: Binding(
                                    get: { agent.isEnabled },
                                    set: { newValue in
                                        Task { await appState.toggleLaunchAgent(agent, enabled: newValue) }
                                    }
                                ))
                                .labelsHidden()
                                .toggleStyle(.switch)
                                .disabled(agent.isProtected)
                            }
                            if agent.id != appState.launchAgents.last?.id {
                                Divider().opacity(0.4)
                            }
                        }
                    }
                }
            }
        }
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

/// Isolated live RAM header card so 1.5s memory ticks ONLY update the gauge & bar — never the process list below!
private struct RamLiveOverviewCard: View {
    let appState: AppState

    var body: some View {
        let mem = appState.snapshot.memory
        let headlessCount = appState.processes.filter { $0.tier == .headlessDaemon && !$0.isProtected }.count
        GlassCard(padding: 22) {
            VStack(spacing: 18) {
                HStack(spacing: 24) {
                    RamMemory3DCoreView(
                        memory: mem,
                        isPurging: appState.isPurgingRAM,
                        size: 158
                    )

                    VStack(alignment: .leading, spacing: 12) {
                        HStack {
                            Text(
                                appState.l10n.language == .vietnamese
                                ? "Bộ nhớ hợp nhất \(ByteFormatting.formatMemory(mem.totalBytes))"
                                : "\(ByteFormatting.formatMemory(mem.totalBytes)) Unified Memory"
                            )
                                .font(.system(size: 17, weight: .bold, design: .rounded))
                            Spacer()
                            PillBadge(
                                "\(appState.l10n.t("ram.pressure")): \(pressureTitle(mem.pressureLevel))",
                                color: pressureColor(mem.pressureLevel)
                            )
                        }

                        GeometryReader { geo in
                            let total = max(1.0, Double(mem.totalBytes))
                            let wActive = geo.size.width * (Double(mem.activeBytes) / total)
                            let wWired = geo.size.width * (Double(mem.wiredBytes) / total)
                            let wComp = geo.size.width * (Double(mem.compressedBytes) / total)
                            let wCache = geo.size.width * (Double(mem.cachedBytes) / total)

                            HStack(spacing: 2) {
                                Capsule().fill(PureMacTheme.accentStart).frame(width: max(4, wActive))
                                Capsule().fill(PureMacTheme.amber).frame(width: max(4, wWired))
                                Capsule().fill(PureMacTheme.violet).frame(width: max(4, wComp))
                                Capsule().fill(PureMacTheme.cyan).frame(width: max(4, wCache))
                                Spacer(minLength: 0)
                            }
                            .frame(height: 10)
                            .padding(2)
                            .background(Color.primary.opacity(0.06), in: Capsule())
                            .animation(PureMacMotion.smooth, value: mem)
                        }
                        .frame(height: 14)

                        // Crisp single-line 3x2 memory breakdown grid (never wraps awkwardly!)
                        Grid(alignment: .leading, horizontalSpacing: 22, verticalSpacing: 7) {
                            GridRow {
                                memLegend(appState.l10n.t("ram.active"), bytes: mem.activeBytes, color: PureMacTheme.accentStart)
                                memLegend(appState.l10n.t("ram.wired"), bytes: mem.wiredBytes, color: PureMacTheme.amber)
                                memLegend(appState.l10n.t("ram.compressed"), bytes: mem.compressedBytes, color: PureMacTheme.violet)
                            }
                            GridRow {
                                memLegend(appState.l10n.t("ram.cached"), bytes: mem.cachedBytes, color: PureMacTheme.cyan)
                                memLegend(appState.l10n.t("ram.free"), bytes: mem.freeBytes, color: PureMacTheme.emerald)
                                memLegend(appState.l10n.t("ram.swap"), bytes: mem.swapUsedBytes, color: .secondary)
                            }
                        }

                        HStack(spacing: 10) {
                            Button {
                                Task { await appState.purgeRAMNow(includeIdleDaemons: true) }
                            } label: {
                                HStack(spacing: 7) {
                                    if appState.isPurgingRAM {
                                        WhiteSpinnerView(size: 15)
                                    } else {
                                        SolarIconView(.boltCircle, size: 16, color: .white)
                                    }
                                    Text(appState.isPurgingRAM ? appState.l10n.t("ram.purging") : appState.l10n.t("ram.purge_now"))
                                }
                            }
                            .buttonStyle(PrimaryGlassButtonStyle())
                            .focusEffectDisabled()
                            .disabled(appState.isPurgingRAM)

                            if headlessCount > 0 {
                                Button {
                                    Task { await appState.sweepHeadlessDaemons() }
                                } label: {
                                    HStack(spacing: 6) {
                                        SolarIconView(.broom, size: 15, color: PureMacTheme.accentStart)
                                        Text("\(appState.l10n.t("ram.sweep_daemons")) (\(headlessCount))")
                                    }
                                }
                                .buttonStyle(SecondaryGlassButtonStyle())
                                .focusEffectDisabled()
                            }
                        }
                        .padding(.top, 2)
                    }
                }
            }
        }
    }

    private func memLegend(_ label: String, bytes: UInt64, color: Color) -> some View {
        HStack(spacing: 6) {
            Circle().fill(color).frame(width: 7, height: 7)
            Text(label)
                .font(.system(size: 12))
                .foregroundStyle(.secondary)
                .lineLimit(1)
            Text(ByteFormatting.formatMemory(bytes))
                .font(.system(size: 12, weight: .semibold, design: .rounded))
                .monospacedDigit()
                .lineLimit(1)
        }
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
