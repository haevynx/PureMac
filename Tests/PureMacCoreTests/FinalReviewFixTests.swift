import Foundation
import Testing
@testable import PureMacCore

@Suite("Final Review Security & Correctness Fixes")
struct FinalReviewFixTests {
    // Finding #1: Descendants of ~/Documents, /private/etc, and intermediate symlinks in workspace
    @Test func validatorRejectsDescendantsOfProtectedUserContentAndPrivateEtc() {
        let home = URL(fileURLWithPath: "/Users/tester")
        let validator = SafePathValidator(homeDirectory: home)
        let forbidden = [
            "/Users/tester/Documents/secret.txt",
            "/Users/tester/Documents/project/android/app/build",
            "/Users/tester/Desktop/notes.md",
            "/Users/tester/Pictures/family.jpg",
            "/private/etc/hosts",
            "/var/db/something"
        ]
        for path in forbidden {
            let res = validator.validate(url: URL(fileURLWithPath: path), protectUserContentSubtrees: true)
            #expect(!res.isAllowed, "Expected \(path) to be blocked in automated cleanup")
        }
        // Explicit user-driven Disk Lens deletion allows descendants of ~/Documents while still protecting /private/etc & .git
        #expect(validator.validate(url: URL(fileURLWithPath: "/Users/tester/Documents/big.iso"), protectUserContentSubtrees: false).isAllowed)
        #expect(!validator.validate(url: URL(fileURLWithPath: "/private/etc/hosts"), protectUserContentSubtrees: false).isAllowed)
    }

    @Test func workspaceScannerRejectsIntermediateSymlinkEscape() async throws {
        let tmp = FileManager.default.temporaryDirectory.resolvingSymlinksInPath().appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: tmp) }

        let outside = tmp.appendingPathComponent("Documents/taxes/build")
        let workspace = tmp.appendingPathComponent("Workspace")
        let app = workspace.appendingPathComponent("evil_app")
        let androidDir = app.appendingPathComponent("android")
        try FileManager.default.createDirectory(at: outside, withIntermediateDirectories: true)
        try FileManager.default.createDirectory(at: androidDir, withIntermediateDirectories: true)
        try Data(repeating: 9, count: 4096).write(to: outside.appendingPathComponent("return.pdf"))

        // Intermediate symlink: android/app -> ~/Documents/taxes
        try FileManager.default.createSymbolicLink(
            at: androidDir.appendingPathComponent("app"),
            withDestinationURL: tmp.appendingPathComponent("Documents/taxes")
        )

        let items = await WorkspaceBuildScanner().scan(roots: [workspace], maxDepth: 5)
        #expect(items.isEmpty, "Intermediate symlink escaping workspace must not be reported as cleanable")
    }

    // Finding #2: Library/Caches/Google must never swallow Library/Caches/Google/Chrome
    @Test func deepCleanExcludesChromeFromSafeGoogleCache() throws {
        let tmp = FileManager.default.temporaryDirectory.resolvingSymlinksInPath().appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: tmp) }
        let googleDir = tmp.appendingPathComponent("Library/Caches/Google")
        let chromeDir = googleDir.appendingPathComponent("Chrome")
        let updaterDir = googleDir.appendingPathComponent("GoogleSoftwareUpdate")
        try FileManager.default.createDirectory(at: chromeDir, withIntermediateDirectories: true)
        try FileManager.default.createDirectory(at: updaterDir, withIntermediateDirectories: true)
        try Data(repeating: 1, count: 2_000_000).write(to: chromeDir.appendingPathComponent("cache.bin"))
        try Data(repeating: 2, count: 2_000_000).write(to: updaterDir.appendingPathComponent("upd.bin"))

        let safeGoogleItems = DeepCleanEngine.scanSafeGoogleCacheChildren(googleDir: googleDir)
        let names = Set(safeGoogleItems.map { $0.path.lastPathComponent })
        #expect(names.contains("GoogleSoftwareUpdate"))
        #expect(!names.contains("Chrome"))
    }

    // Finding #3: Explicit clearContentsOnly flag and symlink container safety
    @Test func safeFileDeleterUsesExplicitClearContentsOnlyAndBlocksSymlinkContainer() async throws {
        let tmp = FileManager.default.temporaryDirectory.resolvingSymlinksInPath().appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: tmp) }
        let realTarget = tmp.appendingPathComponent("KeepMe")
        let logsLink = tmp.appendingPathComponent("Library/Logs")
        try FileManager.default.createDirectory(at: realTarget, withIntermediateDirectories: true)
        try FileManager.default.createDirectory(at: logsLink.deletingLastPathComponent(), withIntermediateDirectories: true)
        let keepFile = realTarget.appendingPathComponent("data.txt")
        try "safe".write(to: keepFile, atomically: true, encoding: .utf8)
        try FileManager.default.createSymbolicLink(at: logsLink, withDestinationURL: realTarget)

        let deleter = SafeFileDeleter(validator: SafePathValidator(homeDirectory: tmp))
        let item = CleanItem(
            id: "logs",
            title: "Logs",
            path: logsLink,
            sizeBytes: 100,
            tier: .safe,
            deletionMode: .permanent,
            requiresAdmin: false,
            isSelected: true,
            clearContentsOnly: true
        )
        let res = await deleter.execute(items: [item], dryRun: false)
        #expect(res.deletedCount == 0 && res.failedItems.count == 1)
        #expect(FileManager.default.fileExists(atPath: keepFile.path))
    }

    // Finding #4: Missing avdRoot fails safe & relocated .ini path= is respected
    @Test func androidAVDAnalyzerFailsSafeWhenAVDRootMissingAndParsesRelocatedIni() throws {
        let tmp = FileManager.default.temporaryDirectory.resolvingSymlinksInPath().appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: tmp) }
        let sdk = tmp.appendingPathComponent("sdk")
        let img37 = sdk.appendingPathComponent("system-images/android-37.0")
        try FileManager.default.createDirectory(at: img37, withIntermediateDirectories: true)
        try Data(repeating: 1, count: 4096).write(to: img37.appendingPathComponent("sys.img"))

        // Missing avdRoot must fail-safe (review, not selected)
        let missingRes = AndroidAVDAnalyzer().scanSystemImages(
            avdRoot: tmp.appendingPathComponent("does-not-exist"),
            sdkRoot: sdk
        )
        let first = try #require(missingRes.first)
        #expect(first.tier == .review && !first.isSelected)

        // Relocated AVD via .ini path=
        let avdRoot = tmp.appendingPathComponent(".android/avd")
        let relocatedAVD = tmp.appendingPathComponent("ExternalAVDs/Custom.AVD")
        try FileManager.default.createDirectory(at: avdRoot, withIntermediateDirectories: true)
        try FileManager.default.createDirectory(at: relocatedAVD, withIntermediateDirectories: true)
        try "path=\(relocatedAVD.path)\n".write(to: avdRoot.appendingPathComponent("Custom.ini"), atomically: true, encoding: .utf8)
        try "IMAGE.SYSDIR.1=system-images\\android-37.0\\google_apis\\\n".write(
            to: relocatedAVD.appendingPathComponent("config.ini"), atomically: true, encoding: .utf8
        )

        let relocatedRes = AndroidAVDAnalyzer().scanSystemImages(avdRoot: avdRoot, sdkRoot: sdk)
        let active = try #require(relocatedRes.first)
        #expect(active.isLockedFromAutoSelect && !active.isSelected)
    }

    // Finding #5: PrivilegedRunner rejects all control chars & Unicode line separators
    @Test func privilegedRunnerRejectsControlCharsAndUnicodeLineSeparators() {
        let runner = PrivilegedRunner()
        for bad in ["/tmp/a\u{0007}b", "/tmp/a\u{001B}b", "/tmp/a\u{007F}b", "/tmp/a\u{2028}b", "/tmp/a\u{2029}b"] {
            #expect(throws: PrivilegedError.self) {
                _ = try runner.shellQuote(bad)
            }
        }
    }

    // Finding #6: LeftoverFinder avoids sibling app bundle-ID collision & separates LaunchAgent vs LaunchDaemon
    @Test func leftoverFinderAvoidsSiblingAppCollisionAndDistinguishesLaunchAgent() throws {
        let tmp = FileManager.default.temporaryDirectory.resolvingSymlinksInPath().appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: tmp) }
        let userLib = tmp.appendingPathComponent("UserLib")
        let sysLib = tmp.appendingPathComponent("SysLib")

        let chromeCache = userLib.appendingPathComponent("Caches/com.google.Chrome")
        let canaryCache = userLib.appendingPathComponent("Caches/com.google.Chrome.canary")
        let groupSibling = userLib.appendingPathComponent("Group Containers/EQHXZ8M8AV.com.google.Chrome.canary")
        let sysAgent = sysLib.appendingPathComponent("LaunchAgents/com.google.Chrome.agent.plist")
        for d in [chromeCache, canaryCache, groupSibling, sysAgent.deletingLastPathComponent()] {
            try FileManager.default.createDirectory(at: d, withIntermediateDirectories: true)
        }
        try Data(repeating: 1, count: 64).write(to: sysAgent)

        let leftovers = LeftoverFinder().findLeftovers(
            bundleID: "com.google.Chrome",
            appName: "Google Chrome",
            otherInstalledBundleIDs: ["com.google.Chrome.canary"],
            userLibrary: userLib,
            systemLibrary: sysLib
        )
        let paths = Set(leftovers.map { $0.path.resolvingSymlinksInPath().path })
        #expect(paths.contains(chromeCache.path))
        #expect(!paths.contains(canaryCache.path))
        #expect(!paths.contains(groupSibling.path))

        let agentItem = try #require(leftovers.first(where: { $0.path.lastPathComponent == "com.google.Chrome.agent.plist" }))
        #expect(agentItem.launchDomain == .systemAgent)
    }

    // Finding #8: LargeOldFileFilter discovers large files nested deeper than maxTreeDepth
    @Test func diskTreeScannerCapturesDeepLargeFilesBeyondMaxTreeDepth() async throws {
        let tmp = FileManager.default.temporaryDirectory.resolvingSymlinksInPath().appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: tmp) }
        let deepDir = tmp.appendingPathComponent("a/b/c/d/e/f/g")
        try FileManager.default.createDirectory(at: deepDir, withIntermediateDirectories: true)
        let deepFile = deepDir.appendingPathComponent("deep-model.bin")
        try Data(repeating: 3, count: 32_768).write(to: deepFile)

        let tree = await DiskTreeScanner().scan(root: tmp, maxTreeDepth: 2, deepLargeFileThreshold: 16_384) { _, _ in }
        let large = LargeOldFileFilter().filter(root: tree, minSizeBytes: 16_384, olderThanDays: nil, now: Date())
        #expect(large.contains(where: { $0.name == "deep-model.bin" }))
    }

    // Finding #9: FileSizeCalculator measures nested packages (.app / .framework / .xcarchive)
    @Test func fileSizeCalculatorCountsNestedBundleContents() throws {
        let tmp = FileManager.default.temporaryDirectory.resolvingSymlinksInPath().appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: tmp) }
        let fw = tmp.appendingPathComponent("Demo.app/Contents/Frameworks/Core.framework")
        try FileManager.default.createDirectory(at: fw, withIntermediateDirectories: true)
        try Data(repeating: 4, count: 65_536).write(to: fw.appendingPathComponent("CoreBinary"))

        let size = FileSizeCalculator.allocatedSize(of: tmp.appendingPathComponent("Demo.app"))
        #expect(size >= 65_536)
    }

    // Finding #10: DevDaemonClassifier does not misclassify Xcode/Apple helpers as heavyApp
    @Test func devDaemonClassifierExcludesXcodeAndAppleHelpers() {
        let c = DevDaemonClassifier()
        let xcode = c.classify(name: "Xcode", executablePath: "/Applications/Xcode.app/Contents/MacOS/Xcode", commandLine: "Xcode")
        let appleHelper = c.classify(name: "com.apple.WebKit.Helper", executablePath: "/System/Library/Frameworks/WebKit.framework/Helper", commandLine: "Helper")
        #expect(xcode.0 == .regular)
        #expect(appleHelper.0 == .regular)
    }

    // Finding #13: MemorySnapshot.availableBytes does not double-count cachedBytes
    @Test func memorySnapshotAvailableBytesDoesNotDoubleCountCache() {
        let snap = MemorySnapshot(
            totalBytes: 16_000_000_000,
            activeBytes: 4_000_000_000,
            wiredBytes: 2_000_000_000,
            compressedBytes: 2_000_000_000,
            cachedBytes: 5_000_000_000,
            freeBytes: 8_000_000_000,
            usedBytes: 8_000_000_000,
            swapUsedBytes: 0,
            swapTotalBytes: 0,
            pressureLevel: .normal
        )
        #expect(snap.availableBytes == snap.freeBytes)
    }
}
