import AppKit
import PureMacCore
import SwiftUI

public struct MainWindowView: View {
    @Bindable var appState: AppState
    @Namespace private var sidebarNS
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
        HStack(spacing: 0) {
            // Left Sidebar — unified translucent macOS surface extending edge-to-edge under traffic lights
            sidebarContent
                .frame(width: 232)
                .frame(maxHeight: .infinity)
                .background(PureMacTheme.sidebarBackground(for: colorScheme))
                .background(.ultraThinMaterial)

            Rectangle()
                .fill(Color.primary.opacity(colorScheme == .dark ? 0.12 : 0.08))
                .frame(width: 1)
                .ignoresSafeArea(.container, edges: .top)

            // Right Detail Canvas — seamlessly matches top edge with zero gray titlebar strip
            ZStack {
                PureMacTheme.canvasBackground(for: colorScheme)
                    .ignoresSafeArea()

                VStack(spacing: 0) {
                    if let err = appState.statusBannerError {
                        errorBanner(err)
                            .transition(.move(edge: .top).combined(with: .opacity))
                    }
                    activeDetailView
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                        .clipped()
                }
            }
            .frame(minWidth: 748, maxWidth: .infinity, maxHeight: .infinity)
            .clipped()
        }
        .ignoresSafeArea(.container, edges: .top)
        .frame(minWidth: 980, minHeight: 640)
        .onAppear {
            SolarIconCache.shared.prewarmAll()
        }
    }

    private var sidebarContent: some View {
        VStack(spacing: 0) {
            // Brand header aligned cleanly below macOS traffic lights
            HStack(spacing: 10) {
                if let img = Self.cachedBrandIcon {
                    Image(nsImage: img)
                        .resizable()
                        .interpolation(.high)
                        .frame(width: 32, height: 32)
                } else {
                    SolarIconView(.starsMinimalistic, size: 26, color: PureMacTheme.accentStart)
                }

                VStack(alignment: .leading, spacing: 1) {
                    Text("PureMac")
                        .font(.system(size: 15, weight: .bold, design: .rounded))
                    Text("macOS Optimizer")
                        .font(.system(size: 11, weight: .medium))
                        .foregroundStyle(.secondary)
                }
                Spacer()
            }
            .padding(.horizontal, 16)
            .padding(.top, 40)
            .padding(.bottom, 18)

            // Navigation items — crisp Apple System Blue active pill, zero focus ring
            VStack(spacing: 3) {
                ForEach(SidebarSection.allCases) { section in
                    sidebarRow(section)
                }
            }
            .padding(.horizontal, 10)

            Spacer(minLength: 8)

            // Organically integrated recessed telemetry footer
            SidebarTelemetryFooter(appState: appState)
                .padding(.horizontal, 12)
                .padding(.bottom, 14)
        }
    }

    private func sidebarRow(_ section: SidebarSection) -> some View {
        let isSelected = appState.selectedSection == section
        return Button {
            guard appState.selectedSection != section else { return }
            withAnimation(PureMacMotion.snappy) {
                appState.selectedSection = section
            }
        } label: {
            HStack(spacing: 10) {
                SolarIconView(
                    section.icon,
                    size: 18,
                    color: isSelected ? .white : PureMacTheme.accentStart
                )
                Text(appState.l10n.t(section.titleKey))
                    .font(.system(size: 13, weight: isSelected ? .semibold : .medium))
                    .foregroundStyle(isSelected ? .white : .primary)
                Spacer()
            }
            .padding(.horizontal, 11)
            .padding(.vertical, 8.5)
            .background {
                if isSelected {
                    RoundedRectangle(cornerRadius: 9, style: .continuous)
                        .fill(PureMacTheme.accentStart)
                        .shadow(color: PureMacTheme.accentStart.opacity(0.22), radius: 5, y: 1.5)
                        .matchedGeometryEffect(id: "sidebar-selection-pill", in: sidebarNS)
                }
            }
            .hoverRow(cornerRadius: 9)
            .contentShape(RoundedRectangle(cornerRadius: 9, style: .continuous))
        }
        .buttonStyle(.plain)
        .focusEffectDisabled()
    }

    @ViewBuilder
    private var activeDetailView: some View {
        switch appState.selectedSection {
        case .dashboard:
            DashboardView(appState: appState)
                .transition(.opacity)
        case .ramBooster:
            RamBoosterView(appState: appState)
                .transition(.opacity)
        case .deepClean:
            DeepCleanView(appState: appState)
                .transition(.opacity)
        case .diskLens:
            DiskLensView(appState: appState)
                .transition(.opacity)
        case .uninstaller:
            UninstallerView(appState: appState)
                .transition(.opacity)
        case .monitor:
            SystemMonitorView(appState: appState)
                .transition(.opacity)
        case .settings:
            SettingsView(appState: appState)
                .transition(.opacity)
        }
    }

    private func errorBanner(_ text: String) -> some View {
        HStack(spacing: 10) {
            SolarIconView(.dangerTriangle, size: 17, color: PureMacTheme.coral)
            Text(text)
                .font(.system(size: 12.5, weight: .medium))
                .lineLimit(2)
            Spacer()
            Button {
                withAnimation(PureMacMotion.snappy) {
                    appState.statusBannerError = nil
                }
            } label: {
                SolarIconView(.closeCircle, size: 16, color: .secondary)
            }
            .buttonStyle(.plain)
            .focusEffectDisabled()
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 10)
        .background(PureMacTheme.coral.opacity(0.12))
    }
}

private struct SidebarTelemetryFooter: View {
    let appState: AppState
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        let mem = appState.snapshot.memory
        let disk = appState.snapshot.disk
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                SolarIconView(.cpuBolt, size: 14, color: PureMacTheme.accentStart)
                Text("RAM")
                    .font(.system(size: 11.5, weight: .semibold))
                    .foregroundStyle(.secondary)
                Spacer()
                Text(String(format: "%.0f%%", mem.usedPercentage))
                    .font(.system(size: 11.5, weight: .bold, design: .rounded))
                    .monospacedDigit()
                    .foregroundStyle(pressureColor(mem.pressureLevel))
                    .contentTransition(.numericText())
            }
            ProgressView(value: mem.usedPercentage, total: 100)
                .tint(pressureColor(mem.pressureLevel))
                .animation(PureMacMotion.smooth, value: mem.usedPercentage)

            HStack {
                SolarIconView(.ssdRound, size: 14, color: PureMacTheme.accentEnd)
                Text(appState.l10n.language == .vietnamese ? "Ổ đĩa trống" : "Disk Free")
                    .font(.system(size: 11.5, weight: .semibold))
                    .foregroundStyle(.secondary)
                Spacer()
                Text(ByteFormatting.format(disk.availableBytes))
                    .font(.system(size: 11.5, weight: .bold, design: .rounded))
                    .monospacedDigit()
                    .contentTransition(.numericText())
            }
        }
        .padding(12)
        .background(
            RoundedRectangle(cornerRadius: 11, style: .continuous)
                .fill(Color.primary.opacity(colorScheme == .dark ? 0.06 : 0.04))
                .overlay(
                    RoundedRectangle(cornerRadius: 11, style: .continuous)
                        .strokeBorder(Color.primary.opacity(0.06), lineWidth: 0.6)
                )
        )
    }

    private func pressureColor(_ level: MemoryPressureLevel) -> Color {
        switch level {
        case .normal: return PureMacTheme.emerald
        case .warning: return PureMacTheme.amber
        case .critical: return PureMacTheme.coral
        }
    }
}
