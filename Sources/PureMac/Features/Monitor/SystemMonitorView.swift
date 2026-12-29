import Charts
import PureMacCore
import SwiftUI

public struct SystemMonitorView: View {
    @Bindable var appState: AppState

    public init(appState: AppState) {
        self.appState = appState
    }

    public var body: some View {
        let activeHistory = appState.selectedSection == .monitor ? appState.history : []
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                VStack(alignment: .leading, spacing: 3) {
                    Text(appState.l10n.t("mon.title"))
                        .font(.system(size: 24, weight: .bold, design: .rounded))
                        .tracking(-0.3)
                    Text(appState.l10n.t("mon.subtitle"))
                        .font(.system(size: 13))
                        .foregroundStyle(.secondary)
                }

                LazyVGrid(columns: [GridItem(.flexible(), spacing: 16), GridItem(.flexible(), spacing: 16)], spacing: 16) {
                    cpuCard(history: activeHistory)
                    ramCard(history: activeHistory)
                    diskCard(history: activeHistory)
                    networkAndThermalCard(history: activeHistory)
                }

                topProcessesCard
            }
            .frame(maxWidth: 1440, alignment: .leading)
            .padding(.horizontal, 28)
            .padding(.top, 22)
            .padding(.bottom, 26)
            .frame(maxWidth: .infinity)
        }
        .task {
            if appState.processes.isEmpty {
                try? await Task.sleep(for: .milliseconds(240))
                await appState.refreshProcesses()
            }
        }
    }

    private func cpuCard(history: [MetricHistoryPoint]) -> some View {
        let cpu = appState.snapshot.cpu
        return GlassCard {
            VStack(alignment: .leading, spacing: 12) {
                HStack {
                    SolarIconView(.cpuBolt, size: 22, color: PureMacTheme.accentStart)
                    Text(appState.l10n.t("mon.cpu")).font(.system(size: 15, weight: .semibold))
                    Spacer()
                    Text(String(format: "%.1f%%", cpu.totalPercent))
                        .font(.system(size: 20, weight: .bold, design: .rounded))
                        .monospacedDigit()
                        .foregroundStyle(PureMacTheme.accentStart)
                }

                Chart(history) { point in
                    AreaMark(x: .value("T", point.timestamp), y: .value("CPU", point.cpuPercent))
                        .interpolationMethod(.catmullRom)
                        .foregroundStyle(
                            LinearGradient(
                                colors: [PureMacTheme.accentStart.opacity(0.32), PureMacTheme.accentStart.opacity(0.02)],
                                startPoint: .top,
                                endPoint: .bottom
                            )
                        )
                    LineMark(x: .value("T", point.timestamp), y: .value("CPU", point.cpuPercent))
                        .interpolationMethod(.catmullRom)
                        .foregroundStyle(PureMacTheme.accentStart)
                        .lineStyle(StrokeStyle(lineWidth: 2.2, lineCap: .round))
                }
                .chartYScale(domain: 0...100)
                .chartXAxis(.hidden)
                .frame(height: 110)

                HStack {
                    Text(String(format: "User: %.1f%%", cpu.userPercent))
                    Text(String(format: "Sys: %.1f%%", cpu.systemPercent))
                    Spacer()
                    Text("\(cpu.perCorePercents.count) cores")
                }
                .font(.system(size: 11.5))
                .foregroundStyle(.secondary)
                .monospacedDigit()
            }
        }
    }

    private func ramCard(history: [MetricHistoryPoint]) -> some View {
        let mem = appState.snapshot.memory
        return GlassCard {
            VStack(alignment: .leading, spacing: 12) {
                HStack {
                    SolarIconView(.boltCircle, size: 22, color: PureMacTheme.violet)
                    Text(appState.l10n.t("mon.ram")).font(.system(size: 15, weight: .semibold))
                    Spacer()
                    Text(String(format: "%.0f%%", mem.usedPercentage))
                        .font(.system(size: 20, weight: .bold, design: .rounded))
                        .monospacedDigit()
                        .foregroundStyle(PureMacTheme.violet)
                }

                Chart(history) { point in
                    AreaMark(x: .value("T", point.timestamp), y: .value("RAM", point.ramPercent))
                        .interpolationMethod(.catmullRom)
                        .foregroundStyle(
                            LinearGradient(
                                colors: [PureMacTheme.violet.opacity(0.30), PureMacTheme.violet.opacity(0.02)],
                                startPoint: .top,
                                endPoint: .bottom
                            )
                        )
                    LineMark(x: .value("T", point.timestamp), y: .value("RAM", point.ramPercent))
                        .interpolationMethod(.catmullRom)
                        .foregroundStyle(PureMacTheme.violet)
                        .lineStyle(StrokeStyle(lineWidth: 2.2, lineCap: .round))
                }
                .chartYScale(domain: 0...100)
                .chartXAxis(.hidden)
                .frame(height: 110)

                HStack {
                    Text("Used: \(ByteFormatting.formatMemory(mem.usedBytes))")
                    Text("Cache: \(ByteFormatting.formatMemory(mem.cachedBytes))")
                    Spacer()
                    Text("Swap: \(ByteFormatting.formatMemory(mem.swapUsedBytes))")
                }
                .font(.system(size: 11.5))
                .foregroundStyle(.secondary)
                .monospacedDigit()
            }
        }
    }

    private func diskCard(history: [MetricHistoryPoint]) -> some View {
        let disk = appState.snapshot.disk
        return GlassCard {
            VStack(alignment: .leading, spacing: 12) {
                HStack {
                    SolarIconView(.ssdRound, size: 22, color: PureMacTheme.emerald)
                    Text(appState.l10n.t("mon.disk")).font(.system(size: 15, weight: .semibold))
                    Spacer()
                    Text(ByteFormatting.format(disk.availableBytes) + " free")
                        .font(.system(size: 15, weight: .bold, design: .rounded))
                        .monospacedDigit()
                        .foregroundStyle(PureMacTheme.emerald)
                }

                ProgressView(value: disk.usedPercentage, total: 100)
                    .tint(disk.usedPercentage > 85 ? PureMacTheme.coral : PureMacTheme.emerald)

                Chart(history) { point in
                    LineMark(x: .value("T", point.timestamp), y: .value("Read", point.diskReadMBs), series: .value("Type", "Read"))
                        .interpolationMethod(.catmullRom)
                        .foregroundStyle(PureMacTheme.emerald)
                        .lineStyle(StrokeStyle(lineWidth: 2, lineCap: .round))
                    LineMark(x: .value("T", point.timestamp), y: .value("Write", point.diskWriteMBs), series: .value("Type", "Write"))
                        .interpolationMethod(.catmullRom)
                        .foregroundStyle(PureMacTheme.amber)
                        .lineStyle(StrokeStyle(lineWidth: 2, lineCap: .round))
                }
                .chartXAxis(.hidden)
                .frame(height: 92)

                HStack {
                    Text("Read: \(ByteFormatting.formatSpeed(disk.readBytesPerSec))").foregroundStyle(PureMacTheme.emerald)
                    Text("Write: \(ByteFormatting.formatSpeed(disk.writeBytesPerSec))").foregroundStyle(PureMacTheme.amber)
                    Spacer()
                    Text("\(ByteFormatting.format(disk.usedBytes)) / \(ByteFormatting.format(disk.totalBytes))").foregroundStyle(.secondary)
                }
                .font(.system(size: 11.5))
                .monospacedDigit()
            }
        }
    }

    private func networkAndThermalCard(history: [MetricHistoryPoint]) -> some View {
        let net = appState.snapshot.network
        let tb = appState.snapshot.thermalBattery
        return GlassCard {
            VStack(alignment: .leading, spacing: 12) {
                HStack {
                    SolarIconView(.wifiRouter, size: 22, color: PureMacTheme.cyan)
                    Text(appState.l10n.t("mon.network")).font(.system(size: 15, weight: .semibold))
                    Spacer()
                    PillBadge(thermalLabel(tb.thermalState), color: thermalColor(tb.thermalState), icon: .flame)
                }

                Chart(history) { point in
                    LineMark(x: .value("T", point.timestamp), y: .value("Down", point.netDownMBs), series: .value("Dir", "Down"))
                        .interpolationMethod(.catmullRom)
                        .foregroundStyle(PureMacTheme.cyan)
                        .lineStyle(StrokeStyle(lineWidth: 2, lineCap: .round))
                    LineMark(x: .value("T", point.timestamp), y: .value("Up", point.netUpMBs), series: .value("Dir", "Up"))
                        .interpolationMethod(.catmullRom)
                        .foregroundStyle(PureMacTheme.accentStart)
                        .lineStyle(StrokeStyle(lineWidth: 2, lineCap: .round))
                }
                .chartXAxis(.hidden)
                .frame(height: 110)

                HStack {
                    Text("↓ \(ByteFormatting.formatSpeed(net.downloadBytesPerSec))").foregroundStyle(PureMacTheme.cyan)
                    Text("↑ \(ByteFormatting.formatSpeed(net.uploadBytesPerSec))").foregroundStyle(PureMacTheme.accentStart)
                    Spacer()
                    if let pct = tb.batteryPercent {
                        HStack(spacing: 4) {
                            SolarIconView(.batteryCharge, size: 14, color: PureMacTheme.emerald)
                            Text("\(pct)%" + (tb.isCharging == true ? " ⚡" : ""))
                        }
                    }
                }
                .font(.system(size: 12, weight: .semibold))
                .monospacedDigit()
            }
        }
    }

    private var topProcessesCard: some View {
        GlassCard {
            VStack(alignment: .leading, spacing: 10) {
                HStack {
                    SolarIconView(.serverSquare, size: 20, color: PureMacTheme.accentStart)
                    Text(appState.l10n.t("mon.top_processes")).font(.system(size: 15, weight: .semibold))
                    Spacer()
                    Button(appState.l10n.t("common.refresh")) {
                        Task { await appState.refreshProcesses() }
                    }
                    .buttonStyle(CompactGlassButtonStyle())
                    .focusEffectDisabled()
                }

                ForEach(appState.processes.prefix(10)) { proc in
                    HStack {
                        Text(proc.name).font(.system(size: 13, weight: .medium))
                        Text("PID \(String(proc.pid))").font(.system(size: 11, design: .monospaced)).foregroundStyle(.secondary)
                        Spacer()
                        Text(ByteFormatting.formatMemory(proc.residentMemoryBytes))
                            .font(.system(size: 13, weight: .bold, design: .rounded))
                            .monospacedDigit()
                    }
                    .padding(.vertical, 3)
                    Divider().opacity(0.35)
                }
            }
        }
    }

    private func thermalLabel(_ state: ProcessInfo.ThermalState) -> String {
        switch state {
        case .nominal: return "Cool"
        case .fair: return "Warm"
        case .serious: return "Hot"
        case .critical: return "Critical"
        @unknown default: return "Nominal"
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
