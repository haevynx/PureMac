import AppKit
import PureMacCore
import SwiftUI

@MainActor
private final class WorkspaceAppIconCache {
    static let shared = WorkspaceAppIconCache()
    private var cache: [String: NSImage] = [:]

    func icon(for path: String) -> NSImage {
        if let existing = cache[path] {
            return existing
        }
        let img = NSWorkspace.shared.icon(forFile: path)
        img.size = NSSize(width: 48, height: 48)
        cache[path] = img
        return img
    }
}

public struct UninstallerView: View {
    @Bindable var appState: AppState
    @State private var searchText = ""
    @State private var selectedAppID: String?
    @State private var pendingAction: (InstalledApp, UninstallMode)?
    @State private var lastUninstallBanner: String?
    @Namespace private var appListNS

    public init(appState: AppState) {
        self.appState = appState
    }

    private var filteredAppIndices: [Int] {
        appState.installedApps.indices.filter { idx in
            let app = appState.installedApps[idx]
            return searchText.isEmpty ||
                app.name.localizedCaseInsensitiveContains(searchText) ||
                app.bundleIdentifier.localizedCaseInsensitiveContains(searchText)
        }
    }

    public var body: some View {
        VStack(spacing: 16) {
            HStack {
                VStack(alignment: .leading, spacing: 4) {
                    Text(appState.l10n.t("uninst.title"))
                        .font(.system(size: 28, weight: .bold, design: .rounded))
                    Text(appState.l10n.t("uninst.subtitle"))
                        .font(.system(size: 13.5))
                        .foregroundStyle(.secondary)
                }
                Spacer()
                Button {
                    Task { await appState.scanInstalledApps() }
                } label: {
                    HStack(spacing: 6) {
                        if appState.isScanningApps {
                            ProgressView().controlSize(.small)
                        } else {
                            SolarIconView(.refresh, size: 15, color: .primary)
                        }
                        Text(appState.l10n.t("common.refresh"))
                    }
                    .padding(.horizontal, 12)
                    .padding(.vertical, 7)
                    .background(Color.primary.opacity(0.07), in: Capsule())
                }
                .buttonStyle(.plain)
            }

            if let msg = lastUninstallBanner {
                GlassCard(padding: 12) {
                    HStack {
                        SolarIconView(.checkCircle, size: 20, color: PureMacTheme.emerald)
                        Text(msg).font(.system(size: 13, weight: .medium))
                        Spacer()
                    }
                }
            }

            HStack(spacing: 16) {
                // Left searchable app list
                GlassCard(padding: 0) {
                    VStack(spacing: 0) {
                        HStack(spacing: 8) {
                            SolarIconView(.search, size: 15, color: .secondary)
                            TextField(appState.l10n.t("uninst.search"), text: $searchText)
                                .textFieldStyle(.plain)
                        }
                        .padding(12)
                        Divider().opacity(0.45)

                        ScrollView {
                            LazyVStack(spacing: 2) {
                                ForEach(filteredAppIndices, id: \.self) { idx in
                                    let app = appState.installedApps[idx]
                                    let isSelected = selectedAppID == app.id
                                    Button {
                                        withAnimation(PureMacMotion.snappy) {
                                            selectedAppID = app.id
                                        }
                                    } label: {
                                        HStack(spacing: 10) {
                                            Image(nsImage: WorkspaceAppIconCache.shared.icon(for: app.bundleURL.path))
                                                .resizable()
                                                .frame(width: 30, height: 30)
                                            VStack(alignment: .leading, spacing: 1) {
                                                Text(app.name)
                                                    .font(.system(size: 13, weight: .semibold))
                                                    .foregroundStyle(isSelected ? .white : .primary)
                                                    .lineLimit(1)
                                                Text("\(app.leftovers.count) leftovers")
                                                    .font(.system(size: 11))
                                                    .foregroundStyle(isSelected ? .white.opacity(0.8) : .secondary)
                                            }
                                            Spacer()
                                            Text(ByteFormatting.format(app.totalSizeBytes))
                                                .font(.system(size: 12, weight: .bold, design: .rounded))
                                                .monospacedDigit()
                                                .foregroundStyle(isSelected ? .white : .secondary)
                                        }
                                        .padding(.horizontal, 12)
                                        .padding(.vertical, 8)
                                        .background {
                                            if isSelected {
                                                RoundedRectangle(cornerRadius: 10, style: .continuous)
                                                    .fill(PureMacTheme.primaryGradient)
                                                    .matchedGeometryEffect(id: "app-list-pill", in: appListNS)
                                            }
                                        }
                                        .hoverRow(cornerRadius: 10)
                                    }
                                    .buttonStyle(.plain)
                                }
                            }
                            .padding(8)
                        }
                    }
                }
                .frame(width: 290)

                // Right detail pane
                GlassCard(padding: 0) {
                    if let idx = appState.installedApps.firstIndex(where: { $0.id == selectedAppID }) {
                        appDetailPane(appIndex: idx)
                    } else {
                        VStack(spacing: 10) {
                            Spacer()
                            SolarIconView(.boxMinimalistic, size: 48, color: PureMacTheme.accentStart)
                            Text(appState.l10n.language == .vietnamese ? "Chọn một ứng dụng để xem tệp đi kèm" : "Select an application to inspect leftovers")
                                .foregroundStyle(.secondary)
                            Spacer()
                        }
                        .frame(maxWidth: .infinity)
                    }
                }
            }
        }
        .padding(26)
        .onChange(of: appState.selectedSection) { _, newSection in
            if newSection == .uninstaller && appState.installedApps.isEmpty && !appState.isScanningApps {
                Task {
                    try? await Task.sleep(for: .milliseconds(200))
                    await appState.scanInstalledApps()
                    selectedAppID = appState.installedApps.first?.id
                }
            }
        }
        .confirmationDialog(
            pendingAction?.1 == .uninstall ? appState.l10n.t("uninst.uninstall") : appState.l10n.t("uninst.reset"),
            isPresented: Binding(
                get: { pendingAction != nil },
                set: { if !$0 { pendingAction = nil } }
            )
        ) {
            if let (app, mode) = pendingAction {
                Button(mode == .uninstall ? appState.l10n.t("uninst.uninstall") : appState.l10n.t("uninst.reset"), role: .destructive) {
                    Task {
                        if let res = await appState.uninstallApp(app, mode: mode) {
                            if !res.failedItems.isEmpty {
                                appState.statusBannerError = res.failedItems.first?.reason ?? "Failed to remove \(app.name)"
                            }
                            if res.deletedCount + res.trashedCount > 0 {
                                lastUninstallBanner = "\(app.name): \(ByteFormatting.format(res.freedBytes)) freed (\(res.failedItems.count) failed)"
                            }
                            selectedAppID = appState.installedApps.first?.id
                        }
                    }
                }
            }
            Button(appState.l10n.t("common.cancel"), role: .cancel) {}
        }
    }

    private func appDetailPane(appIndex: Int) -> some View {
        let app = appState.installedApps[appIndex]
        return VStack(spacing: 0) {
            HStack(spacing: 14) {
                Image(nsImage: WorkspaceAppIconCache.shared.icon(for: app.bundleURL.path))
                    .resizable()
                    .frame(width: 48, height: 48)
                VStack(alignment: .leading, spacing: 3) {
                    Text(app.name).font(.system(size: 18, weight: .bold, design: .rounded))
                    Text("\(app.bundleIdentifier) • v\(app.version)")
                        .font(.system(size: 12, design: .monospaced))
                        .foregroundStyle(.secondary)
                }
                Spacer()
                VStack(alignment: .trailing, spacing: 2) {
                    Text(ByteFormatting.format(app.totalSizeBytes))
                        .font(.system(size: 18, weight: .bold, design: .rounded))
                        .monospacedDigit()
                    Text("\(app.leftovers.count) leftovers")
                        .font(.system(size: 11.5))
                        .foregroundStyle(.secondary)
                }
            }
            .padding(18)

            Divider().opacity(0.45)

            ScrollView {
                VStack(alignment: .leading, spacing: 10) {
                    Text(appState.l10n.t("uninst.bundle"))
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundStyle(.secondary)
                    HStack {
                        Text(app.bundleURL.path).font(.system(size: 12, design: .monospaced))
                        Spacer()
                        Text(ByteFormatting.format(app.bundleSizeBytes)).font(.system(size: 12.5, weight: .semibold)).monospacedDigit()
                    }
                    .padding(10)
                    .background(Color.primary.opacity(0.04), in: RoundedRectangle(cornerRadius: 10))

                    Text(appState.l10n.t("uninst.leftovers"))
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundStyle(.secondary)
                        .padding(.top, 6)

                    if app.leftovers.isEmpty {
                        Text(appState.l10n.t("common.empty")).foregroundStyle(.secondary).font(.system(size: 12.5))
                    } else {
                        ForEach($appState.installedApps[appIndex].leftovers) { $item in
                            HStack(spacing: 10) {
                                Toggle("", isOn: $item.isSelected).labelsHidden().toggleStyle(.checkbox)
                                VStack(alignment: .leading, spacing: 2) {
                                    HStack(spacing: 6) {
                                        Text(item.categoryLabel).font(.system(size: 12.5, weight: .semibold))
                                        if item.requiresAdmin {
                                            PillBadge(appState.l10n.t("clean.admin_required"), color: PureMacTheme.amber, icon: .lockKeyhole)
                                        }
                                    }
                                    Text(item.path.path).font(.system(size: 11, design: .monospaced)).foregroundStyle(.secondary).lineLimit(1)
                                }
                                Spacer()
                                Text(ByteFormatting.format(item.sizeBytes))
                                    .font(.system(size: 12.5, weight: .semibold, design: .rounded))
                                    .monospacedDigit()
                            }
                            .padding(.vertical, 4)
                            Divider().opacity(0.35)
                        }
                    }
                }
                .padding(18)
            }

            Divider().opacity(0.45)

            HStack {
                Button {
                    pendingAction = (app, .resetApp)
                } label: {
                    HStack(spacing: 6) {
                        SolarIconView(.restart, size: 15, color: .primary)
                        Text(appState.l10n.t("uninst.reset"))
                    }
                    .padding(.horizontal, 14)
                    .padding(.vertical, 8)
                    .background(Color.primary.opacity(0.08), in: Capsule())
                }
                .buttonStyle(.plain)
                .disabled(app.leftovers.filter(\.isSelected).isEmpty || appState.isUninstallingApp)

                Spacer()

                Button {
                    pendingAction = (app, .uninstall)
                } label: {
                    HStack(spacing: 7) {
                        SolarIconView(.trashBin, size: 16, color: .white)
                        Text(appState.l10n.t("uninst.uninstall"))
                    }
                }
                .buttonStyle(PrimaryGlassButtonStyle(gradient: LinearGradient(colors: [PureMacTheme.coral, Color.orange], startPoint: .leading, endPoint: .trailing)))
                .disabled(appState.isUninstallingApp)
            }
            .padding(16)
        }
    }
}
