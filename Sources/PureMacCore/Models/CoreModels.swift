import Foundation

public enum SafetyTier: String, Sendable, Codable, CaseIterable, Hashable {
    case safe
    case review
}

public enum DeletionMode: String, Sendable, Codable, Hashable {
    case permanent
    case trash
}

public enum CleanActionKind: Sendable, Hashable {
    case filePath
    case simctlRuntime(identifier: String)
    case finderTrash
}

public struct CleanItem: Identifiable, Sendable, Hashable {
    public let id: String
    public let title: String
    public let detail: String
    public let path: URL
    public let sizeBytes: Int64
    public let tier: SafetyTier
    public let deletionMode: DeletionMode
    public let requiresAdmin: Bool
    public var isSelected: Bool
    public let badge: String?
    public let isLockedFromAutoSelect: Bool
    public let actionKind: CleanActionKind
    public let clearContentsOnly: Bool

    public init(
        id: String,
        title: String,
        detail: String = "",
        path: URL,
        sizeBytes: Int64,
        tier: SafetyTier,
        deletionMode: DeletionMode,
        requiresAdmin: Bool,
        isSelected: Bool,
        badge: String? = nil,
        isLockedFromAutoSelect: Bool = false,
        actionKind: CleanActionKind = .filePath,
        clearContentsOnly: Bool = false
    ) {
        self.id = id
        self.title = title
        self.detail = detail
        self.path = path
        self.sizeBytes = sizeBytes
        self.tier = tier
        self.deletionMode = deletionMode
        self.requiresAdmin = requiresAdmin
        self.isSelected = isLockedFromAutoSelect ? false : isSelected
        self.badge = badge
        self.isLockedFromAutoSelect = isLockedFromAutoSelect
        self.actionKind = actionKind
        self.clearContentsOnly = clearContentsOnly
    }
}

public struct CleanCategory: Identifiable, Sendable, Hashable {
    public let id: String
    public let key: String
    public let titleKey: String
    public let subtitleKey: String
    public let iconName: String
    public var items: [CleanItem]

    public init(
        id: String,
        key: String,
        titleKey: String,
        subtitleKey: String,
        iconName: String,
        items: [CleanItem]
    ) {
        self.id = id
        self.key = key
        self.titleKey = titleKey
        self.subtitleKey = subtitleKey
        self.iconName = iconName
        self.items = items
    }

    public var totalSizeBytes: Int64 {
        items.reduce(0) { $0 + $1.sizeBytes }
    }

    public var selectedSizeBytes: Int64 {
        items.filter(\.isSelected).reduce(0) { $0 + $1.sizeBytes }
    }

    public var selectedCount: Int {
        items.filter(\.isSelected).count
    }
}

public struct FailedCleanItem: Identifiable, Sendable, Hashable {
    public let id: String
    public let path: URL
    public let reason: String

    public init(id: String, path: URL, reason: String) {
        self.id = id
        self.path = path
        self.reason = reason
    }
}

public struct CleanExecutionResult: Sendable, Hashable {
    public let freedBytes: Int64
    public let deletedCount: Int
    public let trashedCount: Int
    public let failedItems: [FailedCleanItem]
    public let wasDryRun: Bool

    public init(
        freedBytes: Int64,
        deletedCount: Int,
        trashedCount: Int,
        failedItems: [FailedCleanItem],
        wasDryRun: Bool
    ) {
        self.freedBytes = freedBytes
        self.deletedCount = deletedCount
        self.trashedCount = trashedCount
        self.failedItems = failedItems
        self.wasDryRun = wasDryRun
    }
}

public enum ByteFormatting {
    public static func format(_ bytes: Int64) -> String {
        let value = Double(max(0, bytes))
        if value >= 1_000_000_000 {
            return String(format: "%.2f GB", value / 1_000_000_000.0)
        }
        if value >= 1_000_000 {
            return String(format: "%.1f MB", value / 1_000_000.0)
        }
        if value >= 1_000 {
            return String(format: "%.0f KB", value / 1_000.0)
        }
        return "\(Int(value)) B"
    }

    public static func formatMemory(_ bytes: UInt64) -> String {
        let gb = Double(bytes) / 1_073_741_824.0
        if gb >= 1.0 {
            return String(format: "%.2f GB", gb)
        }
        let mb = Double(bytes) / 1_048_576.0
        if mb >= 1.0 {
            return String(format: "%.0f MB", mb)
        }
        let kb = Double(bytes) / 1024.0
        return String(format: "%.0f KB", kb)
    }

    public static func formatSpeed(_ bytesPerSec: Double) -> String {
        let clamped = max(0, bytesPerSec)
        if clamped >= 1_048_576 {
            return String(format: "%.1f MB/s", clamped / 1_048_576)
        }
        if clamped >= 1024 {
            return String(format: "%.0f KB/s", clamped / 1024)
        }
        return String(format: "%.0f B/s", clamped)
    }
}
