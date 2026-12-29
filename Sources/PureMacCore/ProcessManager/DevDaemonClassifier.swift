import Foundation

public enum DaemonTier: String, Sendable, CaseIterable, Hashable {
    case headlessDaemon
    case interactiveRuntime
    case heavyApp
    case regular
}

public enum StopStrategyKind: String, Sendable, Hashable {
    case gradleStop
    case watchmanShutdown
    case simctlShutdown
    case adbEmuKill
    case terminateApp
    case sigterm
}

public struct RunningProcessItem: Identifiable, Sendable, Hashable {
    public var id: pid_t { pid }
    public let pid: pid_t
    public let name: String
    public let executablePath: String
    public let argumentsSummary: String
    public let residentMemoryBytes: UInt64
    public let uid: uid_t
    public let tier: DaemonTier
    public let stopStrategy: StopStrategyKind
    public let isProtected: Bool

    public init(
        pid: pid_t,
        name: String,
        executablePath: String,
        argumentsSummary: String,
        residentMemoryBytes: UInt64,
        uid: uid_t,
        tier: DaemonTier,
        stopStrategy: StopStrategyKind,
        isProtected: Bool
    ) {
        self.pid = pid
        self.name = name
        self.executablePath = executablePath
        self.argumentsSummary = argumentsSummary
        self.residentMemoryBytes = residentMemoryBytes
        self.uid = uid
        self.tier = tier
        self.stopStrategy = stopStrategy
        self.isProtected = isProtected
    }
}

public struct DevDaemonClassifier: Sendable {
    public init() {}

    public func classify(name: String, executablePath: String, commandLine: String) -> (DaemonTier, StopStrategyKind) {
        let lowerName = name.lowercased()
        let lowerPath = executablePath.lowercased()
        let lowerCmd = commandLine.lowercased()

        // Tier A: Idle Headless Build Daemons (safe for 1-click sweep)
        if lowerCmd.contains("org.gradle.launcher.daemon") || lowerCmd.contains("gradledaemon") {
            return (.headlessDaemon, .gradleStop)
        }
        if lowerName == "watchman" || lowerPath.hasSuffix("/watchman") {
            return (.headlessDaemon, .watchmanShutdown)
        }
        if lowerCmd.contains("kotlincompiledaemon") || lowerName == "sourcekitservice" || lowerName == "sourcekit-lsp" {
            return (.headlessDaemon, .sigterm)
        }

        // Tier B: Interactive / Stateful Dev Runtimes (manual opt-in only)
        if lowerName == "simulator" || lowerPath.contains("coresimulator") || lowerName.contains("launchd_sim") {
            return (.interactiveRuntime, .simctlShutdown)
        }
        if lowerName.hasPrefix("qemu-system") || lowerPath.contains("/emulator/qemu/") {
            return (.interactiveRuntime, .adbEmuKill)
        }
        if lowerName.contains("docker") || lowerName.contains("orbstack") || lowerPath.contains("docker.app") || lowerPath.contains("orbstack.app") {
            return (.interactiveRuntime, .terminateApp)
        }
        if lowerName == "node" && (
            lowerCmd.contains("react-native") ||
            lowerCmd.contains("metro") ||
            lowerCmd.contains("expo") ||
            lowerCmd.contains("next dev") ||
            lowerCmd.contains("vite")
        ) {
            return (.interactiveRuntime, .sigterm)
        }

        // Exclude Apple system framework binaries from heavyApp classification
        if lowerPath.hasPrefix("/system/") || lowerPath.hasPrefix("/usr/") || lowerName.hasPrefix("com.apple.") || lowerName == "xcode" {
            return (.regular, .sigterm)
        }

        // Tier C: Heavy Browser & Electron helpers
        if lowerName.contains("code helper") ||
            lowerName == "visual studio code" ||
            lowerName.contains("chrome") ||
            lowerName.contains("coccoc") ||
            lowerName.contains("electron") ||
            lowerName.contains("zalo") ||
            lowerName.contains("slack") ||
            lowerName.contains("discord") ||
            lowerName.contains("safari") {
            return (.heavyApp, .sigterm)
        }

        return (.regular, .sigterm)
    }
}
