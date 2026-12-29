import Darwin
import Foundation

public enum MemoryPressureLevel: Int, Sendable, Hashable {
    case normal = 1
    case warning = 2
    case critical = 4

    public init(rawKernelValue: Int32) {
        switch rawKernelValue {
        case 4...: self = .critical
        case 2...3: self = .warning
        default: self = .normal
        }
    }
}

public struct MemorySnapshot: Sendable, Hashable {
    public let totalBytes: UInt64
    public let activeBytes: UInt64
    public let wiredBytes: UInt64
    public let compressedBytes: UInt64
    public let cachedBytes: UInt64
    public let freeBytes: UInt64
    public let usedBytes: UInt64
    public let swapUsedBytes: UInt64
    public let swapTotalBytes: UInt64
    public let pressureLevel: MemoryPressureLevel

    public var usedPercentage: Double {
        guard totalBytes > 0 else { return 0 }
        return min(100, max(0, Double(usedBytes) / Double(totalBytes) * 100.0))
    }

    public var availableBytes: UInt64 {
        min(totalBytes, freeBytes &+ cachedBytes)
    }

    public init(
        totalBytes: UInt64,
        activeBytes: UInt64,
        wiredBytes: UInt64,
        compressedBytes: UInt64,
        cachedBytes: UInt64,
        freeBytes: UInt64,
        usedBytes: UInt64,
        swapUsedBytes: UInt64,
        swapTotalBytes: UInt64,
        pressureLevel: MemoryPressureLevel
    ) {
        self.totalBytes = totalBytes
        self.activeBytes = activeBytes
        self.wiredBytes = wiredBytes
        self.compressedBytes = compressedBytes
        self.cachedBytes = cachedBytes
        self.freeBytes = freeBytes
        self.usedBytes = usedBytes
        self.swapUsedBytes = swapUsedBytes
        self.swapTotalBytes = swapTotalBytes
        self.pressureLevel = pressureLevel
    }
}

public struct MemoryReader: Sendable {
    public init() {}

    public func read() -> MemorySnapshot {
        let total = ProcessInfo.processInfo.physicalMemory
        let pageSize = UInt64(max(4096, getpagesize()))

        var vmStats = vm_statistics64_data_t()
        var count = mach_msg_type_number_t(MemoryLayout<vm_statistics64_data_t>.stride / MemoryLayout<integer_t>.stride)
        let hostPort = mach_host_self()
        let kr = withUnsafeMutablePointer(to: &vmStats) { ptr in
            ptr.withMemoryRebound(to: integer_t.self, capacity: Int(count)) { intPtr in
                host_statistics64(hostPort, HOST_VM_INFO64, intPtr, &count)
            }
        }
        mach_port_deallocate(mach_task_self_, hostPort)

        guard kr == KERN_SUCCESS else {
            return MemorySnapshot(
                totalBytes: total,
                activeBytes: 0, wiredBytes: 0, compressedBytes: 0,
                cachedBytes: 0, freeBytes: total, usedBytes: 0,
                swapUsedBytes: 0, swapTotalBytes: 0,
                pressureLevel: .normal
            )
        }

        // Apple Activity Monitor formula:
        // App Memory = (internal_page_count - purgeable_count) * pageSize
        // Wired = wire_count * pageSize
        // Compressed = compressor_page_count * pageSize
        // Cached Files = (external_page_count + purgeable_count) * pageSize
        let internalPages = UInt64(vmStats.internal_page_count)
        let purgeablePages = UInt64(vmStats.purgeable_count)
        let externalPages = UInt64(vmStats.external_page_count)
        let appPages = internalPages >= purgeablePages ? (internalPages - purgeablePages) : UInt64(vmStats.active_count)

        let active = min(total, appPages * pageSize)
        let wired = min(total, UInt64(vmStats.wire_count) * pageSize)
        let compressed = min(total, UInt64(vmStats.compressor_page_count) * pageSize)
        let cached = min(total, (externalPages + purgeablePages) * pageSize)
        let used = min(total, active + wired + compressed)
        let free = total >= used ? (total - used) : 0

        let (swapUsed, swapTotal) = readSwapUsage()
        let pressure = readMemoryPressure()

        return MemorySnapshot(
            totalBytes: total,
            activeBytes: active,
            wiredBytes: wired,
            compressedBytes: compressed,
            cachedBytes: cached,
            freeBytes: free,
            usedBytes: used,
            swapUsedBytes: swapUsed,
            swapTotalBytes: swapTotal,
            pressureLevel: pressure
        )
    }

    private func readSwapUsage() -> (used: UInt64, total: UInt64) {
        var swap = xsw_usage()
        var size = MemoryLayout<xsw_usage>.stride
        let res = sysctlbyname("vm.swapusage", &swap, &size, nil, 0)
        guard res == 0 else { return (0, 0) }
        return (swap.xsu_used, swap.xsu_total)
    }

    private func readMemoryPressure() -> MemoryPressureLevel {
        var level: Int32 = 1
        var size = MemoryLayout<Int32>.stride
        let res = sysctlbyname("kern.memorystatus_vm_pressure_level", &level, &size, nil, 0)
        guard res == 0 else { return .normal }
        return MemoryPressureLevel(rawKernelValue: level)
    }
}
