import SwiftUI

public enum Cleaning3DMode: Equatable, Sendable {
    case idle
    case scanning
    case cleaning
    case completed
}

/// Interactive 120Hz 3D Gyroscopic Orb & Vortex Particle Stage inspired by CleanMyMac X & Mole Desktop.
/// Uses genuine 3D perspective projection (`rotation3DEffect` + 3D spherical particle canvas) with zero video bloat.
public struct Cleaning3DAnimationView: View {
    public let mode: Cleaning3DMode
    public let progress: Double
    public let size: CGFloat
    public let title: String
    public let subtitle: String

    @Environment(\.colorScheme) private var colorScheme

    public init(
        mode: Cleaning3DMode,
        progress: Double = 0.0,
        size: CGFloat = 164,
        title: String,
        subtitle: String
    ) {
        self.mode = mode
        self.progress = min(1, max(0, progress))
        self.size = size
        self.title = title
        self.subtitle = subtitle
    }

    public var body: some View {
        TimelineView(.animation(minimumInterval: mode == .idle ? (1.0 / 30.0) : (1.0 / 120.0))) { timeline in
            let t = timeline.date.timeIntervalSinceReferenceDate
            stageBody(time: t)
        }
        .frame(width: size, height: size)
        .animation(PureMacMotion.smooth, value: mode)
    }

    @ViewBuilder
    private func stageBody(time t: Double) -> some View {
        let speed: Double = switch mode {
        case .idle: 0.45
        case .scanning: 1.75
        case .cleaning: 3.1
        case .completed: 0.65
        }
        let phase = t * speed
        let floatY = CGFloat(sin(t * (mode == .cleaning ? 3.8 : 1.8))) * (mode == .idle ? 2.2 : 4.0)
        let primaryColor: Color = mode == .completed ? PureMacTheme.emerald : PureMacTheme.logoBlue
        let secondaryColor: Color = mode == .completed ? PureMacTheme.logoAqua : PureMacTheme.logoAqua

        ZStack {
            // 1. Soft 3D ambient volumetric glow aura
            Circle()
                .fill(
                    RadialGradient(
                        colors: [
                            primaryColor.opacity(mode == .cleaning ? 0.30 : (mode == .scanning ? 0.22 : 0.12)),
                            secondaryColor.opacity(mode == .cleaning ? 0.16 : 0.06),
                            .clear
                        ],
                        center: .center,
                        startRadius: size * 0.08,
                        endRadius: size * 0.56
                    )
                )
                .scaleEffect(1.0 + 0.06 * sin(t * (mode == .cleaning ? 4.5 : 2.0)))

            // 2. Real 3D Projected Particle Field (radar orbits in .scanning, helical vortex absorption in .cleaning, celebration sparkles in .completed)
            if mode != .idle {
                Canvas { ctx, canvasSize in
                    let cx = canvasSize.width / 2
                    let cy = canvasSize.height / 2
                    let maxR = Double(min(canvasSize.width, canvasSize.height)) * 0.46
                    let focal = 240.0

                    // Expanding 3D sonar pulse rings in scanning / completed modes
                    if mode == .scanning || mode == .completed {
                        for wave in 0..<2 {
                            let wPhase = (t * (mode == .scanning ? 0.85 : 0.55) + Double(wave) * 0.5).truncatingRemainder(dividingBy: 1.0)
                            let r = maxR * (0.35 + wPhase * 0.72)
                            let alpha = (1.0 - wPhase) * (mode == .completed ? 0.45 : 0.32)
                            var ring = Path()
                            ring.addEllipse(in: CGRect(x: cx - r, y: cy - r * 0.72, width: r * 2, height: r * 1.44))
                            ctx.stroke(
                                ring,
                                with: .color((mode == .completed ? PureMacTheme.emerald : PureMacTheme.logoSky).opacity(alpha)),
                                lineWidth: 1.6
                            )
                        }
                    }

                    // 26 3D depth-projected particles
                    let count = 26
                    for i in 0..<count {
                        let seed = Double(i) * 1.61803398875
                        let baseAngle = seed * 6.28318
                        let tilt = sin(seed * 3.1) * 0.95

                        let radiusNorm: Double
                        let angle: Double
                        let alphaFactor: Double

                        switch mode {
                        case .cleaning:
                            // Helical 3D vortex spiraling rapidly inward toward the purifying center!
                            let life = (t * 0.95 + seed).truncatingRemainder(dividingBy: 1.0)
                            radiusNorm = max(0.08, (1.0 - life) * 1.05)
                            angle = baseAngle + t * (3.6 + (1.0 - radiusNorm) * 4.5)
                            alphaFactor = sin(life * .pi)
                        case .scanning:
                            // Precision 3D orbital scanning cloud sweeping around the sphere
                            radiusNorm = 0.68 + 0.28 * sin(t * 1.8 + seed * 4.0)
                            angle = baseAngle + t * (1.4 + Double(i % 4) * 0.35)
                            alphaFactor = 0.75
                        case .completed:
                            // Joyful outward 3D burst shimmer
                            let life = (t * 0.5 + seed).truncatingRemainder(dividingBy: 1.0)
                            radiusNorm = 0.48 + life * 0.58
                            angle = baseAngle + t * 0.6
                            alphaFactor = (1.0 - life) * 0.9
                        case .idle:
                            radiusNorm = 0.85
                            angle = baseAngle
                            alphaFactor = 0
                        }

                        let r3D = maxR * radiusNorm
                        let x3D = cos(angle) * r3D
                        let y3D = sin(angle) * r3D * cos(tilt)
                        let z3D = sin(angle) * r3D * sin(tilt)

                        let perspective = focal / (focal - z3D)
                        let sx = cx + x3D * perspective
                        let sy = cy + y3D * perspective
                        let depthAlpha = max(0.15, min(1.0, (z3D + maxR) / (2 * maxR))) * alphaFactor
                        let dotRadius = max(1.4, (2.2 + Double(i % 3) * 0.9) * perspective)

                        let dotColor: Color = {
                            if mode == .completed {
                                return i % 2 == 0 ? PureMacTheme.emerald : PureMacTheme.logoAqua
                            }
                            switch i % 3 {
                            case 0: return PureMacTheme.logoBlue
                            case 1: return PureMacTheme.logoSky
                            default: return PureMacTheme.logoAqua
                            }
                        }()

                        let rect = CGRect(x: sx - dotRadius, y: sy - dotRadius, width: dotRadius * 2, height: dotRadius * 2)
                        ctx.fill(Path(ellipseIn: rect), with: .color(dotColor.opacity(depthAlpha)))
                    }
                }
            }

            // 3. Three 3D Tilted Gyroscopic Orbital Rings (true perspective rotation3DEffect!)
            if mode == .scanning || mode == .cleaning {
                // Ring 1 — Primary sapphire-aqua tilted orbital arc
                Circle()
                    .trim(from: 0.05, to: mode == .cleaning ? 0.82 : 0.62)
                    .stroke(
                        AngularGradient(
                            colors: [PureMacTheme.logoBlue.opacity(0.05), PureMacTheme.logoBlue, PureMacTheme.logoSky, PureMacTheme.logoAqua],
                            center: .center
                        ),
                        style: StrokeStyle(lineWidth: size * 0.055, lineCap: .round)
                    )
                    .frame(width: size * 0.88, height: size * 0.88)
                    .rotationEffect(.radians(phase * 1.4))
                    .rotation3DEffect(.degrees(58), axis: (x: 1, y: 0.35, z: 0.1), perspective: 0.55)

                // Ring 2 — Counter-tilted cyan glass ring
                Circle()
                    .trim(from: 0.12, to: 0.72)
                    .stroke(
                        AngularGradient(
                            colors: [PureMacTheme.logoAqua.opacity(0.05), PureMacTheme.logoAqua, PureMacTheme.logoSky],
                            center: .center
                        ),
                        style: StrokeStyle(lineWidth: size * 0.042, lineCap: .round)
                    )
                    .frame(width: size * 0.84, height: size * 0.84)
                    .rotationEffect(.radians(-phase * 1.85))
                    .rotation3DEffect(.degrees(62), axis: (x: -0.4, y: 1, z: 0.2), perspective: 0.55)

                // Ring 3 — High-speed inner energy ribbon
                Circle()
                    .trim(from: 0.0, to: 0.45)
                    .stroke(
                        LinearGradient(
                            colors: [Color.white.opacity(0.85), PureMacTheme.logoSky, PureMacTheme.logoBlue.opacity(0.1)],
                            startPoint: .leading,
                            endPoint: .trailing
                        ),
                        style: StrokeStyle(lineWidth: size * 0.026, lineCap: .round)
                    )
                    .frame(width: size * 0.76, height: size * 0.76)
                    .rotationEffect(.radians(phase * 2.6))
                    .rotation3DEffect(.degrees(44), axis: (x: 0.6, y: -0.7, z: 0.25), perspective: 0.55)
            } else {
                // Idle / Completed: crisp precision progress gauge with subtle 3D depth rim
                Circle()
                    .stroke(Color.primary.opacity(0.075), lineWidth: size * 0.078)
                    .frame(width: size * 0.82, height: size * 0.82)

                Circle()
                    .trim(from: 0, to: mode == .completed ? 1.0 : progress)
                    .stroke(
                        mode == .completed
                            ? LinearGradient(colors: [PureMacTheme.emerald, PureMacTheme.logoAqua], startPoint: .topLeading, endPoint: .bottomTrailing)
                            : PureMacTheme.primaryGradient,
                        style: StrokeStyle(lineWidth: size * 0.078, lineCap: .round)
                    )
                    .frame(width: size * 0.82, height: size * 0.82)
                    .rotationEffect(.degrees(-90))
                    .shadow(color: primaryColor.opacity(0.28), radius: 8, y: 3)
                    .animation(PureMacMotion.smooth, value: progress)
            }

            // 4. Floating 3D Center Frosted Glass Core Disc
            ZStack {
                Circle()
                    .fill(
                        LinearGradient(
                            colors: colorScheme == .dark
                                ? [Color(red: 0.14, green: 0.18, blue: 0.25), Color(red: 0.09, green: 0.12, blue: 0.17)]
                                : [Color.white, Color(red: 0.94, green: 0.965, blue: 0.995)],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        )
                    )
                    .overlay(
                        Circle()
                            .strokeBorder(
                                LinearGradient(
                                    colors: [Color.white.opacity(colorScheme == .dark ? 0.26 : 0.95), primaryColor.opacity(0.18)],
                                    startPoint: .topLeading,
                                    endPoint: .bottomTrailing
                                ),
                                lineWidth: 1.2
                            )
                    )
                    .shadow(color: primaryColor.opacity(colorScheme == .dark ? 0.30 : 0.14), radius: 14, y: 6)

                VStack(spacing: 3) {
                    if mode == .completed {
                        SolarIconView(.checkCircle, size: size * 0.24, color: PureMacTheme.emerald)
                            .transition(.scale.combined(with: .opacity))
                    } else if mode == .cleaning {
                        SolarIconView(.boltCircle, size: size * 0.20, color: PureMacTheme.logoBlue)
                            .scaleEffect(1.0 + 0.09 * sin(t * 7.5))
                    }
                    Text(title)
                        .font(.system(size: mode == .cleaning ? size * 0.14 : size * 0.19, weight: .bold, design: .rounded))
                        .monospacedDigit()
                        .foregroundStyle(.primary)
                        .contentTransition(.numericText())
                        .lineLimit(1)
                    if !subtitle.isEmpty {
                        Text(subtitle)
                            .font(.system(size: max(9.5, size * 0.078), weight: .medium))
                            .foregroundStyle(.secondary)
                            .lineLimit(1)
                    }
                }
                .padding(.horizontal, 10)
            }
            .frame(width: size * 0.60, height: size * 0.60)
            .offset(y: floatY)
            .rotation3DEffect(
                .degrees(mode == .idle ? 0 : sin(t * 2.2) * 8.0),
                axis: (x: 0.4, y: 1.0, z: 0),
                perspective: 0.6
            )
        }
    }
}
