import Foundation

public enum PrivilegedError: Error, LocalizedError, Sendable, Equatable {
    case invalidArgument(String)
    case emptyBatch
    case userCancelled
    case executionFailed(String)

    public var errorDescription: String? {
        switch self {
        case .invalidArgument(let msg): return "Invalid privileged argument: \(msg)"
        case .emptyBatch: return "No privileged commands to execute"
        case .userCancelled: return "Authentication cancelled by user"
        case .executionFailed(let msg): return "Privileged command failed: \(msg)"
        }
    }
}

public enum PrivilegedCommand: Sendable, Hashable {
    case purgeRAM
    case flushDNS
    case clearSystemFontCache
    case removePath(URL)
    case simctlRuntimeDelete(identifier: String)
    case launchctlBootoutSystem(plistURL: URL)
    case launchctlBootstrapSystem(plistURL: URL)
    case launchctlBootoutUser(uid: uid_t, plistURL: URL)
    case launchctlBootstrapUser(uid: uid_t, plistURL: URL)
    case launchctlDisableSystem(label: String)
    case launchctlEnableSystem(label: String)
    case thinTimeMachineSnapshot(name: String)
}

public struct PrivilegedRunner: Sendable {
    private let validator: SafePathValidator

    public init(validator: SafePathValidator = SafePathValidator()) {
        self.validator = validator
    }

    public func shellQuote(_ arg: String) throws -> String {
        if arg.isEmpty || arg.unicodeScalars.contains(where: { $0.value < 0x20 || $0.value == 0x7F || $0.value == 0x2028 || $0.value == 0x2029 }) {
            throw PrivilegedError.invalidArgument("Control or line-separator characters are forbidden")
        }
        let escaped = arg.replacingOccurrences(of: "'", with: "'\\''")
        return "'\(escaped)'"
    }

    public func buildBatchedScript(_ commands: [PrivilegedCommand]) throws -> String {
        guard !commands.isEmpty else { throw PrivilegedError.emptyBatch }
        var segments: [String] = []
        segments.reserveCapacity(commands.count)

        for cmd in commands {
            switch cmd {
            case .purgeRAM:
                segments.append("/usr/sbin/purge")
            case .flushDNS:
                segments.append("/usr/bin/dscacheutil -flushcache && /usr/bin/killall -HUP mDNSResponder")
            case .clearSystemFontCache:
                segments.append("/usr/bin/atsutil databases -remove")
            case .removePath(let url):
                let check = validator.validate(url: url, allowAppBundleDeletion: true)
                guard check.isAllowed else {
                    throw PrivilegedError.invalidArgument(check.reason ?? "Blocked path")
                }
                let q = try shellQuote(url.standardizedFileURL.path)
                segments.append("/bin/rm -rf \(q)")
            case .simctlRuntimeDelete(let id):
                let q = try shellQuote(id)
                segments.append("/usr/bin/xcrun simctl runtime delete \(q)")
            case .launchctlBootoutSystem(let plistURL):
                let q = try shellQuote(plistURL.standardizedFileURL.path)
                segments.append("(/bin/launchctl bootout system \(q) || true)")
            case .launchctlBootstrapSystem(let plistURL):
                let q = try shellQuote(plistURL.standardizedFileURL.path)
                segments.append("(/bin/launchctl bootstrap system \(q) || true)")
            case .launchctlBootoutUser(let uid, let plistURL):
                let q = try shellQuote(plistURL.standardizedFileURL.path)
                segments.append("(/bin/launchctl bootout gui/\(uid) \(q) || true)")
            case .launchctlBootstrapUser(let uid, let plistURL):
                let q = try shellQuote(plistURL.standardizedFileURL.path)
                segments.append("(/bin/launchctl bootstrap gui/\(uid) \(q) || true)")
            case .launchctlDisableSystem(let label):
                let q = try shellQuote("system/\(label)")
                segments.append("/bin/launchctl disable \(q)")
            case .launchctlEnableSystem(let label):
                let q = try shellQuote("system/\(label)")
                segments.append("/bin/launchctl enable \(q)")
            case .thinTimeMachineSnapshot(let name):
                let q = try shellQuote(name)
                segments.append("/usr/bin/tmutil deletelocalsnapshots \(q)")
            }
        }

        return segments.joined(separator: " && ")
    }

    public func execute(_ commands: [PrivilegedCommand]) async throws -> String {
        let shellScript = try buildBatchedScript(commands)
        let appleScriptEscaped = shellScript
            .replacingOccurrences(of: "\\", with: "\\\\")
            .replacingOccurrences(of: "\"", with: "\\\"")
        let appleScript = "do shell script \"\(appleScriptEscaped)\" with administrator privileges"

        return try await withCheckedThrowingContinuation { continuation in
            DispatchQueue.global(qos: .userInitiated).async {
                let proc = Process()
                proc.executableURL = URL(fileURLWithPath: "/usr/bin/osascript")
                proc.arguments = ["-e", appleScript]
                let outPipe = Pipe()
                let errPipe = Pipe()
                proc.standardOutput = outPipe
                proc.standardError = errPipe

                do {
                    try proc.run()
                    // Drain stdout and stderr concurrently BEFORE waitUntilExit to avoid 64KB pipe deadlock
                    let group = DispatchGroup()
                    nonisolated(unsafe) var outData = Data()
                    nonisolated(unsafe) var errData = Data()

                    group.enter()
                    DispatchQueue.global(qos: .utility).async {
                        outData = outPipe.fileHandleForReading.readDataToEndOfFile()
                        group.leave()
                    }
                    group.enter()
                    DispatchQueue.global(qos: .utility).async {
                        errData = errPipe.fileHandleForReading.readDataToEndOfFile()
                        group.leave()
                    }

                    group.wait()
                    proc.waitUntilExit()

                    let outStr = String(decoding: outData, as: UTF8.self)
                    let errStr = String(decoding: errData, as: UTF8.self)

                    if proc.terminationStatus == 0 {
                        continuation.resume(returning: outStr)
                    } else if errStr.localizedCaseInsensitiveContains("User canceled") || errStr.contains("(-128)") {
                        continuation.resume(throwing: PrivilegedError.userCancelled)
                    } else {
                        continuation.resume(throwing: PrivilegedError.executionFailed(errStr.trimmingCharacters(in: .whitespacesAndNewlines)))
                    }
                } catch {
                    continuation.resume(throwing: PrivilegedError.executionFailed(error.localizedDescription))
                }
            }
        }
    }
}
