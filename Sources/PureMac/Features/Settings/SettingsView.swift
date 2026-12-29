import AppKit
import PureMacCore
import SwiftUI

public struct SettingsView: View {
    @Bindable var appState: AppState
    @Environment(\.colorScheme) private var colorScheme

    public init(appState: AppState) {
        self.appState = appState
    }

    public var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                Text(appState.l10n.t("set.title"))
                    .font(.system(size: 24, weight: .bold, design: .rounded))
                    .tracking(-0.3)

                // Language & Menu Bar
                GlassCard(padding: 20) {
                    VStack(alignment: .leading, spacing: 16) {
                        HStack {
                            SolarIconView(.globe, size: 20, color: PureMacTheme.accentStart)
                            Text(appState.l10n.t("set.language"))
                                .font(.system(size: 14.5, weight: .semibold))
                            Spacer()
                            FluidSegmentedControl(
                                options: AppLanguage.allCases,
                                selection: Binding(
                                    get: { appState.l10n.language },
                                    set: { appState.l10n.language = $0 }
                                )
                            ) { lang in
                                lang.displayName
                            }
                        }

                        Divider().opacity(0.4)

                        VStack(alignment: .leading, spacing: 12) {
                            HStack(spacing: 8) {
                                SolarIconView(.widget5, size: 20, color: PureMacTheme.logoSky)
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(appState.l10n.t("set.menubar"))
                                        .font(.system(size: 14.5, weight: .semibold))
                                    Text(appState.l10n.t("set.menubar.hint"))
                                        .font(.system(size: 11.5))
                                        .foregroundStyle(.secondary)
                                }
                                Spacer()
                            }

                            HStack(spacing: 8) {
                                menuBarTogglePill(
                                    title: appState.l10n.t("set.menubar.icon"),
                                    icon: .widget5,
                                    isActive: appState.menuBarMetrics.isEmpty
                                ) {
                                    withAnimation(PureMacMotion.snappy) {
                                        appState.clearMenuBarMetrics()
                                    }
                                }

                                ForEach(MenuBarMetric.allCases) { metric in
                                    menuBarTogglePill(
                                        title: appState.l10n.t(metric.titleKey),
                                        icon: metric.icon,
                                        isActive: appState.menuBarMetrics.contains(metric)
                                    ) {
                                        withAnimation(PureMacMotion.snappy) {
                                            appState.toggleMenuBarMetric(metric)
                                        }
                                    }
                                }
                                Spacer(minLength: 0)
                            }
                        }
                    }
                }

                // Full Disk Access
                GlassCard(padding: 20) {
                    VStack(alignment: .leading, spacing: 12) {
                        HStack(spacing: 10) {
                            SolarIconView(
                                appState.hasFullDiskAccess ? .shieldCheck : .dangerTriangle,
                                size: 24,
                                color: appState.hasFullDiskAccess ? PureMacTheme.emerald : PureMacTheme.amber
                            )
                            VStack(alignment: .leading, spacing: 2) {
                                Text(appState.l10n.t("set.fda"))
                                    .font(.system(size: 15, weight: .semibold))
                                Text(appState.hasFullDiskAccess ? appState.l10n.t("set.fda.granted") : appState.l10n.t("set.fda.missing"))
                                    .font(.system(size: 12.5))
                                    .foregroundStyle(.secondary)
                            }
                            Spacer()
                        }

                        HStack(spacing: 10) {
                            Button {
                                NSWorkspace.shared.open(appState.fdaChecker.systemSettingsURL)
                            } label: {
                                HStack(spacing: 6) {
                                    Text(appState.l10n.t("set.fda.open"))
                                    SolarIconView(.arrowRightUp, size: 14, color: .white)
                                }
                            }
                            .buttonStyle(PrimaryGlassButtonStyle())

                            Button(appState.l10n.t("set.refresh")) {
                                appState.refreshPermissions()
                            }
                            .buttonStyle(SecondaryGlassButtonStyle())
                            .focusEffectDisabled()
                        }
                    }
                }

                // Workspace Roots
                GlassCard(padding: 20) {
                    VStack(alignment: .leading, spacing: 12) {
                        HStack {
                            SolarIconView(.codeSquare, size: 20, color: PureMacTheme.emerald)
                            Text(appState.l10n.t("set.workspaces"))
                                .font(.system(size: 15, weight: .semibold))
                            Spacer()
                            Button {
                                addWorkspaceFolder()
                            } label: {
                                HStack(spacing: 5) {
                                    SolarIconView(.addFolder, size: 15, color: PureMacTheme.logoBlue)
                                    Text(appState.l10n.t("set.add_folder"))
                                }
                            }
                            .buttonStyle(SecondaryGlassButtonStyle())
                            .focusEffectDisabled()
                        }

                        if appState.workspaceRoots.isEmpty {
                            Text(appState.l10n.t("common.empty")).foregroundStyle(.secondary)
                        } else {
                            ForEach(appState.workspaceRoots, id: \.path) { folder in
                                HStack {
                                    SolarIconView(.folderFiles, size: 16, color: .secondary)
                                    Text(folder.path)
                                        .font(.system(size: 12.5, design: .monospaced))
                                    Spacer()
                                    Button {
                                        appState.workspaceRoots.removeAll { $0.path == folder.path }
                                    } label: {
                                        SolarIconView(.closeCircle, size: 15, color: PureMacTheme.coral)
                                    }
                                    .buttonStyle(.plain)
                                }
                                .padding(.vertical, 4)
                                Divider().opacity(0.35)
                            }
                        }
                    }
                }
            }
            .frame(maxWidth: 1080, alignment: .leading)
            .padding(.horizontal, 28)
            .padding(.top, 22)
            .padding(.bottom, 26)
            .frame(maxWidth: .infinity)
        }
        .onAppear {
            appState.refreshPermissions()
        }
    }

    private func menuBarTogglePill(
        title: String,
        icon: SolarIconName,
        isActive: Bool,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            HStack(spacing: 6) {
                SolarIconView(icon, size: 13.5, color: isActive ? .white : .secondary)
                Text(title)
                    .font(.system(size: 12.5, weight: isActive ? .semibold : .medium))
                    .foregroundStyle(isActive ? Color.white : Color.primary.opacity(0.8))
            }
            .padding(.horizontal, 13)
            .padding(.vertical, 7.5)
            .background {
                if isActive {
                    Capsule()
                        .fill(PureMacTheme.primaryGradient)
                        .shadow(color: PureMacTheme.logoBlue.opacity(0.24), radius: 5, y: 2)
                } else {
                    Capsule()
                        .fill(Color.primary.opacity(colorScheme == .dark ? 0.065 : 0.045))
                        .overlay(
                            Capsule()
                                .strokeBorder(PureMacTheme.hairlineBorder(for: colorScheme), lineWidth: 0.65)
                        )
                }
            }
        }
        .buttonStyle(.plain)
        .focusEffectDisabled()
    }

    private func addWorkspaceFolder() {
        let panel = NSOpenPanel()
        panel.canChooseDirectories = true
        panel.canChooseFiles = false
        panel.allowsMultipleSelection = false
        if panel.runModal() == .OK, let url = panel.url {
            if !appState.workspaceRoots.contains(where: { $0.path == url.path }) {
                appState.workspaceRoots.append(url)
            }
        }
    }
}
