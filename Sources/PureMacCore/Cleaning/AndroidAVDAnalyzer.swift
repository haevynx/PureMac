import Foundation

public struct AndroidAVDAnalyzer: Sendable {
    public init() {}

    public func scanSystemImages(
        avdRoot: URL = FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent(".android/avd"),
        sdkRoot: URL = FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent("Library/Android/sdk")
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

        // Parse AVD config.ini files to discover active system images
        var activeByImageName: [String: [String]] = [:]
        var hasUnparseableAVD = false

        if fm.fileExists(atPath: avdRoot.path) {
            if let avdEntries = try? fm.contentsOfDirectory(
                at: avdRoot,
                includingPropertiesForKeys: [.isDirectoryKey],
                options: [.skipsHiddenFiles]
            ) {
                for entry in avdEntries where entry.pathExtension == "avd" {
                    let avdName = entry.deletingPathExtension().lastPathComponent
                    let configURL = entry.appendingPathComponent("config.ini")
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
