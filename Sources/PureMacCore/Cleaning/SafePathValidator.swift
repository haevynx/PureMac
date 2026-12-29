import Foundation

public struct PathValidationResult: Sendable, Hashable {
    public let isAllowed: Bool
    public let reason: String?

    public static let allowed = PathValidationResult(isAllowed: true, reason: nil)
    public static func denied(_ reason: String) -> PathValidationResult {
        PathValidationResult(isAllowed: false, reason: reason)
    }
}

public struct SafePathValidator: Sendable {
    public let homeDirectory: URL

    public init(homeDirectory: URL = FileManager.default.homeDirectoryForCurrentUser) {
        self.homeDirectory = homeDirectory.standardizedFileURL
    }

    public func validate(
        url: URL,
        allowedRoots: [URL]? = nil,
        allowAppBundleDeletion: Bool = false,
        protectUserContentSubtrees: Bool = true
    ) -> PathValidationResult {
        let rawPath = url.path
        if rawPath.isEmpty || rawPath.unicodeScalars.contains(where: { $0.value < 0x20 || $0.value == 0x7F }) {
            return .denied("Invalid path characters")
        }

        let standardized = url.standardizedFileURL
        let resolved = standardized.resolvingSymlinksInPath()
        let canonicalPath = normalize(resolved.path)
        let standardizedPath = normalize(standardized.path)
        let homePath = normalize(homeDirectory.resolvingSymlinksInPath().path)
        let stdHomePath = normalize(homeDirectory.path)

        // Check symlink escape: never allow automated cleanup of symlinks escaping or targeting protected folders
        if let vals = try? standardized.resourceValues(forKeys: [.isSymbolicLinkKey]),
           vals.isSymbolicLink == true {
            if protectUserContentSubtrees {
                return .denied("Symlink target blocked during automated cleanup")
            }
            if let roots = allowedRoots, !roots.isEmpty {
                let insideRoot = roots.contains { root in
                    let normRoot = normalize(root.resolvingSymlinksInPath().path)
                    return isEqualOrDescendant(canonicalPath, of: normRoot)
                }
                if !insideRoot {
                    return .denied("Symlink escapes allowed root")
                }
            }
        }

        for (candidate, homeCandidate) in [(standardizedPath, stdHomePath), (canonicalPath, homePath)] {
            if isHardProtected(
                path: candidate,
                homePath: homeCandidate,
                allowAppBundleDeletion: allowAppBundleDeletion,
                protectUserContentSubtrees: protectUserContentSubtrees
            ) {
                return .denied("Path is protected: \(candidate)")
            }
        }

        if let roots = allowedRoots, !roots.isEmpty {
            let matchesAllowed = roots.contains { root in
                let normRoot = normalize(root.resolvingSymlinksInPath().path)
                return isEqualOrDescendant(canonicalPath, of: normRoot)
            }
            if !matchesAllowed {
                return .denied("Path is outside allowed roots")
            }
        }

        return .allowed
    }

    private func isHardProtected(
        path: String,
        homePath: String,
        allowAppBundleDeletion: Bool,
        protectUserContentSubtrees: Bool
    ) -> Bool {
        let exactForbidden: Set<String> = [
            "/", "/System", "/usr", "/bin", "/sbin", "/etc", "/var", "/private",
            "/private/etc", "/private/var", "/Library", "/Applications", "/Users",
            homePath,
            "\(homePath)/Desktop",
            "\(homePath)/Documents",
            "\(homePath)/Pictures",
            "\(homePath)/Movies",
            "\(homePath)/Music",
            "\(homePath)/Library",
            "\(homePath)/Applications"
        ]
        if exactForbidden.contains(path) {
            return true
        }

        var protectedPrefixes = [
            "/System", "/usr", "/bin", "/sbin", "/etc", "/private/etc",
            "\(homePath)/.ssh", "\(homePath)/.aws", "\(homePath)/.gnupg"
        ]

        // Protect /var and /private/var except test/user temporary directories under /private/var/folders or /var/folders when homePath is inside temp
        let isTempHome = homePath.hasPrefix("/private/var/folders/") || homePath.hasPrefix("/var/folders/")
        if !isTempHome {
            protectedPrefixes.append(contentsOf: ["/var", "/private/var"])
        }

        if protectUserContentSubtrees {
            protectedPrefixes.append(contentsOf: [
                "\(homePath)/Desktop",
                "\(homePath)/Documents",
                "\(homePath)/Pictures",
                "\(homePath)/Movies",
                "\(homePath)/Music"
            ])
        }

        for prefix in protectedPrefixes where isEqualOrDescendant(path, of: prefix) {
            return true
        }

        // Protect any .git directory or contents inside .git
        let components = path.split(separator: "/")
        if components.contains(".git") {
            return true
        }

        // Protect PureMac itself
        if path.hasSuffix("/PureMac.app") || path.contains("/PureMac.app/") {
            return true
        }

        // Protect /Applications bundles unless explicitly permitted (Uninstaller)
        if isEqualOrDescendant(path, of: "/Applications") || isEqualOrDescendant(path, of: "\(homePath)/Applications") {
            if !allowAppBundleDeletion || !path.hasSuffix(".app") {
                return true
            }
        }

        return false
    }

    private func normalize(_ path: String) -> String {
        if path == "/" { return "/" }
        var p = path
        while p.count > 1 && p.hasSuffix("/") {
            p.removeLast()
        }
        return p
    }

    private func isEqualOrDescendant(_ path: String, of root: String) -> Bool {
        path == root || path.hasPrefix(root == "/" ? "/" : root + "/")
    }
}
