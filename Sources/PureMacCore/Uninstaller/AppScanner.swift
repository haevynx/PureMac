import Foundation

public struct InstalledApp: Identifiable, Sendable, Hashable {
    public var id: String { bundleURL.path }
    public let name: String
    public let bundleIdentifier: String
    public let version: String
    public let bundleURL: URL
    public let bundleSizeBytes: Int64
    public var leftovers: [LeftoverItem]

    public var totalSizeBytes: Int64 {
        bundleSizeBytes + leftovers.reduce(0) { $0 + $1.sizeBytes }
    }

    public var selectedLeftoversSizeBytes: Int64 {
        leftovers.filter(\.isSelected).reduce(0) { $0 + $1.sizeBytes }
    }

    public init(
        name: String,
        bundleIdentifier: String,
        version: String,
        bundleURL: URL,
        bundleSizeBytes: Int64,
        leftovers: [LeftoverItem]
    ) {
        self.name = name
        self.bundleIdentifier = bundleIdentifier
        self.version = version
        self.bundleURL = bundleURL
        self.bundleSizeBytes = bundleSizeBytes
        self.leftovers = leftovers
    }
}

public actor AppScanner {
    private let leftoverFinder = LeftoverFinder()

    public init() {}

    public func scanApplications() async -> [InstalledApp] {
        let fm = FileManager.default
        let roots = [
            URL(fileURLWithPath: "/Applications"),
            fm.homeDirectoryForCurrentUser.appendingPathComponent("Applications")
        ]

        var appURLs: [URL] = []
        for root in roots {
            guard let entries = try? fm.contentsOfDirectory(
                at: root,
                includingPropertiesForKeys: [.isDirectoryKey],
                options: [.skipsHiddenFiles]
            ) else { continue }
            for entry in entries where entry.pathExtension == "app" {
                // Exclude PureMac itself from uninstall list
                if entry.lastPathComponent == "PureMac.app" { continue }
                appURLs.append(entry)
            }
        }

        // First pass: collect bundle IDs of all installed apps to prevent sibling leftover collisions
        var bundleIDByURL: [URL: String] = [:]
        for url in appURLs {
            let plistURL = url.appendingPathComponent("Contents/Info.plist")
            if let data = try? Data(contentsOf: plistURL),
               let dict = try? PropertyListSerialization.propertyList(from: data, format: nil) as? [String: Any],
               let bid = dict["CFBundleIdentifier"] as? String {
                bundleIDByURL[url] = bid
            }
        }
        let allInstalledBundleIDs = Set(bundleIDByURL.values)

        let apps: [InstalledApp] = await withTaskGroup(of: InstalledApp?.self) { group in
            for url in appURLs {
                group.addTask {
                    Self.inspectBundle(url: url, allBundleIDs: allInstalledBundleIDs, leftoverFinder: self.leftoverFinder)
                }
            }
            var collected: [InstalledApp] = []
            for await app in group {
                if let app { collected.append(app) }
            }
            return collected.sorted { $0.totalSizeBytes > $1.totalSizeBytes }
        }
        return apps
    }

    private static func inspectBundle(url: URL, allBundleIDs: Set<String>, leftoverFinder: LeftoverFinder) -> InstalledApp? {
        let plistURL = url.appendingPathComponent("Contents/Info.plist")
        let dict = (try? Data(contentsOf: plistURL))
            .flatMap { try? PropertyListSerialization.propertyList(from: $0, format: nil) as? [String: Any] } ?? [:]

        let bundleID = (dict["CFBundleIdentifier"] as? String) ?? ""
        if bundleID == "com.puremac.app" { return nil }

        let name = (dict["CFBundleDisplayName"] as? String)
            ?? (dict["CFBundleName"] as? String)
            ?? url.deletingPathExtension().lastPathComponent
        let version = (dict["CFBundleShortVersionString"] as? String) ?? "—"
        let size = FileSizeCalculator.allocatedSize(of: url)
        let leftovers = leftoverFinder.findLeftovers(
            bundleID: bundleID,
            appName: name,
            otherInstalledBundleIDs: allBundleIDs
        )

        return InstalledApp(
            name: name,
            bundleIdentifier: bundleID,
            version: version,
            bundleURL: url,
            bundleSizeBytes: size,
            leftovers: leftovers
        )
    }
}
