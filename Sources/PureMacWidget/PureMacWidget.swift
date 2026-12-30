import Darwin
import Foundation
import SwiftUI
import WidgetKit

// MARK: - Sandbox-Safe Live macOS Telemetry Reader (Zero App Groups Needed)

struct WidgetMetricsSnapshot: Sendable {
    let date: Date
    let ramUsedPercent: Double
    let ramUsedBytes: UInt64
    let ramTotalBytes: UInt64
    let ramActiveBytes: UInt64
    let ramWiredBytes: UInt64
    let ramCompressedBytes: UInt64
    let ramCachedBytes: UInt64
    let ramFreeBytes: UInt64
    let swapUsedBytes: UInt64
    let diskAvailableBytes: Int64
    let diskTotalBytes: Int64
    let diskUsedPercent: Double
    let thermalState: ProcessInfo.ThermalState
    let coreCount: Int

    static func sample() -> WidgetMetricsSnapshot {
        let totalMem = ProcessInfo.processInfo.physicalMemory
        var pageSize: vm_size_t = 0
        host_page_size(mach_host_self(), &pageSize)
        let ps = UInt64(pageSize == 0 ? 16384 : pageSize)

        var vmStats = vm_statistics64()
        var count = mach_msg_type_number_t(MemoryLayout<vm_statistics64>.size / MemoryLayout<integer_t>.size)
        let kr = withUnsafeMutablePointer(to: &vmStats) { ptr in
            ptr.withMemoryRebound(to: integer_t.self, capacity: Int(count)) { intPtr in
                host_statistics64(mach_host_self(), HOST_VM_INFO64, intPtr, &count)
            }
        }

        let active = kr == KERN_SUCCESS ? UInt64(vmStats.active_count) * ps : 0
        let wired = kr == KERN_SUCCESS ? UInt64(vmStats.wire_count) * ps : 0
        let compressed = kr == KERN_SUCCESS ? UInt64(vmStats.compressor_page_count) * ps : 0
        let cached = kr == KERN_SUCCESS ? (UInt64(vmStats.external_page_count) + UInt64(vmStats.purgeable_count)) * ps : 0
        let used = min(totalMem, active + wired + compressed)
        let free = totalMem > used ? totalMem - used : 0
        let ramPct = totalMem > 0 ? min(100, max(0, Double(used) / Double(totalMem) * 100.0)) : 0

        // Swap usage via sysctl vm.swapusage
        var swapUsage = xsw_usage()
        var swapLen = MemoryLayout<xsw_usage>.size
        let swapUsed: UInt64 = sysctlbyname("vm.swapusage", &swapUsage, &swapLen, nil, 0) == 0 ? swapUsage.xsu_used : 0

        // Disk capacity (sandbox-safe URLResourceValues on root volume)
        let rootURL = URL(fileURLWithPath: "/")
        let vals = try? rootURL.resourceValues(forKeys: [.volumeTotalCapacityKey, .volumeAvailableCapacityForImportantUsageKey, .volumeAvailableCapacityKey])
        let diskTotal = Int64(vals?.volumeTotalCapacity ?? 0)
        let diskAvail = vals?.volumeAvailableCapacityForImportantUsage ?? Int64(vals?.volumeAvailableCapacity ?? 0)
        let diskUsed = max(0, diskTotal - diskAvail)
        let diskPct = diskTotal > 0 ? min(100, max(0, Double(diskUsed) / Double(diskTotal) * 100.0)) : 0

        return WidgetMetricsSnapshot(
            date: Date(),
            ramUsedPercent: ramPct,
            ramUsedBytes: used,
            ramTotalBytes: totalMem,
            ramActiveBytes: active,
            ramWiredBytes: wired,
            ramCompressedBytes: compressed,
            ramCachedBytes: cached,
            ramFreeBytes: free,
            swapUsedBytes: swapUsed,
            diskAvailableBytes: diskAvail,
            diskTotalBytes: diskTotal,
            diskUsedPercent: diskPct,
            thermalState: ProcessInfo.processInfo.thermalState,
            coreCount: ProcessInfo.processInfo.processorCount
        )
    }

    static var placeholder: WidgetMetricsSnapshot {
        WidgetMetricsSnapshot(
            date: Date(),
            ramUsedPercent: 68,
            ramUsedBytes: 11_682_311_045,
            ramTotalBytes: 17_179_869_184,
            ramActiveBytes: 4_800_000_000,
            ramWiredBytes: 3_200_000_000,
            ramCompressedBytes: 3_682_311_045,
            ramCachedBytes: 2_100_000_000,
            ramFreeBytes: 5_497_558_139,
            swapUsedBytes: 1_500_000_000,
            diskAvailableBytes: 86_000_000_000,
            diskTotalBytes: 245_110_000_000,
            diskUsedPercent: 64.9,
            thermalState: .nominal,
            coreCount: 8
        )
    }
}

private enum WidgetFormat {
    static func mem(_ bytes: UInt64) -> String {
        let gb = Double(bytes) / 1_073_741_824.0
        if gb >= 1.0 {
            return String(format: "%.1f GB", gb)
        }
        let mb = Double(bytes) / 1_048_576.0
        return String(format: "%.0f MB", mb)
    }

    static func disk(_ bytes: Int64) -> String {
        let gb = Double(max(0, bytes)) / 1_000_000_000.0
        if gb >= 100 {
            return String(format: "%.0f GB", gb)
        }
        return String(format: "%.1f GB", gb)
    }

    static func thermalText(_ state: ProcessInfo.ThermalState) -> String {
        switch state {
        case .nominal: return "Mát mẻ"
        case .fair: return "Ấm nhẹ"
        case .serious: return "Nóng"
        case .critical: return "Quá nhiệt"
        @unknown default: return "Ổn định"
        }
    }

    static func thermalColor(_ state: ProcessInfo.ThermalState) -> Color {
        switch state {
        case .nominal: return WidgetPalette.emerald
        case .fair: return WidgetPalette.amber
        case .serious, .critical: return WidgetPalette.coral
        @unknown default: return WidgetPalette.emerald
        }
    }
}

private enum WidgetPalette {
    static let sapphire = Color(red: 0.00, green: 0.44, blue: 1.00)
    static let sky = Color(red: 0.04, green: 0.65, blue: 1.00)
    static let aqua = Color(red: 0.08, green: 0.83, blue: 0.76)
    static let emerald = Color(red: 0.06, green: 0.73, blue: 0.51)
    static let amber = Color(red: 0.96, green: 0.62, blue: 0.04)
    static let violet = Color(red: 0.49, green: 0.36, blue: 1.00)
    static let coral = Color(red: 0.95, green: 0.28, blue: 0.35)

    static let brandGradient = LinearGradient(
        colors: [sapphire, sky, aqua],
        startPoint: .topLeading,
        endPoint: .bottomTrailing
    )
}

// MARK: - Timeline Provider

struct PureMacEntry: TimelineEntry {
    let date: Date
    let metrics: WidgetMetricsSnapshot
}

struct PureMacTimelineProvider: TimelineProvider {
    func placeholder(in context: Context) -> PureMacEntry {
        PureMacEntry(date: Date(), metrics: .placeholder)
    }

    func getSnapshot(in context: Context, completion: @escaping (PureMacEntry) -> Void) {
        let snap = context.isPreview ? WidgetMetricsSnapshot.placeholder : WidgetMetricsSnapshot.sample()
        completion(PureMacEntry(date: Date(), metrics: snap))
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<PureMacEntry>) -> Void) {
        let now = Date()
        let entry = PureMacEntry(date: now, metrics: .sample())
        let nextRefresh = Calendar.current.date(byAdding: .minute, value: 5, to: now) ?? now.addingTimeInterval(300)
        completion(Timeline(entries: [entry], policy: .after(nextRefresh)))
    }
}

// MARK: - Widget UI Views

struct PureMacWidgetEntryView: View {
    let entry: PureMacEntry
    @Environment(\.widgetFamily) private var family
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        Group {
            switch family {
            case .systemSmall:
                smallBody
            case .systemMedium:
                mediumBody
            case .systemLarge:
                largeBody
            default:
                mediumBody
            }
        }
        .widgetURL(URL(string: "puremac://open"))
        .containerBackground(for: .widget) {
            ZStack {
                if colorScheme == .dark {
                    Color(red: 0.055, green: 0.075, blue: 0.125)
                    RadialGradient(
                        colors: [WidgetPalette.sapphire.opacity(0.24), .clear],
                        center: .topLeading,
                        startRadius: 8,
                        endRadius: 240
                    )
                } else {
                    Color(red: 0.945, green: 0.962, blue: 0.985)
                    RadialGradient(
                        colors: [WidgetPalette.sky.opacity(0.14), .clear],
                        center: .topLeading,
                        startRadius: 8,
                        endRadius: 220
                    )
                }
            }
        }
    }

    // MARK: Small (RAM Ring + Disk Free)

    private var smallBody: some View {
        let m = entry.metrics
        return VStack(spacing: 8) {
            HStack(spacing: 6) {
                PureMacMiniMark()
                Text("PureMac")
                    .font(.system(size: 12, weight: .bold, design: .rounded))
                Spacer()
                Circle()
                    .fill(ramStatusColor(m.ramUsedPercent))
                    .frame(width: 6.5, height: 6.5)
            }

            Spacer(minLength: 0)

            ramRing(percent: m.ramUsedPercent, size: 78, lineWidth: 8.5, caption: "RAM")

            Spacer(minLength: 0)

            HStack(spacing: 4) {
                Image(systemName: "internaldrive.fill")
                    .font(.system(size: 9.5, weight: .semibold))
                    .foregroundStyle(WidgetPalette.emerald)
                Text("Trống \(WidgetFormat.disk(m.diskAvailableBytes))")
                    .font(.system(size: 10.5, weight: .semibold, design: .rounded))
                    .foregroundStyle(.secondary)
                    .monospacedDigit()
                    .lineLimit(1)
            }
            .padding(.horizontal, 9)
            .padding(.vertical, 4)
            .background(Color.primary.opacity(colorScheme == .dark ? 0.08 : 0.05), in: Capsule())
        }
    }

    // MARK: Medium (RAM Ring + Unified Bar + Storage + Quick Deep Links)

    private var mediumBody: some View {
        let m = entry.metrics
        let total = max(1.0, Double(m.ramTotalBytes))

        return HStack(spacing: 14) {
            VStack(spacing: 6) {
                ramRing(percent: m.ramUsedPercent, size: 88, lineWidth: 9.5, caption: "RAM")
                Text(WidgetFormat.mem(m.ramUsedBytes))
                    .font(.system(size: 10.5, weight: .semibold, design: .rounded))
                    .foregroundStyle(.secondary)
                    .monospacedDigit()
            }

            VStack(alignment: .leading, spacing: 7) {
                HStack(spacing: 6) {
                    PureMacMiniMark()
                    Text("PureMac")
                        .font(.system(size: 13, weight: .bold, design: .rounded))
                    Spacer()
                    Text(WidgetFormat.thermalText(m.thermalState))
                        .font(.system(size: 10, weight: .bold, design: .rounded))
                        .foregroundStyle(WidgetFormat.thermalColor(m.thermalState))
                        .padding(.horizontal, 7)
                        .padding(.vertical, 2.5)
                        .background(WidgetFormat.thermalColor(m.thermalState).opacity(0.14), in: Capsule())
                }

                // 4-segment Unified Memory bar
                VStack(alignment: .leading, spacing: 3.5) {
                    HStack {
                        Text("RAM trống \(WidgetFormat.mem(m.ramFreeBytes))")
                        Spacer()
                        Text("Swap \(WidgetFormat.mem(m.swapUsedBytes))")
                    }
                    .font(.system(size: 10, weight: .medium))
                    .foregroundStyle(.secondary)
                    .monospacedDigit()

                    GeometryReader { g in
                        HStack(spacing: 1.5) {
                            Capsule().fill(WidgetPalette.sapphire).frame(width: max(3, g.size.width * Double(m.ramActiveBytes) / total))
                            Capsule().fill(WidgetPalette.amber).frame(width: max(3, g.size.width * Double(m.ramWiredBytes) / total))
                            Capsule().fill(WidgetPalette.violet).frame(width: max(3, g.size.width * Double(m.ramCompressedBytes) / total))
                            Capsule().fill(WidgetPalette.aqua).frame(width: max(3, g.size.width * Double(m.ramCachedBytes) / total))
                            Spacer(minLength: 0)
                        }
                        .frame(height: 5.5)
                        .background(Color.primary.opacity(0.08), in: Capsule())
                    }
                    .frame(height: 5.5)
                }

                // Disk Free bar
                VStack(alignment: .leading, spacing: 3.5) {
                    HStack {
                        Text("Ổ đĩa trống")
                        Spacer()
                        Text("\(WidgetFormat.disk(m.diskAvailableBytes)) / \(WidgetFormat.disk(m.diskTotalBytes))")
                            .fontWeight(.semibold)
                            .foregroundStyle(.primary)
                    }
                    .font(.system(size: 10, weight: .medium))
                    .foregroundStyle(.secondary)
                    .monospacedDigit()

                    GeometryReader { g in
                        ZStack(alignment: .leading) {
                            Capsule().fill(Color.primary.opacity(0.08))
                            Capsule()
                                .fill(WidgetPalette.brandGradient)
                                .frame(width: max(5, g.size.width * min(1, max(0, m.diskUsedPercent / 100.0))))
                        }
                    }
                    .frame(height: 5.5)
                }

                Spacer(minLength: 0)

                HStack(spacing: 7) {
                    Link(destination: URL(string: "puremac://scan")!) {
                        HStack(spacing: 4) {
                            Image(systemName: "sparkles")
                                .font(.system(size: 10, weight: .bold))
                            Text("Quét rác")
                                .font(.system(size: 11, weight: .semibold, design: .rounded))
                        }
                        .foregroundStyle(.white)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 5.5)
                        .background(WidgetPalette.brandGradient, in: Capsule())
                    }

                    Link(destination: URL(string: "puremac://purge")!) {
                        HStack(spacing: 4) {
                            Image(systemName: "bolt.fill")
                                .font(.system(size: 10, weight: .bold))
                                .foregroundStyle(WidgetPalette.sapphire)
                            Text("Xả RAM")
                                .font(.system(size: 11, weight: .semibold, design: .rounded))
                                .foregroundStyle(.primary)
                        }
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 5.5)
                        .background(
                            Color.primary.opacity(colorScheme == .dark ? 0.10 : 0.06),
                            in: Capsule()
                        )
                    }
                }
            }
        }
    }

    // MARK: Large (Full Health Dashboard)

    private var largeBody: some View {
        let m = entry.metrics
        let total = max(1.0, Double(m.ramTotalBytes))

        return VStack(spacing: 12) {
            HStack(spacing: 7) {
                PureMacMiniMark()
                Text("PureMac")
                    .font(.system(size: 14, weight: .bold, design: .rounded))
                Spacer()
                Text("Trống \(WidgetFormat.disk(m.diskAvailableBytes))")
                    .font(.system(size: 10.5, weight: .bold, design: .rounded))
                    .foregroundStyle(WidgetPalette.emerald)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 3)
                    .background(WidgetPalette.emerald.opacity(0.14), in: Capsule())
                    .monospacedDigit()
            }

            // Hero RAM Card
            HStack(spacing: 14) {
                ramRing(percent: m.ramUsedPercent, size: 92, lineWidth: 10, caption: "RAM")
                VStack(alignment: .leading, spacing: 6) {
                    Text("Bộ nhớ hợp nhất")
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundStyle(.secondary)
                    HStack(alignment: .firstTextBaseline, spacing: 4) {
                        Text(WidgetFormat.mem(m.ramUsedBytes))
                            .font(.system(size: 16.5, weight: .bold, design: .rounded))
                            .monospacedDigit()
                        Text("/ \(WidgetFormat.mem(m.ramTotalBytes))")
                            .font(.system(size: 11.5, weight: .medium))
                            .foregroundStyle(.secondary)
                            .monospacedDigit()
                    }
                    GeometryReader { g in
                        HStack(spacing: 1.5) {
                            Capsule().fill(WidgetPalette.sapphire).frame(width: max(3, g.size.width * Double(m.ramActiveBytes) / total))
                            Capsule().fill(WidgetPalette.amber).frame(width: max(3, g.size.width * Double(m.ramWiredBytes) / total))
                            Capsule().fill(WidgetPalette.violet).frame(width: max(3, g.size.width * Double(m.ramCompressedBytes) / total))
                            Capsule().fill(WidgetPalette.aqua).frame(width: max(3, g.size.width * Double(m.ramCachedBytes) / total))
                            Spacer(minLength: 0)
                        }
                        .frame(height: 6)
                        .background(Color.primary.opacity(0.08), in: Capsule())
                    }
                    .frame(height: 6)
                    Text("Trống \(WidgetFormat.mem(m.ramFreeBytes)) · Cache \(WidgetFormat.mem(m.ramCachedBytes))")
                        .font(.system(size: 10.5, weight: .medium))
                        .foregroundStyle(.secondary)
                        .monospacedDigit()
                }
            }
            .padding(12)
            .background(
                Color.primary.opacity(colorScheme == .dark ? 0.06 : 0.04),
                in: RoundedRectangle(cornerRadius: 16, style: .continuous)
            )

            // Storage Card
            VStack(alignment: .leading, spacing: 6) {
                HStack {
                    Image(systemName: "internaldrive.fill")
                        .font(.system(size: 11.5))
                        .foregroundStyle(WidgetPalette.sapphire)
                    Text("Macintosh HD")
                        .font(.system(size: 12, weight: .semibold, design: .rounded))
                    Spacer()
                    Text("\(Int(m.diskUsedPercent.rounded()))% đã dùng")
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundStyle(.secondary)
                        .monospacedDigit()
                }
                GeometryReader { g in
                    ZStack(alignment: .leading) {
                        Capsule().fill(Color.primary.opacity(0.08))
                        Capsule()
                            .fill(WidgetPalette.brandGradient)
                            .frame(width: max(6, g.size.width * min(1, max(0, m.diskUsedPercent / 100.0))))
                    }
                }
                .frame(height: 6.5)
                HStack {
                    Text("Khả dụng: \(WidgetFormat.disk(m.diskAvailableBytes))")
                    Spacer()
                    Text("Tổng: \(WidgetFormat.disk(m.diskTotalBytes))")
                }
                .font(.system(size: 10.5, weight: .medium))
                .foregroundStyle(.secondary)
                .monospacedDigit()
            }
            .padding(12)
            .background(
                Color.primary.opacity(colorScheme == .dark ? 0.06 : 0.04),
                in: RoundedRectangle(cornerRadius: 16, style: .continuous)
            )

            // 3 Micro Vital Tiles
            HStack(spacing: 8) {
                largeMiniStat(title: "Swap", value: WidgetFormat.mem(m.swapUsedBytes), color: WidgetPalette.violet)
                largeMiniStat(title: "CPU", value: "\(m.coreCount) cores", color: WidgetPalette.sapphire)
                largeMiniStat(title: "Nhiệt độ", value: WidgetFormat.thermalText(m.thermalState), color: WidgetFormat.thermalColor(m.thermalState))
            }

            Spacer(minLength: 0)

            // Action Row
            HStack(spacing: 8) {
                Link(destination: URL(string: "puremac://scan")!) {
                    HStack(spacing: 5) {
                        Image(systemName: "sparkles")
                            .font(.system(size: 11, weight: .bold))
                        Text("Quét rác thông minh")
                            .font(.system(size: 12, weight: .semibold, design: .rounded))
                    }
                    .foregroundStyle(.white)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 8.5)
                    .background(WidgetPalette.brandGradient, in: Capsule())
                }

                Link(destination: URL(string: "puremac://purge")!) {
                    HStack(spacing: 5) {
                        Image(systemName: "bolt.fill")
                            .font(.system(size: 11, weight: .bold))
                            .foregroundStyle(WidgetPalette.sapphire)
                        Text("Xả RAM")
                            .font(.system(size: 12, weight: .semibold, design: .rounded))
                            .foregroundStyle(.primary)
                    }
                    .padding(.horizontal, 14)
                    .padding(.vertical, 8.5)
                    .background(Color.primary.opacity(colorScheme == .dark ? 0.10 : 0.06), in: Capsule())
                }
            }
        }
    }

    private func ramRing(percent: Double, size: CGFloat, lineWidth: CGFloat, caption: String) -> some View {
        let clamped = min(1.0, max(0.0, percent / 100.0))
        return ZStack {
            Circle()
                .stroke(Color.primary.opacity(colorScheme == .dark ? 0.12 : 0.08), lineWidth: lineWidth)
            Circle()
                .trim(from: 0, to: clamped)
                .stroke(
                    WidgetPalette.brandGradient,
                    style: StrokeStyle(lineWidth: lineWidth, lineCap: .round)
                )
                .rotationEffect(.degrees(-90))

            VStack(spacing: 0) {
                Text("\(Int(percent.rounded()))%")
                    .font(.system(size: size * 0.24, weight: .bold, design: .rounded))
                    .monospacedDigit()
                Text(caption)
                    .font(.system(size: size * 0.115, weight: .semibold, design: .rounded))
                    .foregroundStyle(.secondary)
            }
        }
        .frame(width: size, height: size)
    }

    private func largeMiniStat(title: String, value: String, color: Color) -> some View {
        VStack(alignment: .leading, spacing: 3) {
            HStack(spacing: 4) {
                Circle().fill(color).frame(width: 5.5, height: 5.5)
                Text(title)
                    .font(.system(size: 10, weight: .semibold))
                    .foregroundStyle(.secondary)
            }
            Text(value)
                .font(.system(size: 12, weight: .bold, design: .rounded))
                .monospacedDigit()
                .lineLimit(1)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, 10)
        .padding(.vertical, 7)
        .background(
            Color.primary.opacity(colorScheme == .dark ? 0.06 : 0.04),
            in: RoundedRectangle(cornerRadius: 12, style: .continuous)
        )
    }

    private func ramStatusColor(_ pct: Double) -> Color {
        if pct >= 88 { return WidgetPalette.coral }
        if pct >= 75 { return WidgetPalette.amber }
        return WidgetPalette.emerald
    }
}

/// Crisp vector miniature of PureMac's 2.5D Frosted Layers brand mark (renders sharply in WidgetKit)
private struct PureMacMiniMark: View {
    var body: some View {
        ZStack {
            RoundedRectangle(cornerRadius: 5, style: .continuous)
                .fill(WidgetPalette.brandGradient)
            VStack(spacing: -3) {
                RoundedRectangle(cornerRadius: 1.5)
                    .fill(Color.white.opacity(0.95))
                    .frame(width: 8, height: 8)
                    .rotationEffect(.degrees(45))
                    .scaleEffect(y: 0.6)
                RoundedRectangle(cornerRadius: 1.5)
                    .fill(Color.white.opacity(0.55))
                    .frame(width: 8, height: 8)
                    .rotationEffect(.degrees(45))
                    .scaleEffect(y: 0.6)
            }
        }
        .frame(width: 18, height: 18)
    }
}

// MARK: - Widget & Bundle Entry Point

struct PureMacHealthWidget: Widget {
    let kind: String = "com.puremac.app.widget.health"

    var body: some WidgetConfiguration {
        StaticConfiguration(kind: kind, provider: PureMacTimelineProvider()) { entry in
            PureMacWidgetEntryView(entry: entry)
        }
        .configurationDisplayName("PureMac")
        .description("Theo dõi RAM, ổ đĩa trống, nhiệt độ và quét rác / xả RAM nhanh.")
        .supportedFamilies([.systemSmall, .systemMedium, .systemLarge])
    }
}

@main
struct PureMacWidgetBundle: WidgetBundle {
    var body: some Widget {
        PureMacHealthWidget()
    }
}
