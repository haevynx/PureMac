import Foundation

public struct RAMPurgeResult: Sendable, Hashable {
    public let before: MemorySnapshot
    public let after: MemorySnapshot
    public let reclaimedBytes: Int64
    public let daemonsStopped: Int

    public init(before: MemorySnapshot, after: MemorySnapshot, reclaimedBytes: Int64, daemonsStopped: Int) {
        self.before = before
        self.after = after
        self.reclaimedBytes = reclaimedBytes
        self.daemonsStopped = daemonsStopped
    }
}

public actor RAMPurger {
    private let memoryReader = MemoryReader()
    private let privilegedRunner: PrivilegedRunner
    private let daemonExecutor = DaemonStopExecutor()

    public init(privilegedRunner: PrivilegedRunner = PrivilegedRunner()) {
        self.privilegedRunner = privilegedRunner
    }

    public func purge(includeIdleDaemons: Bool = false, daemons: [RunningProcessItem] = []) async throws -> RAMPurgeResult {
        let before = memoryReader.read()
        var stoppedCount = 0

        if includeIdleDaemons && !daemons.isEmpty {
            let results = await daemonExecutor.sweepIdleHeadlessDaemons(daemons)
            stoppedCount = results.filter(\.succeeded).count
        }

        _ = try await privilegedRunner.execute([.purgeRAM])
        try? await Task.sleep(for: .milliseconds(1500))

        let after = memoryReader.read()
        let freeDelta = Int64(after.freeBytes) - Int64(before.freeBytes)
        let cacheDelta = Int64(before.cachedBytes) - Int64(after.cachedBytes)
        let reclaimed = max(0, max(freeDelta, cacheDelta))

        return RAMPurgeResult(
            before: before,
            after: after,
            reclaimedBytes: reclaimed,
            daemonsStopped: stoppedCount
        )
    }
}
