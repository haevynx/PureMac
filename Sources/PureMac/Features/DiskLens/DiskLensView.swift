import AppKit
import PureMacCore
import SwiftUI

public struct DiskLensView: View {
    @Bindable var appState: AppState
    @State private var mode: LensMode = .folderMap
    @State private var breadcrumbStack: [DiskNode] = []
    @State private var minSizeMB: Int = 100
    @State private var olderThanDays: Int? = nil
    @State private var nodeToDeletePermanently: DiskNode?

    enum LensMode: String, CaseIterable, Identifiable {
        case folderMap
        case largeFiles
        var id: String { rawValue }
    }

    public init(appState: AppState) {
        self.appState = appState
    }

    private var currentNode: DiskNode? {
        breadcrumbStack.last ?? appState.diskRootNode
    }

    public var body: some View {
        VStack(spacing: 16) {
            // Header
            HStack {
                VStack(alignment: .leading, spacing: 4) {
                    Text(appState.l10n.t("disk.title"))
                        .font(.system(size: 28, weight: .bold, design: .rounded))
                    Text(appState.l10n.t("disk.subtitle"))
                        .font(.system(size: 13.5))
                        .foregroundStyle(.secondary)
                }
                Spacer()

                HStack(spacing: 8) {
                    Button(appState.l10n.t("disk.scan_home")) {
                        breadcrumbStack = []
                        appState.startDiskScan(root: FileManager.default.homeDirectoryForCurrentUser)
                    }
                    .buttonStyle(SecondaryGlassButtonStyle())
                    .focusEffectDisabled()

                    if let ws = appState.workspaceRoots.first {
                        Button(appState.l10n.t("disk.scan_workspace")) {
                            breadcrumbStack = []
                            appState.startDiskScan(root: ws)
                        }
                        .buttonStyle(SecondaryGlassButtonStyle())
                        .focusEffectDisabled()
                    }

                    Button {
                        pickFolderAndScan()
                    } label: {
                        HStack(spacing: 6) {
                            SolarIconView(.folderFiles, size: 15, color: .white)
                            Text(appState.l10n.t("disk.choose_folder"))
                        }
                    }
                    .buttonStyle(PrimaryGlassButtonStyle())
                    .focusEffectDisabled()
                }
            }

            if appState.isDiskScanning {
                GlassCard(padding: 14) {
                    HStack(spacing: 12) {
                        ProgressView().controlSize(.small)
                        Text(
                            appState.l10n.language == .vietnamese
                            ? "Đang quét: \(appState.diskScanFilesCount) tệp • \(ByteFormatting.format(appState.diskScanBytes))"
                            : "Scanning: \(appState.diskScanFilesCount) files • \(ByteFormatting.format(appState.diskScanBytes))"
                        )
                        .font(.system(size: 13, weight: .medium))
                        .monospacedDigit()
                        Spacer()
                        Button(appState.l10n.t("disk.stop_scan")) {
                            appState.cancelDiskScan()
                        }
                        .buttonStyle(CompactGlassButtonStyle())
                        .focusEffectDisabled()
                    }
                }
            }

            if let root = appState.diskRootNode {
                FluidSegmentedControl(
                    options: LensMode.allCases,
                    selection: $mode
                ) { m in
                    m == .folderMap ? appState.l10n.t("disk.tab.lens") : appState.l10n.t("disk.tab.large")
                }
                .frame(maxWidth: .infinity, alignment: .leading)

                Group {
                    if mode == .folderMap, let active = currentNode {
                        folderMapContent(active: active, root: root)
                    } else {
                        largeFilesContent(root: root)
                    }
                }
                .id(mode)
                .transition(.opacity.combined(with: .offset(y: 4)))
            } else if !appState.isDiskScanning {
                VStack(spacing: 14) {
                    Spacer()
                    SolarIconView(.pieChart, size: 58, color: PureMacTheme.accentStart)
                    Text(appState.l10n.language == .vietnamese ? "Chọn thư mục hoặc bấm 'Quét Home' để phân tích ổ đĩa" : "Choose a folder or click 'Scan Home' to visualize storage")
                        .font(.system(size: 15, weight: .semibold, design: .rounded))
                    Spacer()
                }
                .frame(maxWidth: .infinity)
            }
        }
        .padding(.horizontal, 26)
        .padding(.top, 22)
        .padding(.bottom, 26)
        .confirmationDialog(
            appState.l10n.language == .vietnamese ? "Xóa vĩnh viễn mục này?" : "Permanently delete this item?",
            isPresented: Binding(
                get: { nodeToDeletePermanently != nil },
                set: { if !$0 { nodeToDeletePermanently = nil } }
            ),
            presenting: nodeToDeletePermanently
        ) { target in
            Button(appState.l10n.t("disk.delete_perm"), role: .destructive) {
                deleteNode(target, permanent: true)
            }
            Button(appState.l10n.t("common.cancel"), role: .cancel) {}
        } message: { target in
            Text("\(target.url.path) (\(ByteFormatting.format(target.sizeBytes)))")
        }
    }

    private func folderMapContent(active: DiskNode, root: DiskNode) -> some View {
        VStack(spacing: 12) {
            // Breadcrumbs
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 6) {
                    Button(root.name) { breadcrumbStack = [] }
                        .buttonStyle(CompactGlassButtonStyle(isActive: breadcrumbStack.isEmpty))
                        .focusEffectDisabled()
                    ForEach(Array(breadcrumbStack.enumerated()), id: \.element.id) { idx, crumb in
                        SolarIconView(.chevronRight, size: 12, color: .secondary)
                        Button(crumb.name) {
                            breadcrumbStack = Array(breadcrumbStack.prefix(idx + 1))
                        }
                        .buttonStyle(CompactGlassButtonStyle(isActive: idx == breadcrumbStack.count - 1))
                        .focusEffectDisabled()
                    }
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)

            HStack(spacing: 16) {
                GlassCard(padding: 16) {
                    SunburstChartView(node: active) { child in
                        breadcrumbStack.append(child)
                    }
                    .frame(minWidth: 280, maxWidth: 340, minHeight: 280)
                }

                GlassCard(padding: 0) {
                    ScrollView {
                        LazyVStack(spacing: 0) {
                            ForEach(Array(active.children.prefix(80).enumerated()), id: \.element.id) { idx, child in
                                let pct = active.sizeBytes > 0 ? Double(child.sizeBytes) / Double(active.sizeBytes) * 100 : 0
                                HStack(spacing: 10) {
                                    Circle()
                                        .fill(PureMacTheme.chartPalette[idx % PureMacTheme.chartPalette.count])
                                        .frame(width: 9, height: 9)

                                    SolarIconView(child.isDirectory ? .folderFiles : .ssdRound, size: 17, color: child.isDirectory ? PureMacTheme.accentStart : .secondary)

                                    VStack(alignment: .leading, spacing: 1) {
                                        Text(child.name)
                                            .font(.system(size: 13, weight: .semibold))
                                            .lineLimit(1)
                                        Text(String(format: "%.1f%%", pct))
                                            .font(.system(size: 11))
                                            .foregroundStyle(.secondary)
                                    }

                                    Spacer()

                                    Text(ByteFormatting.format(child.sizeBytes))
                                        .font(.system(size: 13, weight: .bold, design: .rounded))
                                        .monospacedDigit()

                                    Button {
                                        NSWorkspace.shared.activateFileViewerSelecting([child.url])
                                    } label: {
                                        SolarIconView(.folderOpen, size: 15, color: .secondary)
                                    }
                                    .buttonStyle(.plain)

                                    Button {
                                        deleteNode(child, permanent: false)
                                    } label: {
                                        SolarIconView(.trashLinear, size: 15, color: PureMacTheme.amber)
                                    }
                                    .buttonStyle(.plain)
                                    .help(appState.l10n.t("disk.move_trash"))

                                    Button {
                                        nodeToDeletePermanently = child
                                    } label: {
                                        SolarIconView(.closeCircle, size: 15, color: PureMacTheme.coral)
                                    }
                                    .buttonStyle(.plain)
                                    .help(appState.l10n.t("disk.delete_perm"))
                                }
                                .padding(.horizontal, 14)
                                .padding(.vertical, 9)
                                .hoverRow(cornerRadius: 8)
                                .contentShape(Rectangle())
                                .onTapGesture {
                                    if child.isDirectory && !child.children.isEmpty {
                                        withAnimation(PureMacMotion.snappy) {
                                            breadcrumbStack.append(child)
                                        }
                                    }
                                }
                                Divider().opacity(0.35)
                            }
                        }
                    }
                }
            }
        }
    }

    private func largeFilesContent(root: DiskNode) -> some View {
        let filtered = LargeOldFileFilter().filter(
            root: root,
            minSizeBytes: Int64(minSizeMB) * 1_048_576,
            olderThanDays: olderThanDays
        )
        return VStack(spacing: 12) {
            HStack(spacing: 8) {
                ForEach([100, 500, 1024], id: \.self) { mb in
                    Button(mb >= 1024 ? "> 1 GB" : "> \(mb) MB") { minSizeMB = mb }
                        .buttonStyle(CompactGlassButtonStyle(isActive: minSizeMB == mb))
                        .focusEffectDisabled()
                }
                Divider().frame(height: 16)
                Button(appState.l10n.language == .vietnamese ? "Mọi thời gian" : "Any Age") { olderThanDays = nil }
                    .buttonStyle(CompactGlassButtonStyle(isActive: olderThanDays == nil))
                    .focusEffectDisabled()
                Button("> 90d") { olderThanDays = 90 }
                    .buttonStyle(CompactGlassButtonStyle(isActive: olderThanDays == 90))
                    .focusEffectDisabled()
                Button("> 180d") { olderThanDays = 180 }
                    .buttonStyle(CompactGlassButtonStyle(isActive: olderThanDays == 180))
                    .focusEffectDisabled()
                Spacer()
                Text("\(filtered.count) files")
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(.secondary)
            }

            GlassCard(padding: 0) {
                if filtered.isEmpty {
                    VStack {
                        Spacer()
                        Text(appState.l10n.t("common.empty")).foregroundStyle(.secondary)
                        Spacer()
                    }.frame(maxWidth: .infinity)
                } else {
                    ScrollView {
                        LazyVStack(spacing: 0) {
                            ForEach(filtered.prefix(150)) { file in
                                HStack(spacing: 12) {
                                    VStack(alignment: .leading, spacing: 2) {
                                        Text(file.name).font(.system(size: 13, weight: .semibold))
                                        Text(file.url.path).font(.system(size: 11, design: .monospaced)).foregroundStyle(.secondary).lineLimit(1)
                                    }
                                    Spacer()
                                    Text(ByteFormatting.format(file.sizeBytes))
                                        .font(.system(size: 13, weight: .bold, design: .rounded))
                                        .monospacedDigit()
                                    Button {
                                        NSWorkspace.shared.activateFileViewerSelecting([file.url])
                                    } label: {
                                        SolarIconView(.folderOpen, size: 15, color: .secondary)
                                    }.buttonStyle(.plain)
                                    Button {
                                        deleteNode(file, permanent: false)
                                    } label: {
                                        SolarIconView(.trashLinear, size: 15, color: PureMacTheme.amber)
                                    }.buttonStyle(.plain)
                                }
                                .padding(.horizontal, 14)
                                .padding(.vertical, 9)
                                Divider().opacity(0.35)
                            }
                        }
                    }
                }
            }
        }
    }

    private func pickFolderAndScan() {
        let panel = NSOpenPanel()
        panel.canChooseDirectories = true
        panel.canChooseFiles = false
        panel.allowsMultipleSelection = false
        if panel.runModal() == .OK, let url = panel.url {
            breadcrumbStack = []
            appState.startDiskScan(root: url)
        }
    }

    private func deleteNode(_ node: DiskNode, permanent: Bool) {
        let validator = SafePathValidator()
        // Explicit user-driven Disk Lens action allows deleting user files inside ~/Documents/Desktop while still protecting system dirs & .git
        let check = validator.validate(url: node.url, protectUserContentSubtrees: false)
        guard check.isAllowed else {
            appState.statusBannerError = check.reason
            return
        }
        do {
            if permanent {
                try FileManager.default.removeItem(at: node.url)
            } else {
                try FileManager.default.trashItem(at: node.url, resultingItemURL: nil)
            }
            if let root = appState.diskRootNode {
                appState.startDiskScan(root: root.url)
            }
        } catch {
            appState.statusBannerError = error.localizedDescription
        }
    }
}
