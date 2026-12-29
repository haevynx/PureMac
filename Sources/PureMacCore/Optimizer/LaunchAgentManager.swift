import Foundation

public enum LaunchScope: String, Sendable, Hashable {
    case userAgent
    case systemAgent
    case systemDaemon

    public var requiresAdmin: Bool {
        self != .userAgent
    }
}

public struct LaunchAgentItem: Identifiable, Sendable, Hashable {
    public var id: String { "\(scope.rawValue)::\(plistURL.path)" }
    public let label: String
    public let plistURL: URL
    public let programPath: String
    public let scope: LaunchScope
    public let runAtLoad: Bool
    public var isEnabled: Bool
    public let isProtected: Bool

    public init(
        label: String,
        plistURL: URL,
        programPath: String,
        scope: LaunchScope,
        runAtLoad: Bool,
        isEnabled: Bool,
        isProtected: Bool
    ) {
        self.label = label
        self.plistURL = plistURL
        self.programPath = programPath
        self.scope = scope
        self.runAtLoad = runAtLoad
        self.isEnabled = isEnabled
        self.isProtected = isProtected
    }
}

public actor LaunchAgentManager {
    public let loginItemsSettingsURL = URL(string: "x-apple.systempreferences:com.apple.LoginItems-Settings.extension")!
    private let privilegedRunner: PrivilegedRunner

    private static let protectedPrefixes = [
        "com.apple.",
        "org.macosforge.",
        "com.openssh.",
        "com.cloudflare.1dot1dot1dot1",
        "com.wireguard.",
        "com.tailscale.",
        "com.crowdstrike.",
        "com.sentinelone."
    ]

    public init(privilegedRunner: PrivilegedRunner = PrivilegedRunner()) {
        self.privilegedRunner = privilegedRunner
    }

    public func scanAll() -> [LaunchAgentItem] {
        let home = FileManager.default.homeDirectoryForCurrentUser
        let userDisabled = Self.readDisabledOverrides(domain: "gui/\(getuid())")
        let sysDisabled = Self.readDisabledOverrides(domain: "system")

        var all: [LaunchAgentItem] = []
        all.append(contentsOf: Self.parseDirectory(home.appendingPathComponent("Library/LaunchAgents"), scope: .userAgent, disabledOverrides: userDisabled))
        all.append(contentsOf: Self.parseDirectory(URL(fileURLWithPath: "/Library/LaunchAgents"), scope: .systemAgent, disabledOverrides: userDisabled))
        all.append(contentsOf: Self.parseDirectory(URL(fileURLWithPath: "/Library/LaunchDaemons"), scope: .systemDaemon, disabledOverrides: sysDisabled))
        return all.sorted { ($0.scope.rawValue, $0.label.lowercased()) < ($1.scope.rawValue, $1.label.lowercased()) }
    }

    public static func parseDirectory(
        _ dir: URL,
        scope: LaunchScope,
        disabledOverrides: [String: Bool] = [:]
    ) -> [LaunchAgentItem] {
        let fm = FileManager.default
        guard let entries = try? fm.contentsOfDirectory(at: dir, includingPropertiesForKeys: nil, options: [.skipsHiddenFiles]) else {
            return []
        }

        var items: [LaunchAgentItem] = []
        for url in entries where url.pathExtension == "plist" {
            guard let data = try? Data(contentsOf: url),
                  let dict = try? PropertyListSerialization.propertyList(from: data, format: nil) as? [String: Any] else {
                continue
            }
            let label = (dict["Label"] as? String) ?? url.deletingPathExtension().lastPathComponent
            let program: String
            if let prog = dict["Program"] as? String {
                program = prog
            } else if let args = dict["ProgramArguments"] as? [String], let first = args.first {
                program = first
            } else {
                program = ""
            }
            let runAtLoad = (dict["RunAtLoad"] as? Bool) ?? false
            let plistDisabled = (dict["Disabled"] as? Bool) ?? false
            let effectiveDisabled = disabledOverrides[label] ?? plistDisabled
            let lower = label.lowercased()
            let isProtected = protectedPrefixes.contains { lower.hasPrefix($0) }

            items.append(LaunchAgentItem(
                label: label,
                plistURL: url,
                programPath: program,
                scope: scope,
                runAtLoad: runAtLoad,
                isEnabled: !effectiveDisabled,
                isProtected: isProtected
            ))
        }
        return items
    }

    private static func readDisabledOverrides(domain: String) -> [String: Bool] {
        let proc = Process()
        proc.executableURL = URL(fileURLWithPath: "/bin/launchctl")
        proc.arguments = ["print-disabled", domain]
        let pipe = Pipe()
        proc.standardOutput = pipe
        proc.standardError = FileHandle.nullDevice
        do {
            try proc.run()
            let data = pipe.fileHandleForReading.readDataToEndOfFile()
            proc.waitUntilExit()
            guard proc.terminationStatus == 0 else { return [:] }
            let text = String(decoding: data, as: UTF8.self)
            var overrides: [String: Bool] = [:]
            for line in text.components(separatedBy: .newlines) {
                let trimmed = line.trimmingCharacters(in: .whitespaces)
                guard trimmed.hasPrefix("\""), let endQuote = trimmed.dropFirst().firstIndex(of: "\"") else { continue }
                let label = String(trimmed[trimmed.index(after: trimmed.startIndex)..<endQuote])
                if trimmed.contains("=> disabled") || trimmed.contains("=> true") {
                    overrides[label] = true
                } else if trimmed.contains("=> enabled") || trimmed.contains("=> false") {
                    overrides[label] = false
                }
            }
            return overrides
        } catch {
            return [:]
        }
    }

    public func setEnabled(_ item: LaunchAgentItem, enabled: Bool) async throws {
        guard !item.isProtected else { return }
        let uid = getuid()

        if item.scope == .userAgent {
            let domainTarget = "gui/\(uid)"
            let proc = Process()
            proc.executableURL = URL(fileURLWithPath: "/bin/launchctl")
            proc.arguments = enabled
                ? ["enable", "\(domainTarget)/\(item.label)"]
                : ["disable", "\(domainTarget)/\(item.label)"]
            proc.standardOutput = FileHandle.nullDevice
            proc.standardError = FileHandle.nullDevice
            try proc.run()
            proc.waitUntilExit()
            guard proc.terminationStatus == 0 else {
                throw PrivilegedError.executionFailed("launchctl \(enabled ? "enable" : "disable") failed (\(proc.terminationStatus))")
            }

            let ctl = Process()
            ctl.executableURL = URL(fileURLWithPath: "/bin/launchctl")
            ctl.arguments = enabled
                ? ["bootstrap", domainTarget, item.plistURL.path]
                : ["bootout", domainTarget, item.plistURL.path]
            ctl.standardOutput = FileHandle.nullDevice
            ctl.standardError = FileHandle.nullDevice
            try? ctl.run()
            ctl.waitUntilExit()

            let data = try Data(contentsOf: item.plistURL)
            if var dict = try PropertyListSerialization.propertyList(from: data, format: nil) as? [String: Any] {
                dict["Disabled"] = !enabled
                let out = try PropertyListSerialization.data(fromPropertyList: dict, format: .xml, options: 0)
                try out.write(to: item.plistURL)
            }
        } else if item.scope == .systemAgent {
            var cmds: [PrivilegedCommand] = []
            if enabled {
                cmds.append(.launchctlBootstrapUser(uid: uid, plistURL: item.plistURL))
            } else {
                cmds.append(.launchctlBootoutUser(uid: uid, plistURL: item.plistURL))
            }
            // Also toggle user gui override directly
            let proc = Process()
            proc.executableURL = URL(fileURLWithPath: "/bin/launchctl")
            proc.arguments = [enabled ? "enable" : "disable", "gui/\(uid)/\(item.label)"]
            proc.standardOutput = FileHandle.nullDevice
            proc.standardError = FileHandle.nullDevice
            try? proc.run()
            proc.waitUntilExit()
            _ = try await privilegedRunner.execute(cmds)
        } else {
            var cmds: [PrivilegedCommand] = []
            if enabled {
                cmds.append(.launchctlEnableSystem(label: item.label))
                cmds.append(.launchctlBootstrapSystem(plistURL: item.plistURL))
            } else {
                cmds.append(.launchctlDisableSystem(label: item.label))
                cmds.append(.launchctlBootoutSystem(plistURL: item.plistURL))
            }
            _ = try await privilegedRunner.execute(cmds)
        }
    }
}
