import AppKit
import PureMacCore
import SwiftUI

/// Mathematically centered Apple-Design horizontal top navigation shell (Mole-inspired, 100% Capsule pills).
public struct MainWindowView: View {
    @Bindable var appState: AppState
    @Namespace private var topNavNS
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.openWindow) private var openWindow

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
        VStack(spacing: 0) {
            topNavigationBar

            if let err = appState.statusBannerError {
                errorBanner(err)
                    .transition(.move(edge: .top).combined(with: .opacity))
            }

            activeDetailView
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .clipped()
        }
        .overlay(alignment: .bottom) {
            if let toast = appState.currentToast {
                ToastBannerView(toast: toast) {
                    appState.dismissToast()
                }
                .padding(.horizontal, 24)
                .padding(.bottom, 22)
                .transition(
                    .asymmetric(
                        insertion: .move(edge: .bottom).combined(with: .opacity).combined(with: .scale(scale: 0.94)),
                        removal: .opacity.combined(with: .scale(scale: 0.96))
                    )
                )
                .zIndex(100)
            }
        }
        .animation(PureMacMotion.snappy, value: appState.currentToast?.id)
        .frame(minWidth: 1020, minHeight: 680)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background {
            PureMacTheme.atmosphericCanvas(for: colorScheme)
                .ignoresSafeArea(.all)
        }
        .ignoresSafeArea(.container, edges: .all)
        .onAppear {
            SolarIconCache.shared.prewarmAll()
            appState.openMainWindowAction = { openWindow(id: "main") }
        }
    }

    private var topNavigationBar: some View {
        ZStack {
            // Left & Right edge controls
            HStack {
                HStack(spacing: 8) {
                    if let img = Self.cachedBrandIcon {
                        Image(nsImage: img)
                            .resizable()
                            .interpolation(.high)
                            .frame(width: 24, height: 24)
                    }
                    Text("PureMac")
                        .font(.system(size: 14, weight: .bold, design: .rounded))
                        .foregroundStyle(.primary)
                }
                .padding(.leading, 78)

                Spacer()

                HStack(spacing: 8) {
                    TopBarTelemetryChip(appState: appState)

                    let isSettings = appState.selectedSection == .settings
                    Button {
                        withAnimation(PureMacMotion.snappy) {
                            appState.selectedSection = .settings
                        }
                    } label: {
                        SolarIconView(.settings, size: 16, color: isSettings ? .white : .secondary)
                            .frame(width: 34, height: 34)
                            .background {
                                Circle()
                                    .fill(
                                        isSettings
                                            ? AnyShapeStyle(PureMacTheme.primaryGradient)
                                            : AnyShapeStyle(Color.primary.opacity(colorScheme == .dark ? 0.08 : 0.048))
                                    )
                                    .overlay(
                                        Circle()
                                            .strokeBorder(isSettings ? Color.clear : PureMacTheme.hairlineBorder(for: colorScheme), lineWidth: 0.6)
                                    )
                            }
                    }
                    .buttonStyle(.plain)
                    .focusEffectDisabled()
                    .help(appState.l10n.t("nav.settings"))
                }
                .padding(.trailing, 18)
            }

            // Dead-center Apple Design floating Capsule Navigation Pill
            HStack(spacing: 2) {
                ForEach(Self.primarySections) { section in
                    topNavButton(section)
                }
            }
            .padding(4)
            .background(
                Capsule()
                    .fill(PureMacTheme.cardSurface(for: colorScheme).opacity(colorScheme == .dark ? 0.85 : 0.92))
                    .overlay(
                        Capsule()
                            .strokeBorder(PureMacTheme.hairlineBorder(for: colorScheme), lineWidth: 0.75)
                    )
                    .shadow(
                        color: Color(red: 0.02, green: 0.08, blue: 0.22).opacity(colorScheme == .dark ? 0.28 : 0.055),
                        radius: 8,
                        y: 2
                    )
            )
        }
        .frame(height: 46)
        .padding(.top, 6)
        .padding(.bottom, 6)
        .background(Color.clear)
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
                    size: 15,
                    color: isSelected ? .white : PureMacTheme.logoBlue
                )
                Text(appState.l10n.t(section.titleKey))
                    .font(.system(size: 12.5, weight: isSelected ? .semibold : .medium))
                    .foregroundStyle(isSelected ? .white : .primary)
                    .lineLimit(1)
            }
            .padding(.horizontal, 13)
            .padding(.vertical, 7)
            .background {
                if isSelected {
                    Capsule()
                        .fill(PureMacTheme.primaryGradient)
                        .shadow(color: PureMacTheme.logoBlue.opacity(0.28), radius: 6, y: 2)
                        .matchedGeometryEffect(id: "top-nav-active", in: topNavNS)
                }
            }
            .hoverPill()
            .contentShape(Capsule())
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
        .padding(.horizontal, 12)
        .frame(height: 34)
        .background(
            Capsule()
                .fill(Color.primary.opacity(colorScheme == .dark ? 0.08 : 0.048))
                .overlay(
                    Capsule()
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
