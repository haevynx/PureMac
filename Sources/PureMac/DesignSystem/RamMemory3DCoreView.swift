import PureMacCore
import SwiftUI

/// Dedicated 120Hz 3D Isometric Unified Memory Stack & Turbo Purge Core for RAM Booster.
/// Renders 3 floating 3D perspective glass memory rings (Active · Wired/Compressed · Purgeable Cache)
/// that reflect real-time RAM usage and spin into a 3D vertical energy purge vortex during `purge`.
public struct RamMemory3DCoreView: View {
    public let memory: MemorySnapshot
    public let isPurging: Bool
    public let size: CGFloat

    @Environment(\.colorScheme) private var colorScheme

    public init(memory: MemorySnapshot, isPurging: Bool, size: CGFloat = 156) {
        self.memory = memory
        self.isPurging = isPurging
        self.size = size
    }

    public var body: some View {
        TimelineView(.animation(minimumInterval: isPurging ? (1.0 / 120.0) : (1.0 / 60.0))) { context in
            let t = context.date.timeIntervalSinceReferenceDate
            coreStage(time: t)
        }
        .frame(width: size, height: size)
        .animation(PureMacMotion.smooth, value: isPurging)
    }

    @ViewBuilder
    private func coreStage(time t: Double) -> some View {
        let total = max(1.0, Double(memory.totalBytes))
        let activeFrac = min(1.0, max(0.18, Double(memory.activeBytes) / total * 1.45))
        let midFrac = min(1.0, max(0.18, Double(memory.wiredBytes + memory.compressedBytes) / total * 1.45))
        let cacheFrac = min(1.0, max(0.16, Double(memory.cachedBytes) / total * 2.2))

        let floatOffset = CGFloat(sin(t * (isPurging ? 4.2 : 1.7))) * (isPurging ? 3.5 : 2.2)
        let spinSpeed = isPurging ? 3.8 : 0.55

        ZStack {
            // 1. Soft ambient core glow behind the 3D memory stack
            Circle()
                .fill(
                    RadialGradient(
                        colors: [
                            (isPurging ? PureMacTheme.logoAqua : PureMacTheme.logoSky).opacity(isPurging ? 0.30 : 0.16),
                            PureMacTheme.logoBlue.opacity(isPurging ? 0.14 : 0.06),
                            .clear
                        ],
                        center: .center,
                        startRadius: size * 0.08,
                        endRadius: size * 0.52
                    )
                )
                .scaleEffect(1.0 + 0.05 * sin(t * (isPurging ? 5.0 : 2.0)))

            // 2. Grounded soft floor shadow underneath the levitating 3D memory stack
            Ellipse()
                .fill(
                    RadialGradient(
                        colors: [PureMacTheme.logoBlue.opacity(colorScheme == .dark ? 0.34 : 0.20), .clear],
                        center: .center,
                        startRadius: 2,
                        endRadius: size * 0.34
                    )
                )
                .frame(width: size * 0.68, height: size * 0.18)
                .offset(y: size * 0.34)
                .blur(radius: 6)

            // 3. Back 3D vertical energy data particles rising through the silicon memory core
            particlesCanvas(time: t, drawFront: false)

            // 4. Three Stacked 3D Isometric Perspective Memory Rings (Bottom: Active, Mid: Wired/Comp, Top: Cache)
            ZStack {
                // Bottom 3D Platter: Active Memory (Sapphire)
                memoryPlatter3D(
                    fraction: activeFrac,
                    diameter: size * 0.80,
                    thickness: 7.5,
                    colorStart: PureMacTheme.logoBlue,
                    colorEnd: PureMacTheme.logoSky,
                    rotation: t * spinSpeed * 0.9,
                    tiltDegrees: 62,
                    yOffset: size * 0.16 + floatOffset * 0.45
                )

                // Middle 3D Platter: Wired + Compressed (Sky -> Violet-Blue)
                memoryPlatter3D(
                    fraction: midFrac,
                    diameter: size * 0.86,
                    thickness: 7.5,
                    colorStart: PureMacTheme.logoSky,
                    colorEnd: PureMacTheme.violet,
                    rotation: -t * spinSpeed * 1.15 + 1.2,
                    tiltDegrees: 62,
                    yOffset: floatOffset * 0.85
                )

                // Top 3D Platter: Purgeable File Cache (Pure Aqua -> Emerald)
                memoryPlatter3D(
                    fraction: isPurging ? max(0.12, cacheFrac * (0.45 + 0.45 * sin(t * 7.0))) : cacheFrac,
                    diameter: size * 0.78,
                    thickness: 7.0,
                    colorStart: PureMacTheme.logoAqua,
                    colorEnd: PureMacTheme.emerald,
                    rotation: t * spinSpeed * 1.45 + 2.4,
                    tiltDegrees: 62,
                    yOffset: -size * 0.16 + floatOffset * 1.25
                )
            }

            // 5. Expanding 3D turbo shockwave rings when purging RAM
            if isPurging {
                ForEach(0..<2, id: \.self) { idx in
                    let wave = (t * 1.05 + Double(idx) * 0.5).truncatingRemainder(dividingBy: 1.0)
                    Circle()
                        .stroke(PureMacTheme.logoAqua.opacity((1.0 - wave) * 0.55), lineWidth: 2.0)
                        .frame(width: size * (0.42 + wave * 0.58), height: size * (0.42 + wave * 0.58))
                        .rotation3DEffect(.degrees(62), axis: (x: 1, y: 0, z: 0), perspective: 0.55)
                        .offset(y: CGFloat(0.16 - wave * 0.34) * size)
                }
            }

            // 6. Floating Center 3D Glass Core Pill Readout (crisp legibility over the 3D memory rings!)
            ZStack {
                Circle()
                    .fill(
                        isPurging
                            ? AnyShapeStyle(
                                RadialGradient(
                                    colors: [PureMacTheme.logoAqua, PureMacTheme.logoSky, PureMacTheme.logoBlue],
                                    center: UnitPoint(x: 0.32, y: 0.28),
                                    startRadius: 2,
                                    endRadius: size * 0.32
                                )
                            )
                            : AnyShapeStyle(PureMacTheme.cardSurface(for: colorScheme).opacity(colorScheme == .dark ? 0.92 : 0.95))
                    )
                    .frame(width: size * 0.48, height: size * 0.48)
                    .overlay(
                        Circle()
                            .strokeBorder(
                                isPurging
                                    ? Color.white.opacity(0.65)
                                    : PureMacTheme.hairlineBorder(for: colorScheme, emphasized: true),
                                lineWidth: isPurging ? 1.4 : 0.9
                            )
                    )
                    .shadow(
                        color: (isPurging ? PureMacTheme.logoBlue : Color.black).opacity(isPurging ? 0.32 : (colorScheme == .dark ? 0.35 : 0.10)),
                        radius: isPurging ? 16 : 10,
                        y: 4
                    )

                if isPurging {
                    SolarIconView(.boltCircle, size: size * 0.22, color: .white)
                        .scaleEffect(1.0 + 0.10 * sin(t * 8.0))
                        .shadow(color: Color.black.opacity(0.22), radius: 4, y: 1)
                } else {
                    VStack(spacing: 1) {
                        Text(String(format: "%.0f%%", memory.usedPercentage))
                            .font(.system(size: size * 0.145, weight: .bold, design: .rounded))
                            .foregroundStyle(.primary)
                            .monospacedDigit()
                            .contentTransition(.numericText())
                            .lineLimit(1)
                        Text(ByteFormatting.formatMemory(memory.usedBytes))
                            .font(.system(size: max(9.5, size * 0.068), weight: .semibold, design: .rounded))
                            .foregroundStyle(.secondary)
                            .monospacedDigit()
                            .lineLimit(1)
                            .minimumScaleFactor(0.75)
                    }
                    .padding(.horizontal, 6)
                }
            }
            .offset(y: floatOffset * 0.65)

            // 7. Front 3D energy particles rising & spiraling in front of the memory stack
            particlesCanvas(time: t, drawFront: true)
        }
    }

    private func memoryPlatter3D(
        fraction: Double,
        diameter: CGFloat,
        thickness: CGFloat,
        colorStart: Color,
        colorEnd: Color,
        rotation: Double,
        tiltDegrees: Double,
        yOffset: CGFloat
    ) -> some View {
        ZStack {
            // Subtle translucent glass disc track
            Circle()
                .fill(
                    RadialGradient(
                        colors: [colorStart.opacity(colorScheme == .dark ? 0.16 : 0.09), colorEnd.opacity(0.03), .clear],
                        center: .center,
                        startRadius: diameter * 0.15,
                        endRadius: diameter * 0.5
                    )
                )
                .frame(width: diameter, height: diameter)

            // Precision recessed ring rail
            Circle()
                .stroke(Color.primary.opacity(colorScheme == .dark ? 0.12 : 0.07), lineWidth: thickness * 0.72)
                .frame(width: diameter, height: diameter)

            // Active luminous 3D memory segment arc
            Circle()
                .trim(from: 0.0, to: isPurging ? 0.72 : min(0.92, fraction))
                .stroke(
                    AngularGradient(
                        colors: [colorStart.opacity(0.22), colorStart, colorEnd, Color.white.opacity(0.85)],
                        center: .center,
                        startAngle: .degrees(0),
                        endAngle: .degrees(320)
                    ),
                    style: StrokeStyle(lineWidth: thickness, lineCap: .round)
                )
                .frame(width: diameter, height: diameter)
                .rotationEffect(.radians(rotation))
                .shadow(color: colorStart.opacity(0.32), radius: 5, y: 2)
        }
        .rotation3DEffect(.degrees(tiltDegrees), axis: (x: 1, y: 0.12, z: 0), perspective: 0.55)
        .offset(y: yOffset)
    }

    private func particlesCanvas(time t: Double, drawFront: Bool) -> some View {
        Canvas { ctx, cSize in
            let cx = cSize.width * 0.5
            let cy = cSize.height * 0.5
            let maxR = Double(min(cSize.width, cSize.height)) * 0.40
            let focal = 240.0
            let count = isPurging ? 24 : 10

            for i in 0..<count {
                let seed = Double(i) * 1.61803398875
                let speed = isPurging ? 1.15 : 0.38
                let life = (t * speed + seed).truncatingRemainder(dividingBy: 1.0)

                // Helical upward release of freed cache energy when purging; calm orbit when idle
                let ang = seed * 6.28318 + t * (isPurging ? 4.2 : 0.85)
                let rad = maxR * (isPurging ? (0.45 + life * 0.65) : (0.78 + 0.14 * sin(t + seed * 3.0)))
                let y3D = isPurging
                    ? (0.34 - life * 0.88) * Double(cSize.height)
                    : (sin(seed * 4.2 + t * 0.9) * 0.24) * Double(cSize.height)

                let x3D = cos(ang) * rad
                let z3D = sin(ang) * rad

                if (drawFront && z3D < 0) || (!drawFront && z3D >= 0) { continue }

                let persp = focal / (focal - z3D)
                let sx = cx + x3D * persp
                let sy = cy + y3D * persp
                let fade = isPurging ? sin(life * .pi) : 0.65
                let alpha = (drawFront ? 0.88 : 0.35) * fade
                let dotR = max(1.3, (1.7 + Double(i % 3) * 0.65) * persp)

                let dotColor: Color = {
                    if isPurging {
                        return i % 2 == 0 ? PureMacTheme.logoAqua : PureMacTheme.emerald
                    }
                    switch i % 3 {
                    case 0: return PureMacTheme.logoBlue
                    case 1: return PureMacTheme.logoSky
                    default: return PureMacTheme.logoAqua
                    }
                }()

                ctx.fill(
                    Path(ellipseIn: CGRect(x: sx - dotR, y: sy - dotR, width: dotR * 2, height: dotR * 2)),
                    with: .color(dotColor.opacity(alpha))
                )
            }
        }
    }
}
