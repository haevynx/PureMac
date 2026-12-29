import Foundation

public struct SmartCarePlan: Sendable {
    public var diskCategories: [CleanCategory]
    public let memory: MemorySnapshot
    public var idleDaemons: [RunningProcessItem]
    public var maintenanceTasks: [MaintenanceTaskItem]
    public var includeRAMPurge: Bool

    public var totalReclaimableDiskBytes: Int64 {
        diskCategories.reduce(0) { $0 + $1.selectedSizeBytes }
    }

    public var estimatedReclaimableRAMBytes: UInt64 {
        let daemonMem = idleDaemons.reduce(UInt64(0)) { $0 + $1.residentMemoryBytes }
        return (includeRAMPurge ? memory.cachedBytes : 0) + daemonMem
    }

    public var selectedDiskItemCount: Int {
        diskCategories.reduce(0) { $0 + $1.selectedCount }
    }

    public var selectedMaintenanceCount: Int {
        maintenanceTasks.filter(\.isSelected).count
    }

    public init(
        diskCategories: [CleanCategory],
        memory: MemorySnapshot,
        idleDaemons: [RunningProcessItem],
        maintenanceTasks: [MaintenanceTaskItem],
        includeRAMPurge: Bool = true
    ) {
        self.diskCategories = diskCategories
        self.memory = memory
        self.idleDaemons = idleDaemons
        self.maintenanceTasks = maintenanceTasks
        self.includeRAMPurge = includeRAMPurge
    }
}

public struct SmartCareReport: Sendable {
    public let freedDiskBytes: Int64
    public let reclaimedRAMBytes: Int64
    public let deletedItemCount: Int
    public let daemonsStopped: Int
    public let maintenanceCompleted: Int
    public let failedItems: [FailedCleanItem]

    public init(
        freedDiskBytes: Int64,
        reclaimedRAMBytes: Int64,
        deletedItemCount: Int,
        daemonsStopped: Int,
        maintenanceCompleted: Int,
        failedItems: [FailedCleanItem]
    ) {
        self.freedDiskBytes = freedDiskBytes
        self.reclaimedRAMBytes = reclaimedRAMBytes
        self.deletedItemCount = deletedItemCount
        self.daemonsStopped = daemonsStopped
        self.maintenanceCompleted = maintenanceCompleted
        self.failedItems = failedItems
    }
}

public actor SmartCareCoordinator {
    private let deepCleanEngine = DeepCleanEngine()
    private let processScanner = ProcessScanner()
    private let daemonExecutor = DaemonStopExecutor()
    private let maintenanceRunner: MaintenanceRunner
    private let fileDeleter: SafeFileDeleter
    private let memoryReader = MemoryReader()
    private let privilegedRunner: PrivilegedRunner

    public init(privilegedRunner: PrivilegedRunner = PrivilegedRunner()) {
        self.privilegedRunner = privilegedRunner
        self.maintenanceRunner = MaintenanceRunner(privilegedRunner: privilegedRunner)
        self.fileDeleter = SafeFileDeleter(privilegedRunner: privilegedRunner)
    }

    public func scan(workspaceRoots: [URL]) async -> SmartCarePlan {
        async let categories = deepCleanEngine.scanAll(workspaceRoots: workspaceRoots, includeSystemPaths: true)
        async let processes = processScanner.scanUserProcesses()
        async let tasks = maintenanceRunner.availableTasks()
        let mem = memoryReader.read()

        let (cats, procs, mTasks) = await (categories, processes, tasks)
        let idleHeadless = procs.filter { $0.tier == .headlessDaemon && !$0.isProtected }

        return SmartCarePlan(
            diskCategories: cats,
            memory: mem,
            idleDaemons: idleHeadless,
            maintenanceTasks: mTasks,
            includeRAMPurge: true
        )
    }

    public func execute(plan: SmartCarePlan) async throws -> SmartCareReport {
        let memBefore = memoryReader.read()

        // 1. Stop Tier A idle headless dev daemons gracefully (user-space)
        let daemonResults = await daemonExecutor.sweepIdleHeadlessDaemons(plan.idleDaemons)
        let stoppedDaemons = daemonResults.filter(\.succeeded).count

        // 2. Partition disk items into user-space vs admin-elevated
        let selectedDiskItems = plan.diskCategories.flatMap(\.items).filter(\.isSelected)
        let userDiskItems = selectedDiskItems.filter { !$0.requiresAdmin }
        let adminDiskItems = selectedDiskItems.filter { $0.requiresAdmin }

        let userDeleteResult = await fileDeleter.execute(items: userDiskItems, dryRun: false)

        // 3. Run non-privileged maintenance tasks (e.g. QuickLook)
        let nonPrivMaint = await maintenanceRunner.runNonPrivileged(plan.maintenanceTasks)

        // 4. Batch ALL root-level operations into ONE single Touch ID / password prompt
        var batchedPrivCommands: [PrivilegedCommand] = []
        var acceptedAdminItems: [CleanItem] = []
        var failed = userDeleteResult.failedItems

        for item in adminDiskItems {
            let cmds = await fileDeleter.buildPrivilegedCommands(for: [item])
            if cmds.isEmpty {
                failed.append(FailedCleanItem(id: item.id, path: item.path, reason: "Blocked by safety guard"))
            } else {
                batchedPrivCommands.append(contentsOf: cmds)
                acceptedAdminItems.append(item)
            }
        }

        batchedPrivCommands.append(contentsOf: await maintenanceRunner.buildPrivilegedCommands(for: plan.maintenanceTasks))
        if plan.includeRAMPurge {
            batchedPrivCommands.append(.purgeRAM)
        }

        var adminFreedBytes: Int64 = 0
        var adminDeletedCount = 0
        var adminMaintCompleted = 0

        if !batchedPrivCommands.isEmpty {
            do {
                _ = try await privilegedRunner.execute(batchedPrivCommands)
                adminFreedBytes = acceptedAdminItems.reduce(0) { $0 + $1.sizeBytes }
                adminDeletedCount = acceptedAdminItems.count
                adminMaintCompleted = plan.maintenanceTasks.filter { $0.isSelected && $0.requiresAdmin }.count
                if plan.includeRAMPurge {
                    try? await Task.sleep(for: .milliseconds(1500))
                }
            } catch {
                for item in acceptedAdminItems {
                    failed.append(FailedCleanItem(id: item.id, path: item.path, reason: error.localizedDescription))
                }
                if acceptedAdminItems.isEmpty && plan.includeRAMPurge {
                    failed.append(FailedCleanItem(id: "ram-purge", path: URL(fileURLWithPath: "/usr/sbin/purge"), reason: error.localizedDescription))
                }
            }
        }

        let memAfter = memoryReader.read()
        let freeDelta = Int64(memAfter.freeBytes) - Int64(memBefore.freeBytes)
        let cacheDelta = Int64(memBefore.cachedBytes) - Int64(memAfter.cachedBytes)
        let reclaimedRAM = max(0, max(freeDelta, cacheDelta))

        return SmartCareReport(
            freedDiskBytes: userDeleteResult.freedBytes + adminFreedBytes,
            reclaimedRAMBytes: reclaimedRAM,
            deletedItemCount: userDeleteResult.deletedCount + userDeleteResult.trashedCount + adminDeletedCount,
            daemonsStopped: stoppedDaemons,
            maintenanceCompleted: nonPrivMaint.filter(\.succeeded).count + adminMaintCompleted,
            failedItems: failed
        )
    }
}
