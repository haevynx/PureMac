import Foundation

public enum MaintenanceActionID: String, Sendable, CaseIterable, Hashable {
    case flushDNS
    case resetQuickLook
    case clearFontCache
    case rebuildLaunchServices
    case thinTimeMachineSnapshots
}

public struct MaintenanceTaskItem: Identifiable, Sendable, Hashable {
    public let id: MaintenanceActionID
    public let titleVi: String
    public let titleEn: String
    public let detailVi: String
    public let detailEn: String
    public let tier: SafetyTier
    public let requiresAdmin: Bool
    public var isSelected: Bool
    public let isAvailable: Bool

    public init(
        id: MaintenanceActionID,
        titleVi: String,
        titleEn: String,
        detailVi: String,
        detailEn: String,
        tier: SafetyTier,
        requiresAdmin: Bool,
        isSelected: Bool,
        isAvailable: Bool = true
    ) {
        self.id = id
        self.titleVi = titleVi
        self.titleEn = titleEn
        self.detailVi = detailVi
        self.detailEn = detailEn
        self.tier = tier
        self.requiresAdmin = requiresAdmin
        self.isSelected = isAvailable ? isSelected : false
        self.isAvailable = isAvailable
    }

    public func title(for language: AppLanguage) -> String {
        language == .vietnamese ? titleVi : titleEn
    }

    public func detail(for language: AppLanguage) -> String {
        language == .vietnamese ? detailVi : detailEn
    }
}

public struct MaintenanceResult: Identifiable, Sendable, Hashable {
    public let id: MaintenanceActionID
    public let succeeded: Bool
    public let message: String

    public init(id: MaintenanceActionID, succeeded: Bool, message: String) {
        self.id = id
        self.succeeded = succeeded
        self.message = message
    }
}

public actor MaintenanceRunner {
    private let privilegedRunner: PrivilegedRunner

    public init(privilegedRunner: PrivilegedRunner = PrivilegedRunner()) {
        self.privilegedRunner = privilegedRunner
    }

    public static func parseRemovableSnapshots(_ output: String) -> [String] {
        output
            .components(separatedBy: .newlines)
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { $0.hasPrefix("com.apple.TimeMachine.") && $0.hasSuffix(".local") }
    }

    public static func defaultTaskDefinitions(hasRemovableSnapshots: Bool) -> [MaintenanceTaskItem] {
        var tasks: [MaintenanceTaskItem] = [
            MaintenanceTaskItem(
                id: .flushDNS,
                titleVi: "Xả bộ nhớ đệm DNS",
                titleEn: "Flush DNS Cache",
                detailVi: "Khắc phục lỗi mạng chậm hoặc phân giải tên miền cũ (dscacheutil & mDNSResponder)",
                detailEn: "Fix stale hostname lookups and refresh DNS resolution",
                tier: .safe,
                requiresAdmin: true,
                isSelected: true
            ),
            MaintenanceTaskItem(
                id: .resetQuickLook,
                titleVi: "Làm mới bộ nhớ đệm QuickLook",
                titleEn: "Reset QuickLook Cache",
                detailVi: "Dọn cache xem trước ảnh/file bị phình to hoặc lỗi hiển thị icon",
                detailEn: "Clear bloated preview thumbnails and refresh Finder QuickLook",
                tier: .safe,
                requiresAdmin: false,
                isSelected: true
            ),
            MaintenanceTaskItem(
                id: .clearFontCache,
                titleVi: "Dọn bộ nhớ đệm Font người dùng",
                titleEn: "Clear User Font Cache",
                detailVi: "Xóa cache font cũ giúp ứng dụng đồ họa và trình duyệt khởi động gọn hơn",
                detailEn: "Remove stale user font caches via atsutil",
                tier: .review,
                requiresAdmin: false,
                isSelected: false
            ),
            MaintenanceTaskItem(
                id: .rebuildLaunchServices,
                titleVi: "Tái tạo danh mục Launch Services",
                titleEn: "Rebuild Launch Services",
                detailVi: "Sửa lỗi trùng lặp menu 'Open With' trong Finder",
                detailEn: "Fix duplicate entries in Finder's Open With menu",
                tier: .review,
                requiresAdmin: false,
                isSelected: false
            )
        ]

        if hasRemovableSnapshots {
            tasks.append(MaintenanceTaskItem(
                id: .thinTimeMachineSnapshots,
                titleVi: "Dọn bản sao lưu cục bộ Time Machine",
                titleEn: "Thin Time Machine Local Snapshots",
                detailVi: "Xóa các snapshot Time Machine cục bộ (bảo vệ tuyệt đối snapshot cập nhật macOS)",
                detailEn: "Remove local Time Machine snapshots while preserving macOS update snapshots",
                tier: .review,
                requiresAdmin: true,
                isSelected: false
            ))
        }
        return tasks
    }

    public func availableTasks() async -> [MaintenanceTaskItem] {
        let snapshots = listRemovableSnapshots()
        return Self.defaultTaskDefinitions(hasRemovableSnapshots: !snapshots.isEmpty)
    }

    public func buildPrivilegedCommands(for tasks: [MaintenanceTaskItem]) -> [PrivilegedCommand] {
        var cmds: [PrivilegedCommand] = []
        for task in tasks where task.isSelected {
            switch task.id {
            case .flushDNS:
                cmds.append(.flushDNS)
            case .thinTimeMachineSnapshots:
                for snap in listRemovableSnapshots() {
                    // tmutil deletelocalsnapshots expects date suffix (YYYY-MM-DD-HHMMSS)
                    let cleaned = snap
                        .replacingOccurrences(of: "com.apple.TimeMachine.", with: "")
                        .replacingOccurrences(of: ".local", with: "")
                    if !cleaned.isEmpty {
                        cmds.append(.thinTimeMachineSnapshot(name: cleaned))
                    }
                }
            default:
                break
            }
        }
        return cmds
    }

    public func runNonPrivileged(_ tasks: [MaintenanceTaskItem]) -> [MaintenanceResult] {
        var results: [MaintenanceResult] = []
        for task in tasks where task.isSelected && !task.requiresAdmin {
            switch task.id {
            case .resetQuickLook:
                let ok = runProcess("/usr/bin/qlmanage", args: ["-r", "cache"])
                results.append(MaintenanceResult(id: task.id, succeeded: ok, message: ok ? "QuickLook cache reset" : "Failed"))
            case .clearFontCache:
                let ok = runProcess("/usr/bin/atsutil", args: ["databases", "-removeUser"])
                results.append(MaintenanceResult(id: task.id, succeeded: ok, message: ok ? "User font cache cleared" : "Failed"))
            case .rebuildLaunchServices:
                let lsreg = "/System/Library/Frameworks/CoreServices.framework/Frameworks/LaunchServices.framework/Support/lsregister"
                let ok = runProcess(lsreg, args: ["-kill", "-r", "-domain", "local", "-domain", "user"])
                results.append(MaintenanceResult(id: task.id, succeeded: ok, message: ok ? "Launch Services rebuilt" : "Failed"))
            default:
                break
            }
        }
        return results
    }

    public func run(_ tasks: [MaintenanceTaskItem]) async throws -> [MaintenanceResult] {
        var results = runNonPrivileged(tasks)
        let privCmds = buildPrivilegedCommands(for: tasks)
        if !privCmds.isEmpty {
            _ = try await privilegedRunner.execute(privCmds)
            for task in tasks where task.isSelected && task.requiresAdmin {
                results.append(MaintenanceResult(id: task.id, succeeded: true, message: "Completed with admin privileges"))
            }
        }
        return results
    }

    private func listRemovableSnapshots() -> [String] {
        let proc = Process()
        proc.executableURL = URL(fileURLWithPath: "/usr/bin/tmutil")
        proc.arguments = ["listlocalsnapshots", "/"]
        let pipe = Pipe()
        proc.standardOutput = pipe
        proc.standardError = FileHandle.nullDevice
        do {
            try proc.run()
            let data = pipe.fileHandleForReading.readDataToEndOfFile()
            proc.waitUntilExit()
            let output = String(decoding: data, as: UTF8.self)
            return Self.parseRemovableSnapshots(output)
        } catch {
            return []
        }
    }

    private func runProcess(_ path: String, args: [String]) -> Bool {
        guard FileManager.default.isExecutableFile(atPath: path) else { return false }
        let proc = Process()
        proc.executableURL = URL(fileURLWithPath: path)
        proc.arguments = args
        proc.standardOutput = FileHandle.nullDevice
        proc.standardError = FileHandle.nullDevice
        do {
            try proc.run()
            proc.waitUntilExit()
            return proc.terminationStatus == 0
        } catch {
            return false
        }
    }
}
