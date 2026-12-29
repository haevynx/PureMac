import Foundation

public struct WorkspaceBuildScanner: Sendable {
    public init() {}

    public func scan(roots: [URL], maxDepth: Int = 5) async -> [CleanItem] {
        var found: [CleanItem] = []
        for root in roots where FileManager.default.fileExists(atPath: root.path) {
            if Task.isCancelled { break }
            let canonicalRoot = root.resolvingSymlinksInPath().standardizedFileURL
            scanDirectory(canonicalRoot, workspaceRoot: canonicalRoot, currentDepth: 0, maxDepth: maxDepth, results: &found)
        }
        return found.sorted { $0.sizeBytes > $1.sizeBytes }
    }

    private func scanDirectory(_ dir: URL, workspaceRoot: URL, currentDepth: Int, maxDepth: Int, results: inout [CleanItem]) {
        guard currentDepth <= maxDepth, !Task.isCancelled else { return }
        let fm = FileManager.default
        guard let entries = try? fm.contentsOfDirectory(
            at: dir,
            includingPropertiesForKeys: [.isDirectoryKey, .isSymbolicLinkKey],
            options: []
        ) else { return }

        let names = Set(entries.map(\.lastPathComponent))

        // Check React Native / Android / iOS / Web project markers
        let isProject = names.contains("package.json") || names.contains("android") || names.contains("ios")
        if isProject {
            collectProjectArtifacts(projectDir: dir, workspaceRoot: workspaceRoot, results: &results)
        }

        for entry in entries {
            if Task.isCancelled { return }
            let name = entry.lastPathComponent
            if name == ".git" || name == "node_modules" || name == "Pods" || name == "build" || name == ".cxx" || name == ".gradle" || name == ".build" {
                continue
            }
            guard let rv = try? entry.resourceValues(forKeys: [.isDirectoryKey, .isSymbolicLinkKey]),
                  rv.isDirectory == true, rv.isSymbolicLink != true else {
                continue
            }
            scanDirectory(entry, workspaceRoot: workspaceRoot, currentDepth: currentDepth + 1, maxDepth: maxDepth, results: &results)
        }
    }

    private func isSafeNonSymlinkDescendant(_ target: URL, relativeTo base: URL, workspaceRoot: URL) -> Bool {
        // Check every intermediate path component from base down to target for symlinks
        var cursor = base
        let relComponents = target.standardizedFileURL.pathComponents.dropFirst(base.standardizedFileURL.pathComponents.count)
        for comp in relComponents {
            cursor = cursor.appendingPathComponent(comp)
            guard let rv = try? cursor.resourceValues(forKeys: [.isSymbolicLinkKey]),
                  rv.isSymbolicLink != true else {
                return false
            }
        }
        let resolvedTarget = target.resolvingSymlinksInPath().path
        let rootPath = workspaceRoot.resolvingSymlinksInPath().path
        return resolvedTarget == rootPath || resolvedTarget.hasPrefix(rootPath + "/")
    }

    private func collectProjectArtifacts(projectDir: URL, workspaceRoot: URL, results: inout [CleanItem]) {
        let projectName = projectDir.lastPathComponent
        let relativeTargets: [(String, String)] = [
            ("android/app/build", "Android App Build"),
            ("android/app/.cxx", "Android Native C++ (.cxx)"),
            ("android/.gradle", "Project Gradle Cache"),
            ("ios/build", "iOS Build Output"),
            (".next/cache", "Next.js Cache"),
            (".turbo", "Turborepo Cache"),
            (".parcel-cache", "Parcel Cache"),
            (".nuxt", "Nuxt Build Cache")
        ]

        let fm = FileManager.default
        for (rel, label) in relativeTargets {
            let target = projectDir.appendingPathComponent(rel)
            if fm.fileExists(atPath: target.path),
               isSafeNonSymlinkDescendant(target, relativeTo: projectDir, workspaceRoot: workspaceRoot) {
                let size = FileSizeCalculator.allocatedSize(of: target)
                if size > 0 {
                    results.append(CleanItem(
                        id: "ws-\(target.path)",
                        title: "\(projectName) — \(label)",
                        detail: target.path,
                        path: target,
                        sizeBytes: size,
                        tier: .safe,
                        deletionMode: .permanent,
                        requiresAdmin: false,
                        isSelected: true
                    ))
                }
            }
        }

        // Scan node_modules/*/android/{build,.cxx} and node_modules/@scope/*/android/{build,.cxx}
        let nm = projectDir.appendingPathComponent("node_modules")
        guard isSafeNonSymlinkDescendant(nm, relativeTo: projectDir, workspaceRoot: workspaceRoot),
              let packages = try? fm.contentsOfDirectory(
                at: nm,
                includingPropertiesForKeys: [.isDirectoryKey, .isSymbolicLinkKey],
                options: [.skipsHiddenFiles]
              ) else { return }

        for pkg in packages {
            guard let rv = try? pkg.resourceValues(forKeys: [.isDirectoryKey, .isSymbolicLinkKey]),
                  rv.isDirectory == true, rv.isSymbolicLink != true else { continue }
            if pkg.lastPathComponent.hasPrefix("@") {
                if let scoped = try? fm.contentsOfDirectory(at: pkg, includingPropertiesForKeys: [.isDirectoryKey, .isSymbolicLinkKey], options: [.skipsHiddenFiles]) {
                    for sub in scoped {
                        collectNodeModuleNativeBuilds(pkgDir: sub, projectDir: projectDir, workspaceRoot: workspaceRoot, projectName: projectName, results: &results)
                    }
                }
            } else {
                collectNodeModuleNativeBuilds(pkgDir: pkg, projectDir: projectDir, workspaceRoot: workspaceRoot, projectName: projectName, results: &results)
            }
        }
    }

    private func collectNodeModuleNativeBuilds(pkgDir: URL, projectDir: URL, workspaceRoot: URL, projectName: String, results: inout [CleanItem]) {
        let fm = FileManager.default
        for sub in ["android/build", "android/.cxx"] {
            let candidate = pkgDir.appendingPathComponent(sub)
            guard fm.fileExists(atPath: candidate.path),
                  isSafeNonSymlinkDescendant(candidate, relativeTo: projectDir, workspaceRoot: workspaceRoot) else { continue }
            let size = FileSizeCalculator.allocatedSize(of: candidate)
            if size > 0 {
                results.append(CleanItem(
                    id: "ws-nm-\(candidate.path)",
                    title: "\(projectName)/\(pkgDir.lastPathComponent) (\(sub))",
                    detail: candidate.path,
                    path: candidate,
                    sizeBytes: size,
                    tier: .safe,
                    deletionMode: .permanent,
                    requiresAdmin: false,
                    isSelected: true
                ))
            }
        }
    }
}
