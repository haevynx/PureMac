import Darwin
import Foundation

public struct NetworkSnapshot: Sendable, Hashable {
    public let downloadBytesPerSec: Double
    public let uploadBytesPerSec: Double

    public init(downloadBytesPerSec: Double, uploadBytesPerSec: Double) {
        self.downloadBytesPerSec = downloadBytesPerSec
        self.uploadBytesPerSec = uploadBytesPerSec
    }
}

public final class NetworkMetricsReader: @unchecked Sendable {
    private var lastInBytes: UInt64?
    private var lastOutBytes: UInt64?
    private var lastSampleDate: Date?

    public init() {}

    public func read() -> NetworkSnapshot {
        let now = Date()
        let (inBytes, outBytes) = readInterfaceTotals()
        var down: Double = 0
        var up: Double = 0

        if let prevIn = lastInBytes, let prevOut = lastOutBytes, let prevDate = lastSampleDate {
            let dt = now.timeIntervalSince(prevDate)
            if dt > 0.05 {
                down = inBytes >= prevIn ? Double(inBytes - prevIn) / dt : 0
                up = outBytes >= prevOut ? Double(outBytes - prevOut) / dt : 0
            }
        }

        lastInBytes = inBytes
        lastOutBytes = outBytes
        lastSampleDate = now
        return NetworkSnapshot(downloadBytesPerSec: down, uploadBytesPerSec: up)
    }

    private func readInterfaceTotals() -> (UInt64, UInt64) {
        var addrs: UnsafeMutablePointer<ifaddrs>?
        guard getifaddrs(&addrs) == 0, let first = addrs else { return (0, 0) }
        defer { freeifaddrs(first) }

        var totalIn: UInt64 = 0
        var totalOut: UInt64 = 0
        var cursor: UnsafeMutablePointer<ifaddrs>? = first

        while let ptr = cursor {
            let ifa = ptr.pointee
            if let addr = ifa.ifa_addr, addr.pointee.sa_family == UInt8(AF_LINK),
               let namePtr = ifa.ifa_name {
                let name = String(cString: namePtr)
                if name.hasPrefix("en"), let data = ifa.ifa_data {
                    let ifData = data.assumingMemoryBound(to: if_data.self).pointee
                    totalIn &+= UInt64(ifData.ifi_ibytes)
                    totalOut &+= UInt64(ifData.ifi_obytes)
                }
            }
            cursor = ifa.ifa_next
        }
        return (totalIn, totalOut)
    }
}
