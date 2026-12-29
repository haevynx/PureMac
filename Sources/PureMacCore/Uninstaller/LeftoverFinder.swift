import Foundation

public enum LeftoverLaunchDomain: String, Sendable, Hashable {
    case none
    case userAgent
    case systemAgent
    case systemDaemon
}

public struct LeftoverItem: Identifiable, Sendable, Hashable {
    public var id: String { path.path }
    public let path: URL
    public let sizeBytes: Int64
    public let categoryLabel: String
    public let requiresAdmin: Bool
    public let launchDomain: LeftoverLaunchDomain
    public var isSelected: Bool

    public var isLaunchDaemon: Bool {
        launchDomain == .systemDaemon || launchDomain == .systemAgent
    }

    public init(
        path: URL,
        sizeBytes: Int64,
        categoryLabel: String,
        requiresAdmin: Bool,
        launchDomain: LeftoverLaunchDomain = .none,
        isSelected: Bool = true
    ) {
        self.path = path
        self.sizeBytes = sizeBytes
        self.categoryLabel = categoryLabel
        self.requiresAdmin = requiresAdmin
        self.launchDomain = launchDomain
        self.isSelected = isSelected
    }
}

public struct LeftoverFinder: Sendable {
    private static let sharedVendorUmbrellas: Set<String> = [
        "apple", "apple inc", "google", "microsoft", "adobe",
        "jetbrains", "mozilla", "oracle", "meta", "amazon", "caches", "preferences"
    ]

    private static let knownVariantSuffixes: Set<String> = [
        "canary", "beta", "dev", "nightly", "insiders", "alpha", "preview", "lite", "pro"
    ]

    public init() {}

    public func findLeftovers(
        bundleID: String,
        appName: String,
        otherInstalledBundleIDs: Set<String> = [],
        userLibrary: URL = FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent("Library"),
        systemLibrary: URL? = URL(fileURLWithPath: "/Library")
    ) -> [LeftoverItem] {
        var found: [LeftoverItem] = []
        var seen = Set<String>()

        let normalizedBundleID = bundleID.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        let normalizedAppName = appName.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        let compactAppName = normalizedAppName.replacingOccurrences(of: " ", with: "")
        let otherBundleIDs = Set(otherInstalledBundleIDs.map { $0.lowercased() }.filter { $0 != normalizedBundleID && !$0.isEmpty })

        let userDirs: [(String, String, LeftoverLaunchDomain)] = [
            ("Application Support", "Application Support", .none),
            ("Caches", "Caches", .none),
            ("Preferences", "Preferences", .none),
            ("Saved Application State", "Saved State", .none),
            ("Logs", "Logs", .none),
            ("Containers", "Containers", .none),
            ("Group Containers", "Group Containers", .none),
            ("HTTPStorages", "HTTPStorages", .none),
            ("WebKit", "WebKit", .none),
            ("LaunchAgents", "LaunchAgents", .userAgent)
        ]

        for (sub, label, domain) in userDirs {
            let base = userLibrary.appendingPathComponent(sub)
            scanDirectory(
                base: base,
                label: label,
                bundleID: normalizedBundleID,
                appName: normalizedAppName,
                compactAppName: compactAppName,
                otherBundleIDs: otherBundleIDs,
                strictBundleOnly: false,
                requiresAdmin: false,
                launchDomain: domain,
                seen: &seen,
                into: &found
            )
        }

        if let sysLib = systemLibrary {
            let sysDirs: [(String, String, LeftoverLaunchDomain)] = [
                ("Application Support", "System Application Support", .none),
                ("Caches", "System Caches", .none),
                ("Preferences", "System Preferences", .none),
                ("LaunchAgents", "System LaunchAgents", .systemAgent),
                ("LaunchDaemons", "System LaunchDaemons", .systemDaemon),
                ("PrivilegedHelperTools", "Privileged Helper Tools", .none)
            ]
            for (sub, label, domain) in sysDirs {
                let base = sysLib.appendingPathComponent(sub)
                scanDirectory(
                    base: base,
                    label: label,
                    bundleID: normalizedBundleID,
                    appName: normalizedAppName,
                    compactAppName: compactAppName,
                    otherBundleIDs: otherBundleIDs,
                    strictBundleOnly: true,
                    requiresAdmin: true,
                    launchDomain: domain,
                    seen: &seen,
                    into: &found
                )
            }
        }

        return found.sorted { $0.sizeBytes > $1.sizeBytes }
    }

    private func scanDirectory(
        base: URL,
        label: String,
        bundleID: String,
        appName: String,
        compactAppName: String,
        otherBundleIDs: Set<String>,
        strictBundleOnly: Bool,
        requiresAdmin: Bool,
        launchDomain: LeftoverLaunchDomain,
        seen: inout Set<String>,
        into found: inout [LeftoverItem]
    ) {
        let fm = FileManager.default
        guard let entries = try? fm.contentsOfDirectory(at: base, includingPropertiesForKeys: nil, options: [.skipsHiddenFiles]) else {
            return
        }

        for entry in entries {
            let rawName = entry.lastPathComponent
            let lowerName = rawName.lowercased()
            let stem = entry.deletingPathExtension().lastPathComponent.lowercased()

            // Never match shared vendor umbrella folders
            if Self.sharedVendorUmbrellas.contains(lowerName) || Self.sharedVendorUmbrellas.contains(stem) {
                continue
            }

            // Never match an entry that more specifically belongs to another installed app
            let belongsToSibling = otherBundleIDs.contains { sibling in
                sibling.count > bundleID.count && (
                    lowerName == sibling ||
                    stem == sibling ||
                    lowerName.hasPrefix(sibling + ".") ||
                    lowerName.hasSuffix("." + sibling)
                )
            }
            if belongsToSibling { continue }

            let matchesBundle = matchesBundleIdentifier(
                entryName: lowerName,
                stem: stem,
                bundleID: bundleID,
                isGroupContainer: label == "Group Containers"
            )

            let matchesAppName: Bool
            if strictBundleOnly || appName.count < 4 {
                matchesAppName = false
            } else {
                matchesAppName = (lowerName == appName || lowerName == compactAppName || stem == appName)
            }

            guard matchesBundle || matchesAppName else { continue }
            let canonical = entry.standardizedFileURL.path
            guard !seen.contains(canonical) else { continue }
            seen.insert(canonical)

            let size = FileSizeCalculator.allocatedSize(of: entry)
            found.append(LeftoverItem(
                path: entry,
                sizeBytes: size,
                categoryLabel: label,
                requiresAdmin: requiresAdmin,
                launchDomain: launchDomain,
                isSelected: true
            ))
        }
    }

    private func matchesBundleIdentifier(
        entryName: String,
        stem: String,
        bundleID: String,
        isGroupContainer: Bool
    ) -> Bool {
        guard !bundleID.isEmpty else { return false }

        if isGroupContainer {
            // Group Containers are typically "<TEAMID>.<bundleID>" or "group.<bundleID>"
            return entryName == bundleID || entryName.hasSuffix("." + bundleID)
        }

        if entryName == bundleID || stem == bundleID {
            return true
        }

        if entryName.hasPrefix(bundleID + ".") {
            let remainder = String(entryName.dropFirst(bundleID.count + 1))
            let firstSegment = remainder.split(separator: ".").first.map(String.init) ?? ""
            // Reject sibling release channel apps (e.g., com.google.Chrome.canary / .beta)
            if Self.knownVariantSuffixes.contains(firstSegment) {
                return false
            }
            return true
        }

        return false
    }
}
