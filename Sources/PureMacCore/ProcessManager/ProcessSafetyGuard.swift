import Foundation

public struct ProcessSafetyGuard: Sendable {
    private static let protectedNames: Set<String> = [
        "launchd",
        "kernel_task",
        "windowserver",
        "finder",
        "dock",
        "loginwindow",
        "systemuiserver",
        "coreaudiod",
        "controlcenter",
        "notificationcenter",
        "puremac"
    ]

    public init() {}

    public func isProtected(
        pid: pid_t,
        uid: uid_t,
        name: String,
        currentPID: pid_t = getpid(),
        currentUID: uid_t = getuid()
    ) -> Bool {
        if pid <= 100 || pid == currentPID {
            return true
        }
        if uid == 0 || uid != currentUID {
            return true
        }
        let lowered = name.lowercased()
        if Self.protectedNames.contains(lowered) {
            return true
        }
        return false
    }
}
