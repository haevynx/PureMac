import Darwin
import Foundation

public struct CPUSnapshot: Sendable, Hashable {
    public let userPercent: Double
    public let systemPercent: Double
    public let idlePercent: Double
    public let totalPercent: Double
    public let perCorePercents: [Double]

    public init(
        userPercent: Double,
        systemPercent: Double,
        idlePercent: Double,
        totalPercent: Double,
        perCorePercents: [Double]
    ) {
        self.userPercent = userPercent
        self.systemPercent = systemPercent
        self.idlePercent = idlePercent
        self.totalPercent = totalPercent
        self.perCorePercents = perCorePercents
    }
}

public final class CPUReader: @unchecked Sendable {
    private struct CoreTicks {
        var user: UInt32
        var system: UInt32
        var idle: UInt32
        var nice: UInt32
    }

    private var previousTicks: [CoreTicks] = []

    public init() {}

    public func read() -> CPUSnapshot {
        let current = readCurrentCoreTicks()
        defer { previousTicks = current }

        guard !current.isEmpty else {
            return CPUSnapshot(userPercent: 0, systemPercent: 0, idlePercent: 100, totalPercent: 0, perCorePercents: [])
        }

        if previousTicks.count != current.count {
            return CPUSnapshot(
                userPercent: 0,
                systemPercent: 0,
                idlePercent: 100,
                totalPercent: 0,
                perCorePercents: Array(repeating: 0, count: current.count)
            )
        }

        var totalUser: Double = 0
        var totalSys: Double = 0
        var totalIdle: Double = 0
        var perCore: [Double] = []
        perCore.reserveCapacity(current.count)

        for i in 0..<current.count {
            let dUser = Double(current[i].user &- previousTicks[i].user) + Double(current[i].nice &- previousTicks[i].nice)
            let dSys = Double(current[i].system &- previousTicks[i].system)
            let dIdle = Double(current[i].idle &- previousTicks[i].idle)
            let sum = dUser + dSys + dIdle
            totalUser += dUser
            totalSys += dSys
            totalIdle += dIdle
            if sum > 0 {
                perCore.append(min(100, max(0, (dUser + dSys) / sum * 100.0)))
            } else {
                perCore.append(0)
            }
        }

        let grandTotal = totalUser + totalSys + totalIdle
        guard grandTotal > 0 else {
            return CPUSnapshot(userPercent: 0, systemPercent: 0, idlePercent: 100, totalPercent: 0, perCorePercents: perCore)
        }

        let uPct = min(100, max(0, totalUser / grandTotal * 100.0))
        let sPct = min(100, max(0, totalSys / grandTotal * 100.0))
        let iPct = min(100, max(0, totalIdle / grandTotal * 100.0))
        let tPct = min(100, max(0, (totalUser + totalSys) / grandTotal * 100.0))
        return CPUSnapshot(userPercent: uPct, systemPercent: sPct, idlePercent: iPct, totalPercent: tPct, perCorePercents: perCore)
    }

    private func readCurrentCoreTicks() -> [CoreTicks] {
        var numCPUs: natural_t = 0
        var cpuInfo: processor_info_array_t?
        var numCPUInfo: mach_msg_type_number_t = 0

        let hostPort = mach_host_self()
        let kr = host_processor_info(hostPort, PROCESSOR_CPU_LOAD_INFO, &numCPUs, &cpuInfo, &numCPUInfo)
        mach_port_deallocate(mach_task_self_, hostPort)

        guard kr == KERN_SUCCESS, let cpuInfo else { return [] }
        defer {
            let byteCount = vm_size_t(numCPUInfo) * vm_size_t(MemoryLayout<integer_t>.stride)
            vm_deallocate(mach_task_self_, vm_address_t(bitPattern: cpuInfo), byteCount)
        }

        var ticks: [CoreTicks] = []
        ticks.reserveCapacity(Int(numCPUs))
        let stride = Int(CPU_STATE_MAX)
        for i in 0..<Int(numCPUs) {
            let base = i * stride
            ticks.append(CoreTicks(
                user: UInt32(bitPattern: cpuInfo[base + Int(CPU_STATE_USER)]),
                system: UInt32(bitPattern: cpuInfo[base + Int(CPU_STATE_SYSTEM)]),
                idle: UInt32(bitPattern: cpuInfo[base + Int(CPU_STATE_IDLE)]),
                nice: UInt32(bitPattern: cpuInfo[base + Int(CPU_STATE_NICE)])
            ))
        }
        return ticks
    }
}
