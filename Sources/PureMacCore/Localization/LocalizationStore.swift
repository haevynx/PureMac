import Foundation
import Observation

public enum AppLanguage: String, Sendable, CaseIterable, Identifiable {
    case vietnamese = "vi"
    case english = "en"

    public var id: String { rawValue }

    public var displayName: String {
        switch self {
        case .vietnamese: return "Tiếng Việt"
        case .english: return "English"
        }
    }
}

@MainActor
@Observable
public final class LocalizationStore {
    public var language: AppLanguage {
        didSet {
            UserDefaults.standard.set(language.rawValue, forKey: "puremac.language")
        }
    }

    public init(language: AppLanguage? = nil) {
        if let language {
            self.language = language
        } else if let saved = UserDefaults.standard.string(forKey: "puremac.language"),
                  let parsed = AppLanguage(rawValue: saved) {
            self.language = parsed
        } else {
            self.language = .vietnamese
        }
    }

    public func t(_ key: String) -> String {
        switch language {
        case .vietnamese:
            return Self.vi[key] ?? Self.en[key] ?? key
        case .english:
            return Self.en[key] ?? Self.vi[key] ?? key
        }
    }

    private static let vi: [String: String] = [
        // Navigation (concise labels tailored for Mole-style horizontal top bar)
        "nav.dashboard": "Tổng quan",
        "nav.ram": "Dọn RAM",
        "nav.clean": "Dọn rác",
        "nav.disk": "Ổ đĩa",
        "nav.uninstaller": "Gỡ app",
        "nav.monitor": "Giám sát",
        "nav.settings": "Cài đặt",
        // Dashboard / Smart Care
        "dash.title": "Chăm sóc thông minh",
        "dash.subtitle": "Quét toàn diện rác hệ thống, bộ nhớ RAM và tối ưu tốc độ Mac",
        "dash.scan": "Quét thông minh",
        "dash.scanning": "Đang quét hệ thống...",
        "dash.clean_all": "Dọn & Tối ưu ngay",
        "dash.cleaning": "Đang dọn dẹp & tối ưu...",
        "dash.review_details": "Xem chi tiết",
        "dash.card.disk": "Rác ổ đĩa & Dev",
        "dash.card.ram": "RAM & Dev Daemons",
        "dash.card.speed": "Bảo trì & Tăng tốc",
        "dash.done_title": "Máy Mac đã sạch sẽ và nhẹ bẫng!",
        "dash.freed_disk": "Đã giải phóng ổ đĩa",
        "dash.freed_ram": "Đã xả bộ nhớ RAM",
        "dash.stopped_daemons": "Tiến trình đã dừng",
        // RAM Booster
        "ram.title": "Dọn RAM & Tăng tốc",
        "ram.subtitle": "Giải phóng bộ nhớ đệm thật bằng purge, săn Dev Daemons và tối ưu khởi động",
        "ram.purge_now": "Xả RAM ngay (Purge)",
        "ram.purging": "Đang xả bộ nhớ đệm...",
        "ram.sweep_daemons": "Dọn nhanh Dev Daemons",
        "ram.active": "Đang dùng",
        "ram.wired": "Wired",
        "ram.compressed": "Đã nén",
        "ram.cached": "Cache",
        "ram.free": "Còn trống",
        "ram.swap": "Swap",
        "ram.pressure": "Áp lực bộ nhớ",
        "ram.pressure.normal": "Ổn định",
        "ram.pressure.warning": "Cao",
        "ram.pressure.critical": "Quá tải",
        "ram.tab.processes": "Dev Daemons & Tiến trình",
        "ram.tab.maintenance": "Bảo trì hệ thống",
        "ram.tab.launch": "Khởi động cùng máy",
        "ram.tier.headless": "Dev Daemons nền (Dọn 1 chạm)",
        "ram.tier.interactive": "Máy ảo & Runtime tương tác (Chọn thủ công)",
        "ram.tier.heavy": "Ứng dụng & Tiến trình ngốn RAM",
        "ram.stop": "Dừng",
        "ram.force_kill": "Buộc dừng",
        "ram.run_maintenance": "Chạy tác vụ đã chọn",
        "ram.open_login_items": "Mở Mục đăng nhập trong Cài đặt Hệ thống",
        "ram.smapp_banner": "Các ứng dụng hiện đại dùng Login Items chuẩn Apple (SMAppService) được quản lý trực tiếp trong Cài đặt Hệ thống.",
        // Deep Clean
        "clean.title": "Dọn rác sâu",
        "clean.subtitle": "Quét sạch rác hệ thống, cache ứng dụng và thư mục build Developer an toàn",
        "clean.scan": "Quét rác sâu",
        "clean.clean_selected": "Dọn sạch mục đã chọn",
        "clean.cat.system": "Rác hệ thống & Ứng dụng",
        "clean.cat.system.sub": "Cache app, bản cập nhật ShipIt, Logs, Thùng rác",
        "clean.cat.dev": "Rác Developer & Build",
        "clean.cat.dev.sub": "Gradle, React Native/Android/iOS build, node_modules native, npm",
        "clean.cat.mobile": "Xcode & Android SDK",
        "clean.cat.mobile.sub": "DerivedData, Simulator Devices/Runtimes, System Images dư thừa",
        "clean.cat.review": "Trình duyệt & Dữ liệu nặng",
        "clean.cat.review.sub": "Cache trình duyệt, lịch sử AI CLI, dữ liệu Zalo (cần xem kỹ)",
        "clean.tier.safe": "An toàn",
        "clean.tier.review": "Cần xem lại",
        "clean.reveal": "Mở Finder",
        "clean.admin_required": "Cần Touch ID",
        "clean.dry_run_note": "Mọi mục đều được xem trước trước khi xóa. Source code & .git luôn được bảo vệ tuyệt đối.",
        // Disk Lens
        "disk.title": "Phân tích ổ đĩa",
        "disk.subtitle": "Trực quan hóa thư mục chiếm dung lượng và tìm tệp lớn, tệp cũ",
        "disk.tab.lens": "Bản đồ thư mục",
        "disk.tab.large": "Tệp lớn & cũ",
        "disk.choose_folder": "Chọn thư mục...",
        "disk.scan_home": "Quét Home",
        "disk.scan_workspace": "Quét Workspace",
        "disk.stop_scan": "Dừng quét",
        "disk.move_trash": "Chuyển Thùng rác",
        "disk.delete_perm": "Xóa vĩnh viễn",
        // Uninstaller
        "uninst.title": "Gỡ ứng dụng tận gốc",
        "uninst.subtitle": "Xóa sạch ứng dụng cùng toàn bộ file rác, preferences và daemon đi kèm",
        "uninst.search": "Tìm ứng dụng...",
        "uninst.uninstall": "Gỡ sạch ứng dụng",
        "uninst.reset": "Đặt lại ứng dụng",
        "uninst.leftovers": "Tệp đi kèm & Dữ liệu dư",
        "uninst.bundle": "Gói ứng dụng (.app)",
        // Monitor
        "mon.title": "Theo dõi hệ thống",
        "mon.subtitle": "Giám sát trực tiếp CPU, RAM, Ổ đĩa, Mạng và Nhiệt độ theo thời gian thực",
        "mon.cpu": "Bộ xử lý (CPU)",
        "mon.ram": "Bộ nhớ (RAM)",
        "mon.disk": "Ổ đĩa & Tốc độ I/O",
        "mon.network": "Lưu lượng mạng",
        "mon.thermal": "Nhiệt độ & Pin",
        "mon.top_processes": "Tiến trình sử dụng RAM cao nhất",
        // Menu Bar
        "menu.free_ram": "Giải phóng RAM ngay",
        "menu.quick_scan": "Quét nhanh",
        "menu.open_app": "Mở PureMac",
        "menu.quit": "Thoát PureMac",
        // Settings
        "set.title": "Cài đặt",
        "set.language": "Ngôn ngữ giao diện",
        "set.workspaces": "Thư mục dự án Developer cần quét build",
        "set.add_folder": "Thêm thư mục",
        "set.menubar": "Hiển thị trên Menu Bar",
        "set.menubar.hint": "Bật nhiều chỉ số cùng lúc cạnh quả cầu động",
        "set.menubar.icon": "Chỉ biểu tượng",
        "set.menubar.percent": "Biểu tượng + % RAM",
        "set.menubar.free": "Biểu tượng + RAM trống",
        "set.menubar.metric.ram": "% RAM",
        "set.menubar.metric.free_ram": "RAM trống",
        "set.menubar.metric.cpu": "CPU",
        "set.menubar.metric.disk": "Ổ đĩa",
        "set.menubar.metric.network": "Mạng",
        "set.fda": "Quyền Truy cập Toàn ổ đĩa (Full Disk Access)",
        "set.fda.granted": "Đã cấp quyền — Có thể dọn sạch Thùng rác & dữ liệu bảo vệ",
        "set.fda.missing": "Chưa cấp quyền — Một số mục như Thùng rác hoặc Safari sẽ bị giới hạn",
        "set.fda.open": "Mở Cài đặt Quyền riêng tư",
        "set.refresh": "Kiểm tra lại",
        // Common
        "common.confirm": "Xác nhận",
        "common.cancel": "Hủy",
        "common.refresh": "Làm mới",
        "common.select_all": "Chọn mục an toàn",
        "common.deselect_all": "Bỏ chọn tất cả",
        "common.empty": "Không có mục nào",
        "common.reclaimed": "Đã giải phóng"
    ]

    private static let en: [String: String] = [
        "nav.dashboard": "Overview",
        "nav.ram": "RAM",
        "nav.clean": "Clean",
        "nav.disk": "Analyze",
        "nav.uninstaller": "Apps",
        "nav.monitor": "Status",
        "nav.settings": "Settings",
        "dash.title": "Smart Care",
        "dash.subtitle": "Unified scan for system & developer junk, RAM pressure, and speed optimization",
        "dash.scan": "Smart Scan",
        "dash.scanning": "Scanning your Mac...",
        "dash.clean_all": "Clean & Optimize",
        "dash.cleaning": "Cleaning & optimizing...",
        "dash.review_details": "Review Details",
        "dash.card.disk": "Disk & Dev Junk",
        "dash.card.ram": "RAM & Dev Daemons",
        "dash.card.speed": "Maintenance & Speed",
        "dash.done_title": "Your Mac is clean and responsive!",
        "dash.freed_disk": "Disk Space Freed",
        "dash.freed_ram": "RAM Reclaimed",
        "dash.stopped_daemons": "Daemons Stopped",
        "ram.title": "RAM Booster & Speed",
        "ram.subtitle": "Real macOS memory purge, dev daemon hunter, maintenance, and startup manager",
        "ram.purge_now": "Purge RAM Now",
        "ram.purging": "Purging file cache...",
        "ram.sweep_daemons": "Sweep Idle Dev Daemons",
        "ram.active": "Active",
        "ram.wired": "Wired",
        "ram.compressed": "Compressed",
        "ram.cached": "Cached Files",
        "ram.free": "Free",
        "ram.swap": "Swap",
        "ram.pressure": "Memory Pressure",
        "ram.pressure.normal": "Normal",
        "ram.pressure.warning": "Warning",
        "ram.pressure.critical": "Critical",
        "ram.tab.processes": "Dev Daemons & Processes",
        "ram.tab.maintenance": "Maintenance",
        "ram.tab.launch": "Startup Items",
        "ram.tier.headless": "Idle Headless Dev Daemons (1-Click Safe)",
        "ram.tier.interactive": "Interactive VMs & Runtimes (Manual Opt-in)",
        "ram.tier.heavy": "Memory-Heavy Apps & Helpers",
        "ram.stop": "Stop",
        "ram.force_kill": "Force Quit",
        "ram.run_maintenance": "Run Selected Tasks",
        "ram.open_login_items": "Open Login Items in System Settings",
        "ram.smapp_banner": "Modern macOS apps using SMAppService Login Items are managed directly in System Settings.",
        "clean.title": "Deep Clean",
        "clean.subtitle": "Safely reclaim gigabytes from system caches and developer build artifacts",
        "clean.scan": "Scan Deep Junk",
        "clean.clean_selected": "Clean Selected Items",
        "clean.cat.system": "System & App Caches",
        "clean.cat.system.sub": "App caches, ShipIt updaters, Logs, Trash",
        "clean.cat.dev": "Developer & Build Junk",
        "clean.cat.dev.sub": "Gradle, React Native/Android/iOS builds, native node_modules, npm",
        "clean.cat.mobile": "Xcode & Android SDK",
        "clean.cat.mobile.sub": "DerivedData, Simulator Devices/Runtimes, unused System Images",
        "clean.cat.review": "Browsers & Heavy Data",
        "clean.cat.review.sub": "Browser caches, AI CLI histories, Zalo data (review carefully)",
        "clean.tier.safe": "Safe",
        "clean.tier.review": "Review",
        "clean.reveal": "Reveal in Finder",
        "clean.admin_required": "Touch ID",
        "clean.dry_run_note": "Every path is previewed before deletion. Source code and .git folders are always protected.",
        "disk.title": "Disk Lens",
        "disk.subtitle": "Visualize storage hogs and discover large or forgotten files",
        "disk.tab.lens": "Folder Map",
        "disk.tab.large": "Large & Old Files",
        "disk.choose_folder": "Choose Folder...",
        "disk.scan_home": "Scan Home",
        "disk.scan_workspace": "Scan Workspace",
        "disk.stop_scan": "Stop Scan",
        "disk.move_trash": "Move to Trash",
        "disk.delete_perm": "Delete Permanently",
        "uninst.title": "App Uninstaller",
        "uninst.subtitle": "Completely remove apps with all leftover caches, preferences, and daemons",
        "uninst.search": "Search applications...",
        "uninst.uninstall": "Uninstall Completely",
        "uninst.reset": "Reset App Data",
        "uninst.leftovers": "Associated Leftovers",
        "uninst.bundle": "Application Bundle (.app)",
        "mon.title": "System Monitor",
        "mon.subtitle": "Live telemetry for CPU, RAM, Disk I/O, Network, and Thermal state",
        "mon.cpu": "Processor (CPU)",
        "mon.ram": "Memory (RAM)",
        "mon.disk": "Disk & I/O Throughput",
        "mon.network": "Network Activity",
        "mon.thermal": "Thermal & Battery",
        "mon.top_processes": "Top Memory Processes",
        "menu.free_ram": "Free RAM Now",
        "menu.quick_scan": "Quick Scan",
        "menu.open_app": "Open PureMac",
        "menu.quit": "Quit PureMac",
        "set.title": "Settings",
        "set.language": "Interface Language",
        "set.workspaces": "Developer Workspace Folders to Scan",
        "set.add_folder": "Add Folder",
        "set.menubar": "Menu Bar Display",
        "set.menubar.hint": "Toggle any combination beside the animated orb",
        "set.menubar.icon": "Icon Only",
        "set.menubar.percent": "Icon + RAM %",
        "set.menubar.free": "Icon + Free RAM",
        "set.menubar.metric.ram": "RAM %",
        "set.menubar.metric.free_ram": "Free RAM",
        "set.menubar.metric.cpu": "CPU",
        "set.menubar.metric.disk": "Disk",
        "set.menubar.metric.network": "Network",
        "set.fda": "Full Disk Access Permission",
        "set.fda.granted": "Granted — Full access to Trash and protected folders",
        "set.fda.missing": "Not Granted — Trash and some protected folders are restricted",
        "set.fda.open": "Open Privacy Settings",
        "set.refresh": "Re-check",
        "common.confirm": "Confirm",
        "common.cancel": "Cancel",
        "common.refresh": "Refresh",
        "common.select_all": "Select Safe",
        "common.deselect_all": "Deselect All",
        "common.empty": "No items found",
        "common.reclaimed": "Reclaimed"
    ]
}
