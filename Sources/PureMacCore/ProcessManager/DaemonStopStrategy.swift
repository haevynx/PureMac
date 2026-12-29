import AppKit
import Darwin
import Foundation

public struct StopResult: Sendable, Hashable {
    public let pid: pid_t
    public let name: String
    public let succeeded: Bool
    public let message: String

    public init(pid: pid_t, name: String, succeeded: Bool, message: String) {
        self.pid = pid
        self.name = name
        self.succeeded = succeeded
        self.message = message
    }
}

public actor DaemonStopExecutor {
    private let safetyGuard = ProcessSafetyGuard()

    public init() {}

    public func stop(_ process: RunningProcessItem, forceKill: Bool = false) async -> StopResult {
        if process.isProtected || safetyGuard.isProtected(pid: process.pid, uid: process.uid, name: process.name) {
            return StopResult(pid: process.pid, name: process.name, succeeded: false, message: "Protected system process")
        }

        if forceKill {
            let res = kill(process.pid, SIGKILL)
            return StopResult(
                pid: process.pid,
                name: process.name,
                succeeded: res == 0,
                message: res == 0 ? "Force killed (SIGKILL)" : "SIGKILL failed (errno \(errno))"
            )
        }

        // Graceful tool-specific shutdown strategy first
        switch process.stopStrategy {
        case .gradleStop:
            _ = runToolIfPresent(candidates: ["/opt/homebrew/bin/gradle", "/usr/local/bin/gradle"], args: ["--stop"])
            if await waitForExit(pid: process.pid, timeoutMs: 2000) {
                return StopResult(pid: process.pid, name: process.name, succeeded: true, message: "Stopped via gradle --stop")
            }
        case .watchmanShutdown:
            _ = runToolIfPresent(candidates: ["/opt/homebrew/bin/watchman", "/usr/local/bin/watchman"], args: ["shutdown-server"])
            if await waitForExit(pid: process.pid, timeoutMs: 2000) {
                return StopResult(pid: process.pid, name: process.name, succeeded: true, message: "Stopped via watchman shutdown-server")
            }
        case .simctlShutdown:
            _ = runToolIfPresent(candidates: ["/usr/bin/xcrun"], args: ["simctl", "shutdown", "all"])
            await terminateNSRunningApp(pid: process.pid)
            if await waitForExit(pid: process.pid, timeoutMs: 2500) {
                return StopResult(pid: process.pid, name: process.name, succeeded: true, message: "Stopped Simulator cleanly")
            }
        case .adbEmuKill:
            let env = ProcessInfo.processInfo.environment
            let home = FileManager.default.homeDirectoryForCurrentUser.path
            var adbCandidates = [
                "\(home)/Library/Android/sdk/platform-tools/adb",
                "/opt/homebrew/bin/adb",
                "/usr/local/bin/adb"
            ]
            if let sdk = env["ANDROID_HOME"] ?? env["ANDROID_SDK_ROOT"], !sdk.isEmpty {
                adbCandidates.insert("\(sdk)/platform-tools/adb", at: 0)
            }
            let adbArgs: [String]
            if let port = extractEmulatorPort(from: process.argumentsSummary) {
                adbArgs = ["-s", "emulator-\(port)", "emu", "kill"]
            } else {
                adbArgs = ["emu", "kill"]
            }
            _ = runToolIfPresent(candidates: adbCandidates, args: adbArgs)
            if await waitForExit(pid: process.pid, timeoutMs: 2500) {
                return StopResult(pid: process.pid, name: process.name, succeeded: true, message: "Stopped Emulator via adb emu kill")
            }
        case .terminateApp:
            await terminateNSRunningApp(pid: process.pid)
            if await waitForExit(pid: process.pid, timeoutMs: 2500) {
                return StopResult(pid: process.pid, name: process.name, succeeded: true, message: "Terminated app gracefully")
            }
        case .sigterm:
            break
        }

        // Fallback to graceful SIGTERM
        let res = kill(process.pid, SIGTERM)
        if res != 0 && errno == ESRCH {
            return StopResult(pid: process.pid, name: process.name, succeeded: true, message: "Already exited")
        }
        let exited = await waitForExit(pid: process.pid, timeoutMs: 2000)
        return StopResult(
            pid: process.pid,
            name: process.name,
            succeeded: exited,
            message: exited ? "Stopped gracefully (SIGTERM)" : "Process still running after SIGTERM"
        )
    }

    public func sweepIdleHeadlessDaemons(_ items: [RunningProcessItem]) async -> [StopResult] {
        let targets = items.filter { $0.tier == .headlessDaemon && !$0.isProtected }
        var results: [StopResult] = []
        for target in targets {
            let result = await stop(target, forceKill: false)
            results.append(result)
        }
        return results
    }

    private func terminateNSRunningApp(pid: pid_t) async {
        await MainActor.run {
            _ = NSRunningApplication(processIdentifier: pid)?.terminate()
        }
    }

    private func waitForExit(pid: pid_t, timeoutMs: Int) async -> Bool {
        let steps = max(1, timeoutMs / 150)
        for _ in 0..<steps {
            if kill(pid, 0) != 0 && errno == ESRCH {
                return true
            }
            try? await Task.sleep(for: .milliseconds(150))
        }
        return kill(pid, 0) != 0 && errno == ESRCH
    }

    private func extractEmulatorPort(from cmdLine: String) -> String? {
        let tokens = cmdLine.split(separator: " ").map(String.init)
        for i in 0..<(tokens.count - 1) where tokens[i] == "-port" {
            let candidate = tokens[i + 1]
            if candidate.allSatisfy(\.isNumber) { return candidate }
        }
        return nil
    }

    @discardableResult
    private func runToolIfPresent(candidates: [String], args: [String]) -> Bool {
        guard let executable = candidates.first(where: { FileManager.default.isExecutableFile(atPath: $0) }) else {
            return false
        }
        let proc = Process()
        proc.executableURL = URL(fileURLWithPath: executable)
        proc.arguments = args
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
