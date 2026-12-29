import Foundation
import Testing
@testable import PureMacCore

@Suite("DeepClean Engine")
struct DeepCleanTests {
    @Test func androidAVDAnalyzerProtectsActiveImageAndFlagsUnused() throws {
        let tmp = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: tmp) }

        let avdDir = tmp.appendingPathComponent(".android/avd/Pixel_10.avd")
        let img37 = tmp.appendingPathComponent("sdk/system-images/android-37.0")
        let img36 = tmp.appendingPathComponent("sdk/system-images/android-36")
        try FileManager.default.createDirectory(at: avdDir, withIntermediateDirectories: true)
        try FileManager.default.createDirectory(at: img37, withIntermediateDirectories: true)
        try FileManager.default.createDirectory(at: img36, withIntermediateDirectories: true)
        try "image.sysdir.1=system-images/android-37.0/google_apis_playstore/arm64-v8a/\n".write(
            to: avdDir.appendingPathComponent("config.ini"), atomically: true, encoding: .utf8
        )
        try Data(repeating: 1, count: 4096).write(to: img37.appendingPathComponent("sys.img"))
        try Data(repeating: 1, count: 4096).write(to: img36.appendingPathComponent("sys.img"))

        let items = AndroidAVDAnalyzer().scanSystemImages(
            avdRoot: tmp.appendingPathComponent(".android/avd"),
            sdkRoot: tmp.appendingPathComponent("sdk")
        )
        let active = try #require(items.first(where: { $0.path.lastPathComponent == "android-37.0" }))
        let unused = try #require(items.first(where: { $0.path.lastPathComponent == "android-36" }))
        #expect(active.isLockedFromAutoSelect && !active.isSelected)
        #expect(!unused.isLockedFromAutoSelect && unused.tier == .safe && unused.isSelected)
    }

    @Test func androidAVDAnalyzerFailsSafeOnCorruptConfig() throws {
        let tmp = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: tmp) }
        let avdDir = tmp.appendingPathComponent(".android/avd/Broken.avd")
        let img = tmp.appendingPathComponent("sdk/system-images/android-37.0")
        try FileManager.default.createDirectory(at: avdDir, withIntermediateDirectories: true)
        try FileManager.default.createDirectory(at: img, withIntermediateDirectories: true)
        try Data(repeating: 1, count: 4096).write(to: img.appendingPathComponent("sys.img"))

        let items = AndroidAVDAnalyzer().scanSystemImages(
            avdRoot: tmp.appendingPathComponent(".android/avd"),
            sdkRoot: tmp.appendingPathComponent("sdk")
        )
        let item = try #require(items.first)
        #expect(!item.isSelected && item.tier == .review)
    }

    @Test func workspaceScannerFindsRNBuildOutputsAndIgnoresSourceAndGit() async throws {
        let tmp = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: tmp) }
        let app = tmp.appendingPathComponent("my_rn_app")
        let build = app.appendingPathComponent("android/app/build")
        let cxx = app.appendingPathComponent("node_modules/react-native-reanimated/android/.cxx")
        let src = app.appendingPathComponent("src")
        let git = app.appendingPathComponent(".git")
        for d in [build, cxx, src, git] {
            try FileManager.default.createDirectory(at: d, withIntermediateDirectories: true)
            try Data(repeating: 2, count: 2048).write(to: d.appendingPathComponent("file.dat"))
        }

        let items = await WorkspaceBuildScanner().scan(roots: [tmp], maxDepth: 5)
        let paths = Set(items.map { $0.path.resolvingSymlinksInPath().path })
        #expect(paths.contains(build.resolvingSymlinksInPath().path))
        #expect(paths.contains(cxx.resolvingSymlinksInPath().path))
        #expect(!paths.contains(src.resolvingSymlinksInPath().path))
        #expect(!paths.contains(git.resolvingSymlinksInPath().path))
    }

    @Test func safeFileDeleterHonorsDryRunAndNeverFollowsSymlinkEscape() async throws {
        let tmp = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: tmp) }
        let docs = tmp.appendingPathComponent("Documents")
        let cache = tmp.appendingPathComponent("Library/Caches/test-cache")
        try FileManager.default.createDirectory(at: docs, withIntermediateDirectories: true)
        try FileManager.default.createDirectory(at: cache, withIntermediateDirectories: true)
        let secret = docs.appendingPathComponent("important.txt")
        try "keep".write(to: secret, atomically: true, encoding: .utf8)
        let link = cache.appendingPathComponent("escape")
        try FileManager.default.createSymbolicLink(at: link, withDestinationURL: docs)

        let deleter = SafeFileDeleter(validator: SafePathValidator(homeDirectory: tmp))
        let item = CleanItem(id: "1", title: "Escape", path: link, sizeBytes: 10, tier: .safe, deletionMode: .permanent, requiresAdmin: false, isSelected: true)
        let dry = await deleter.execute(items: [item], dryRun: true)
        #expect(dry.deletedCount == 0 && FileManager.default.fileExists(atPath: secret.path))

        let real = await deleter.execute(items: [item], dryRun: false)
        #expect(real.failedItems.count == 1 && FileManager.default.fileExists(atPath: secret.path))
    }
}
