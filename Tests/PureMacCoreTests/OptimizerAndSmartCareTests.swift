import Foundation
import Testing
@testable import PureMacCore

@Suite("Optimizer & SmartCare")
struct OptimizerAndSmartCareTests {
    @Test func timeMachineSnapshotParserExcludesOSUpdateSnapshots() {
        let output = """
        Snapshots for disk /:
        com.apple.os.update-9A91EDBD140271063B786C536C3AC26E58AD0E7C7F07601D5628E11CD66CC339
        com.apple.TimeMachine.2026-12-28-101500.local
        com.apple.TimeMachine.2026-12-29-080000.local
        """
        let removable = MaintenanceRunner.parseRemovableSnapshots(output)
        #expect(removable == [
            "com.apple.TimeMachine.2026-12-28-101500.local",
            "com.apple.TimeMachine.2026-12-29-080000.local"
        ])
    }

    @Test func launchAgentManagerParsesPlistAndProtectsAppleDaemons() throws {
        let tmp = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: tmp) }
        try FileManager.default.createDirectory(at: tmp, withIntermediateDirectories: true)

        let userPlist = tmp.appendingPathComponent("com.example.updater.plist")
        let applePlist = tmp.appendingPathComponent("com.apple.security.helper.plist")
        try PropertyListSerialization.data(fromPropertyList: ["Label": "com.example.updater", "Program": "/usr/local/bin/upd", "RunAtLoad": true], format: .xml, options: 0).write(to: userPlist)
        try PropertyListSerialization.data(fromPropertyList: ["Label": "com.apple.security.helper", "Program": "/usr/sbin/sec", "RunAtLoad": true], format: .xml, options: 0).write(to: applePlist)

        let items = LaunchAgentManager.parseDirectory(tmp, scope: .systemDaemon)
        let userItem = try #require(items.first(where: { $0.label == "com.example.updater" }))
        let appleItem = try #require(items.first(where: { $0.label == "com.apple.security.helper" }))
        #expect(!userItem.isProtected && userItem.runAtLoad)
        #expect(appleItem.isProtected)
    }

    @Test func smartCarePreselectsOnlySafeAndTierAItems() {
        let tasks = MaintenanceRunner.defaultTaskDefinitions(hasRemovableSnapshots: true)
        let preselected = Set(tasks.filter(\.isSelected).map(\.id))
        #expect(preselected == [.flushDNS, .resetQuickLook])
    }
}
