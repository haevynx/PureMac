import AppKit
import Foundation
import Observation
import PureMacCore
import SwiftUI

public enum SidebarSection: String, CaseIterable, Identifiable, Sendable {
    case dashboard
    case ramBooster
    case deepClean
    case diskLens
    case uninstaller
    case monitor
    case settings

    public var id: String { rawValue }

    public var titleKey: String {
        switch self {
        case .dashboard: return "nav.dashboard"
        case .ramBooster: return "nav.ram"
        case .deepClean: return "nav.clean"
        case .diskLens: return "nav.disk"
        case .uninstaller: return "nav.uninstaller"
        case .monitor: return "nav.monitor"
        case .settings: return "nav.settings"
        }
    }

    public var icon: SolarIconName {
        switch self {
        case .dashboard: return .widget5
        case .ramBooster: return .boltCircle
        case .deepClean: return .broom
        case .diskLens: return .pieChart
        case .uninstaller: return .boxMinimalistic
        case .monitor: return .chart2
        case .settings: return .settings
        }
    }
}

public enum MenuBarMetric: String, CaseIterable, Identifiable, Sendable, Hashable {
    case ramPercent
    case freeRAM
    case cpu
    case diskFree
    case network

    public var id: String { rawValue }

    public var titleKey: String {
        switch self {
        case .ramPercent: return "set.menubar.metric.ram"
        case .freeRAM: return "set.menubar.metric.free_ram"
        case .cpu: return "set.menubar.metric.cpu"
        case .diskFree: return "set.menubar.metric.disk"
        case .network: return "set.menubar.metric.network"
        }
    }

    public var icon: SolarIconName {
        switch self {
        case .ramPercent: return .boltCircle
        case .freeRAM: return .layers
        case .cpu: return .cpuBolt
        case .diskFree: return .ssdRound
        case .network: return .wifiRouter
        }
    }
}

public enum MenuBarDisplayMode: String, CaseIterable, Identifiable, Sendable {
    case iconOnly
    case ramPercent
    case freeRAM

    public var id: String { rawValue }

    public var titleKey: String {
        switch self {
        case .iconOnly: return "set.menubar.icon"
        case .ramPercent: return "set.menubar.percent"
        case .freeRAM: return "set.menubar.free"
        }
    }
}

public struct MetricHistoryPoint: Identifiable, Sendable {
    public let id = UUID()
    public let timestamp: Date
    public let cpuPercent: Double
    public let ramPercent: Double
    public let swapGB: Double
    public let netDownMBs: Double
    public let netUpMBs: Double
    public let diskReadMBs: Double
    public let diskWriteMBs: Double
}

@MainActor
@Observable
public final class AppState {
    public var selectedSection: SidebarSection = .dashboard
    public let l10n = LocalizationStore()

    // Services
    public let metricsService = SystemMetricsService()
    public let smartCare = SmartCareCoordinator()
    public let deepCleanEngine = DeepCleanEngine()
    public let fileDeleter = SafeFileDeleter()
    public let processScanner = ProcessScanner()
    public let daemonExecutor = DaemonStopExecutor()
    public let ramPurger = RAMPurger()
    public let maintenanceRunner = MaintenanceRunner()
    public let launchAgentManager = LaunchAgentManager()
    public let diskScanner = DiskTreeScanner()
    public let appScanner = AppScanner()
    public let appUninstaller = AppUninstallerExecutor()
    public let fdaChecker = FullDiskAccessChecker()

    // Live Telemetry
    public var snapshot: SystemSnapshot
    public var history: [MetricHistoryPoint] = []
    public var hasFullDiskAccess: Bool = false

    // Settings
    public var workspaceRoots: [URL] {
        didSet {
            let paths = workspaceRoots.map(\.path)
            UserDefaults.standard.set(paths, forKey: "puremac.workspaceRoots")
        }
    }

    public var menuBarDisplayMode: MenuBarDisplayMode {
        didSet {
            UserDefaults.standard.set(menuBarDisplayMode.rawValue, forKey: "puremac.menuBarMode")
        }
    }

    public var menuBarMetrics: Set<MenuBarMetric> {
        didSet {
            let raw = menuBarMetrics.map(\.rawValue).sorted()
            UserDefaults.standard.set(raw, forKey: "puremac.menuBarMetrics")
        }
    }

    public var notificationsEnabled: Bool {
        didSet {
            UserDefaults.standard.set(notificationsEnabled, forKey: "puremac.notificationsEnabled")
            if notificationsEnabled {
                MacNotificationService.shared.requestAuthorization()
            }
        }
    }

    public var desktopWidgetEnabled: Bool {
        didSet {
            UserDefaults.standard.set(desktopWidgetEnabled, forKey: "puremac.desktopWidgetEnabled")
        }
    }

    public var desktopWidgetSize: DesktopWidgetSize {
        didSet {
            UserDefaults.standard.set(desktopWidgetSize.rawValue, forKey: "puremac.desktopWidgetSize")
        }
    }

    public var desktopWidgetAlwaysOnTop: Bool {
        didSet {
            UserDefaults.standard.set(desktopWidgetAlwaysOnTop, forKey: "puremac.desktopWidgetAlwaysOnTop")
        }
    }

    public func sendTestNotification() {
        let isVI = l10n.language == .vietnamese
        let title = isVI ? "Thông báo PureMac đang hoạt động" : "PureMac Notifications Ready"
        let body = isVI
            ? "Bạn sẽ nhận thông báo khi dọn rác, xả RAM, gỡ app hoặc khi RAM/ổ đĩa sắp đầy."
            : "You'll be notified after cleaning, RAM purges, app uninstalls, or high memory alerts."
        MacNotificationService.shared.send(title: title, body: body, section: .dashboard, enabled: true)
        showToast(.success, title: isVI ? "Đã gửi thông báo thử nghiệm" : "Test notification sent")
    }

    public func toggleMenuBarMetric(_ metric: MenuBarMetric) {
        if menuBarMetrics.contains(metric) {
            menuBarMetrics.remove(metric)
        } else {
            menuBarMetrics.insert(metric)
        }
    }

    public func clearMenuBarMetrics() {
        menuBarMetrics.removeAll()
    }

    // Smart Care State
    public var isSmartScanning = false
    public var isSmartCleaning = false
    public var smartCarePlan: SmartCarePlan?
    public var smartCareReport: SmartCareReport?

    // RAM Booster State
    public var processes: [RunningProcessItem] = []
    public var isLoadingProcesses = false
    public var isPurgingRAM = false
    public var lastPurgeResult: RAMPurgeResult?
    public var maintenanceTasks: [MaintenanceTaskItem] = []
    public var isRunningMaintenance = false
    public var maintenanceStatusMessage: String?
    public var launchAgents: [LaunchAgentItem] = []
    public var statusBannerError: String?
    public var currentToast: AppToast?
    private var toastDismissTask: Task<Void, Never>?

    public func showToast(_ style: ToastStyle, title: String, subtitle: String? = nil, duration: Double = 3.8) {
        toastDismissTask?.cancel()
        let toast = AppToast(style: style, title: title, subtitle: subtitle)
        withAnimation(PureMacMotion.snappy) {
            currentToast = toast
        }
        toastDismissTask = Task { [weak self] in
            try? await Task.sleep(for: .seconds(duration))
            guard !Task.isCancelled else { return }
            await MainActor.run {
                guard let self, self.currentToast?.id == toast.id else { return }
                withAnimation(PureMacMotion.gentle) {
                    self.currentToast = nil
                }
            }
        }
    }

    public func dismissToast() {
        toastDismissTask?.cancel()
        withAnimation(PureMacMotion.gentle) {
            currentToast = nil
        }
    }

    // Deep Clean State
    public var cleanCategories: [CleanCategory] = []
    public var isDeepScanning = false
    public var isDeepCleaning = false
    public var lastCleanResult: CleanExecutionResult?

    // Disk Lens State
    public var diskRootNode: DiskNode?
    public var isDiskScanning = false
    public var diskScanFilesCount = 0
    public var diskScanBytes: Int64 = 0
    private var diskScanTask: Task<Void, Never>?

    // Uninstaller State
    public var installedApps: [InstalledApp] = []
    public var isScanningApps = false
    public var isUninstallingApp = false

    private var pollingTask: Task<Void, Never>?
    @ObservationIgnored public var openMainWindowAction: (() -> Void)?
    @ObservationIgnored public var isMenuBarPopoverOpen = false

    public func presentMainWindow() {
        NSApp.activate(ignoringOtherApps: true)
        if let existing = NSApp.windows.first(where: { !($0 is NSPanel) && $0.canBecomeMain }) {
            if existing.isMiniaturized {
                existing.deminiaturize(nil)
            }
            existing.makeKeyAndOrderFront(nil)
        } else {
            openMainWindowAction?()
        }
    }

    public init() {
        let initialMem = MemoryReader().read()
        let initialDisk = DiskMetricsReader().read()
        self.snapshot = SystemSnapshot(
            timestamp: Date(),
            memory: initialMem,
            cpu: CPUSnapshot(userPercent: 0, systemPercent: 0, idlePercent: 100, totalPercent: 0, perCorePercents: []),
            disk: initialDisk,
            network: NetworkSnapshot(downloadBytesPerSec: 0, uploadBytesPerSec: 0),
            thermalBattery: ThermalBatteryReader().read()
        )

        if let savedRoots = UserDefaults.standard.stringArray(forKey: "puremac.workspaceRoots"), !savedRoots.isEmpty {
            self.workspaceRoots = savedRoots.map { URL(fileURLWithPath: $0) }
        } else {
            let home = FileManager.default.homeDirectoryForCurrentUser
            let detected = ["Workspace", "Projects", "Developer"]
                .map { home.appendingPathComponent($0) }
                .filter { FileManager.default.fileExists(atPath: $0.path) }
            self.workspaceRoots = detected.isEmpty ? [home.appendingPathComponent("Workspace")] : detected
        }

        let initialMode: MenuBarDisplayMode
        if let savedMode = UserDefaults.standard.string(forKey: "puremac.menuBarMode"),
           let parsed = MenuBarDisplayMode(rawValue: savedMode) {
            initialMode = parsed
        } else {
            initialMode = .ramPercent
        }
        self.menuBarDisplayMode = initialMode

        if let savedMetrics = UserDefaults.standard.stringArray(forKey: "puremac.menuBarMetrics") {
            self.menuBarMetrics = Set(savedMetrics.compactMap(MenuBarMetric.init(rawValue:)))
        } else {
            switch initialMode {
            case .iconOnly: self.menuBarMetrics = []
            case .ramPercent: self.menuBarMetrics = [.ramPercent]
            case .freeRAM: self.menuBarMetrics = [.freeRAM]
            }
        }

        if UserDefaults.standard.object(forKey: "puremac.notificationsEnabled") != nil {
            self.notificationsEnabled = UserDefaults.standard.bool(forKey: "puremac.notificationsEnabled")
        } else {
            self.notificationsEnabled = true
        }

        if UserDefaults.standard.object(forKey: "puremac.desktopWidgetEnabled") != nil {
            self.desktopWidgetEnabled = UserDefaults.standard.bool(forKey: "puremac.desktopWidgetEnabled")
        } else {
            self.desktopWidgetEnabled = true
        }

        if let savedWidgetSize = UserDefaults.standard.string(forKey: "puremac.desktopWidgetSize"),
           let parsedSize = DesktopWidgetSize(rawValue: savedWidgetSize) {
            self.desktopWidgetSize = parsedSize
        } else {
            self.desktopWidgetSize = .medium
        }

        self.desktopWidgetAlwaysOnTop = UserDefaults.standard.bool(forKey: "puremac.desktopWidgetAlwaysOnTop")

        self.hasFullDiskAccess = fdaChecker.hasFullDiskAccess()
        MacNotificationService.shared.onSelectSection = { [weak self] section in
            self?.selectedSection = section
            self?.presentMainWindow()
        }
        if self.notificationsEnabled {
            MacNotificationService.shared.requestAuthorization()
        }
        startPolling()
        prewarmBackgroundData()
    }

    private func prewarmBackgroundData() {
        Task.detached(priority: .utility) { [processScanner, maintenanceRunner, launchAgentManager] in
            async let procs = processScanner.scanUserProcesses()
            async let tasks = maintenanceRunner.availableTasks()
            async let agents = launchAgentManager.scanAll()
            let (p, t, a) = await (procs, tasks, agents)
            await MainActor.run { [weak self] in
                guard let self else { return }
                if self.processes.isEmpty { self.processes = p }
                if self.maintenanceTasks.isEmpty { self.maintenanceTasks = t }
                if self.launchAgents.isEmpty { self.launchAgents = a }
            }
        }
    }

    public func startPolling() {
        pollingTask?.cancel()
        pollingTask = Task { [weak self] in
            while !Task.isCancelled {
                guard let self else { break }
                let snap = await self.metricsService.sample()
                self.snapshot = snap
                let point = MetricHistoryPoint(
                    timestamp: snap.timestamp,
                    cpuPercent: snap.cpu.totalPercent,
                    ramPercent: snap.memory.usedPercentage,
                    swapGB: Double(snap.memory.swapUsedBytes) / 1_073_741_824.0,
                    netDownMBs: snap.network.downloadBytesPerSec / 1_048_576.0,
                    netUpMBs: snap.network.uploadBytesPerSec / 1_048_576.0,
                    diskReadMBs: snap.disk.readBytesPerSec / 1_048_576.0,
                    diskWriteMBs: snap.disk.writeBytesPerSec / 1_048_576.0
                )
                self.history.append(point)
                if self.history.count > 60 {
                    self.history.removeFirst(self.history.count - 60)
                }
                MacNotificationService.shared.evaluateHealthAlerts(
                    snapshot: snap,
                    enabled: self.notificationsEnabled,
                    isVI: self.l10n.language == .vietnamese
                )
                let active = NSApp.isActive || self.isMenuBarPopoverOpen || self.desktopWidgetEnabled
                try? await Task.sleep(for: .milliseconds(active ? 1500 : 4000))
            }
        }
    }

    public func refreshPermissions() {
        hasFullDiskAccess = fdaChecker.hasFullDiskAccess()
    }

    // MARK: - Smart Care
    public func runSmartScan() async {
        isSmartScanning = true
        smartCareReport = nil
        statusBannerError = nil
        let plan = await smartCare.scan(workspaceRoots: workspaceRoots)
        smartCarePlan = plan
        cleanCategories = plan.diskCategories
        maintenanceTasks = plan.maintenanceTasks
        isSmartScanning = false
    }

    public func executeSmartCare() async {
        guard let plan = smartCarePlan else { return }
        isSmartCleaning = true
        statusBannerError = nil
        do {
            let report = try await smartCare.execute(plan: plan)
            smartCareReport = report
            smartCarePlan = nil
            cleanCategories = []
            let isVI = l10n.language == .vietnamese
            let diskText = ByteFormatting.format(report.freedDiskBytes)
            let ramText = ByteFormatting.formatMemory(UInt64(max(0, report.reclaimedRAMBytes)))
            if !report.failedItems.isEmpty {
                let firstReason = report.failedItems.first?.reason ?? ""
                statusBannerError = isVI
                    ? "Có \(report.failedItems.count) mục không thể dọn: \(firstReason)"
                    : "\(report.failedItems.count) items failed to clean: \(firstReason)"
                showToast(
                    .warning,
                    title: isVI ? "Hoàn tất kèm \(report.failedItems.count) mục bỏ qua" : "Completed with \(report.failedItems.count) skipped",
                    subtitle: isVI ? "Ổ đĩa +\(diskText) · RAM +\(ramText)" : "Disk +\(diskText) · RAM +\(ramText)"
                )
            } else {
                showToast(
                    .success,
                    title: isVI ? "Đã dọn dẹp & tối ưu xong!" : "Smart Care complete!",
                    subtitle: isVI ? "Ổ đĩa +\(diskText) · RAM +\(ramText)" : "Disk +\(diskText) · RAM +\(ramText)"
                )
                MacNotificationService.shared.send(
                    title: isVI ? "PureMac · Dọn dẹp hoàn tất" : "PureMac · Smart Care Complete",
                    body: isVI ? "Đã giải phóng \(diskText) ổ đĩa và \(ramText) RAM." : "Freed \(diskText) disk space and \(ramText) RAM.",
                    section: .dashboard,
                    enabled: notificationsEnabled
                )
            }
            snapshot = await metricsService.sample()
            await refreshProcesses()
        } catch {
            statusBannerError = error.localizedDescription
            showToast(.error, title: l10n.language == .vietnamese ? "Không thể hoàn tất dọn dẹp" : "Clean failed", subtitle: error.localizedDescription)
        }
        isSmartCleaning = false
    }

    // MARK: - RAM Booster
    public func refreshProcesses() async {
        isLoadingProcesses = true
        processes = await processScanner.scanUserProcesses()
        isLoadingProcesses = false
    }

    public func purgeRAMNow(includeIdleDaemons: Bool = true) async {
        isPurgingRAM = true
        statusBannerError = nil
        do {
            if processes.isEmpty {
                processes = await processScanner.scanUserProcesses()
            }
            let result = try await ramPurger.purge(includeIdleDaemons: includeIdleDaemons, daemons: processes)
            lastPurgeResult = result
            snapshot = await metricsService.sample()
            await refreshProcesses()
            let isVI = l10n.language == .vietnamese
            let freed = ByteFormatting.formatMemory(UInt64(max(0, result.reclaimedBytes)))
            let daemonNote = result.daemonsStopped > 0
                ? (isVI ? " · Dừng \(result.daemonsStopped) daemon" : " · \(result.daemonsStopped) daemons stopped")
                : ""
            showToast(
                .success,
                title: isVI ? "Đã giải phóng bộ nhớ RAM" : "RAM cache purged",
                subtitle: (isVI ? "Đã xả \(freed)" : "Reclaimed \(freed)") + daemonNote
            )
            MacNotificationService.shared.send(
                title: isVI ? "PureMac · Đã xả bộ nhớ RAM" : "PureMac · RAM Cache Purged",
                body: (isVI ? "Đã giải phóng \(freed)" : "Reclaimed \(freed)") + daemonNote,
                section: .ramBooster,
                enabled: notificationsEnabled
            )
        } catch {
            statusBannerError = error.localizedDescription
            showToast(.error, title: l10n.language == .vietnamese ? "Không thể xả RAM" : "RAM purge failed", subtitle: error.localizedDescription)
        }
        isPurgingRAM = false
    }

    public func sweepHeadlessDaemons() async {
        let targets = processes.filter { $0.tier == .headlessDaemon && !$0.isProtected }
        let results = await daemonExecutor.sweepIdleHeadlessDaemons(processes)
        let okCount = results.filter(\.succeeded).count
        let estBytes = targets.reduce(UInt64(0)) { $0 + $1.residentMemoryBytes }
        await refreshProcesses()
        snapshot = await metricsService.sample()
        let isVI = l10n.language == .vietnamese
        if okCount > 0 {
            showToast(
                .success,
                title: isVI ? "Đã dọn \(okCount) Dev Daemon nền" : "Swept \(okCount) idle Dev Daemons",
                subtitle: isVI ? "Giải phóng ~\(ByteFormatting.formatMemory(estBytes)) RAM" : "Freed ~\(ByteFormatting.formatMemory(estBytes)) RAM"
            )
        } else {
            showToast(
                .info,
                title: isVI ? "Không có Dev Daemon nhàn rỗi" : "No idle Dev Daemons found"
            )
        }
    }

    public func stopProcess(_ proc: RunningProcessItem, forceKill: Bool = false) async {
        let res = await daemonExecutor.stop(proc, forceKill: forceKill)
        await refreshProcesses()
        snapshot = await metricsService.sample()
        let isVI = l10n.language == .vietnamese
        if res.succeeded {
            showToast(
                .success,
                title: isVI ? "Đã dừng \(proc.name)" : "Stopped \(proc.name)",
                subtitle: isVI ? "Giải phóng ~\(ByteFormatting.formatMemory(proc.residentMemoryBytes))" : "Freed ~\(ByteFormatting.formatMemory(proc.residentMemoryBytes))"
            )
        } else {
            showToast(
                .warning,
                title: isVI ? "Không thể dừng \(proc.name)" : "Could not stop \(proc.name)",
                subtitle: res.message
            )
        }
    }

    public func loadMaintenanceAndLaunchAgents() async {
        maintenanceTasks = await maintenanceRunner.availableTasks()
        launchAgents = await launchAgentManager.scanAll()
    }

    public func runSelectedMaintenance() async {
        isRunningMaintenance = true
        statusBannerError = nil
        do {
            let res = try await maintenanceRunner.run(maintenanceTasks)
            let okCount = res.filter(\.succeeded).count
            let isVI = l10n.language == .vietnamese
            maintenanceStatusMessage = isVI
                ? "Đã hoàn tất \(okCount)/\(res.count) tác vụ bảo trì."
                : "Completed \(okCount)/\(res.count) maintenance tasks."
            showToast(
                okCount == res.count ? .success : .warning,
                title: isVI ? "Hoàn tất bảo trì hệ thống" : "Maintenance complete",
                subtitle: maintenanceStatusMessage
            )
        } catch {
            statusBannerError = error.localizedDescription
            showToast(.error, title: l10n.language == .vietnamese ? "Lỗi chạy bảo trì" : "Maintenance failed", subtitle: error.localizedDescription)
        }
        isRunningMaintenance = false
    }

    public func toggleLaunchAgent(_ item: LaunchAgentItem, enabled: Bool) async {
        statusBannerError = nil
        do {
            try await launchAgentManager.setEnabled(item, enabled: enabled)
            launchAgents = await launchAgentManager.scanAll()
            let isVI = l10n.language == .vietnamese
            showToast(
                .success,
                title: enabled
                    ? (isVI ? "Đã bật mục khởi động" : "Enabled startup item")
                    : (isVI ? "Đã tắt mục khởi động" : "Disabled startup item"),
                subtitle: item.label
            )
        } catch {
            statusBannerError = error.localizedDescription
            showToast(.error, title: l10n.language == .vietnamese ? "Không thể thay đổi mục khởi động" : "Failed to update startup item", subtitle: error.localizedDescription)
        }
    }

    // MARK: - Deep Clean
    public func runDeepCleanScan() async {
        isDeepScanning = true
        lastCleanResult = nil
        statusBannerError = nil
        cleanCategories = await deepCleanEngine.scanAll(workspaceRoots: workspaceRoots, includeSystemPaths: true)
        isDeepScanning = false
    }

    public func executeDeepClean() async {
        isDeepCleaning = true
        statusBannerError = nil
        let allItems = cleanCategories.flatMap(\.items)
        let res = await fileDeleter.execute(items: allItems, dryRun: false)
        lastCleanResult = res
        cleanCategories = await deepCleanEngine.scanAll(workspaceRoots: workspaceRoots, includeSystemPaths: true)
        snapshot = await metricsService.sample()
        isDeepCleaning = false

        let isVI = l10n.language == .vietnamese
        let cleanedCount = res.deletedCount + res.trashedCount
        let freedText = ByteFormatting.format(res.freedBytes)
        if cleanedCount > 0 && res.failedItems.isEmpty {
            showToast(
                .success,
                title: isVI ? "Đã dọn sạch \(cleanedCount) mục rác!" : "Cleaned \(cleanedCount) junk items!",
                subtitle: isVI ? "Đã giải phóng \(freedText)" : "Freed \(freedText)"
            )
            MacNotificationService.shared.send(
                title: isVI ? "PureMac · Dọn rác hoàn tất" : "PureMac · Deep Clean Complete",
                body: isVI ? "Đã dọn \(cleanedCount) mục rác · Giải phóng \(freedText)." : "Cleaned \(cleanedCount) items · Freed \(freedText).",
                section: .deepClean,
                enabled: notificationsEnabled
            )
        } else if cleanedCount > 0 {
            showToast(
                .warning,
                title: isVI ? "Đã dọn \(cleanedCount) mục (\(res.failedItems.count) mục bỏ qua)" : "Cleaned \(cleanedCount) items (\(res.failedItems.count) skipped)",
                subtitle: isVI ? "Đã giải phóng \(freedText)" : "Freed \(freedText)"
            )
        } else if let firstFail = res.failedItems.first {
            showToast(
                .error,
                title: isVI ? "Không thể xóa mục đã chọn" : "Could not clean selected items",
                subtitle: firstFail.reason
            )
        } else {
            showToast(
                .info,
                title: isVI ? "Chưa có mục nào được chọn để dọn" : "No items selected to clean"
            )
        }
    }

    // MARK: - Disk Lens
    public func startDiskScan(root: URL) {
        diskScanTask?.cancel()
        isDiskScanning = true
        diskScanFilesCount = 0
        diskScanBytes = 0
        diskScanTask = Task { [weak self] in
            guard let self else { return }
            let scanner = self.diskScanner
            let node = await scanner.scan(root: root, maxTreeDepth: 5) { [weak self] files, bytes in
                Task { @MainActor [weak self] in
                    self?.diskScanFilesCount = files
                    self?.diskScanBytes = bytes
                }
            }
            if !Task.isCancelled {
                self.diskRootNode = node
                self.isDiskScanning = false
            }
        }
    }

    public func cancelDiskScan() {
        diskScanTask?.cancel()
        isDiskScanning = false
    }

    // MARK: - Uninstaller
    public func scanInstalledApps() async {
        isScanningApps = true
        installedApps = await appScanner.scanApplications()
        isScanningApps = false
    }

    public func uninstallApp(_ app: InstalledApp, mode: UninstallMode) async -> CleanExecutionResult? {
        isUninstallingApp = true
        statusBannerError = nil
        defer { isUninstallingApp = false }
        do {
            let res = try await appUninstaller.uninstall(app, mode: mode)
            installedApps = await appScanner.scanApplications()
            snapshot = await metricsService.sample()
            let isVI = l10n.language == .vietnamese
            let cleanedCount = res.deletedCount + res.trashedCount
            let freedText = ByteFormatting.format(res.freedBytes)
            let actionTitle: String = {
                switch mode {
                case .resetApp:
                    return isVI ? "Đã đặt lại dữ liệu \(app.name)" : "Reset \(app.name) data"
                case .uninstall:
                    return isVI ? "Đã gỡ sạch \(app.name)" : "Uninstalled \(app.name)"
                }
            }()
            showToast(
                res.failedItems.isEmpty ? .success : .warning,
                title: actionTitle,
                subtitle: isVI ? "Giải phóng \(freedText) · \(cleanedCount) mục" : "Freed \(freedText) · \(cleanedCount) items"
            )
            MacNotificationService.shared.send(
                title: actionTitle,
                body: isVI ? "Đã giải phóng \(freedText) (\(cleanedCount) mục)." : "Freed \(freedText) (\(cleanedCount) items).",
                section: .uninstaller,
                enabled: notificationsEnabled
            )
            return res
        } catch {
            statusBannerError = error.localizedDescription
            showToast(.error, title: l10n.language == .vietnamese ? "Không thể gỡ \(app.name)" : "Failed to uninstall \(app.name)", subtitle: error.localizedDescription)
            return nil
        }
    }
}
