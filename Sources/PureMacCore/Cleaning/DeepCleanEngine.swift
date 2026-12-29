import Foundation

public actor DeepCleanEngine {
    private let avdAnalyzer = AndroidAVDAnalyzer()
    private let simulatorAnalyzer = SimulatorAnalyzer()
    private let workspaceScanner = WorkspaceBuildScanner()
    private let fdaChecker = FullDiskAccessChecker()

    public init() {}

    public func scanAll(workspaceRoots: [URL], includeSystemPaths: Bool = true) async -> [CleanCategory] {
        let home = FileManager.default.homeDirectoryForCurrentUser

        async let sysItems = scanSystemAndAppCaches(home: home, includeSystemPaths: includeSystemPaths)
        async let devItems = scanDeveloperJunk(home: home, workspaceRoots: workspaceRoots)
        async let mobileItems = scanXcodeAndAndroidSDK(home: home)
        async let reviewItems = scanReviewData(home: home)

        let (sys, dev, mobile, review) = await (sysItems, devItems, mobileItems, reviewItems)

        return [
            CleanCategory(
                id: "system",
                key: "system",
                titleKey: "clean.cat.system",
                subtitleKey: "clean.cat.system.sub",
                iconName: "trash-bin-minimalistic-bold-duotone",
                items: sys
            ),
            CleanCategory(
                id: "dev",
                key: "dev",
                titleKey: "clean.cat.dev",
                subtitleKey: "clean.cat.dev.sub",
                iconName: "code-square-bold-duotone",
                items: dev
            ),
            CleanCategory(
                id: "mobile",
                key: "mobile",
                titleKey: "clean.cat.mobile",
                subtitleKey: "clean.cat.mobile.sub",
                iconName: "smartphone-2-bold-duotone",
                items: mobile
            ),
            CleanCategory(
                id: "review",
                key: "review",
                titleKey: "clean.cat.review",
                subtitleKey: "clean.cat.review.sub",
                iconName: "layers-minimalistic-bold-duotone",
                items: review
            )
        ]
    }

    private func scanSystemAndAppCaches(home: URL, includeSystemPaths: Bool) -> [CleanItem] {
        let fm = FileManager.default
        var items: [CleanItem] = []

        // 1. ShipIt updater caches (*.ShipIt)
        let cachesDir = home.appendingPathComponent("Library/Caches")
        if let cacheEntries = try? fm.contentsOfDirectory(at: cachesDir, includingPropertiesForKeys: nil, options: [.skipsHiddenFiles]) {
            for entry in cacheEntries where entry.lastPathComponent.hasSuffix(".ShipIt") {
                let size = FileSizeCalculator.allocatedSize(of: entry)
                if size > 0 {
                    items.append(CleanItem(
                        id: "cache-shipit-\(entry.lastPathComponent)",
                        title: "Update Cache: \(entry.lastPathComponent)",
                        detail: entry.path,
                        path: entry,
                        sizeBytes: size,
                        tier: .safe,
                        deletionMode: .permanent,
                        requiresAdmin: false,
                        isSelected: true
                    ))
                }
            }
        }

        // 2. Known safe user app/tool caches (excluding Google/Chrome which belongs in Review)
        let knownSafeCaches: [(String, String, Bool)] = [
            ("Library/Caches/JetBrains", "JetBrains IDE Cache", false),
            ("Library/Caches/typescript", "TypeScript Server Cache", false),
            ("Library/Caches/Yarn", "Yarn Cache", false),
            ("Library/Caches/CocoaPods", "CocoaPods Cache", false),
            ("Library/Caches/Homebrew", "Homebrew Download Cache", false),
            ("Library/Caches/com.apple.dt.Xcode", "Xcode HTTP/Index Cache", false),
            ("Library/Logs", "User Application Logs", true)
        ]
        for (rel, title, clearOnly) in knownSafeCaches {
            let url = home.appendingPathComponent(rel)
            guard fm.fileExists(atPath: url.path) else { continue }
            let size = FileSizeCalculator.allocatedSize(of: url)
            if size > 1_048_576 {
                items.append(CleanItem(
                    id: "sys-\(rel)",
                    title: title,
                    detail: url.path,
                    path: url,
                    sizeBytes: size,
                    tier: .safe,
                    deletionMode: .permanent,
                    requiresAdmin: false,
                    isSelected: true,
                    clearContentsOnly: clearOnly
                ))
            }
        }

        // Google non-browser caches only (never touch Library/Caches/Google/Chrome in Safe tier)
        items.append(contentsOf: Self.scanSafeGoogleCacheChildren(googleDir: home.appendingPathComponent("Library/Caches/Google")))

        // 3. Trash
        let trashURL = home.appendingPathComponent(".Trash")
        if fdaChecker.hasFullDiskAccess() {
            let trashSize = FileSizeCalculator.allocatedSize(of: trashURL)
            if trashSize > 0 {
                items.append(CleanItem(
                    id: "sys-trash",
                    title: "Thùng rác (Trash)",
                    detail: trashURL.path,
                    path: trashURL,
                    sizeBytes: trashSize,
                    tier: .safe,
                    deletionMode: .permanent,
                    requiresAdmin: false,
                    isSelected: true,
                    actionKind: .finderTrash
                ))
            }
        } else {
            items.append(CleanItem(
                id: "sys-trash-finder",
                title: "Thùng rác (Empty via Finder)",
                detail: "Cần Full Disk Access để đo dung lượng chính xác; có thể dọn qua Finder",
                path: trashURL,
                sizeBytes: 0,
                tier: .review,
                deletionMode: .permanent,
                requiresAdmin: false,
                isSelected: false,
                badge: "Cần FDA",
                actionKind: .finderTrash
            ))
        }

        // 4. System Logs (optional admin)
        if includeSystemPaths {
            let sysLogs = URL(fileURLWithPath: "/Library/Logs/DiagnosticReports")
            if fm.fileExists(atPath: sysLogs.path) {
                let size = FileSizeCalculator.allocatedSize(of: sysLogs)
                if size > 1_048_576 {
                    items.append(CleanItem(
                        id: "sys-diag-logs",
                        title: "System Diagnostic Logs",
                        detail: sysLogs.path,
                        path: sysLogs,
                        sizeBytes: size,
                        tier: .safe,
                        deletionMode: .permanent,
                        requiresAdmin: true,
                        isSelected: true
                    ))
                }
            }
        }

        return items.sorted { $0.sizeBytes > $1.sizeBytes }
    }

    public static func scanSafeGoogleCacheChildren(googleDir: URL) -> [CleanItem] {
        let fm = FileManager.default
        guard let children = try? fm.contentsOfDirectory(
            at: googleDir,
            includingPropertiesForKeys: [.isSymbolicLinkKey],
            options: [.skipsHiddenFiles]
        ) else { return [] }

        let excludedBrowserFolders: Set<String> = ["chrome", "chrome beta", "chrome canary", "chrome dev"]
        var result: [CleanItem] = []
        for child in children {
            let name = child.lastPathComponent
            if excludedBrowserFolders.contains(name.lowercased()) { continue }
            guard (try? child.resourceValues(forKeys: [.isSymbolicLinkKey]).isSymbolicLink) != true else { continue }
            let size = FileSizeCalculator.allocatedSize(of: child)
            if size > 1_048_576 {
                result.append(CleanItem(
                    id: "sys-google-\(name)",
                    title: "Google Cache: \(name)",
                    detail: child.path,
                    path: child,
                    sizeBytes: size,
                    tier: .safe,
                    deletionMode: .permanent,
                    requiresAdmin: false,
                    isSelected: true
                ))
            }
        }
        return result
    }

    private func scanDeveloperJunk(home: URL, workspaceRoots: [URL]) async -> [CleanItem] {
        let fm = FileManager.default
        var items: [CleanItem] = []

        let devCaches: [(String, String, SafetyTier)] = [
            (".gradle/caches", "Gradle Global Caches", .safe),
            (".gradle/.tmp", "Gradle Temp Files", .safe),
            (".npm/_cacache", "npm Package Cache", .safe),
            (".cache/codex-runtimes", "Codex Runtime Cache", .safe),
            (".cache/giget", "Giget Template Cache", .safe),
            (".cache/pip", "Python pip Cache", .safe),
            (".cache/uv", "Python uv Cache", .safe),
            ("Library/Android/sdk/.downloadIntermediates", "Android SDK Partial Downloads", .safe),
            (".pnpm-store", "pnpm Content Store", .review)
        ]

        for (rel, title, tier) in devCaches {
            let url = home.appendingPathComponent(rel)
            guard fm.fileExists(atPath: url.path) else { continue }
            let size = FileSizeCalculator.allocatedSize(of: url)
            if size > 1_048_576 {
                items.append(CleanItem(
                    id: "dev-\(rel)",
                    title: title,
                    detail: url.path,
                    path: url,
                    sizeBytes: size,
                    tier: tier,
                    deletionMode: .permanent,
                    requiresAdmin: false,
                    isSelected: tier == .safe
                ))
            }
        }

        let workspaceArtifacts = await workspaceScanner.scan(roots: workspaceRoots, maxDepth: 5)
        items.append(contentsOf: workspaceArtifacts)
        return items.sorted { $0.sizeBytes > $1.sizeBytes }
    }

    private func scanXcodeAndAndroidSDK(home: URL) -> [CleanItem] {
        let fm = FileManager.default
        var items: [CleanItem] = []

        let xcodePaths: [(String, String, SafetyTier, Bool)] = [
            ("Library/Developer/Xcode/DerivedData", "Xcode DerivedData", .safe, true),
            ("Library/Developer/CoreSimulator/Caches", "CoreSimulator User Caches", .safe, true),
            ("Library/Developer/Xcode/Archives", "Xcode Archives", .review, false),
            ("Library/Developer/Xcode/iOS DeviceSupport", "iOS DeviceSupport Symbols", .review, false)
        ]
        for (rel, title, tier, clearOnly) in xcodePaths {
            let url = home.appendingPathComponent(rel)
            guard fm.fileExists(atPath: url.path) else { continue }
            let size = FileSizeCalculator.allocatedSize(of: url)
            if size > 1_048_576 {
                items.append(CleanItem(
                    id: "xcode-\(rel)",
                    title: title,
                    detail: url.path,
                    path: url,
                    sizeBytes: size,
                    tier: tier,
                    deletionMode: .permanent,
                    requiresAdmin: false,
                    isSelected: tier == .safe,
                    clearContentsOnly: clearOnly
                ))
            }
        }

        // Android SDK unused vs active system images
        items.append(contentsOf: avdAnalyzer.scanSystemImages())

        // iOS Simulator devices & runtimes
        let (simDevices, refRuntimes) = simulatorAnalyzer.scanSimulatorDevices()
        items.append(contentsOf: simDevices)
        items.append(contentsOf: simulatorAnalyzer.scanSimulatorRuntimes(referencedRuntimes: refRuntimes))

        return items.sorted { $0.sizeBytes > $1.sizeBytes }
    }

    private func scanReviewData(home: URL) -> [CleanItem] {
        let fm = FileManager.default
        var items: [CleanItem] = []

        let reviewPaths: [(String, String, String)] = [
            ("Library/Caches/CocCoc", "Cốc Cốc Browser Cache", "Cache trình duyệt"),
            ("Library/Caches/Google/Chrome", "Google Chrome Cache", "Cache trình duyệt"),
            (".claude/projects", "Claude Code Session Logs", "Lịch sử chat AI"),
            ("Library/Application Support/ZaloData", "Zalo Local Data (Nên dọn trong app Zalo)", "Dữ liệu chat/file")
        ]

        for (rel, title, badge) in reviewPaths {
            let url = home.appendingPathComponent(rel)
            guard fm.fileExists(atPath: url.path) else { continue }
            let size = FileSizeCalculator.allocatedSize(of: url)
            if size > 5 * 1_048_576 {
                items.append(CleanItem(
                    id: "review-\(rel)",
                    title: title,
                    detail: url.path,
                    path: url,
                    sizeBytes: size,
                    tier: .review,
                    deletionMode: .trash,
                    requiresAdmin: false,
                    isSelected: false,
                    badge: badge,
                    isLockedFromAutoSelect: rel.contains("ZaloData")
                ))
            }
        }

        return items.sorted { $0.sizeBytes > $1.sizeBytes }
    }
}
