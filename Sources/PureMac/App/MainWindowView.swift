import AppKit
import PureMacCore
import SwiftUI

public struct MainWindowView: View {
    @Bindable var appState: AppState
    @Namespace private var sidebarNS
    @State private var mountedSections: Set<SidebarSection> = [.dashboard]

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
        NavigationSplitView {
            sidebarContent
                .navigationSplitViewColumnWidth(min: 224, ideal: 240, max: 270)
        } detail: {
            ZStack {
                ambientBackground
                VStack(spacing: 0) {
                    if let err = appState.statusBannerError {
                        errorBanner(err)
                            .transition(.move(edge: .top).combined(with: .opacity))
                    }
                    // Retained GPU-composited deck: switching visited sections never rebuilds views or stalls 120Hz!
                    ZStack {
                        ForEach(SidebarSection.allCases) { section in
                            if mountedSections.contains(section) {
                                let isActive = appState.selectedSection == section
                                sectionView(for: section)
                                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                                    .opacity(isActive ? 1 : 0)
                                    .offset(y: isActive ? 0 : 6)
                                    .allowsHitTesting(isActive)
                                    .zIndex(isActive ? 1 : 0)
                                    .accessibilityHidden(!isActive)
                            }
                        }
                    }
                }
            }
        }
        .navigationSplitViewStyle(.balanced)
        .frame(minWidth: 980, minHeight: 640)
        .onChange(of: appState.selectedSection) { _, newValue in
            mountedSections.insert(newValue)
        }
        .task {
            SolarIconCache.shared.prewarmAll()
            mountedSections.insert(appState.selectedSection)
            // Stagger-mount remaining sections gently right after launch so even the VERY FIRST click on any tab is 0ms instant!
            for section in SidebarSection.allCases where !mountedSections.contains(section) {
                try? await Task.sleep(for: .milliseconds(120))
                mountedSections.insert(section)
            }
        }
    }

    private var sidebarContent: some View {
        VStack(spacing: 0) {
            // App Brand Header
            HStack(spacing: 11) {
                if let img = Self.cachedBrandIcon {
                    Image(nsImage: img)
                        .resizable()
                        .interpolation(.high)
                        .frame(width: 34, height: 34)
                } else {
                    SolarIconView(.starsMinimalistic, size: 28, color: PureMacTheme.accentStart)
                }

                VStack(alignment: .leading, spacing: 1) {
                    Text("PureMac")
                        .font(.system(size: 16, weight: .bold, design: .rounded))
                    Text("macOS Optimizer")
                        .font(.system(size: 11, weight: .medium))
                        .foregroundStyle(.secondary)
                }
                Spacer()
            }
            .padding(.horizontal, 16)
            .padding(.top, 14)
            .padding(.bottom, 16)

            // Navigation items
            ScrollView {
                VStack(spacing: 4) {
                    ForEach(SidebarSection.allCases) { section in
                        sidebarRow(section)
                    }
                }
                .padding(.horizontal, 10)
            }

            Spacer(minLength: 8)

            // Isolated live telemetry footer so 1.5s ticks NEVER re-render MainWindowView or sidebar buttons!
            SidebarTelemetryFooter(appState: appState)
                .padding(.horizontal, 12)
                .padding(.bottom, 14)
        }
    }

    private func sidebarRow(_ section: SidebarSection) -> some View {
        let isSelected = appState.selectedSection == section
        return Button {
            mountedSections.insert(section)
            withAnimation(PureMacMotion.snappy) {
                appState.selectedSection = section
            }
        } label: {
            HStack(spacing: 10) {
                SolarIconView(
                    section.icon,
                    size: 19,
                    color: isSelected ? .white : PureMacTheme.accentStart
                )
                Text(appState.l10n.t(section.titleKey))
                    .font(.system(size: 13.5, weight: isSelected ? .semibold : .medium))
                    .foregroundStyle(isSelected ? .white : .primary)
                Spacer()
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 9)
            .background {
                if isSelected {
                    RoundedRectangle(cornerRadius: 11, style: .continuous)
                        .fill(PureMacTheme.primaryGradient)
                        .shadow(color: PureMacTheme.accentStart.opacity(0.26), radius: 7, y: 2)
                        .matchedGeometryEffect(id: "sidebar-selection-pill", in: sidebarNS)
                }
            }
            .hoverRow(cornerRadius: 11)
            .contentShape(RoundedRectangle(cornerRadius: 11, style: .continuous))
        }
        .buttonStyle(.plain)
    }

    @ViewBuilder
    private func sectionView(for section: SidebarSection) -> some View {
        switch section {
        case .dashboard:
            DashboardView(appState: appState)
        case .ramBooster:
            RamBoosterView(appState: appState)
        case .deepClean:
            DeepCleanView(appState: appState)
        case .diskLens:
            DiskLensView(appState: appState)
        case .uninstaller:
            UninstallerView(appState: appState)
        case .monitor:
            SystemMonitorView(appState: appState)
        case .settings:
            SettingsView(appState: appState)
        }
    }

    private var ambientBackground: some View {
        ZStack {
            Color(nsColor: .windowBackgroundColor)
            RadialGradient(
                colors: [PureMacTheme.accentStart.opacity(0.065), .clear],
                center: .topTrailing,
                startRadius: 20,
                endRadius: 520
            )
            RadialGradient(
                colors: [PureMacTheme.accentEnd.opacity(0.05), .clear],
                center: .bottomLeading,
                startRadius: 20,
                endRadius: 480
            )
        }
        .ignoresSafeArea()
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
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 10)
        .background(PureMacTheme.coral.opacity(0.12))
    }
}

private struct SidebarTelemetryFooter: View {
    let appState: AppState

    var body: some View {
        let mem = appState.snapshot.memory
        let disk = appState.snapshot.disk
        GlassCard(padding: 12, cornerRadius: 14) {
            VStack(alignment: .leading, spacing: 8) {
                HStack {
                    SolarIconView(.cpuBolt, size: 15, color: PureMacTheme.accentStart)
                    Text("RAM")
                        .font(.system(size: 11.5, weight: .semibold))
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
                    SolarIconView(.ssdRound, size: 15, color: PureMacTheme.cyan)
                    Text(appState.l10n.language == .vietnamese ? "Ổ đĩa trống" : "Disk Free")
                        .font(.system(size: 11.5, weight: .semibold))
                    Spacer()
                    Text(ByteFormatting.format(disk.availableBytes))
                        .font(.system(size: 11.5, weight: .bold, design: .rounded))
                        .monospacedDigit()
                        .contentTransition(.numericText())
                }
            }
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
