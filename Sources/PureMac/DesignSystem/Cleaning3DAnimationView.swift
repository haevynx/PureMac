import SwiftUI

public enum Cleaning3DMode: Equatable, Sendable {
    case idle
    case scanning
    case cleaning
    case completed
}

/// Crisp pure-white 120Hz SwiftUI spinner for gradient buttons (avoids macOS dark NSProgressIndicator).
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

/// Sculptural Apple Liquid Glass 3D Sphere & Gyroscopic Vortex Stage (CleanMyMac X / Mole Desktop style).
/// Never displays long/truncated text inside the sphere — renders iconic 3D glass depth, orbital rings,
/// helical vortex particle absorption, and crisp minimal center iconography/percentage.
public struct Cleaning3DAnimationView: View {
    public let mode: Cleaning3DMode
    public let progress: Double
    public let size: CGFloat
    public let centerValue: String?
    public let centerCaption: String?

    @Environment(\.colorScheme) private var colorScheme

    public init(
        mode: Cleaning3DMode,
        progress: Double = 0.0,
        size: CGFloat = 200,
        centerValue: String? = nil,
        centerCaption: String? = nil
    ) {
        self.mode = mode
        self.progress = min(1, max(0, progress))
        self.size = size
        self.centerValue = centerValue
        self.centerCaption = centerCaption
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
        case .idle: 0.42
        case .scanning: 1.55
        case .cleaning: 2.95
        case .completed: 0.55
        }
        let phase = t * speed
        let floatY = CGFloat(sin(t * (mode == .cleaning ? 3.4 : 1.7))) * (mode == .idle ? 3.0 : 4.5)
        let isSuccess = mode == .completed
        let orbSize = size * 0.58

        ZStack {
            // 1. Grounded soft ambient floor shadow beneath the floating 3D sphere
            Ellipse()
                .fill(
                    RadialGradient(
                        colors: [
                            (isSuccess ? PureMacTheme.emerald : PureMacTheme.logoBlue).opacity(colorScheme == .dark ? 0.34 : 0.22),
                            .clear
                        ],
                        center: .center,
                        startRadius: 2,
                        endRadius: size * 0.36
                    )
                )
                .frame(width: size * 0.66, height: size * 0.16)
                .offset(y: size * 0.40)
                .scaleEffect(1.0 - Double(floatY) * 0.015)

            // 2. Volumetric ambient light halo behind the sphere
            Circle()
                .fill(
                    RadialGradient(
                        colors: [
                            (isSuccess ? PureMacTheme.emerald : PureMacTheme.logoSky).opacity(mode == .cleaning ? 0.32 : (mode == .scanning ? 0.24 : 0.14)),
                            PureMacTheme.logoAqua.opacity(mode == .cleaning ? 0.18 : 0.06),
                            .clear
                        ],
                        center: .center,
                        startRadius: orbSize * 0.25,
                        endRadius: size * 0.52
                    )
                )
                .scaleEffect(1.0 + 0.05 * sin(t * (mode == .cleaning ? 4.2 : 1.9)))

            // 3. Back 3D orbital glass rings & radar/vortex particle canvas
            Canvas { ctx, canvasSize in
                let cx = canvasSize.width / 2
                let cy = canvasSize.height / 2
                let maxR = Double(min(canvasSize.width, canvasSize.height)) * 0.46
                let focal = 260.0

                // Expanding sonar wave pulses during scanning or completed celebration
                if mode == .scanning || mode == .completed {
                    for wave in 0..<2 {
                        let wPhase = (t * (mode == .scanning ? 0.72 : 0.48) + Double(wave) * 0.5).truncatingRemainder(dividingBy: 1.0)
                        let r = maxR * (0.48 + wPhase * 0.56)
                        let alpha = (1.0 - wPhase) * (mode == .completed ? 0.42 : 0.28)
                        let waveColor = isSuccess ? PureMacTheme.emerald : PureMacTheme.logoSky
                        var ring = Path()
                        ring.addEllipse(in: CGRect(x: cx - r, y: cy - r * 0.62, width: r * 2, height: r * 1.24))
                        ctx.stroke(ring, with: .color(waveColor.opacity(alpha)), lineWidth: 1.5)
                    }
                }

                // 3D depth-sorted orbital/vortex particles
                let count = mode == .idle ? 8 : 28
                for i in 0..<count {
                    let seed = Double(i) * 1.61803398875
                    let baseAngle = seed * 6.28318
                    let tilt = sin(seed * 2.9) * 0.85

                    let radiusNorm: Double
                    let angle: Double
                    let alphaFactor: Double

                    switch mode {
                    case .idle:
                        radiusNorm = 0.76 + 0.12 * sin(t * 0.9 + seed * 3.0)
                        angle = baseAngle + t * 0.35
                        alphaFactor = 0.38
                    case .scanning:
                        radiusNorm = 0.66 + 0.26 * sin(t * 1.7 + seed * 3.7)
                        angle = baseAngle + t * (1.45 + Double(i % 4) * 0.3)
                        alphaFactor = 0.82
                    case .cleaning:
                        // Dramatic 3D helical vortex spiraling inward into the purifying glass core
                        let life = (t * 0.92 + seed).truncatingRemainder(dividingBy: 1.0)
                        radiusNorm = max(0.10, (1.0 - life) * 1.06)
                        angle = baseAngle + t * (3.8 + (1.0 - radiusNorm) * 4.8)
                        alphaFactor = sin(life * .pi)
                    case .completed:
                        let life = (t * 0.52 + seed).truncatingRemainder(dividingBy: 1.0)
                        radiusNorm = 0.52 + life * 0.52
                        angle = baseAngle + t * 0.55
                        alphaFactor = (1.0 - life) * 0.88
                    }

                    let r3D = maxR * radiusNorm
                    let x3D = cos(angle) * r3D
                    let y3D = sin(angle) * r3D * cos(tilt)
                    let z3D = sin(angle) * r3D * sin(tilt)

                    let perspective = focal / (focal - z3D)
                    let sx = cx + x3D * perspective
                    let sy = cy + y3D * perspective
                    let depthAlpha = max(0.14, min(1.0, (z3D + maxR) / (2 * maxR))) * alphaFactor
                    let dotR = max(1.4, (2.0 + Double(i % 3) * 0.85) * perspective)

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

            // 4. Sculptural 3D Liquid Glass Orb (Apple Siri / CleanMyMac X inspired)
            ZStack {
                // Deep luminous 3D shaded sphere base
                Circle()
                    .fill(
                        RadialGradient(
                            colors: isSuccess
                                ? [PureMacTheme.logoAqua, PureMacTheme.emerald, Color(red: 0.04, green: 0.52, blue: 0.44)]
                                : [PureMacTheme.logoAqua, PureMacTheme.logoSky, PureMacTheme.logoBlue, Color(red: 0.02, green: 0.28, blue: 0.84)],
                            center: UnitPoint(x: 0.32, y: 0.26),
                            startRadius: orbSize * 0.04,
                            endRadius: orbSize * 0.72
                        )
                    )
                    .shadow(color: (isSuccess ? PureMacTheme.emerald : PureMacTheme.logoBlue).opacity(0.36), radius: 18, y: 8)

                // Soft internal swirling aurora highlight
                Circle()
                    .fill(
                        AngularGradient(
                            colors: [
                                Color.white.opacity(0.32),
                                PureMacTheme.logoAqua.opacity(0.28),
                                Color.clear,
                                Color.white.opacity(0.22),
                                Color.white.opacity(0.32)
                            ],
                            center: .center
                        )
                    )
                    .rotationEffect(.radians(phase * (mode == .cleaning ? 2.4 : 0.9)))
                    .blur(radius: 6)
                    .clipShape(Circle())

                // Upper-left crisp Fresnel glass specular dome highlight
                Ellipse()
                    .fill(
                        LinearGradient(
                            colors: [Color.white.opacity(0.62), Color.white.opacity(0.05)],
                            startPoint: .top,
                            endPoint: .bottom
                        )
                    )
                    .frame(width: orbSize * 0.66, height: orbSize * 0.38)
                    .offset(x: -orbSize * 0.06, y: -orbSize * 0.24)
                    .rotationEffect(.degrees(-14))

                // Lower-right subtle aqua subsurface bounce rim
                Circle()
                    .strokeBorder(
                        LinearGradient(
                            colors: [Color.white.opacity(0.55), Color.white.opacity(0.08), PureMacTheme.logoAqua.opacity(0.55)],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        ),
                        lineWidth: 1.5
                    )

                // Crisp white center glyph / short percentage (NEVER long text!)
                VStack(spacing: 2) {
                    if mode == .completed {
                        SolarIconView(.checkCircle, size: orbSize * 0.44, color: .white)
                    } else if mode == .scanning {
                        SolarIconView(.starsMinimalistic, size: orbSize * 0.42, color: .white)
                            .scaleEffect(1.0 + 0.08 * sin(t * 4.5))
                    } else if mode == .cleaning {
                        SolarIconView(.boltCircle, size: orbSize * 0.44, color: .white)
                            .scaleEffect(1.0 + 0.11 * sin(t * 7.5))
                    } else if let centerValue {
                        Text(centerValue)
                            .font(.system(size: orbSize * 0.30, weight: .bold, design: .rounded))
                            .foregroundStyle(.white)
                            .monospacedDigit()
                            .contentTransition(.numericText())
                        if let centerCaption {
                            Text(centerCaption)
                                .font(.system(size: max(10, orbSize * 0.105), weight: .semibold))
                                .foregroundStyle(Color.white.opacity(0.84))
                        }
                    } else {
                        SolarIconView(.starsMinimalistic, size: orbSize * 0.42, color: .white)
                    }
                }
                .shadow(color: Color.black.opacity(0.18), radius: 4, y: 1)
            }
            .frame(width: orbSize, height: orbSize)
            .offset(y: floatY)
            .rotation3DEffect(
                .degrees(mode == .idle ? sin(t * 1.1) * 3.5 : sin(t * 2.4) * 9.0),
                axis: (x: 0.45, y: 1.0, z: 0.1),
                perspective: 0.6
            )

            // 5. Sleek 3D Tilted Glass Orbital Rings hugging the sphere
            let ringOpacity = mode == .idle ? 0.55 : 0.92
            Circle()
                .trim(from: 0.06, to: mode == .cleaning ? 0.80 : 0.58)
                .stroke(
                    LinearGradient(
                        colors: [Color.white.opacity(0.9), PureMacTheme.logoAqua, PureMacTheme.logoBlue.opacity(0.15)],
                        startPoint: .leading,
                        endPoint: .trailing
                    ),
                    style: StrokeStyle(lineWidth: mode == .cleaning ? 4.0 : 2.8, lineCap: .round)
                )
                .frame(width: size * 0.84, height: size * 0.84)
                .rotationEffect(.radians(phase * 1.35))
                .rotation3DEffect(.degrees(66), axis: (x: 1, y: 0.32, z: 0.08), perspective: 0.55)
                .opacity(ringOpacity)
                .offset(y: floatY * 0.5)

            if mode == .scanning || mode == .cleaning {
                Circle()
                    .trim(from: 0.12, to: 0.68)
                    .stroke(
                        LinearGradient(
                            colors: [PureMacTheme.logoAqua.opacity(0.1), PureMacTheme.logoSky, Color.white.opacity(0.85)],
                            startPoint: .leading,
                            endPoint: .trailing
                        ),
                        style: StrokeStyle(lineWidth: 2.6, lineCap: .round)
                    )
                    .frame(width: size * 0.80, height: size * 0.80)
                    .rotationEffect(.radians(-phase * 1.9))
                    .rotation3DEffect(.degrees(68), axis: (x: -0.35, y: 1, z: 0.15), perspective: 0.55)
                    .offset(y: floatY * 0.5)
            }
        }
    }
}
