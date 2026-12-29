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
        var all: [LaunchAgentItem] = []
        all.append(contentsOf: Self.parseDirectory(home.appendingPathComponent("Library/LaunchAgents"), scope: .userAgent))
        all.append(contentsOf: Self.parseDirectory(URL(fileURLWithPath: "/Library/LaunchAgents"), scope: .systemAgent))
        all.append(contentsOf: Self.parseDirectory(URL(fileURLWithPath: "/Library/LaunchDaemons"), scope: .systemDaemon))
        return all.sorted { ($0.scope.rawValue, $0.label.lowercased()) < ($1.scope.rawValue, $1.label.lowercased()) }
    }

    public static func parseDirectory(_ dir: URL, scope: LaunchScope) -> [LaunchAgentItem] {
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
            let disabled = (dict["Disabled"] as? Bool) ?? false
            let lower = label.lowercased()
            let isProtected = protectedPrefixes.contains { lower.hasPrefix($0) }

            items.append(LaunchAgentItem(
                label: label,
                plistURL: url,
                programPath: program,
                scope: scope,
                runAtLoad: runAtLoad,
                isEnabled: !disabled,
                isProtected: isProtected
            ))
        }
        return items
    }

    public func setEnabled(_ item: LaunchAgentItem, enabled: Bool) async throws {
        guard !item.isProtected else { return }

        if item.scope == .userAgent {
            let uid = getuid()
            let domainTarget = "gui/\(uid)"
            let proc = Process()
            proc.executableURL = URL(fileURLWithPath: "/bin/launchctl")
            proc.arguments = enabled
                ? ["enable", "\(domainTarget)/\(item.label)"]
                : ["disable", "\(domainTarget)/\(item.label)"]
            proc.standardOutput = Pipe()
            proc.standardError = Pipe()
            try proc.run()
            proc.waitUntilExit()

            // Also bootout/bootstrap cleanly
            let ctl = Process()
            ctl.executableURL = URL(fileURLWithPath: "/bin/launchctl")
            ctl.arguments = enabled
                ? ["bootstrap", domainTarget, item.plistURL.path]
                : ["bootout", domainTarget, item.plistURL.path]
            ctl.standardOutput = Pipe()
            ctl.standardError = Pipe()
            try? ctl.run()
            ctl.waitUntilExit()

            // Persist Disabled key in user plist
            if let data = try? Data(contentsOf: item.plistURL),
               var dict = try? PropertyListSerialization.propertyList(from: data, format: nil) as? [String: Any] {
                dict["Disabled"] = !enabled
                if let out = try? PropertyListSerialization.data(fromPropertyList: dict, format: .xml, options: 0) {
                    try? out.write(to: item.plistURL)
                }
            }
        } else {
            var cmds: [PrivilegedCommand] = []
            if enabled {
                cmds.append(.launchctlEnableSystem(label: item.label))
            } else {
                cmds.append(.launchctlDisableSystem(label: item.label))
                cmds.append(.launchctlBootoutSystem(plistURL: item.plistURL))
            }
            _ = try await privilegedRunner.execute(cmds)
        }
    }
}
