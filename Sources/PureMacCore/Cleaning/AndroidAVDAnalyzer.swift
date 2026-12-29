import Foundation

public struct AndroidAVDAnalyzer: Sendable {
    public init() {}

    public static func defaultAVDRoot() -> URL {
        if let env = ProcessInfo.processInfo.environment["ANDROID_AVD_HOME"], !env.isEmpty {
            return URL(fileURLWithPath: env)
        }
        return FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent(".android/avd")
    }

    public static func defaultSDKRoot() -> URL {
        let env = ProcessInfo.processInfo.environment
        if let home = env["ANDROID_HOME"] ?? env["ANDROID_SDK_ROOT"], !home.isEmpty {
            return URL(fileURLWithPath: home)
        }
        return FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent("Library/Android/sdk")
    }

    public func scanSystemImages(
        avdRoot: URL = AndroidAVDAnalyzer.defaultAVDRoot(),
        sdkRoot: URL = AndroidAVDAnalyzer.defaultSDKRoot()
    ) -> [CleanItem] {
        let fm = FileManager.default
        let imagesRoot = sdkRoot.appendingPathComponent("system-images")
        guard let imageDirs = try? fm.contentsOfDirectory(
            at: imagesRoot,
            includingPropertiesForKeys: [.isDirectoryKey],
            options: [.skipsHiddenFiles]
        ) else {
            return []
        }

        // Fail-safe if avdRoot does not exist or cannot be read
        var activeByImageName: [String: [String]] = [:]
        var hasUnparseableAVD = false

        if !fm.fileExists(atPath: avdRoot.path) {
            hasUnparseableAVD = true
        } else if let avdEntries = try? fm.contentsOfDirectory(
            at: avdRoot,
            includingPropertiesForKeys: [.isDirectoryKey],
            options: []
        ) {
            var avdDirsToParse: [(name: String, dir: URL)] = []
            var seenDirs = Set<String>()

            for entry in avdEntries {
                let ext = entry.pathExtension.lowercased()
                if ext == "avd" {
                    let key = entry.standardizedFileURL.path
                    if seenDirs.insert(key).inserted {
                        avdDirsToParse.append((entry.deletingPathExtension().lastPathComponent, entry))
                    }
                } else if ext == "ini" {
                    // Check for relocated AVD via path=... inside <name>.ini
                    if let content = try? String(contentsOf: entry, encoding: .utf8) {
                        for line in content.components(separatedBy: .newlines) {
                            let trimmed = line.trimmingCharacters(in: .whitespacesAndNewlines)
                            if trimmed.lowercased().hasPrefix("path="),
                               let eq = trimmed.firstIndex(of: "=") {
                                let targetPath = String(trimmed[trimmed.index(after: eq)...]).trimmingCharacters(in: .whitespacesAndNewlines)
                                if !targetPath.isEmpty {
                                    let targetURL = URL(fileURLWithPath: targetPath)
                                    let key = targetURL.standardizedFileURL.path
                                    if seenDirs.insert(key).inserted {
                                        avdDirsToParse.append((entry.deletingPathExtension().lastPathComponent, targetURL))
                                    }
                                }
                            }
                        }
                    }
                }
            }

            for (avdName, dir) in avdDirsToParse {
                let configURL = dir.appendingPathComponent("config.ini")
                guard let content = try? String(contentsOf: configURL, encoding: .utf8) else {
                    hasUnparseableAVD = true
                    continue
                }
                var matchedAny = false
                for rawLine in content.components(separatedBy: .newlines) {
                    let trimmed = rawLine.trimmingCharacters(in: .whitespacesAndNewlines)
                    let lower = trimmed.lowercased()
                    guard lower.hasPrefix("image.sysdir.") else { continue }
                    guard let eqIdx = trimmed.firstIndex(of: "=") else { continue }
                    let value = String(trimmed[trimmed.index(after: eqIdx)...])
                        .trimmingCharacters(in: .whitespacesAndNewlines)
                        .replacingOccurrences(of: "\\", with: "/")
                    let comps = value.split(separator: "/").map(String.init)
                    if let sysIdx = comps.firstIndex(where: { $0.lowercased() == "system-images" }),
                       sysIdx + 1 < comps.count {
                        let imgFolder = comps[sysIdx + 1].lowercased()
                        activeByImageName[imgFolder, default: []].append(avdName)
                        matchedAny = true
                    }
                }
                if !matchedAny {
                    hasUnparseableAVD = true
                }
            }
        } else {
            hasUnparseableAVD = true
        }

        var results: [CleanItem] = []
        for dir in imageDirs {
            guard (try? dir.resourceValues(forKeys: [.isDirectoryKey]).isDirectory) == true else { continue }
            let name = dir.lastPathComponent
            let size = FileSizeCalculator.allocatedSize(of: dir)
            guard size > 0 else { continue }

            let activeAVDs = activeByImageName[name.lowercased()] ?? []
            if !activeAVDs.isEmpty {
                let avdList = activeAVDs.joined(separator: ", ")
                results.append(CleanItem(
                    id: "android-sysimg-\(name)",
                    title: "Android System Image (\(name))",
                    detail: dir.path,
                    path: dir,
                    sizeBytes: size,
                    tier: .review,
                    deletionMode: .permanent,
                    requiresAdmin: false,
                    isSelected: false,
                    badge: "Đang dùng bởi \(avdList)",
                    isLockedFromAutoSelect: true
                ))
            } else if hasUnparseableAVD {
                results.append(CleanItem(
                    id: "android-sysimg-\(name)",
                    title: "Android System Image (\(name))",
                    detail: dir.path,
                    path: dir,
                    sizeBytes: size,
                    tier: .review,
                    deletionMode: .permanent,
                    requiresAdmin: false,
                    isSelected: false,
                    badge: "Cần xem lại (không đọc đủ AVD)",
                    isLockedFromAutoSelect: false
                ))
            } else {
                results.append(CleanItem(
                    id: "android-sysimg-\(name)",
                    title: "Android System Image (\(name))",
                    detail: dir.path,
                    path: dir,
                    sizeBytes: size,
                    tier: .safe,
                    deletionMode: .permanent,
                    requiresAdmin: false,
                    isSelected: true,
                    badge: "Không có AVD nào dùng",
                    isLockedFromAutoSelect: false
                ))
            }
        }

        return results.sorted { $0.sizeBytes > $1.sizeBytes }
    }
}
