import Foundation

public struct LeftoverItem: Identifiable, Sendable, Hashable {
    public var id: String { path.path }
    public let path: URL
    public let sizeBytes: Int64
    public let categoryLabel: String
    public let requiresAdmin: Bool
    public let isLaunchDaemon: Bool
    public var isSelected: Bool

    public init(
        path: URL,
        sizeBytes: Int64,
        categoryLabel: String,
        requiresAdmin: Bool,
        isLaunchDaemon: Bool,
        isSelected: Bool = true
    ) {
        self.path = path
        self.sizeBytes = sizeBytes
        self.categoryLabel = categoryLabel
        self.requiresAdmin = requiresAdmin
        self.isLaunchDaemon = isLaunchDaemon
        self.isSelected = isSelected
    }
}

public struct LeftoverFinder: Sendable {
    private static let sharedVendorUmbrellas: Set<String> = [
        "apple", "apple inc", "google", "microsoft", "adobe",
        "jetbrains", "mozilla", "oracle", "meta", "amazon", "caches", "preferences"
    ]

    public init() {}

    public func findLeftovers(
        bundleID: String,
        appName: String,
        userLibrary: URL = FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent("Library"),
        systemLibrary: URL? = URL(fileURLWithPath: "/Library")
    ) -> [LeftoverItem] {
        var found: [LeftoverItem] = []
        var seen = Set<String>()

        let normalizedBundleID = bundleID.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        let normalizedAppName = appName.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        let compactAppName = normalizedAppName.replacingOccurrences(of: " ", with: "")

        let userDirs: [(String, String)] = [
            ("Application Support", "Application Support"),
            ("Caches", "Caches"),
            ("Preferences", "Preferences"),
            ("Saved Application State", "Saved State"),
            ("Logs", "Logs"),
            ("Containers", "Containers"),
            ("Group Containers", "Group Containers"),
            ("HTTPStorages", "HTTPStorages"),
            ("WebKit", "WebKit"),
            ("LaunchAgents", "LaunchAgents")
        ]

        for (sub, label) in userDirs {
            let base = userLibrary.appendingPathComponent(sub)
            scanDirectory(
                base: base,
                label: label,
                bundleID: normalizedBundleID,
                appName: normalizedAppName,
                compactAppName: compactAppName,
                strictBundleOnly: false,
                requiresAdmin: false,
                isLaunchDaemon: false,
                seen: &seen,
                into: &found
            )
        }

        if let sysLib = systemLibrary {
            let sysDirs: [(String, String, Bool)] = [
                ("Application Support", "System Application Support", false),
                ("Caches", "System Caches", false),
                ("Preferences", "System Preferences", false),
                ("LaunchAgents", "System LaunchAgents", true),
                ("LaunchDaemons", "System LaunchDaemons", true),
                ("PrivilegedHelperTools", "Privileged Helper Tools", false)
            ]
            for (sub, label, isDaemon) in sysDirs {
                let base = sysLib.appendingPathComponent(sub)
                scanDirectory(
                    base: base,
                    label: label,
                    bundleID: normalizedBundleID,
                    appName: normalizedAppName,
                    compactAppName: compactAppName,
                    strictBundleOnly: true,
                    requiresAdmin: true,
                    isLaunchDaemon: isDaemon,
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
        strictBundleOnly: Bool,
        requiresAdmin: Bool,
        isLaunchDaemon: Bool,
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

            let matchesBundle = !bundleID.isEmpty && (
                lowerName == bundleID ||
                lowerName.hasPrefix(bundleID + ".") ||
                stem == bundleID ||
                (label == "Group Containers" && lowerName.contains(bundleID))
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
                isLaunchDaemon: isLaunchDaemon,
                isSelected: true
            ))
        }
    }
}
