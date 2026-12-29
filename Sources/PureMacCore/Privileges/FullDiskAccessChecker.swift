import Foundation

public struct FullDiskAccessChecker: Sendable {
    public let systemSettingsURL = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_AllFiles")!

    public init() {}

    public func hasFullDiskAccess() -> Bool {
        let home = FileManager.default.homeDirectoryForCurrentUser
        let probes = [
            home.appendingPathComponent(".Trash"),
            home.appendingPathComponent("Library/Safari")
        ]
        for url in probes {
            if FileManager.default.fileExists(atPath: url.path) {
                if (try? FileManager.default.contentsOfDirectory(atPath: url.path)) != nil {
                    return true
                }
            }
        }
        return false
    }
}
