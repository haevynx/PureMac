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

            if appState.isDiskScanning && appState.diskRootNode != nil {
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
            } else if appState.isDiskScanning {
                VStack(spacing: 20) {
                    Spacer()
                    DiskSunburstScannerView(isScanning: true, size: 190)

                    VStack(spacing: 6) {
                        Text(ByteFormatting.format(appState.diskScanBytes))
                            .font(.system(size: 32, weight: .bold, design: .rounded))
                            .foregroundStyle(PureMacTheme.primaryGradient)
                            .monospacedDigit()
                            .contentTransition(.numericText())
                        Text(
                            appState.l10n.language == .vietnamese
                                ? "Đang lập bản đồ \(appState.diskScanFilesCount.formatted()) tệp & thư mục..."
                                : "Mapping \(appState.diskScanFilesCount.formatted()) files & folders..."
                        )
                        .font(.system(size: 13.5, weight: .medium))
                        .foregroundStyle(.secondary)
                        .monospacedDigit()
                    }

                    Button {
                        appState.cancelDiskScan()
                    } label: {
                        HStack(spacing: 6) {
                            SolarIconView(.stop, size: 13, color: .primary)
                            Text(appState.l10n.t("disk.stop_scan"))
                        }
                    }
                    .buttonStyle(SecondaryGlassButtonStyle())
                    .focusEffectDisabled()
                    Spacer()
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .transition(.opacity)
            } else {
                VStack(spacing: 18) {
                    Spacer()
                    DiskSunburstScannerView(isScanning: false, size: 176)
                    VStack(spacing: 6) {
                        Text(appState.l10n.language == .vietnamese ? "Trực quan hóa toàn bộ dung lượng ổ đĩa" : "Visualize storage usage across your Mac")
                            .font(.system(size: 18, weight: .bold, design: .rounded))
                        Text(appState.l10n.language == .vietnamese ? "Chọn thư mục bất kỳ hoặc bấm Quét Home để tìm thư mục chiếm dung lượng & tệp lớn." : "Choose any folder or scan Home to uncover heavy directories and large old files.")
                            .font(.system(size: 13))
                            .foregroundStyle(.secondary)
                            .multilineTextAlignment(.center)
                            .frame(maxWidth: 460)
                    }
                    Spacer()
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
        }
        .frame(maxWidth: 980, maxHeight: .infinity, alignment: .top)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .padding(.horizontal, 28)
        .padding(.top, 24)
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

/// Dedicated 120Hz Animated Sunburst Ring Scanner for Disk Lens (mirrors the Sunburst disk map UI).
private struct DiskSunburstScannerView: View {
    let isScanning: Bool
    let size: CGFloat

    var body: some View {
        TimelineView(.animation(minimumInterval: isScanning ? (1.0 / 120.0) : (1.0 / 45.0))) { context in
            let t = context.date.timeIntervalSinceReferenceDate
            let speed = isScanning ? 1.55 : 0.28
            let coreSize = size * 0.42

            ZStack {
                // Soft ambient glow
                Circle()
                    .fill(
                        RadialGradient(
                            colors: [PureMacTheme.logoSky.opacity(isScanning ? 0.22 : 0.12), .clear],
                            center: .center,
                            startRadius: coreSize * 0.2,
                            endRadius: size * 0.54
                        )
                    )

                // Outer Sunburst segmented ring
                ZStack {
                    sunburstSegment(from: 0.02, to: 0.28, color: PureMacTheme.logoBlue, width: 10, diameter: size * 0.92)
                    sunburstSegment(from: 0.32, to: 0.54, color: PureMacTheme.logoSky, width: 10, diameter: size * 0.92)
                    sunburstSegment(from: 0.58, to: 0.78, color: PureMacTheme.logoAqua, width: 10, diameter: size * 0.92)
                    sunburstSegment(from: 0.82, to: 0.98, color: PureMacTheme.emerald.opacity(0.85), width: 10, diameter: size * 0.92)
                }
                .rotationEffect(.radians(t * speed))

                // Inner Sunburst segmented ring (counter-rotating)
                ZStack {
                    sunburstSegment(from: 0.05, to: 0.36, color: PureMacTheme.logoAqua.opacity(0.85), width: 8.5, diameter: size * 0.68)
                    sunburstSegment(from: 0.42, to: 0.70, color: PureMacTheme.logoBlue.opacity(0.82), width: 8.5, diameter: size * 0.68)
                    sunburstSegment(from: 0.76, to: 0.96, color: PureMacTheme.logoSky.opacity(0.85), width: 8.5, diameter: size * 0.68)
                }
                .rotationEffect(.radians(-t * speed * 1.35))

                // Luminous 3D Crystal SSD Center Core
                ZStack {
                    Circle()
                        .fill(
                            RadialGradient(
                                colors: [Color(red: 0.72, green: 0.96, blue: 1.0), PureMacTheme.logoAqua, PureMacTheme.logoSky, PureMacTheme.logoBlue],
                                center: UnitPoint(x: 0.32, y: 0.26),
                                startRadius: 2,
                                endRadius: coreSize * 0.70
                            )
                        )
                        .overlay(
                            Circle()
                                .strokeBorder(
                                    LinearGradient(
                                        colors: [Color.white.opacity(0.85), Color.white.opacity(0.18), PureMacTheme.logoAqua.opacity(0.50)],
                                        startPoint: .topLeading,
                                        endPoint: .bottomTrailing
                                    ),
                                    lineWidth: 1.4
                                )
                        )
                        .shadow(color: PureMacTheme.logoBlue.opacity(0.28), radius: 14, y: 6)

                    SolarIconView(.ssdRound, size: coreSize * 0.46, color: .white)
                        .scaleEffect(isScanning ? (1.0 + 0.06 * sin(t * 5.0)) : 1.0)
                        .shadow(color: Color.black.opacity(0.18), radius: 4, y: 1)
                }
                .frame(width: coreSize, height: coreSize)
            }
            .frame(width: size, height: size)
        }
    }

    private func sunburstSegment(from: CGFloat, to: CGFloat, color: Color, width: CGFloat, diameter: CGFloat) -> some View {
        Circle()
            .trim(from: from, to: to)
            .stroke(color, style: StrokeStyle(lineWidth: width, lineCap: .round))
            .frame(width: diameter, height: diameter)
    }
}
