import SwiftUI

public enum Cleaning3DMode: Equatable, Sendable {
    case idle
    case scanning
    case ready
    case cleaning
    case completed
}

/// Crisp pure-white 60fps SwiftUI arc spinner for gradient buttons (avoids macOS dark NSProgressIndicator).
public struct WhiteSpinnerView: View {
    public let size: CGFloat
    public init(size: CGFloat = 15) {
        self.size = size
    }

    public var body: some View {
        TimelineView(.animation(minimumInterval: 1.0 / 60.0)) { context in
            let angle = (context.date.timeIntervalSinceReferenceDate * 320.0).truncatingRemainder(dividingBy: 360.0)
            Circle()
                .trim(from: 0.08, to: 0.78)
                .stroke(Color.white, style: StrokeStyle(lineWidth: 2, lineCap: .round))
                .rotationEffect(.degrees(angle))
                .frame(width: size, height: size)
        }
    }
}

/// Apple Liquid Glass / VisionOS-inspired 3D Volumetric Sphere & Gyroscopic Orbital Stage.
/// Zero flat clip-art gloss ovals, zero flat pancake shadows, zero overflowing text.
public struct Cleaning3DAnimationView: View {
    public let mode: Cleaning3DMode
    public let progress: Double
    public let size: CGFloat
    public let centerValue: String?
    public let centerCaption: String?
    public let centerIcon: SolarIconName?

    @Environment(\.colorScheme) private var colorScheme

    public init(
        mode: Cleaning3DMode,
        progress: Double = 0.0,
        size: CGFloat = 200,
        centerValue: String? = nil,
        centerCaption: String? = nil,
        centerIcon: SolarIconName? = nil
    ) {
        self.mode = mode
        self.progress = min(1, max(0, progress))
        self.size = size
        self.centerValue = centerValue
        self.centerCaption = centerCaption
        self.centerIcon = centerIcon
    }

    public var body: some View {
        let fpsInterval: TimeInterval = (mode == .idle || mode == .ready) ? (1.0 / 45.0) : (1.0 / 120.0)
        TimelineView(.animation(minimumInterval: fpsInterval)) { timeline in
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
        case .ready: 0.72
        case .scanning: 1.65
        case .cleaning: 3.15
        case .completed: 0.52
        }
        let phase = t * speed
        let breath = 1.0 + 0.028 * sin(t * (mode == .cleaning ? 4.8 : 1.9))
        let floatY = CGFloat(sin(t * (mode == .cleaning ? 3.2 : 1.5))) * (mode == .idle ? 2.5 : 4.0)
        let isSuccess = mode == .completed
        let orbSize = size * 0.56

        ZStack {
            // 1. Soft atmospheric bloom behind the crystal sphere (melts smoothly into canvas)
            Circle()
                .fill(
                    RadialGradient(
                        colors: [
                            (isSuccess ? PureMacTheme.emerald : PureMacTheme.logoSky).opacity(
                                mode == .cleaning ? 0.34 : (mode == .scanning ? 0.26 : 0.17)
                            ),
                            (isSuccess ? PureMacTheme.logoAqua : PureMacTheme.logoBlue).opacity(
                                mode == .cleaning ? 0.18 : 0.08
                            ),
                            .clear
                        ],
                        center: .center,
                        startRadius: orbSize * 0.22,
                        endRadius: size * 0.52
                    )
                )
                .scaleEffect(breath)
                .blur(radius: 10)

            // 2. 3D Depth-Projected Orbital & Vortex Particle Field + Scanning Waves
            Canvas { ctx, canvasSize in
                let cx = canvasSize.width / 2
                let cy = canvasSize.height / 2
                let maxR = Double(min(canvasSize.width, canvasSize.height)) * 0.45
                let focal = 280.0

                // Subtle expanding 3D tilted radar ripples during scanning / completed
                if mode == .scanning || mode == .completed {
                    for wave in 0..<2 {
                        let wPhase = (t * (mode == .scanning ? 0.68 : 0.46) + Double(wave) * 0.5).truncatingRemainder(dividingBy: 1.0)
                        let r = maxR * (0.48 + wPhase * 0.54)
                        let alpha = (1.0 - wPhase) * (mode == .completed ? 0.40 : 0.26)
                        let c = isSuccess ? PureMacTheme.emerald : PureMacTheme.logoSky
                        var ring = Path()
                        ring.addEllipse(in: CGRect(x: cx - r, y: cy - r * 0.56, width: r * 2, height: r * 1.12))
                        ctx.stroke(ring, with: .color(c.opacity(alpha)), lineWidth: 1.4)
                    }
                }

                // True 3D perspective particles
                let count: Int = switch mode {
                case .idle: 10
                case .ready: 16
                case .scanning: 26
                case .cleaning: 34
                case .completed: 20
                }

                for i in 0..<count {
                    let seed = Double(i) * 1.61803398875
                    let baseAngle = seed * 6.28318
                    let tilt = sin(seed * 3.1) * 0.82

                    let radiusNorm: Double
                    let angle: Double
                    let alphaFactor: Double

                    switch mode {
                    case .idle:
                        radiusNorm = 0.78 + 0.12 * sin(t * 0.8 + seed * 2.5)
                        angle = baseAngle + t * 0.34
                        alphaFactor = 0.42
                    case .ready:
                        radiusNorm = 0.72 + 0.16 * sin(t * 1.2 + seed * 3.1)
                        angle = baseAngle + t * 0.65
                        alphaFactor = 0.65
                    case .scanning:
                        radiusNorm = 0.64 + 0.26 * sin(t * 1.8 + seed * 3.5)
                        angle = baseAngle + t * (1.45 + Double(i % 3) * 0.35)
                        alphaFactor = 0.82
                    case .cleaning:
                        // Helical 3D vortex spiraling inward into the purifying glass core
                        let life = (t * 0.96 + seed).truncatingRemainder(dividingBy: 1.0)
                        radiusNorm = max(0.10, (1.0 - life) * 1.06)
                        angle = baseAngle + t * (4.0 + (1.0 - radiusNorm) * 5.2)
                        alphaFactor = sin(life * .pi)
                    case .completed:
                        let life = (t * 0.50 + seed).truncatingRemainder(dividingBy: 1.0)
                        radiusNorm = 0.50 + life * 0.54
                        angle = baseAngle + t * 0.50
                        alphaFactor = (1.0 - life) * 0.85
                    }

                    let r3D = maxR * radiusNorm
                    let x3D = cos(angle) * r3D
                    let y3D = sin(angle) * r3D * cos(tilt)
                    let z3D = sin(angle) * r3D * sin(tilt)

                    let perspective = focal / (focal - z3D)
                    let sx = cx + x3D * perspective
                    let sy = cy + y3D * perspective
                    let depthAlpha = max(0.15, min(1.0, (z3D + maxR) / (2 * maxR))) * alphaFactor
                    let dotR = max(1.3, (1.8 + Double(i % 3) * 0.75) * perspective)

                    let dotColor: Color = {
                        if isSuccess { return i % 2 == 0 ? PureMacTheme.emerald : PureMacTheme.logoAqua }
                        switch i % 3 {
                        case 0: return PureMacTheme.logoBlue
                        case 1: return PureMacTheme.logoSky
                        default: return PureMacTheme.logoAqua
                        }
                    }()

                    let rect = CGRect(x: sx - dotR, y: sy - dotR, width: dotR * 2, height: dotR * 2)
                    ctx.fill(Path(ellipseIn: rect), with: .color(dotColor.opacity(depthAlpha)))
                }
            }

            // 3. Back-tilted thin luminous 3D glass orbital ring (behind the orb)
            Circle()
                .trim(from: 0.08, to: mode == .cleaning ? 0.84 : 0.62)
                .stroke(
                    LinearGradient(
                        colors: [
                            (isSuccess ? PureMacTheme.emerald : PureMacTheme.logoBlue).opacity(0.08),
                            (isSuccess ? PureMacTheme.logoAqua : PureMacTheme.logoSky).opacity(0.82),
                            Color.white.opacity(0.75)
                        ],
                        startPoint: .leading,
                        endPoint: .trailing
                    ),
                    style: StrokeStyle(lineWidth: mode == .cleaning ? 3.2 : 2.2, lineCap: .round)
                )
                .frame(width: size * 0.82, height: size * 0.82)
                .rotationEffect(.radians(-phase * 1.15))
                .rotation3DEffect(.degrees(68), axis: (x: -0.35, y: 1.0, z: 0.14), perspective: 0.55)
                .opacity(mode == .idle ? 0.50 : 0.88)
                .offset(y: floatY * 0.45)

            // 4. Apple Intelligence / VisionOS Liquid Crystal Volumetric Orb
            ZStack {
                // Translucent pearl-glass outer vessel base
                Circle()
                    .fill(
                        RadialGradient(
                            colors: isSuccess
                                ? [
                                    Color(red: 0.78, green: 0.99, blue: 0.94),
                                    PureMacTheme.logoAqua.opacity(0.88),
                                    PureMacTheme.emerald
                                ]
                                : [
                                    Color(red: 0.84, green: 0.96, blue: 1.0),
                                    PureMacTheme.logoSky.opacity(0.88),
                                    PureMacTheme.logoBlue
                                ],
                            center: UnitPoint(x: 0.36, y: 0.30),
                            startRadius: orbSize * 0.06,
                            endRadius: orbSize * 0.68
                        )
                    )

                // Organic flowing internal volumetric aurora lobes (3 orbiting soft blobs clipped inside sphere)
                ZStack {
                    Circle()
                        .fill(isSuccess ? PureMacTheme.emerald : PureMacTheme.logoBlue)
                        .frame(width: orbSize * 0.72, height: orbSize * 0.72)
                        .offset(
                            x: CGFloat(cos(phase * 1.1)) * orbSize * 0.18,
                            y: CGFloat(sin(phase * 1.1)) * orbSize * 0.18
                        )
                        .blur(radius: orbSize * 0.18)

                    Circle()
                        .fill(PureMacTheme.logoAqua)
                        .frame(width: orbSize * 0.66, height: orbSize * 0.66)
                        .offset(
                            x: CGFloat(cos(phase * 1.45 + 2.1)) * orbSize * 0.20,
                            y: CGFloat(sin(phase * 1.45 + 2.1)) * orbSize * 0.16
                        )
                        .blur(radius: orbSize * 0.18)

                    Circle()
                        .fill(Color.white.opacity(0.45))
                        .frame(width: orbSize * 0.52, height: orbSize * 0.52)
                        .offset(
                            x: CGFloat(cos(-phase * 0.9 + 4.0)) * orbSize * 0.16,
                            y: CGFloat(sin(-phase * 0.9 + 4.0)) * orbSize * 0.16 - orbSize * 0.08
                        )
                        .blur(radius: orbSize * 0.16)
                }
                .clipShape(Circle())

                // Subtle satin inner glass edge light (modern Apple glass — NO harsh white oval sticker!)
                Circle()
                    .strokeBorder(
                        LinearGradient(
                            colors: [
                                Color.white.opacity(0.75),
                                Color.white.opacity(0.18),
                                PureMacTheme.logoAqua.opacity(0.48),
                                Color.white.opacity(0.12)
                            ],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        ),
                        lineWidth: 1.8
                    )

                // Soft frosted inner halo ring
                Circle()
                    .strokeBorder(Color.white.opacity(0.22), lineWidth: 1)
                    .padding(6)

                // Crisp center content — strictly scaled & single-line so it NEVER wraps or clips!
                centerContent(orbSize: orbSize, time: t)
            }
            .frame(width: orbSize, height: orbSize)
            .shadow(
                color: (isSuccess ? PureMacTheme.emerald : PureMacTheme.logoBlue).opacity(colorScheme == .dark ? 0.45 : 0.28),
                radius: 22,
                y: 12
            )
            .offset(y: floatY)
            .scaleEffect(breath)
            .rotation3DEffect(
                .degrees(mode == .idle ? sin(t * 1.0) * 3.0 : sin(t * 2.2) * 7.5),
                axis: (x: 0.4, y: 1.0, z: 0.1),
                perspective: 0.65
            )

            // 5. Signature Front 3D Orbital Sweep Ring (matches PureMac App Icon DNA)
            Circle()
                .trim(from: 0.05, to: mode == .cleaning ? 0.78 : 0.54)
                .stroke(
                    LinearGradient(
                        colors: [
                            Color.white.opacity(0.92),
                            isSuccess ? PureMacTheme.emerald : PureMacTheme.logoAqua,
                            (isSuccess ? PureMacTheme.emerald : PureMacTheme.logoBlue).opacity(0.12)
                        ],
                        startPoint: .leading,
                        endPoint: .trailing
                    ),
                    style: StrokeStyle(lineWidth: mode == .cleaning ? 3.8 : 2.6, lineCap: .round)
                )
                .frame(width: size * 0.86, height: size * 0.86)
                .rotationEffect(.radians(phase * 1.4))
                .rotation3DEffect(.degrees(65), axis: (x: 1.0, y: 0.30, z: 0.06), perspective: 0.55)
                .opacity(mode == .idle ? 0.62 : 0.94)
                .offset(y: floatY * 0.55)
        }
    }

    @ViewBuilder
    private func centerContent(orbSize: CGFloat, time t: Double) -> some View {
        Group {
            if mode == .completed {
                SolarIconView(.checkCircle, size: orbSize * 0.40, color: .white)
            } else if mode == .cleaning {
                SolarIconView(.boltCircle, size: orbSize * 0.40, color: .white)
                    .scaleEffect(1.0 + 0.09 * sin(t * 7.5))
            } else if mode == .scanning {
                SolarIconView(.starsMinimalistic, size: orbSize * 0.38, color: .white)
                    .scaleEffect(1.0 + 0.07 * sin(t * 4.4))
            } else if let centerValue {
                VStack(spacing: 1) {
                    Text(centerValue)
                        .font(.system(size: orbSize * 0.25, weight: .bold, design: .rounded))
                        .foregroundStyle(.white)
                        .lineLimit(1)
                        .minimumScaleFactor(0.55)
                        .monospacedDigit()
                        .contentTransition(.numericText())
                    if let centerCaption {
                        Text(centerCaption)
                            .font(.system(size: max(9.5, orbSize * 0.095), weight: .semibold))
                            .foregroundStyle(Color.white.opacity(0.88))
                            .lineLimit(1)
                            .minimumScaleFactor(0.75)
                    }
                }
                .padding(.horizontal, orbSize * 0.16)
            } else {
                SolarIconView(centerIcon ?? (mode == .ready ? .rocket : .starsMinimalistic), size: orbSize * 0.38, color: .white)
            }
        }
        .shadow(color: Color(red: 0.0, green: 0.15, blue: 0.42).opacity(0.28), radius: 6, y: 2)
    }
}
