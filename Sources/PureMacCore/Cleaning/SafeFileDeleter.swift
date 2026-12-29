import Foundation

public actor SafeFileDeleter {
    private let validator: SafePathValidator
    private let privilegedRunner: PrivilegedRunner

    public init(
        validator: SafePathValidator = SafePathValidator(),
        privilegedRunner: PrivilegedRunner = PrivilegedRunner()
    ) {
        self.validator = validator
        self.privilegedRunner = privilegedRunner
    }

    public func execute(items: [CleanItem], dryRun: Bool = false) async -> CleanExecutionResult {
        let selected = items.filter(\.isSelected)
        if dryRun {
            return CleanExecutionResult(
                freedBytes: 0,
                deletedCount: 0,
                trashedCount: 0,
                failedItems: [],
                wasDryRun: true
            )
        }

        var freed: Int64 = 0
        var deletedCount = 0
        var trashedCount = 0
        var failed: [FailedCleanItem] = []
        var privilegedCommands: [(CleanItem, PrivilegedCommand)] = []

        let fm = FileManager.default

        for item in selected {
            switch item.actionKind {
            case .finderTrash:
                if emptyTrash(trashURL: item.path) {
                    freed += item.sizeBytes
                    deletedCount += 1
                } else {
                    failed.append(FailedCleanItem(id: item.id, path: item.path, reason: "Unable to empty Trash"))
                }
            case .simctlRuntime(let identifier):
                privilegedCommands.append((item, .simctlRuntimeDelete(identifier: identifier)))
            case .filePath:
                let validation = validator.validate(url: item.path)
                guard validation.isAllowed else {
                    failed.append(FailedCleanItem(id: item.id, path: item.path, reason: validation.reason ?? "Blocked by safety guard"))
                    continue
                }

                if item.requiresAdmin {
                    privilegedCommands.append((item, .removePath(item.path)))
                    continue
                }

                if item.clearContentsOnly {
                    // Never enumerate a symlink container
                    if (try? item.path.resourceValues(forKeys: [.isSymbolicLinkKey]).isSymbolicLink) == true {
                        failed.append(FailedCleanItem(id: item.id, path: item.path, reason: "Refused symlink container"))
                        continue
                    }
                    do {
                        let children = try fm.contentsOfDirectory(at: item.path, includingPropertiesForKeys: [.isSymbolicLinkKey])
                        var actualFreed: Int64 = 0
                        var anyRemoved = false
                        for child in children {
                            let childVal = validator.validate(url: child, allowedRoots: [item.path])
                            guard childVal.isAllowed else {
                                failed.append(FailedCleanItem(id: "\(item.id)-\(child.lastPathComponent)", path: child, reason: childVal.reason ?? "Blocked"))
                                continue
                            }
                            let childSize = FileSizeCalculator.allocatedSize(of: child)
                            if item.deletionMode == .trash {
                                try fm.trashItem(at: child, resultingItemURL: nil)
                            } else {
                                try fm.removeItem(at: child)
                            }
                            actualFreed += childSize
                            anyRemoved = true
                        }
                        if anyRemoved {
                            freed += actualFreed
                            if item.deletionMode == .trash { trashedCount += 1 } else { deletedCount += 1 }
                        }
                    } catch {
                        failed.append(FailedCleanItem(id: item.id, path: item.path, reason: error.localizedDescription))
                    }
                } else {
                    do {
                        if item.deletionMode == .trash {
                            try fm.trashItem(at: item.path, resultingItemURL: nil)
                            freed += item.sizeBytes
                            trashedCount += 1
                        } else {
                            try fm.removeItem(at: item.path)
                            freed += item.sizeBytes
                            deletedCount += 1
                        }
                    } catch {
                        failed.append(FailedCleanItem(id: item.id, path: item.path, reason: error.localizedDescription))
                    }
                }
            }
        }

        if !privilegedCommands.isEmpty {
            do {
                _ = try await privilegedRunner.execute(privilegedCommands.map(\.1))
                for (item, _) in privilegedCommands {
                    freed += item.sizeBytes
                    deletedCount += 1
                }
            } catch {
                for (item, _) in privilegedCommands {
                    failed.append(FailedCleanItem(id: item.id, path: item.path, reason: error.localizedDescription))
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

    public func buildPrivilegedCommands(for items: [CleanItem]) -> [PrivilegedCommand] {
        var cmds: [PrivilegedCommand] = []
        for item in items where item.isSelected {
            switch item.actionKind {
            case .simctlRuntime(let identifier):
                cmds.append(.simctlRuntimeDelete(identifier: identifier))
            case .filePath where item.requiresAdmin:
                if validator.validate(url: item.path).isAllowed {
                    cmds.append(.removePath(item.path))
                }
            default:
                break
            }
        }
        return cmds
    }

    private func emptyTrash(trashURL: URL) -> Bool {
        let fm = FileManager.default
        if let contents = try? fm.contentsOfDirectory(at: trashURL, includingPropertiesForKeys: nil) {
            var allOk = true
            for entry in contents {
                do {
                    try fm.removeItem(at: entry)
                } catch {
                    allOk = false
                }
            }
            if allOk { return true }
        }

        // Fallback via Finder AppleScript when FDA is not granted
        let proc = Process()
        proc.executableURL = URL(fileURLWithPath: "/usr/bin/osascript")
        proc.arguments = ["-e", "tell application \"Finder\" to empty trash"]
        proc.standardOutput = FileHandle.nullDevice
        proc.standardError = FileHandle.nullDevice
        do {
            try proc.run()
            proc.waitUntilExit()
            return proc.terminationStatus == 0
        } catch {
            return false
        }
    }
}
