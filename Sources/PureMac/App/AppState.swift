import AppKit
import Foundation
import Observation
import PureMacCore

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

        self.hasFullDiskAccess = fdaChecker.hasFullDiskAccess()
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
                let active = NSApp.isActive || self.isMenuBarPopoverOpen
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
            if !report.failedItems.isEmpty {
                let firstReason = report.failedItems.first?.reason ?? ""
                statusBannerError = l10n.language == .vietnamese
                    ? "Có \(report.failedItems.count) mục không thể dọn: \(firstReason)"
                    : "\(report.failedItems.count) items failed to clean: \(firstReason)"
            }
            snapshot = await metricsService.sample()
            await refreshProcesses()
        } catch {
            statusBannerError = error.localizedDescription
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
        } catch {
            statusBannerError = error.localizedDescription
        }
        isPurgingRAM = false
    }

    public func sweepHeadlessDaemons() async {
        _ = await daemonExecutor.sweepIdleHeadlessDaemons(processes)
        await refreshProcesses()
        snapshot = await metricsService.sample()
    }

    public func stopProcess(_ proc: RunningProcessItem, forceKill: Bool = false) async {
        _ = await daemonExecutor.stop(proc, forceKill: forceKill)
        await refreshProcesses()
        snapshot = await metricsService.sample()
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
            maintenanceStatusMessage = l10n.language == .vietnamese
                ? "Đã hoàn tất \(okCount)/\(res.count) tác vụ bảo trì."
                : "Completed \(okCount)/\(res.count) maintenance tasks."
        } catch {
            statusBannerError = error.localizedDescription
        }
        isRunningMaintenance = false
    }

    public func toggleLaunchAgent(_ item: LaunchAgentItem, enabled: Bool) async {
        statusBannerError = nil
        do {
            try await launchAgentManager.setEnabled(item, enabled: enabled)
            launchAgents = await launchAgentManager.scanAll()
        } catch {
            statusBannerError = error.localizedDescription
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
            return res
        } catch {
            statusBannerError = error.localizedDescription
            return nil
        }
    }
}
