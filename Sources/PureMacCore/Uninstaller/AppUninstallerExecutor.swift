import AppKit
import Foundation

public enum UninstallMode: Sendable {
    case uninstall
    case resetApp
}

public actor AppUninstallerExecutor {
    private let validator: SafePathValidator
    private let privilegedRunner: PrivilegedRunner

    public init(
        validator: SafePathValidator = SafePathValidator(),
        privilegedRunner: PrivilegedRunner = PrivilegedRunner()
    ) {
        self.validator = validator
        self.privilegedRunner = privilegedRunner
    }

    public func uninstall(_ app: InstalledApp, mode: UninstallMode) async throws -> CleanExecutionResult {
        guard !app.bundleURL.path.hasPrefix("/System/Applications"),
              app.bundleIdentifier != "com.puremac.app",
              app.bundleURL.lastPathComponent != "PureMac.app" else {
            return CleanExecutionResult(
                freedBytes: 0,
                deletedCount: 0,
                trashedCount: 0,
                failedItems: [FailedCleanItem(id: app.id, path: app.bundleURL, reason: "Protected application")],
                wasDryRun: false
            )
        }

        // Quit running instance cleanly if active
        if !app.bundleIdentifier.isEmpty {
            await quitRunningApp(bundleIdentifier: app.bundleIdentifier)
        }

        let fm = FileManager.default
        var freed: Int64 = 0
        var trashedCount = 0
        var deletedCount = 0
        var failed: [FailedCleanItem] = []
        var privCmds: [PrivilegedCommand] = []
        var privPendingSizes: [(URL, Int64)] = []

        // 1. Handle leftovers
        for leftover in app.leftovers where leftover.isSelected {
            let val = validator.validate(url: leftover.path)
            guard val.isAllowed else {
                failed.append(FailedCleanItem(id: leftover.id, path: leftover.path, reason: val.reason ?? "Blocked"))
                continue
            }

            if leftover.requiresAdmin {
                switch leftover.launchDomain {
                case .systemDaemon:
                    privCmds.append(.launchctlBootoutSystem(plistURL: leftover.path))
                case .systemAgent:
                    privCmds.append(.launchctlBootoutUser(uid: getuid(), plistURL: leftover.path))
                case .userAgent, .none:
                    break
                }
                privCmds.append(.removePath(leftover.path))
                privPendingSizes.append((leftover.path, leftover.sizeBytes))
            } else {
                do {
                    try fm.trashItem(at: leftover.path, resultingItemURL: nil)
                    freed += leftover.sizeBytes
                    trashedCount += 1
                } catch {
                    failed.append(FailedCleanItem(id: leftover.id, path: leftover.path, reason: error.localizedDescription))
                }
            }
        }

        // 2. Handle .app bundle when uninstalling
        if mode == .uninstall {
            let appVal = validator.validate(url: app.bundleURL, allowAppBundleDeletion: true)
            if !appVal.isAllowed {
                failed.append(FailedCleanItem(id: app.id, path: app.bundleURL, reason: appVal.reason ?? "Blocked"))
            } else {
                do {
                    try fm.trashItem(at: app.bundleURL, resultingItemURL: nil)
                    freed += app.bundleSizeBytes
                    trashedCount += 1
                } catch {
                    // Fallback to privileged removal for root-owned /Applications bundles
                    privCmds.append(.removePath(app.bundleURL))
                    privPendingSizes.append((app.bundleURL, app.bundleSizeBytes))
                }
            }
        }

        if !privCmds.isEmpty {
            do {
                _ = try await privilegedRunner.execute(privCmds)
                for (_, sz) in privPendingSizes {
                    freed += sz
                    deletedCount += 1
                }
            } catch {
                for (u, _) in privPendingSizes {
                    failed.append(FailedCleanItem(id: u.path, path: u, reason: error.localizedDescription))
                }
            }
        }

        return CleanExecutionResult(
            freedBytes: freed,
            deletedCount: deletedCount,
            trashedCount: trashedCount,
            failedItems: failed,
            wasDryRun: false
        )
    }

    private func quitRunningApp(bundleIdentifier: String) async {
        await MainActor.run {
            let running = NSRunningApplication.runningApplications(withBundleIdentifier: bundleIdentifier)
            for app in running {
                _ = app.terminate()
            }
        }
        try? await Task.sleep(for: .milliseconds(800))
    }
}
