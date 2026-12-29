import AppKit
import PureMacCore
import SwiftUI

/// Mole-Desktop inspired horizontal top navigation shell with 100% Apple SwiftUI craft & logo-matched palette.
public struct MainWindowView: View {
    @Bindable var appState: AppState
    @Namespace private var topNavNS
    @Environment(\.colorScheme) private var colorScheme

    private static let primarySections: [SidebarSection] = [
        .dashboard, .ramBooster, .deepClean, .diskLens, .uninstaller, .monitor
    ]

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
        ZStack {
            PureMacTheme.canvasBackground(for: colorScheme)
                .ignoresSafeArea()

            VStack(spacing: 0) {
                topNavigationBar

                Rectangle()
                    .fill(PureMacTheme.hairlineBorder(for: colorScheme))
                    .frame(height: 0.75)

                if let err = appState.statusBannerError {
                    errorBanner(err)
                        .transition(.move(edge: .top).combined(with: .opacity))
                }

                activeDetailView
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .clipped()
            }
        }
        .ignoresSafeArea(.container, edges: .top)
        .frame(minWidth: 980, minHeight: 660)
        .onAppear {
            SolarIconCache.shared.prewarmAll()
        }
    }

    private var topNavigationBar: some View {
        HStack(spacing: 12) {
            // Left: space for native macOS traffic lights + crisp PureMac brand lockup
            HStack(spacing: 8) {
                if let img = Self.cachedBrandIcon {
                    Image(nsImage: img)
                        .resizable()
                        .interpolation(.high)
                        .frame(width: 26, height: 26)
                }
                Text("PureMac")
                    .font(.system(size: 14, weight: .bold, design: .rounded))
                    .foregroundStyle(.primary)
            }
            .padding(.leading, 76) // Clear native red/yellow/green window controls cleanly

            Spacer(minLength: 10)

            // Center: Mole-style horizontal navigation bar with smooth matchedGeometryEffect indicator
            HStack(spacing: 3) {
                ForEach(Self.primarySections) { section in
                    topNavButton(section)
                }
            }
            .padding(4)
            .background(
                RoundedRectangle(cornerRadius: PureMacRadius.panel, style: .continuous)
                    .fill(Color.primary.opacity(colorScheme == .dark ? 0.08 : 0.045))
                    .overlay(
                        RoundedRectangle(cornerRadius: PureMacRadius.panel, style: .continuous)
                            .strokeBorder(PureMacTheme.hairlineBorder(for: colorScheme), lineWidth: 0.6)
                    )
            )

            Spacer(minLength: 10)

            // Right: isolated live RAM/Disk compact chip + Settings gear
            HStack(spacing: 8) {
                TopBarTelemetryChip(appState: appState)

                let isSettings = appState.selectedSection == .settings
                Button {
                    withAnimation(PureMacMotion.snappy) {
                        appState.selectedSection = .settings
                    }
                } label: {
                    SolarIconView(.settings, size: 17, color: isSettings ? .white : .secondary)
                        .frame(width: 32, height: 32)
                        .background {
                            RoundedRectangle(cornerRadius: PureMacRadius.control, style: .continuous)
                                .fill(isSettings ? AnyShapeStyle(PureMacTheme.primaryGradient) : AnyShapeStyle(Color.primary.opacity(colorScheme == .dark ? 0.07 : 0.045)))
                                .overlay(
                                    RoundedRectangle(cornerRadius: PureMacRadius.control, style: .continuous)
                                        .strokeBorder(isSettings ? Color.clear : PureMacTheme.hairlineBorder(for: colorScheme), lineWidth: 0.6)
                                )
                        }
                }
                .buttonStyle(.plain)
                .focusEffectDisabled()
                .help(appState.l10n.t("nav.settings"))
            }
            .padding(.trailing, 16)
        }
        .frame(height: 58)
        .background(PureMacTheme.headerBackground(for: colorScheme))
        .background(.ultraThinMaterial)
    }

    private func topNavButton(_ section: SidebarSection) -> some View {
        let isSelected = appState.selectedSection == section
        return Button {
            guard appState.selectedSection != section else { return }
            withAnimation(PureMacMotion.snappy) {
                appState.selectedSection = section
            }
        } label: {
            HStack(spacing: 6) {
                SolarIconView(
                    section.icon,
                    size: 16,
                    color: isSelected ? .white : PureMacTheme.logoBlue
                )
                Text(appState.l10n.t(section.titleKey))
                    .font(.system(size: 12.5, weight: isSelected ? .semibold : .medium))
                    .foregroundStyle(isSelected ? .white : .primary)
                    .lineLimit(1)
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 7)
            .background {
                if isSelected {
                    RoundedRectangle(cornerRadius: PureMacRadius.control - 1, style: .continuous)
                        .fill(PureMacTheme.primaryGradient)
                        .shadow(color: PureMacTheme.logoBlue.opacity(0.26), radius: 6, y: 2)
                        .matchedGeometryEffect(id: "top-nav-active", in: topNavNS)
                }
            }
            .hoverRow(cornerRadius: PureMacRadius.control - 1)
            .contentShape(RoundedRectangle(cornerRadius: PureMacRadius.control - 1, style: .continuous))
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
        .padding(.horizontal, 18)
        .padding(.vertical, 10)
        .background(PureMacTheme.coral.opacity(0.11))
    }
}

/// Isolated compact live RAM/Disk status badge in top-right header (never causes top nav buttons to re-render).
private struct TopBarTelemetryChip: View {
    let appState: AppState
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        let mem = appState.snapshot.memory
        let disk = appState.snapshot.disk
        HStack(spacing: 10) {
            HStack(spacing: 5) {
                Circle()
                    .fill(pressureColor(mem.pressureLevel))
                    .frame(width: 7, height: 7)
                Text("RAM \(String(format: "%.0f%%", mem.usedPercentage))")
                    .font(.system(size: 11.5, weight: .semibold, design: .rounded))
                    .monospacedDigit()
                    .contentTransition(.numericText())
            }

            Rectangle()
                .fill(PureMacTheme.hairlineBorder(for: colorScheme, emphasized: true))
                .frame(width: 1, height: 12)

            Text(ByteFormatting.format(disk.availableBytes))
                .font(.system(size: 11.5, weight: .semibold, design: .rounded))
                .foregroundStyle(.secondary)
                .monospacedDigit()
                .contentTransition(.numericText())
        }
        .padding(.horizontal, 10)
        .frame(height: 32)
        .background(
            RoundedRectangle(cornerRadius: PureMacRadius.control, style: .continuous)
                .fill(Color.primary.opacity(colorScheme == .dark ? 0.07 : 0.045))
                .overlay(
                    RoundedRectangle(cornerRadius: PureMacRadius.control, style: .continuous)
                        .strokeBorder(PureMacTheme.hairlineBorder(for: colorScheme), lineWidth: 0.6)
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
