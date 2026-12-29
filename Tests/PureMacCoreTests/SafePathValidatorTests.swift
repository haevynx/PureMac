import Foundation
import Testing
@testable import PureMacCore

@Suite("SafePathValidator")
struct SafePathValidatorTests {
    @Test func rejectsProtectedSystemAndHomeRoots() {
        let home = URL(fileURLWithPath: "/Users/tester")
        let validator = SafePathValidator(homeDirectory: home)
        let forbidden = [
            "/", "/System", "/System/Library", "/usr/bin", "/Applications",
            "/Users/tester", "/Users/tester/Desktop", "/Users/tester/Documents",
            "/Users/tester/Workspace/app/.git", "/Users/tester/.ssh/id_rsa"
        ]
        for path in forbidden {
            let result = validator.validate(url: URL(fileURLWithPath: path))
            #expect(!result.isAllowed, "Expected \(path) to be rejected")
        }
    }

    @Test func rejectsSymlinkEscapingToProtectedDirectory() throws {
        let tmp = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        let docs = tmp.appendingPathComponent("Documents")
        let buildDir = tmp.appendingPathComponent("Workspace/app/android/app/build")
        try FileManager.default.createDirectory(at: docs, withIntermediateDirectories: true)
        try FileManager.default.createDirectory(at: buildDir, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: tmp) }

        let escapeLink = buildDir.appendingPathComponent("link-to-docs")
        try FileManager.default.createSymbolicLink(at: escapeLink, withDestinationURL: docs)

        let validator = SafePathValidator(homeDirectory: tmp)
        let result = validator.validate(url: escapeLink, allowedRoots: [buildDir])
        #expect(!result.isAllowed)
    }

    @Test func acceptsValidCacheAndBuildDirectories() throws {
        let tmp = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        let cache = tmp.appendingPathComponent("Library/Caches/com.microsoft.VSCode.ShipIt")
        try FileManager.default.createDirectory(at: cache, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: tmp) }

        let validator = SafePathValidator(homeDirectory: tmp)
        #expect(validator.validate(url: cache).isAllowed)
    }

    @Test func allowsAppBundleOnlyWhenExplicitlyPermitted() {
        let home = URL(fileURLWithPath: "/Users/tester")
        let validator = SafePathValidator(homeDirectory: home)
        let app = URL(fileURLWithPath: "/Applications/Sample.app")
        let sysApp = URL(fileURLWithPath: "/System/Applications/Safari.app")
        let selfApp = URL(fileURLWithPath: "/Applications/PureMac.app")
        #expect(!validator.validate(url: app, allowAppBundleDeletion: false).isAllowed)
        #expect(validator.validate(url: app, allowAppBundleDeletion: true).isAllowed)
        #expect(!validator.validate(url: sysApp, allowAppBundleDeletion: true).isAllowed)
        #expect(!validator.validate(url: selfApp, allowAppBundleDeletion: true).isAllowed)
    }
}
