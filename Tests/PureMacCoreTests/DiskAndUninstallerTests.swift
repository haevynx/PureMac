import Foundation
import Testing
@testable import PureMacCore

@Suite("DiskAnalyzer & Uninstaller")
struct DiskAndUninstallerTests {
    @Test func diskTreeScannerHandlesSymlinkLoopAndMeasuresFiles() async throws {
        let tmp = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: tmp) }
        let sub = tmp.appendingPathComponent("sub")
        try FileManager.default.createDirectory(at: sub, withIntermediateDirectories: true)
        try Data(repeating: 7, count: 8192).write(to: sub.appendingPathComponent("big.bin"))
        try FileManager.default.createSymbolicLink(at: sub.appendingPathComponent("loop"), withDestinationURL: tmp)

        let tree = await DiskTreeScanner().scan(root: tmp) { _, _ in }
        #expect(tree.sizeBytes >= 8192)
        #expect(tree.children.count == 1)

        let large = LargeOldFileFilter().filter(root: tree, minSizeBytes: 4096, olderThanDays: nil, now: Date())
        #expect(large.count == 1 && large[0].name == "big.bin")
    }

    @Test func leftoverFinderProtectsSharedVendorUmbrellaFolders() throws {
        let tmp = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: tmp) }
        let userLib = tmp.appendingPathComponent("UserLib")
        let sysLib = tmp.appendingPathComponent("SysLib")

        let vendorGoogle = sysLib.appendingPathComponent("Application Support/Google")
        let chromeCache = userLib.appendingPathComponent("Caches/com.google.Chrome")
        let chromePlist = userLib.appendingPathComponent("Preferences/com.google.Chrome.plist")
        let sysDaemon = sysLib.appendingPathComponent("LaunchDaemons/com.google.Chrome.helper.plist")
        for d in [vendorGoogle, chromeCache, chromePlist.deletingLastPathComponent(), sysDaemon.deletingLastPathComponent()] {
            try FileManager.default.createDirectory(at: d, withIntermediateDirectories: true)
        }
        try Data(repeating: 1, count: 1024).write(to: chromeCache.appendingPathComponent("c.dat"))
        try Data(repeating: 1, count: 128).write(to: chromePlist)
        try Data(repeating: 1, count: 128).write(to: sysDaemon)

        let leftovers = LeftoverFinder().findLeftovers(
            bundleID: "com.google.Chrome", appName: "Google Chrome",
            userLibrary: userLib, systemLibrary: sysLib
        )
        let paths = Set(leftovers.map { $0.path.resolvingSymlinksInPath().path })
        #expect(paths.contains(chromeCache.resolvingSymlinksInPath().path))
        #expect(paths.contains(chromePlist.resolvingSymlinksInPath().path))
        #expect(paths.contains(sysDaemon.resolvingSymlinksInPath().path))
        #expect(!paths.contains(vendorGoogle.resolvingSymlinksInPath().path))
    }
}
