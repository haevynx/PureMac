import Foundation

public struct SimulatorAnalyzer: Sendable {
    public init() {}

    public func scanSimulatorDevices(
        devicesRoot: URL = FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent("Library/Developer/CoreSimulator/Devices"),
        now: Date = Date()
    ) -> (items: [CleanItem], referencedRuntimes: Set<String>) {
        let fm = FileManager.default
        guard let dirs = try? fm.contentsOfDirectory(
            at: devicesRoot,
            includingPropertiesForKeys: [.isDirectoryKey],
            options: [.skipsHiddenFiles]
        ) else {
            return ([], [])
        }

        var items: [CleanItem] = []
        var referencedRuntimes: Set<String> = []
        let sevenDays: TimeInterval = 7 * 24 * 3600

        for dir in dirs {
            let plistURL = dir.appendingPathComponent("device.plist")
            guard let data = try? Data(contentsOf: plistURL),
                  let dict = try? PropertyListSerialization.propertyList(from: data, format: nil) as? [String: Any] else {
                continue
            }
            let size = FileSizeCalculator.allocatedSize(of: dir)
            guard size > 20 * 1_048_576 else { continue } // Only surface simulators > 20MB

            let name = (dict["name"] as? String) ?? dir.lastPathComponent
            let runtime = (dict["runtime"] as? String) ?? ""
            if !runtime.isEmpty {
                referencedRuntimes.insert(runtime)
            }
            let lastUsed = dict["lastUsedAt"] as? Date
            let isRecent = lastUsed.map { now.timeIntervalSince($0) < sevenDays } ?? false

            let runtimeShort = runtime.components(separatedBy: ".").last ?? runtime
            items.append(CleanItem(
                id: "sim-device-\(dir.lastPathComponent)",
                title: "iOS Simulator: \(name) (\(runtimeShort))",
                detail: dir.path,
                path: dir,
                sizeBytes: size,
                tier: .review,
                deletionMode: .permanent,
                requiresAdmin: false,
                isSelected: false,
                badge: isRecent ? "Đang dùng gần đây" : nil,
                isLockedFromAutoSelect: isRecent
            ))
        }

        return (items.sorted { $0.sizeBytes > $1.sizeBytes }, referencedRuntimes)
    }

    public func scanSimulatorRuntimes(referencedRuntimes: Set<String>) -> [CleanItem] {
        let proc = Process()
        proc.executableURL = URL(fileURLWithPath: "/usr/bin/xcrun")
        proc.arguments = ["simctl", "runtime", "list", "-j"]
        let pipe = Pipe()
        proc.standardOutput = pipe
        proc.standardError = FileHandle.nullDevice
        do {
            try proc.run()
            let data = pipe.fileHandleForReading.readDataToEndOfFile()
            proc.waitUntilExit()
            guard proc.terminationStatus == 0 else { return [] }
            return parseRuntimeListJSON(data, referencedRuntimeIDs: referencedRuntimes)
        } catch {
            return []
        }
    }

    public func parseRuntimeListJSON(_ data: Data, referencedRuntimeIDs: Set<String>) -> [CleanItem] {
        guard let root = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else {
            return []
        }

        var items: [CleanItem] = []
        for (key, value) in root {
            guard let entry = value as? [String: Any] else { continue }
            let identifier = (entry["identifier"] as? String) ?? key
            let runtimeIdentifier = (entry["runtimeIdentifier"] as? String) ?? ""
            let platform = (entry["platformIdentifier"] as? String)?.components(separatedBy: ".").last ?? "iOS"
            let version = (entry["version"] as? String) ?? ""
            let build = (entry["build"] as? String) ?? ""
            let size = (entry["sizeBytes"] as? NSNumber)?.int64Value ?? 0
            let mountPath = (entry["mountPath"] as? String) ?? "/Library/Developer/CoreSimulator/Images"

            let isReferenced = referencedRuntimeIDs.contains(runtimeIdentifier)
            items.append(CleanItem(
                id: "sim-runtime-\(identifier)",
                title: "Simulator Runtime: \(platform) \(version) (\(build))",
                detail: "xcrun simctl runtime delete \(identifier)",
                path: URL(fileURLWithPath: mountPath),
                sizeBytes: size,
                tier: .review,
                deletionMode: .permanent,
                requiresAdmin: true,
                isSelected: false,
                badge: isReferenced ? "Có Simulator đang gắn" : "Runtime cũ",
                isLockedFromAutoSelect: true,
                actionKind: .simctlRuntime(identifier: identifier)
            ))
        }

        return items.sorted { $0.sizeBytes > $1.sizeBytes }
    }
}
