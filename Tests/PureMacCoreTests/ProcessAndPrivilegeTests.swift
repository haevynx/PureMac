import Foundation
import Testing
@testable import PureMacCore

@Suite("ProcessManager & PrivilegedRunner")
struct ProcessAndPrivilegeTests {
    @Test func safetyGuardProtectsSystemAndSelfProcesses() {
        let guarder = ProcessSafetyGuard()
        #expect(guarder.isProtected(pid: 1, uid: 0, name: "launchd", currentPID: 500, currentUID: 501))
        #expect(guarder.isProtected(pid: 88, uid: 501, name: "anything", currentPID: 500, currentUID: 501))
        #expect(guarder.isProtected(pid: 500, uid: 501, name: "PureMac", currentPID: 500, currentUID: 501))
        #expect(guarder.isProtected(pid: 900, uid: 501, name: "WindowServer", currentPID: 500, currentUID: 501))
        #expect(guarder.isProtected(pid: 901, uid: 501, name: "Finder", currentPID: 500, currentUID: 501))
        #expect(!guarder.isProtected(pid: 1200, uid: 501, name: "java", currentPID: 500, currentUID: 501))
    }

    @Test func classifierSplitsHeadlessDaemonsFromInteractiveRuntimes() {
        let c = DevDaemonClassifier()
        let gradle = c.classify(name: "java", executablePath: "/jdk/bin/java", commandLine: "java org.gradle.launcher.daemon.bootstrap.GradleDaemon")
        #expect(gradle.0 == .headlessDaemon && gradle.1 == .gradleStop)

        let watchman = c.classify(name: "watchman", executablePath: "/opt/homebrew/bin/watchman", commandLine: "watchman --foreground")
        #expect(watchman.0 == .headlessDaemon && watchman.1 == .watchmanShutdown)

        let sim = c.classify(name: "Simulator", executablePath: "/Applications/Xcode.app/.../Simulator", commandLine: "Simulator")
        #expect(sim.0 == .interactiveRuntime && sim.1 == .simctlShutdown)

        let emu = c.classify(name: "qemu-system-aarch64", executablePath: "/sdk/emulator/qemu-system-aarch64", commandLine: "qemu-system-aarch64 -avd Pixel")
        #expect(emu.0 == .interactiveRuntime && emu.1 == .adbEmuKill)

        let metro = c.classify(name: "node", executablePath: "/opt/homebrew/bin/node", commandLine: "node react-native start")
        #expect(metro.0 == .interactiveRuntime && metro.1 == .sigterm)
    }

    @Test func privilegedRunnerSafelyQuotesPathsAndRejectsNewlines() throws {
        let runner = PrivilegedRunner()
        let quoted = try runner.shellQuote("/Library/Application Support/My's App $(whoami)")
        #expect(quoted == "'/Library/Application Support/My'\\''s App $(whoami)'")

        #expect(throws: PrivilegedError.self) {
            _ = try runner.shellQuote("/tmp/bad\nrm -rf /")
        }

        let script = try runner.buildBatchedScript([.purgeRAM, .flushDNS])
        #expect(script.contains("/usr/sbin/purge"))
        #expect(script.contains("dscacheutil -flushcache"))
    }
}
