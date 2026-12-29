import Foundation
import Testing
@testable import PureMacCore

@Suite("SystemMetrics")
struct SystemMetricsTests {
    @Test func memorySnapshotHasValidPhysicalBounds() {
        let snap = MemoryReader().read()
        #expect(snap.totalBytes > 0)
        #expect(snap.usedBytes <= snap.totalBytes)
        #expect(snap.freeBytes <= snap.totalBytes)
        #expect(snap.wiredBytes <= snap.totalBytes)
    }

    @Test func systemMetricsServiceProducesConsistentDeltas() async {
        let service = SystemMetricsService()
        let s1 = await service.sample()
        try? await Task.sleep(for: .milliseconds(150))
        let s2 = await service.sample()
        #expect(s2.disk.totalBytes > 0)
        #expect(s2.disk.usedBytes <= s2.disk.totalBytes)
        #expect(s2.cpu.totalPercent >= 0 && s2.cpu.totalPercent <= 100)
        #expect(s2.network.downloadBytesPerSec >= 0)
        #expect(s2.network.uploadBytesPerSec >= 0)
        #expect(s2.timestamp >= s1.timestamp)
    }
}
