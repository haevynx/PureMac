import Foundation
import IOKit

public struct DiskSnapshot: Sendable, Hashable {
    public let totalBytes: Int64
    public let availableBytes: Int64
    public let usedBytes: Int64
    public let readBytesPerSec: Double
    public let writeBytesPerSec: Double

    public var usedPercentage: Double {
        guard totalBytes > 0 else { return 0 }
        return min(100, max(0, Double(usedBytes) / Double(totalBytes) * 100.0))
    }

    public init(
        totalBytes: Int64,
        availableBytes: Int64,
        usedBytes: Int64,
        readBytesPerSec: Double,
        writeBytesPerSec: Double
    ) {
        self.totalBytes = totalBytes
        self.availableBytes = availableBytes
        self.usedBytes = usedBytes
        self.readBytesPerSec = readBytesPerSec
        self.writeBytesPerSec = writeBytesPerSec
    }
}

public final class DiskMetricsReader: @unchecked Sendable {
    private var lastReadBytes: UInt64?
    private var lastWriteBytes: UInt64?
    private var lastSampleDate: Date?

    public init() {}

    public func read() -> DiskSnapshot {
        let rootURL = URL(fileURLWithPath: "/")
        let keys: Set<URLResourceKey> = [
            .volumeTotalCapacityKey,
            .volumeAvailableCapacityForImportantUsageKey,
            .volumeAvailableCapacityKey
        ]
        let values = try? rootURL.resourceValues(forKeys: keys)
        let total = Int64(values?.volumeTotalCapacity ?? 0)
        let availImportant = values?.volumeAvailableCapacityForImportantUsage
        let availFallback = values?.volumeAvailableCapacity.map { Int64($0) } ?? 0
        let available = max(0, availImportant ?? availFallback)
        let used = max(0, total - available)

        let now = Date()
        let (totalRead, totalWrite) = readIOKitBlockBytes()
        var readSpeed: Double = 0
        var writeSpeed: Double = 0

        if let prevRead = lastReadBytes, let prevWrite = lastWriteBytes, let prevDate = lastSampleDate {
            let dt = now.timeIntervalSince(prevDate)
            if dt > 0.05 {
                let dRead = totalRead >= prevRead ? Double(totalRead - prevRead) : 0
                let dWrite = totalWrite >= prevWrite ? Double(totalWrite - prevWrite) : 0
                readSpeed = dRead / dt
                writeSpeed = dWrite / dt
            }
        }

        lastReadBytes = totalRead
        lastWriteBytes = totalWrite
        lastSampleDate = now

        return DiskSnapshot(
            totalBytes: total,
            availableBytes: available,
            usedBytes: used,
            readBytesPerSec: readSpeed,
            writeBytesPerSec: writeSpeed
        )
    }

    private func readIOKitBlockBytes() -> (UInt64, UInt64) {
        var iterator: io_iterator_t = 0
        guard let matching = IOServiceMatching("IOBlockStorageDriver") else { return (0, 0) }
        guard IOServiceGetMatchingServices(kIOMainPortDefault, matching, &iterator) == KERN_SUCCESS else {
            return (0, 0)
        }
        defer { IOObjectRelease(iterator) }

        var totalRead: UInt64 = 0
        var totalWrite: UInt64 = 0

        while case let entry = IOIteratorNext(iterator), entry != 0 {
            defer { IOObjectRelease(entry) }
            if let props = IORegistryEntryCreateCFProperty(entry, "Statistics" as CFString, kCFAllocatorDefault, 0)?.takeRetainedValue() as? [String: Any] {
                if let r = props["Bytes (Read)"] as? NSNumber {
                    totalRead &+= r.uint64Value
                }
                if let w = props["Bytes (Write)"] as? NSNumber {
                    totalWrite &+= w.uint64Value
                }
            }
        }
        return (totalRead, totalWrite)
    }
}
