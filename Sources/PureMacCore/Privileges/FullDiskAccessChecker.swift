import Foundation

public struct FullDiskAccessChecker: Sendable {
    public let systemSettingsURL = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_AllFiles")!

    public init() {}

    /// Silent Full Disk Access check that never triggers macOS per-app "access data from other apps" notifications.
    public func hasFullDiskAccess() -> Bool {
        let tccPath = "/Library/Application Support/com.apple.TCC/TCC.db"
        if let file = fopen(tccPath, "r") {
            fclose(file)
            return true
        }
        let userTCC = FileManager.default.homeDirectoryForCurrentUser
            .appendingPathComponent("Library/Application Support/com.apple.TCC/TCC.db").path
        if let file = fopen(userTCC, "r") {
            fclose(file)
            return true
        }
        return false
    }
}
