import AppKit
import Foundation
import PureMacCore
@preconcurrency import UserNotifications

/// Native macOS UserNotifications service (safely guarded when running outside a .app bundle, e.g. `swift test`).
@MainActor
public final class MacNotificationService: NSObject, UNUserNotificationCenterDelegate {
    public static let shared = MacNotificationService()

    private var isConfigured = false
    private var lastRAMAlertDate: Date = .distantPast
    private var lastDiskAlertDate: Date = .distantPast
    public var onSelectSection: ((SidebarSection) -> Void)?

    private var isBundledApp: Bool {
        Bundle.main.bundlePath.hasSuffix(".app") && Bundle.main.bundleIdentifier != nil
    }

    private override init() {
        super.init()
    }

    public func configure() {
        guard isBundledApp, !isConfigured else { return }
        isConfigured = true
        let center = UNUserNotificationCenter.current()
        center.delegate = self
    }

    public func requestAuthorization() {
        guard isBundledApp else { return }
        configure()
        UNUserNotificationCenter.current().getNotificationSettings { settings in
            if settings.authorizationStatus == .notDetermined {
                UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound, .badge]) { _, _ in }
            }
        }
    }

    public func send(title: String, body: String, section: SidebarSection = .dashboard, enabled: Bool) {
        guard enabled, isBundledApp else { return }
        configure()
        let center = UNUserNotificationCenter.current()
        let content = UNMutableNotificationContent()
        content.title = title
        content.body = body
        content.sound = .default
        content.userInfo = ["section": section.rawValue]

        let request = UNNotificationRequest(
            identifier: "puremac.\(UUID().uuidString)",
            content: content,
            trigger: nil
        )
        center.add(request) { _ in }
    }

    /// Periodic smart health alert (30-minute cooldown so it never spams).
    public func evaluateHealthAlerts(snapshot: SystemSnapshot, enabled: Bool, isVI: Bool) {
        guard enabled, isBundledApp else { return }
        let now = Date()
        let cooldown: TimeInterval = 1800

        if snapshot.memory.usedPercentage >= 92.0, now.timeIntervalSince(lastRAMAlertDate) >= cooldown {
            lastRAMAlertDate = now
            let pct = Int(snapshot.memory.usedPercentage.rounded())
            send(
                title: isVI ? "Bộ nhớ RAM đang cao (\(pct)%)" : "High Memory Pressure (\(pct)%)",
                body: isVI
                    ? "Bấm vào đây để xả bộ nhớ đệm RAM và dọn Dev Daemons nhanh."
                    : "Click to purge file cache and sweep idle Dev Daemons.",
                section: .ramBooster,
                enabled: true
            )
        } else if snapshot.disk.availableBytes > 0,
                  snapshot.disk.availableBytes < 12_000_000_000,
                  now.timeIntervalSince(lastDiskAlertDate) >= cooldown {
            lastDiskAlertDate = now
            let freeStr = ByteFormatting.format(snapshot.disk.availableBytes)
            send(
                title: isVI ? "Ổ đĩa sắp đầy (còn \(freeStr))" : "Low Disk Space (\(freeStr) free)",
                body: isVI
                    ? "Mở PureMac để quét và dọn sạch rác hệ thống & thư mục Developer."
                    : "Open PureMac to safely reclaim system & developer build caches.",
                section: .deepClean,
                enabled: true
            )
        }
    }

    // Show banners even when PureMac is active in foreground
    public nonisolated func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        willPresent notification: UNNotification,
        withCompletionHandler completionHandler: @escaping (UNNotificationPresentationOptions) -> Void
    ) {
        completionHandler([.banner, .sound])
    }

    public nonisolated func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        didReceive response: UNNotificationResponse,
        withCompletionHandler completionHandler: @escaping () -> Void
    ) {
        let rawSection = response.notification.request.content.userInfo["section"] as? String
        Task { @MainActor in
            if let rawSection, let section = SidebarSection(rawValue: rawSection) {
                self.onSelectSection?(section)
            } else {
                self.onSelectSection?(.dashboard)
            }
        }
        completionHandler()
    }
}
