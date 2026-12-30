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
    let cpuLoadPercent: Double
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

        // Instant CPU load % via sandbox-safe getloadavg
        let cores = max(1, ProcessInfo.processInfo.processorCount)
        var loadAvg = [Double](repeating: 0, count: 3)
        let cpuPct: Double
        if getloadavg(&loadAvg, 3) > 0 {
            cpuPct = min(100, max(1, (loadAvg[0] / Double(cores)) * 100.0))
        } else {
            cpuPct = 0
        }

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
            cpuLoadPercent: cpuPct,
            thermalState: ProcessInfo.processInfo.thermalState,
            coreCount: cores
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
            cpuLoadPercent: 28,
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

    static func cardFill(for scheme: ColorScheme) -> Color {
        scheme == .dark ? Color.white.opacity(0.065) : Color.white.opacity(0.86)
    }

    static func cardBorder(for scheme: ColorScheme) -> LinearGradient {
        LinearGradient(
            colors: scheme == .dark
                ? [Color.white.opacity(0.18), Color.white.opacity(0.04)]
                : [Color.white.opacity(0.95), Color.black.opacity(0.06)],
            startPoint: .top,
            endPoint: .bottom
        )
    }
}

// MARK: - Signature PureMac 3D Liquid-Filled Crystal Sphere (Matched 1:1 with In-App RamMemory3DCoreView)

private struct WidgetWaveShape: Shape {
    let fillFraction: Double
    let amplitude: CGFloat
    let phase: Double

    func path(in rect: CGRect) -> Path {
        let clamped = min(0.88, max(0.16, fillFraction))
        let baseY = rect.height * (1.0 - clamped)
        var path = Path()
        path.move(to: CGPoint(x: 0, y: rect.height))
        path.addLine(to: CGPoint(x: 0, y: baseY))
        let steps = 40
        for i in 0...steps {
            let t = Double(i) / Double(steps)
            let x = rect.width * t
            let y = baseY + sin(t * .pi * 2.0 + phase) * amplitude
            path.addLine(to: CGPoint(x: x, y: y))
        }
        path.addLine(to: CGPoint(x: rect.width, y: rect.height))
        path.closeSubpath()
        return path
    }
}

private struct PureMacLiquidSphereView: View {
    let percent: Double
    let subtitle: String
    let size: CGFloat
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        let fillFraction = min(0.84, max(0.22, percent / 100.0))

        ZStack {
            // Soft Sapphire -> Aqua ambient halo behind sphere
            Circle()
                .fill(
                    RadialGradient(
                        colors: [
                            WidgetPalette.sapphire.opacity(colorScheme == .dark ? 0.36 : 0.24),
                            WidgetPalette.aqua.opacity(colorScheme == .dark ? 0.16 : 0.12),
                            .clear
                        ],
                        center: .center,
                        startRadius: size * 0.24,
                        endRadius: size * 0.64
                    )
                )
                .frame(width: size * 1.18, height: size * 1.18)

            // Frameless crystal glass body
            ZStack {
                // Translucent empty glass interior
                Circle()
                    .fill(
                        RadialGradient(
                            colors: colorScheme == .dark
                                ? [Color(red: 0.12, green: 0.18, blue: 0.30), Color(red: 0.06, green: 0.09, blue: 0.16)]
                                : [Color.white.opacity(0.95), Color(red: 0.86, green: 0.92, blue: 0.98)],
                            center: UnitPoint(x: 0.35, y: 0.25),
                            startRadius: 2,
                            endRadius: size * 0.65
                        )
                    )

                // Back translucent aqua liquid wave (3D depth layer)
                WidgetWaveShape(fillFraction: fillFraction + 0.03, amplitude: size * 0.042, phase: 2.2)
                    .fill(
                        LinearGradient(
                            colors: [WidgetPalette.aqua.opacity(0.68), WidgetPalette.sky.opacity(0.55)],
                            startPoint: .top,
                            endPoint: .bottom
                        )
                    )

                // Front vibrant Sapphire -> Sky -> Aqua liquid wave
                WidgetWaveShape(fillFraction: fillFraction, amplitude: size * 0.048, phase: 0.55)
                    .fill(
                        LinearGradient(
                            colors: [WidgetPalette.aqua, WidgetPalette.sky, WidgetPalette.sapphire],
                            startPoint: .topTrailing,
                            endPoint: .bottomLeading
                        )
                    )

                // Top-left crystal studio specular sheen
                Ellipse()
                    .fill(
                        LinearGradient(
                            colors: [Color.white.opacity(0.52), Color.white.opacity(0.0)],
                            startPoint: .top,
                            endPoint: .bottom
                        )
                    )
                    .frame(width: size * 0.56, height: size * 0.28)
                    .offset(x: -size * 0.08, y: -size * 0.28)
                    .rotationEffect(.degrees(-14))

                // Crisp refractive glass inner rim
                Circle()
                    .strokeBorder(
                        LinearGradient(
                            colors: [
                                Color.white.opacity(colorScheme == .dark ? 0.45 : 0.92),
                                WidgetPalette.aqua.opacity(0.28),
                                WidgetPalette.sapphire.opacity(0.32)
                            ],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        ),
                        lineWidth: 1.4
                    )

                // Centered crisp typography with subtle readability halo
                VStack(spacing: 1) {
                    Text("\(Int(percent.rounded()))%")
                        .font(.system(size: size * 0.26, weight: .bold, design: .rounded))
                        .foregroundStyle(.white)
                        .monospacedDigit()
                        .shadow(color: Color(red: 0, green: 0.14, blue: 0.38).opacity(0.48), radius: 4, y: 1)

                    Text(subtitle)
                        .font(.system(size: size * 0.125, weight: .semibold, design: .rounded))
                        .foregroundStyle(Color.white.opacity(0.92))
                        .monospacedDigit()
                        .lineLimit(1)
                        .shadow(color: Color(red: 0, green: 0.14, blue: 0.38).opacity(0.45), radius: 3, y: 1)
                }
            }
            .frame(width: size, height: size)
            .clipShape(Circle())
            .shadow(color: WidgetPalette.sapphire.opacity(colorScheme == .dark ? 0.34 : 0.22), radius: 10, y: 5)
        }
        .frame(width: size, height: size)
    }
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

// MARK: - Widget UI Views (100% Harmonized with PureMac Bento Glass & Exact Concentric Padding)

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
                    Color(red: 0.048, green: 0.066, blue: 0.112)
                    RadialGradient(
                        colors: [WidgetPalette.sapphire.opacity(0.22), WidgetPalette.aqua.opacity(0.08), .clear],
                        center: .topLeading,
                        startRadius: 10,
                        endRadius: 280
                    )
                } else {
                    Color(red: 0.933, green: 0.949, blue: 0.970)
                    RadialGradient(
                        colors: [WidgetPalette.sky.opacity(0.14), WidgetPalette.aqua.opacity(0.07), .clear],
                        center: .topLeading,
                        startRadius: 10,
                        endRadius: 260
                    )
                }
            }
        }
    }

    // MARK: Small (Exact 14pt symmetric margin, 3D Liquid Sphere)

    private var smallBody: some View {
        let m = entry.metrics
        return VStack(spacing: 0) {
            HStack(spacing: 6) {
                PureMacMiniMark(size: 18)
                Text("PureMac")
                    .font(.system(size: 12.5, weight: .bold, design: .rounded))
                Spacer()
                Circle()
                    .fill(diskStatusColor(m.diskUsedPercent))
                    .frame(width: 6.5, height: 6.5)
            }

            Spacer(minLength: 4)

            PureMacLiquidSphereView(
                percent: m.diskUsedPercent,
                subtitle: "Trống \(WidgetFormat.disk(m.diskAvailableBytes))",
                size: 84
            )

            Spacer(minLength: 4)

            HStack(spacing: 4) {
                Image(systemName: "bolt.circle.fill")
                    .font(.system(size: 10, weight: .semibold))
                    .foregroundStyle(WidgetPalette.sapphire)
                Text("RAM \(Int(m.ramUsedPercent.rounded()))%")
                    .font(.system(size: 10.5, weight: .semibold, design: .rounded))
                    .foregroundStyle(.secondary)
                    .monospacedDigit()
                    .lineLimit(1)
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 4)
            .background {
                Capsule()
                    .fill(WidgetPalette.cardFill(for: colorScheme))
                    .overlay(Capsule().strokeBorder(WidgetPalette.cardBorder(for: colorScheme), lineWidth: 0.7))
            }
        }
        .padding(14)
    }

    // MARK: Medium (Exact 15pt symmetric margin, 3D Liquid Sphere + Bento Bars + Clean Actions)

    private var mediumBody: some View {
        let m = entry.metrics
        let total = max(1.0, Double(m.ramTotalBytes))

        return HStack(spacing: 14) {
            VStack(spacing: 6) {
                PureMacLiquidSphereView(
                    percent: m.diskUsedPercent,
                    subtitle: "Trống \(WidgetFormat.disk(m.diskAvailableBytes))",
                    size: 92
                )
                Text("Macintosh HD")
                    .font(.system(size: 10.5, weight: .semibold, design: .rounded))
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }

            VStack(alignment: .leading, spacing: 8) {
                HStack(spacing: 6) {
                    PureMacMiniMark(size: 18)
                    Text("PureMac")
                        .font(.system(size: 13, weight: .bold, design: .rounded))
                    Spacer()
                    Text("Trống \(WidgetFormat.disk(m.diskAvailableBytes))")
                        .font(.system(size: 10, weight: .bold, design: .rounded))
                        .foregroundStyle(WidgetPalette.emerald)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 2.5)
                        .background(WidgetPalette.emerald.opacity(0.15), in: Capsule())
                        .monospacedDigit()
                }

                // Macintosh HD Storage bar (Primary)
                VStack(alignment: .leading, spacing: 4) {
                    HStack {
                        Text("Bộ nhớ ổ đĩa")
                        Spacer()
                        Text("\(WidgetFormat.disk(max(0, m.diskTotalBytes - m.diskAvailableBytes))) / \(WidgetFormat.disk(m.diskTotalBytes))")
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

                // Unified Memory 4-layer bar (Secondary)
                VStack(alignment: .leading, spacing: 4) {
                    HStack {
                        Text("RAM \(Int(m.ramUsedPercent.rounded()))%")
                        Spacer()
                        Text("Trống \(WidgetFormat.mem(m.ramFreeBytes)) · CPU \(Int(m.cpuLoadPercent.rounded()))%")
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

                Spacer(minLength: 0)

                HStack(spacing: 7) {
                    Link(destination: URL(string: "puremac://scan")!) {
                        HStack(spacing: 4) {
                            Image(systemName: "magnifyingglass")
                                .font(.system(size: 10, weight: .bold))
                            Text("Quét rác")
                                .font(.system(size: 11, weight: .semibold, design: .rounded))
                        }
                        .foregroundStyle(.white)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 6)
                        .background(WidgetPalette.brandGradient, in: Capsule())
                    }

                    Link(destination: URL(string: "puremac://purge")!) {
                        HStack(spacing: 4) {
                            Image(systemName: "bolt.circle.fill")
                                .font(.system(size: 11, weight: .semibold))
                                .foregroundStyle(WidgetPalette.sapphire)
                            Text("Xả RAM")
                                .font(.system(size: 11, weight: .semibold, design: .rounded))
                                .foregroundStyle(.primary)
                        }
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 6)
                        .background {
                            Capsule()
                                .fill(WidgetPalette.cardFill(for: colorScheme))
                                .overlay(Capsule().strokeBorder(WidgetPalette.cardBorder(for: colorScheme), lineWidth: 0.7))
                        }
                    }
                }
            }
        }
        .padding(15)
    }

    // MARK: Large (Exact 16pt concentric margin on ALL 4 edges — generous top/bottom breathing!)

    private var largeBody: some View {
        let m = entry.metrics
        let total = max(1.0, Double(m.ramTotalBytes))

        return VStack(spacing: 11) {
            // Header
            HStack(spacing: 7) {
                PureMacMiniMark(size: 20)
                Text("PureMac")
                    .font(.system(size: 14, weight: .bold, design: .rounded))
                Spacer()
                Text("Trống \(WidgetFormat.disk(m.diskAvailableBytes))")
                    .font(.system(size: 10.5, weight: .bold, design: .rounded))
                    .foregroundStyle(WidgetPalette.emerald)
                    .padding(.horizontal, 9)
                    .padding(.vertical, 3.5)
                    .background(WidgetPalette.emerald.opacity(0.15), in: Capsule())
                    .monospacedDigit()
            }

            // Hero 3D Liquid Storage Bento Card (Primary Feature: Disk Space & Junk Cleaning)
            HStack(spacing: 13) {
                PureMacLiquidSphereView(
                    percent: m.diskUsedPercent,
                    subtitle: "Ổ đĩa",
                    size: 78
                )

                VStack(alignment: .leading, spacing: 5.5) {
                    Text("Macintosh HD")
                        .font(.system(size: 10.5, weight: .semibold))
                        .foregroundStyle(.secondary)
                    HStack(alignment: .firstTextBaseline, spacing: 4) {
                        Text(WidgetFormat.disk(m.diskAvailableBytes))
                            .font(.system(size: 16.5, weight: .bold, design: .rounded))
                            .monospacedDigit()
                        Text("trống / \(WidgetFormat.disk(m.diskTotalBytes))")
                            .font(.system(size: 11, weight: .medium))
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
                    .frame(height: 6)

                    Text("Đã dùng \(WidgetFormat.disk(max(0, m.diskTotalBytes - m.diskAvailableBytes))) · \(Int(m.diskUsedPercent.rounded()))% dung lượng")
                        .font(.system(size: 10, weight: .medium))
                        .foregroundStyle(.secondary)
                        .monospacedDigit()
                        .lineLimit(1)
                }
            }
            .padding(11)
            .background {
                RoundedRectangle(cornerRadius: 16, style: .continuous)
                    .fill(WidgetPalette.cardFill(for: colorScheme))
                    .overlay(
                        RoundedRectangle(cornerRadius: 16, style: .continuous)
                            .strokeBorder(WidgetPalette.cardBorder(for: colorScheme), lineWidth: 0.75)
                    )
            }

            // Unified Memory (RAM) Bento Card
            VStack(alignment: .leading, spacing: 5.5) {
                HStack {
                    Image(systemName: "bolt.circle.fill")
                        .font(.system(size: 11))
                        .foregroundStyle(WidgetPalette.sapphire)
                    Text("Bộ nhớ RAM")
                        .font(.system(size: 11.5, weight: .semibold, design: .rounded))
                    Spacer()
                    Text("\(WidgetFormat.mem(m.ramUsedBytes)) / \(WidgetFormat.mem(m.ramTotalBytes)) (\(Int(m.ramUsedPercent.rounded()))%)")
                        .font(.system(size: 10.5, weight: .semibold))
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
                HStack {
                    Text("Trống: \(WidgetFormat.mem(m.ramFreeBytes))")
                    Spacer()
                    Text("Cache: \(WidgetFormat.mem(m.ramCachedBytes))")
                }
                .font(.system(size: 10, weight: .medium))
                .foregroundStyle(.secondary)
                .monospacedDigit()
            }
            .padding(11)
            .background {
                RoundedRectangle(cornerRadius: 16, style: .continuous)
                    .fill(WidgetPalette.cardFill(for: colorScheme))
                    .overlay(
                        RoundedRectangle(cornerRadius: 16, style: .continuous)
                            .strokeBorder(WidgetPalette.cardBorder(for: colorScheme), lineWidth: 0.75)
                    )
            }

            // 3 Uniform Vital Bento Chips
            HStack(spacing: 8) {
                largeMiniStat(title: "CPU", value: "\(Int(m.cpuLoadPercent.rounded()))%", color: WidgetPalette.sapphire)
                largeMiniStat(title: "Swap", value: WidgetFormat.mem(m.swapUsedBytes), color: WidgetPalette.violet)
                largeMiniStat(title: "Nhiệt độ", value: WidgetFormat.thermalText(m.thermalState), color: WidgetFormat.thermalColor(m.thermalState))
            }

            Spacer(minLength: 0)

            // Bottom Capsule CTA Row (generous bottom margin from outer .padding(16))
            HStack(spacing: 8) {
                Link(destination: URL(string: "puremac://scan")!) {
                    HStack(spacing: 5) {
                        Image(systemName: "magnifyingglass")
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
                        Image(systemName: "bolt.circle.fill")
                            .font(.system(size: 12, weight: .semibold))
                            .foregroundStyle(WidgetPalette.sapphire)
                        Text("Xả RAM")
                            .font(.system(size: 12, weight: .semibold, design: .rounded))
                            .foregroundStyle(.primary)
                    }
                    .padding(.horizontal, 14)
                    .padding(.vertical, 8.5)
                    .background {
                        Capsule()
                            .fill(WidgetPalette.cardFill(for: colorScheme))
                            .overlay(Capsule().strokeBorder(WidgetPalette.cardBorder(for: colorScheme), lineWidth: 0.75))
                    }
                }
            }
        }
        .padding(16)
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
        .background {
            RoundedRectangle(cornerRadius: 13, style: .continuous)
                .fill(WidgetPalette.cardFill(for: colorScheme))
                .overlay(
                    RoundedRectangle(cornerRadius: 13, style: .continuous)
                        .strokeBorder(WidgetPalette.cardBorder(for: colorScheme), lineWidth: 0.7)
                )
        }
    }

    private func diskStatusColor(_ pct: Double) -> Color {
        if pct >= 90 { return WidgetPalette.coral }
        if pct >= 78 { return WidgetPalette.amber }
        return WidgetPalette.emerald
    }
}

/// Crisp vector miniature of PureMac's 2.5D Frosted Glass Layers brand icon
private struct PureMacMiniMark: View {
    let size: CGFloat

    var body: some View {
        ZStack {
            RoundedRectangle(cornerRadius: size * 0.27, style: .continuous)
                .fill(WidgetPalette.brandGradient)
            ZStack {
                RoundedRectangle(cornerRadius: 1.4)
                    .fill(Color.white.opacity(0.42))
                    .frame(width: size * 0.44, height: size * 0.44)
                    .rotationEffect(.degrees(45))
                    .scaleEffect(y: 0.58)
                    .offset(y: size * 0.14)
                RoundedRectangle(cornerRadius: 1.4)
                    .fill(Color.white.opacity(0.72))
                    .frame(width: size * 0.44, height: size * 0.44)
                    .rotationEffect(.degrees(45))
                    .scaleEffect(y: 0.58)
                RoundedRectangle(cornerRadius: 1.4)
                    .fill(Color.white.opacity(0.98))
                    .frame(width: size * 0.44, height: size * 0.44)
                    .rotationEffect(.degrees(45))
                    .scaleEffect(y: 0.58)
                    .offset(y: -size * 0.14)
            }
        }
        .frame(width: size, height: size)
    }
}

// MARK: - Widget & Bundle Entry Point

struct PureMacHealthWidget: Widget {
    let kind: String = "com.puremac.app.widget.health"

    var body: some WidgetConfiguration {
        StaticConfiguration(kind: kind, provider: PureMacTimelineProvider()) { entry in
            PureMacWidgetEntryView(entry: entry)
        }
        .contentMarginsDisabled()
        .configurationDisplayName("PureMac")
        .description("Theo dõi RAM 3D, ổ đĩa trống, CPU, nhiệt độ và quét rác / xả RAM nhanh.")
        .supportedFamilies([.systemSmall, .systemMedium, .systemLarge])
    }
}

@main
struct PureMacWidgetBundle: WidgetBundle {
    var body: some Widget {
        PureMacHealthWidget()
    }
}
