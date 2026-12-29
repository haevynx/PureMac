import PureMacCore
import SwiftUI

/// Dedicated 120Hz 3D Liquid-Filled Crystal Sphere Gauge for RAM Booster.
/// Displays a tactile 3D crystal glass sphere filled with dual-layer sloshing Sapphire→Aqua liquid
/// matching real-time RAM usage, surrounded by a precision outer progress ring.
/// During RAM purge, the liquid swirls actively with rising bubbles and a 120Hz orbital sweep.
public struct RamMemory3DCoreView: View {
    public let memory: MemorySnapshot
    public let isPurging: Bool
    public let size: CGFloat

    @Environment(\.colorScheme) private var colorScheme

    public init(memory: MemorySnapshot, isPurging: Bool, size: CGFloat = 152) {
        self.memory = memory
        self.isPurging = isPurging
        self.size = size
    }

    public var body: some View {
        TimelineView(.animation(minimumInterval: isPurging ? (1.0 / 120.0) : (1.0 / 60.0))) { context in
            let t = context.date.timeIntervalSinceReferenceDate
            liquidSphereStage(time: t)
        }
        .frame(width: size, height: size)
        .animation(PureMacMotion.smooth, value: isPurging)
    }

    @ViewBuilder
    private func liquidSphereStage(time t: Double) -> some View {
        let rawFill = min(0.95, max(0.08, memory.usedPercentage / 100.0))
        // During purge, animate a gentle dynamic draining wave level
        let fillLevel = isPurging ? max(0.28, rawFill - 0.14 * (0.5 + 0.5 * sin(t * 2.8))) : rawFill
        let orbSize = size * 0.78
        let ringSize = size * 0.94
        let textOverLiquid = fillLevel >= 0.44 || isPurging

        ZStack {
            // 1. Soft atmospheric ambient shadow & glow under the crystal orb
            Circle()
                .fill(
                    RadialGradient(
                        colors: [
                            (isPurging ? PureMacTheme.logoAqua : PureMacTheme.logoBlue).opacity(isPurging ? 0.24 : 0.14),
                            .clear
                        ],
                        center: .center,
                        startRadius: orbSize * 0.28,
                        endRadius: size * 0.54
                    )
                )

            // 2. Outer Precision Apple Progress Ring (calm progress when idle, 120Hz comet sweep when purging)
            Circle()
                .stroke(Color.primary.opacity(colorScheme == .dark ? 0.10 : 0.065), lineWidth: 5.5)
                .frame(width: ringSize, height: ringSize)

            if isPurging {
                let angle = (t * 240.0).truncatingRemainder(dividingBy: 360.0)
                Circle()
                    .trim(from: 0.0, to: 0.38)
                    .stroke(
                        AngularGradient(
                            colors: [PureMacTheme.logoBlue.opacity(0.05), PureMacTheme.logoSky, PureMacTheme.logoAqua, PureMacTheme.emerald],
                            center: .center,
                            startAngle: .degrees(0),
                            endAngle: .degrees(140)
                        ),
                        style: StrokeStyle(lineWidth: 5.5, lineCap: .round)
                    )
                    .frame(width: ringSize, height: ringSize)
                    .rotationEffect(.degrees(angle - 90))
            } else {
                Circle()
                    .trim(from: 0.0, to: rawFill)
                    .stroke(
                        PureMacTheme.primaryGradient,
                        style: StrokeStyle(lineWidth: 5.5, lineCap: .round)
                    )
                    .frame(width: ringSize, height: ringSize)
                    .rotationEffect(.degrees(-90))
                    .animation(PureMacMotion.smooth, value: rawFill)
            }

            // 3. 3D Crystal Glass Liquid Sphere
            ZStack {
                // 3a. Concave translucent glass interior background
                Circle()
                    .fill(
                        RadialGradient(
                            colors: colorScheme == .dark
                                ? [Color(red: 0.13, green: 0.18, blue: 0.28), Color(red: 0.07, green: 0.10, blue: 0.17)]
                                : [Color(red: 0.96, green: 0.985, blue: 1.0), Color(red: 0.87, green: 0.93, blue: 0.99)],
                            center: UnitPoint(x: 0.36, y: 0.28),
                            startRadius: 2,
                            endRadius: orbSize * 0.65
                        )
                    )

                // 3b. Dual-layer 3D sloshing liquid & rising bubbles clipped inside the sphere
                Canvas { ctx, cSize in
                    let w = cSize.width
                    let h = cSize.height
                    let waterY = h * (1.0 - fillLevel)
                    let ampBack = isPurging ? h * 0.055 : h * 0.032
                    let ampFront = isPurging ? h * 0.062 : h * 0.036
                    let freq = 2.0 * .pi / w
                    let phaseSpeed = isPurging ? 5.2 : 2.0

                    // Back wave (deeper perspective layer)
                    var backWave = Path()
                    backWave.move(to: CGPoint(x: 0, y: h))
                    for x in stride(from: 0.0, through: Double(w), by: 2.0) {
                        let y = waterY - ampBack * 0.35
                            + sin(x * freq * 1.15 - t * phaseSpeed * 0.85 + 1.9) * ampBack
                        backWave.addLine(to: CGPoint(x: x, y: y))
                    }
                    backWave.addLine(to: CGPoint(x: w, y: h))
                    backWave.closeSubpath()

                    ctx.fill(
                        backWave,
                        with: .linearGradient(
                            Gradient(colors: [
                                (isPurging ? PureMacTheme.emerald : PureMacTheme.logoAqua).opacity(0.62),
                                PureMacTheme.logoBlue.opacity(0.82)
                            ]),
                            startPoint: CGPoint(x: w * 0.5, y: max(0, waterY - ampBack)),
                            endPoint: CGPoint(x: w * 0.5, y: h)
                        )
                    )

                    // Front wave (luminous Sapphire -> Sky -> Aqua main liquid body)
                    var frontWave = Path()
                    var crestLine = Path()
                    frontWave.move(to: CGPoint(x: 0, y: h))
                    var isFirst = true
                    for x in stride(from: 0.0, through: Double(w), by: 2.0) {
                        let y = waterY
                            + sin(x * freq * 1.05 + t * phaseSpeed) * ampFront
                            + cos(x * freq * 2.1 - t * phaseSpeed * 0.6) * (ampFront * 0.25)
                        let pt = CGPoint(x: x, y: y)
                        frontWave.addLine(to: pt)
                        if isFirst {
                            crestLine.move(to: pt)
                            isFirst = false
                        } else {
                            crestLine.addLine(to: pt)
                        }
                    }
                    frontWave.addLine(to: CGPoint(x: w, y: h))
                    frontWave.closeSubpath()

                    ctx.fill(
                        frontWave,
                        with: .linearGradient(
                            Gradient(colors: isPurging
                                ? [PureMacTheme.logoAqua, PureMacTheme.emerald, PureMacTheme.logoBlue]
                                : [PureMacTheme.logoAqua, PureMacTheme.logoSky, PureMacTheme.logoBlue, Color(red: 0.02, green: 0.28, blue: 0.82)]
                            ),
                            startPoint: CGPoint(x: w * 0.25, y: max(0, waterY - ampFront)),
                            endPoint: CGPoint(x: w * 0.75, y: h)
                        )
                    )

                    // Luminous liquid meniscus highlight along the curved wave crest
                    ctx.stroke(
                        crestLine,
                        with: .color(Color.white.opacity(0.68)),
                        style: StrokeStyle(lineWidth: 1.8, lineCap: .round)
                    )

                    // Subtle rising micro-bubbles inside the liquid (more energetic during RAM purge)
                    let bubbleCount = isPurging ? 12 : 5
                    for i in 0..<bubbleCount {
                        let seed = Double(i) * 1.61803398875
                        let life = (t * (isPurging ? 0.95 : 0.28) + seed).truncatingRemainder(dividingBy: 1.0)
                        let bx = (0.20 + 0.60 * ((seed * 3.7).truncatingRemainder(dividingBy: 1.0))) * w
                            + sin(t * 2.5 + seed * 5.0) * 4.0
                        let by = h - life * (h - waterY - 4.0)
                        if by > waterY + 5 {
                            let r = 1.6 + Double(i % 3) * 1.1
                            let alpha = sin(life * .pi) * (isPurging ? 0.55 : 0.28)
                            ctx.fill(
                                Path(ellipseIn: CGRect(x: bx - r, y: by - r, width: r * 2, height: r * 2)),
                                with: .color(Color.white.opacity(alpha))
                            )
                        }
                    }
                }
                .clipShape(Circle())

                // 3c. Spherical 3D optical shading overlay (gives true 3D curved-glass curvature to the liquid!)
                Circle()
                    .fill(
                        RadialGradient(
                            stops: [
                                .init(color: .clear, location: 0.0),
                                .init(color: .clear, location: 0.58),
                                .init(color: Color(red: 0.0, green: 0.14, blue: 0.45).opacity(0.26), location: 1.0)
                            ],
                            center: UnitPoint(x: 0.36, y: 0.30),
                            startRadius: 2,
                            endRadius: orbSize * 0.54
                        )
                    )

                // 3d. Soft lower-right optical caustic light bounce
                Circle()
                    .fill(
                        RadialGradient(
                            colors: [PureMacTheme.logoAqua.opacity(0.38), .clear],
                            center: UnitPoint(x: 0.72, y: 0.80),
                            startRadius: 1,
                            endRadius: orbSize * 0.36
                        )
                    )
                    .clipShape(Circle())

                // 3e. Feathered upper-left crystal glass dome highlight
                Circle()
                    .fill(
                        RadialGradient(
                            colors: [Color.white.opacity(0.56), Color.white.opacity(0.12), .clear],
                            center: UnitPoint(x: 0.28, y: 0.20),
                            startRadius: 1,
                            endRadius: orbSize * 0.38
                        )
                    )
                    .clipShape(Circle())

                // 3f. Crisp Fresnel glass rim border
                Circle()
                    .strokeBorder(
                        LinearGradient(
                            colors: [
                                Color.white.opacity(0.85),
                                Color.white.opacity(0.18),
                                PureMacTheme.logoAqua.opacity(0.50),
                                Color.white.opacity(0.22)
                            ],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        ),
                        lineWidth: 1.5
                    )

                // 3g. Razor-sharp centered telemetry readout (ZERO particles obstructing the digits!)
                if isPurging {
                    VStack(spacing: 3) {
                        SolarIconView(.boltCircle, size: orbSize * 0.30, color: .white)
                            .scaleEffect(1.0 + 0.08 * sin(t * 7.5))
                        Text(String(format: "%.0f%%", memory.usedPercentage))
                            .font(.system(size: orbSize * 0.15, weight: .bold, design: .rounded))
                            .foregroundStyle(Color.white.opacity(0.95))
                            .monospacedDigit()
                    }
                    .shadow(color: Color(red: 0.0, green: 0.16, blue: 0.42).opacity(0.35), radius: 5, y: 1)
                } else {
                    VStack(spacing: 1) {
                        Text(String(format: "%.0f%%", memory.usedPercentage))
                            .font(.system(size: orbSize * 0.26, weight: .bold, design: .rounded))
                            .foregroundStyle(textOverLiquid ? Color.white : Color.primary)
                            .monospacedDigit()
                            .contentTransition(.numericText())
                            .lineLimit(1)
                        Text(ByteFormatting.formatMemory(memory.usedBytes))
                            .font(.system(size: max(10, orbSize * 0.105), weight: .semibold, design: .rounded))
                            .foregroundStyle(textOverLiquid ? Color.white.opacity(0.90) : Color.secondary)
                            .monospacedDigit()
                            .lineLimit(1)
                            .minimumScaleFactor(0.75)
                    }
                    .padding(.horizontal, 10)
                    .shadow(
                        color: textOverLiquid ? Color(red: 0.0, green: 0.14, blue: 0.42).opacity(0.35) : .clear,
                        radius: 4,
                        y: 1
                    )
                }
            }
            .frame(width: orbSize, height: orbSize)
            .shadow(
                color: PureMacTheme.logoBlue.opacity(colorScheme == .dark ? 0.38 : 0.22),
                radius: 16,
                y: 8
            )
        }
    }
}
