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
        Group {
            if let root = appState.diskRootNode {
                resultsLayout(root: root)
            } else {
                GeometryReader { geo in
                    let isWide = geo.size.width >= 1420
                    ScrollView {
                        VStack(alignment: .leading, spacing: 20) {
                            diskHeader

                            if isWide {
                                HStack(alignment: .top, spacing: 22) {
                                    macStorageHeroColumn
                                        .frame(width: min(450, geo.size.width * 0.34))

                                    VStack(spacing: 20) {
                                        if appState.isDiskScanning {
                                            scanningProgressCard
                                                .transition(.opacity)
                                        } else {
                                            quickScanSection
                                        }
                                    }
                                    .frame(maxWidth: .infinity)
                                }
                            } else {
                                macStorageOverviewCard
                                if appState.isDiskScanning {
                                    scanningProgressCard
                                        .transition(.opacity)
                                } else {
                                    quickScanSection
                                }
                            }
                        }
                        .padding(.horizontal, 28)
                        .padding(.top, 22)
                        .padding(.bottom, 28)
                        .frame(maxWidth: .infinity, alignment: .leading)
                    }
                }
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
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

    private var diskHeader: some View {
        HStack {
            VStack(alignment: .leading, spacing: 4) {
                Text(appState.l10n.t("disk.title"))
                    .font(.system(size: 28, weight: .bold, design: .rounded))
                Text(appState.l10n.t("disk.subtitle"))
                    .font(.system(size: 13.5))
                    .foregroundStyle(.secondary)
            }
            Spacer()

            if appState.diskRootNode != nil || appState.isDiskScanning {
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
        }
    }

    private func resultsLayout(root: DiskNode) -> some View {
        VStack(spacing: 16) {
            diskHeader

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
        }
        .padding(.horizontal, 28)
        .padding(.top, 22)
        .padding(.bottom, 26)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
    }

    private var scanningProgressCard: some View {
        GlassCard(padding: 26) {
            VStack(alignment: .leading, spacing: 18) {
                HStack(spacing: 14) {
                    IconMedallion(.ssdRound, color: PureMacTheme.logoBlue, size: 44)
                    VStack(alignment: .leading, spacing: 3) {
                        Text(
                            appState.l10n.language == .vietnamese
                                ? "Đang phân tích cấu trúc thư mục..."
                                : "Mapping directory tree..."
                        )
                        .font(.system(size: 16.5, weight: .bold, design: .rounded))
                        Text(
                            appState.l10n.language == .vietnamese
                                ? "\(appState.diskScanFilesCount.formatted()) tệp đã kiểm tra"
                                : "\(appState.diskScanFilesCount.formatted()) files inspected"
                        )
                        .font(.system(size: 12.5))
                        .foregroundStyle(.secondary)
                        .monospacedDigit()
                    }
                    Spacer()
                    Text(ByteFormatting.format(appState.diskScanBytes))
                        .font(.system(size: 26, weight: .bold, design: .rounded))
                        .foregroundStyle(PureMacTheme.primaryGradient)
                        .monospacedDigit()
                        .contentTransition(.numericText())
                }

                FluidShimmerProgressBar(height: 6)

                HStack {
                    Text(
                        appState.l10n.language == .vietnamese
                            ? "Bản đồ Sunburst và danh sách tệp lớn sẽ hiển thị ngay khi hoàn tất."
                            : "The interactive Sunburst map and large files list will appear as soon as the scan completes."
                    )
                    .font(.system(size: 12))
                    .foregroundStyle(.secondary)
                    Spacer()
                    Button {
                        appState.cancelDiskScan()
                    } label: {
                        HStack(spacing: 5) {
                            SolarIconView(.stop, size: 12, color: .primary)
                            Text(appState.l10n.t("disk.stop_scan"))
                        }
                    }
                    .buttonStyle(SecondaryGlassButtonStyle())
                    .focusEffectDisabled()
                }
            }
        }
    }

    private var quickScanSection: some View {
        let isVI = appState.l10n.language == .vietnamese
        return VStack(spacing: 20) {
            LazyVGrid(
                columns: [GridItem(.flexible(), spacing: 16), GridItem(.flexible(), spacing: 16), GridItem(.flexible(), spacing: 16)],
                spacing: 16
            ) {
                quickScanDestinationCard(
                    icon: .folderFiles,
                    color: PureMacTheme.logoBlue,
                    title: isVI ? "Thư mục Home (~)" : "Home Folder (~)",
                    detail: isVI ? "Quét toàn bộ dữ liệu người dùng, Library, Downloads và dự án." : "Analyze user files, Library, Downloads, and personal folders."
                ) {
                    breadcrumbStack = []
                    appState.startDiskScan(root: FileManager.default.homeDirectoryForCurrentUser)
                }

                if let ws = appState.workspaceRoots.first {
                    quickScanDestinationCard(
                        icon: .codeSquare,
                        color: PureMacTheme.logoSky,
                        title: isVI ? "Workspace dự án" : "Developer Workspace",
                        detail: (isVI ? "Phân tích dự án & thư mục build tại " : "Inspect projects & builds in ") + ws.lastPathComponent
                    ) {
                        breadcrumbStack = []
                        appState.startDiskScan(root: ws)
                    }
                } else {
                    quickScanDestinationCard(
                        icon: .layers,
                        color: PureMacTheme.logoSky,
                        title: isVI ? "Thư viện ứng dụng" : "User Library",
                        detail: isVI ? "Kiểm tra ~/Library nơi chứa cache, dữ liệu app & mô phỏng." : "Inspect ~/Library for heavy app data, caches, and simulators."
                    ) {
                        breadcrumbStack = []
                        appState.startDiskScan(root: FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent("Library"))
                    }
                }

                quickScanDestinationCard(
                    icon: .folderOpen,
                    color: PureMacTheme.logoAqua,
                    title: isVI ? "Chọn thư mục tùy ý..." : "Choose Any Folder...",
                    detail: isVI ? "Mở Finder để phân tích bất kỳ thư mục hoặc ổ đĩa ngoài nào." : "Open Finder to inspect any specific directory or external volume."
                ) {
                    pickFolderAndScan()
                }
            }

            quickHeavyFoldersCard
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

            HStack(alignment: .top, spacing: 16) {
                GlassCard(padding: 20) {
                    SunburstChartView(node: active) { child in
                        breadcrumbStack.append(child)
                    }
                    .frame(width: 326, height: 326)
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

    private var macStorageHeroColumn: some View {
        let disk = appState.snapshot.disk
        let usedPct = min(1.0, max(0.0, disk.usedPercentage / 100.0))
        let isVI = appState.l10n.language == .vietnamese
        return GlassCard(padding: 28) {
            VStack(spacing: 18) {
                RamMemory3DCoreView(
                    usedPercentage: disk.usedPercentage,
                    centerSubtitle: ByteFormatting.format(disk.availableBytes) + (isVI ? " trống" : " free"),
                    isActive: appState.isDiskScanning,
                    activeIcon: .ssdRound,
                    size: 186
                )

                VStack(spacing: 6) {
                    Text("Macintosh HD")
                        .font(.system(size: 19, weight: .bold, design: .rounded))
                    PillBadge(
                        (isVI ? "Còn trống " : "Available ") + ByteFormatting.format(disk.availableBytes),
                        color: PureMacTheme.emerald
                    )
                }

                GeometryReader { geo in
                    ZStack(alignment: .leading) {
                        Capsule().fill(Color.primary.opacity(0.07))
                        Capsule()
                            .fill(PureMacTheme.primaryGradient)
                            .frame(width: max(8, geo.size.width * usedPct))
                            .animation(PureMacMotion.smooth, value: usedPct)
                    }
                }
                .frame(height: 9)

                VStack(spacing: 10) {
                    diskStatRow(color: PureMacTheme.logoBlue, label: isVI ? "Đã sử dụng" : "Used", value: ByteFormatting.format(disk.usedBytes))
                    Divider().opacity(0.35)
                    diskStatRow(color: PureMacTheme.emerald, label: isVI ? "Dung lượng trống" : "Available", value: ByteFormatting.format(disk.availableBytes))
                    Divider().opacity(0.35)
                    diskStatRow(color: PureMacTheme.logoSky, label: isVI ? "Tổng dung lượng SSD" : "Total Capacity", value: ByteFormatting.format(disk.totalBytes))
                }
                .padding(.top, 4)
            }
        }
    }

    private func diskStatRow(color: Color, label: String, value: String) -> some View {
        HStack {
            HStack(spacing: 8) {
                Circle().fill(color).frame(width: 8, height: 8)
                Text(label).font(.system(size: 13)).foregroundStyle(.secondary)
            }
            Spacer()
            Text(value)
                .font(.system(size: 13.5, weight: .bold, design: .rounded))
                .monospacedDigit()
        }
    }

    private var macStorageOverviewCard: some View {
        let disk = appState.snapshot.disk
        let usedPct = min(1.0, max(0.0, disk.usedPercentage / 100.0))
        let isVI = appState.l10n.language == .vietnamese
        return GlassCard(padding: 22) {
            HStack(spacing: 24) {
                // Frameless 3D Liquid-Filled Storage Sphere (matches RAM Booster's tactile 3D crystal sphere!)
                RamMemory3DCoreView(
                    usedPercentage: disk.usedPercentage,
                    centerSubtitle: ByteFormatting.format(disk.availableBytes) + (isVI ? " trống" : " free"),
                    isActive: appState.isDiskScanning,
                    activeIcon: .ssdRound,
                    size: 144
                )

                VStack(alignment: .leading, spacing: 12) {
                    HStack {
                        VStack(alignment: .leading, spacing: 2) {
                            Text("Macintosh HD")
                                .font(.system(size: 17, weight: .bold, design: .rounded))
                            Text(
                                isVI
                                    ? "Đã dùng \(ByteFormatting.format(disk.usedBytes)) trên \(ByteFormatting.format(disk.totalBytes))"
                                    : "Used \(ByteFormatting.format(disk.usedBytes)) of \(ByteFormatting.format(disk.totalBytes))"
                            )
                            .font(.system(size: 12.5))
                            .foregroundStyle(.secondary)
                        }
                        Spacer()
                        PillBadge(
                            (isVI ? "Còn trống " : "Available ") + ByteFormatting.format(disk.availableBytes),
                            color: PureMacTheme.emerald
                        )
                    }

                    GeometryReader { geo in
                        ZStack(alignment: .leading) {
                            Capsule().fill(Color.primary.opacity(0.07))
                            Capsule()
                                .fill(PureMacTheme.primaryGradient)
                                .frame(width: max(8, geo.size.width * usedPct))
                                .animation(PureMacMotion.smooth, value: usedPct)
                        }
                    }
                    .frame(height: 10)

                    HStack(spacing: 20) {
                        HStack(spacing: 6) {
                            Circle().fill(PureMacTheme.logoBlue).frame(width: 7, height: 7)
                            Text(isVI ? "Đã dùng" : "Used").font(.system(size: 12)).foregroundStyle(.secondary)
                            Text(ByteFormatting.format(disk.usedBytes)).font(.system(size: 12, weight: .semibold, design: .rounded)).monospacedDigit()
                        }
                        HStack(spacing: 6) {
                            Circle().fill(PureMacTheme.emerald).frame(width: 7, height: 7)
                            Text(isVI ? "Khả dụng" : "Available").font(.system(size: 12)).foregroundStyle(.secondary)
                            Text(ByteFormatting.format(disk.availableBytes)).font(.system(size: 12, weight: .semibold, design: .rounded)).monospacedDigit()
                        }
                        HStack(spacing: 6) {
                            Circle().fill(PureMacTheme.logoSky).frame(width: 7, height: 7)
                            Text(isVI ? "Tổng dung lượng" : "Capacity").font(.system(size: 12)).foregroundStyle(.secondary)
                            Text(ByteFormatting.format(disk.totalBytes)).font(.system(size: 12, weight: .semibold, design: .rounded)).monospacedDigit()
                        }
                    }
                }
            }
        }
    }

    private func quickScanDestinationCard(
        icon: SolarIconName,
        color: Color,
        title: String,
        detail: String,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            GlassCard(padding: 18, interactive: true) {
                VStack(alignment: .leading, spacing: 14) {
                    HStack {
                        IconMedallion(icon, color: color, size: 40)
                        Spacer()
                        SolarIconView(.chevronRight, size: 14, color: .secondary)
                    }
                    VStack(alignment: .leading, spacing: 4) {
                        Text(title)
                            .font(.system(size: 14.5, weight: .bold, design: .rounded))
                            .foregroundStyle(.primary)
                        Text(detail)
                            .font(.system(size: 12))
                            .foregroundStyle(.secondary)
                            .lineLimit(2)
                            .multilineTextAlignment(.leading)
                            .frame(minHeight: 32, alignment: .topLeading)
                    }
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            }
            .frame(minHeight: 132)
        }
        .buttonStyle(.plain)
        .focusEffectDisabled()
    }

    private var quickHeavyFoldersCard: some View {
        let home = FileManager.default.homeDirectoryForCurrentUser
        let isVI = appState.l10n.language == .vietnamese
        let presets: [(label: String, icon: SolarIconName, color: Color, url: URL)] = [
            ("Downloads", .folderFiles, PureMacTheme.logoBlue, home.appendingPathComponent("Downloads")),
            ("Library / Developer", .codeSquare, PureMacTheme.logoSky, home.appendingPathComponent("Library/Developer")),
            ("Library / Caches", .layers, PureMacTheme.logoAqua, home.appendingPathComponent("Library/Caches")),
            ("Android SDK", .smartphone, PureMacTheme.emerald, home.appendingPathComponent("Library/Android")),
            (".gradle", .serverSquare, PureMacTheme.violet, home.appendingPathComponent(".gradle"))
        ].filter { FileManager.default.fileExists(atPath: $0.url.path) }

        return GlassCard(padding: 18) {
            VStack(alignment: .leading, spacing: 12) {
                HStack(spacing: 8) {
                    SolarIconView(.boltCircle, size: 16, color: PureMacTheme.logoBlue)
                    Text(isVI ? "Lối tắt quét nhanh các thư mục thường chiếm nhiều dung lượng" : "Quick-scan common heavy directories")
                        .font(.system(size: 13.5, weight: .bold, design: .rounded))
                    Spacer()
                    Text(isVI ? "Bấm để phân tích ngay" : "Click to inspect")
                        .font(.system(size: 11.5))
                        .foregroundStyle(.secondary)
                }

                HStack(spacing: 10) {
                    ForEach(presets, id: \.label) { item in
                        Button {
                            breadcrumbStack = []
                            appState.startDiskScan(root: item.url)
                        } label: {
                            HStack(spacing: 6) {
                                SolarIconView(item.icon, size: 14, color: item.color)
                                Text(item.label)
                                    .font(.system(size: 12, weight: .semibold))
                                    .foregroundStyle(.primary)
                                    .lineLimit(1)
                            }
                            .padding(.horizontal, 12)
                            .padding(.vertical, 8)
                            .background(
                                Capsule()
                                    .fill(Color.primary.opacity(0.045))
                                    .overlay(
                                        Capsule()
                                            .strokeBorder(Color.primary.opacity(0.08), lineWidth: 0.6)
                                    )
                            )
                        }
                        .buttonStyle(.plain)
                        .focusEffectDisabled()
                    }
                    Spacer(minLength: 0)
                }
            }
        }
    }
}
