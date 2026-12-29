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

/// True 3D Volumetric Liquid Crystal Sphere with front/back Z-occluded orbital light rings & particles.
/// Inspired by Apple Intelligence / VisionOS / Siri 3D Glass Orb — perfectly spherical silhouette,
/// internal flowing silk aurora waves, realistic glass caustics, and zero cartoon icons cluttering the core.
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
        size: CGFloat = 212,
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
        let fpsInterval: TimeInterval = (mode == .idle || mode == .ready) ? (1.0 / 60.0) : (1.0 / 120.0)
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
        case .idle: 0.55
        case .ready: 0.85
        case .scanning: 1.75
        case .cleaning: 3.25
        case .completed: 0.55
        }
        let phase = t * speed
        let breath = 1.0 + 0.022 * sin(t * (mode == .cleaning ? 4.6 : 1.7))
        let floatY = CGFloat(sin(t * (mode == .cleaning ? 3.1 : 1.45))) * (mode == .idle ? 2.5 : 4.0)
        let isSuccess = mode == .completed
        let orbSize = size * 0.64

        ZStack {
            // 1. Soft atmospheric ambient bloom melting smoothly into the background canvas
            Circle()
                .fill(
                    RadialGradient(
                        colors: [
                            (isSuccess ? PureMacTheme.emerald : PureMacTheme.logoSky).opacity(
                                mode == .cleaning ? 0.34 : (mode == .scanning ? 0.25 : 0.16)
                            ),
                            (isSuccess ? PureMacTheme.logoAqua : PureMacTheme.logoBlue).opacity(
                                mode == .cleaning ? 0.16 : 0.07
                            ),
                            .clear
                        ],
                        center: .center,
                        startRadius: orbSize * 0.28,
                        endRadius: size * 0.54
                    )
                )
                .scaleEffect(breath)
                .blur(radius: 14)

            // 2. BACK Hemisphere (z < 0): Orbital light ring + particles passing BEHIND the 3D sphere
            orbitalFieldCanvas(time: t, phase: phase, isSuccess: isSuccess, drawFront: false)
                .offset(y: floatY * 0.45)

            // 3. PERFECT 3D VOLUMETRIC LIQUID GLASS SPHERE (always round — never squished into a flat coin!)
            ZStack {
                // 3a. Physical 3D sphere shading (lit upper-left hemisphere -> rich midtone -> deep lower-right shadow)
                Circle()
                    .fill(
                        RadialGradient(
                            stops: isSuccess
                                ? [
                                    .init(color: Color(red: 0.72, green: 0.99, blue: 0.93), location: 0.0),
                                    .init(color: PureMacTheme.logoAqua, location: 0.34),
                                    .init(color: PureMacTheme.emerald, location: 0.70),
                                    .init(color: Color(red: 0.02, green: 0.36, blue: 0.38), location: 1.0)
                                ]
                                : [
                                    .init(color: Color(red: 0.78, green: 0.96, blue: 1.0), location: 0.0),
                                    .init(color: PureMacTheme.logoAqua, location: 0.28),
                                    .init(color: PureMacTheme.logoSky, location: 0.54),
                                    .init(color: PureMacTheme.logoBlue, location: 0.80),
                                    .init(color: Color(red: 0.01, green: 0.20, blue: 0.66), location: 1.0)
                                ],
                            center: UnitPoint(x: 0.30, y: 0.24),
                            startRadius: orbSize * 0.03,
                            endRadius: orbSize * 0.76
                        )
                    )

                // 3b. Internal 3D Volumetric Silk Aurora Waves & Spherical Latitude Caustics (clipped to sphere)
                Canvas { ctx, cSize in
                    let r = min(cSize.width, cSize.height) * 0.5
                    let cx = cSize.width * 0.5
                    let cy = cSize.height * 0.5

                    // Flowing internal volumetric aurora clouds orbiting in 3D spherical coordinates
                    let cloudCount = 3
                    for i in 0..<cloudCount {
                        let a = phase * (0.95 + Double(i) * 0.35) + Double(i) * 2.094
                        let lat = sin(phase * 0.7 + Double(i) * 1.7) * 0.45
                        let px = cx + CGFloat(cos(a) * cos(lat)) * r * 0.46
                        let py = cy + CGFloat(sin(lat)) * r * 0.46
                        let cr = r * (0.64 - CGFloat(i) * 0.07)

                        let cloudColor: Color = {
                            if isSuccess {
                                return i == 0 ? PureMacTheme.logoAqua : (i == 1 ? PureMacTheme.emerald : .white)
                            }
                            switch i {
                            case 0: return PureMacTheme.logoAqua
                            case 1: return Color(red: 0.04, green: 0.48, blue: 1.0)
                            default: return Color(red: 0.68, green: 0.96, blue: 1.0)
                            }
                        }()

                        let grad = Gradient(colors: [cloudColor.opacity(i == 2 ? 0.42 : 0.56), cloudColor.opacity(0.0)])
                        ctx.fill(
                            Path(ellipseIn: CGRect(x: px - cr, y: py - cr, width: cr * 2, height: cr * 2)),
                            with: .radialGradient(grad, center: CGPoint(x: px, y: py), startRadius: 2, endRadius: cr)
                        )
                    }

                    // Smooth curved 3D silk light ribbons flowing across the curved inner sphere
                    let ribbonCount = mode == .cleaning ? 4 : 3
                    for k in 0..<ribbonCount {
                        let kOffset = Double(k) * 1.45
                        var path = Path()
                        let steps = 40
                        let yBand = -0.34 + Double(k) * (0.68 / Double(max(1, ribbonCount - 1)))
                        for s in 0...steps {
                            let u = Double(s) / Double(steps) // 0...1 across sphere width
                            let xNorm = -1.0 + 2.0 * u
                            let wave = sin(xNorm * 2.6 + phase * (mode == .cleaning ? 2.8 : 1.25) + kOffset) * (mode == .cleaning ? 0.24 : 0.14)
                            let yNorm = yBand + wave * sqrt(max(0.05, 1.0 - xNorm * xNorm * 0.72))
                            let pt = CGPoint(x: cx + CGFloat(xNorm) * r * 0.96, y: cy + CGFloat(yNorm) * r * 0.88)
                            if s == 0 { path.move(to: pt) } else { path.addLine(to: pt) }
                        }
                        let ribbonOpacity = mode == .cleaning ? 0.52 : (mode == .scanning ? 0.44 : 0.30)
                        ctx.stroke(
                            path,
                            with: .linearGradient(
                                Gradient(colors: [
                                    Color.white.opacity(0.0),
                                    (k % 2 == 0 ? Color.white : PureMacTheme.logoAqua).opacity(ribbonOpacity),
                                    Color.white.opacity(0.0)
                                ]),
                                startPoint: CGPoint(x: 0, y: cy),
                                endPoint: CGPoint(x: cSize.width, y: cy)
                            ),
                            style: StrokeStyle(lineWidth: mode == .cleaning ? 2.6 : 1.8, lineCap: .round)
                        )
                    }

                    // Scanning state: smooth luminous 3D equatorial scan wave sweeping vertically across sphere curvature
                    if mode == .scanning {
                        let scanY = sin(t * 2.3) * 0.72
                        let halfChord = sqrt(max(0.0, 1.0 - scanY * scanY))
                        let yPx = cy + CGFloat(scanY) * r
                        let rx = CGFloat(halfChord) * r
                        let ry = rx * 0.24
                        var band = Path()
                        for s in 0...32 {
                            let ang = Double(s) / 32.0 * .pi
                            let bx = cx - cos(ang) * rx
                            let by = yPx + sin(ang) * ry
                            if s == 0 { band.move(to: CGPoint(x: bx, y: by)) } else { band.addLine(to: CGPoint(x: bx, y: by)) }
                        }
                        ctx.stroke(
                            band,
                            with: .linearGradient(
                                Gradient(colors: [.white.opacity(0.05), .white.opacity(0.82), .white.opacity(0.05)]),
                                startPoint: CGPoint(x: cx - rx, y: yPx),
                                endPoint: CGPoint(x: cx + rx, y: yPx)
                            ),
                            style: StrokeStyle(lineWidth: 2.2, lineCap: .round)
                        )
                    }
                }
                .clipShape(Circle())

                // 3c. Lower-right optical caustic bounce (light refracting through bottom of glass sphere)
                Circle()
                    .fill(
                        RadialGradient(
                            colors: [
                                (isSuccess ? Color(red: 0.74, green: 1.0, blue: 0.90) : PureMacTheme.logoAqua).opacity(0.52),
                                .clear
                            ],
                            center: UnitPoint(x: 0.72, y: 0.78),
                            startRadius: 2,
                            endRadius: orbSize * 0.44
                        )
                    )
                    .clipShape(Circle())

                // 3d. Soft feathered optical top-left glass reflection (NO hard oval clip-art!)
                Circle()
                    .fill(
                        RadialGradient(
                            colors: [
                                Color.white.opacity(0.54),
                                Color.white.opacity(0.14),
                                .clear
                            ],
                            center: UnitPoint(x: 0.28, y: 0.22),
                            startRadius: 1,
                            endRadius: orbSize * 0.42
                        )
                    )
                    .clipShape(Circle())

                // 3e. Subtle 3D spherical dark rim occlusion + crisp Fresnel edge highlight
                Circle()
                    .strokeBorder(
                        LinearGradient(
                            colors: [
                                Color.white.opacity(0.78),
                                Color.white.opacity(0.14),
                                (isSuccess ? PureMacTheme.logoAqua : PureMacTheme.logoAqua).opacity(0.55),
                                Color.white.opacity(0.18)
                            ],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        ),
                        lineWidth: 1.4
                    )

                // 3f. Minimalist center content (pure uninterrupted glass by default; crisp checkmark on done; clean % on RAM)
                centerOverlay(orbSize: orbSize)
            }
            .frame(width: orbSize, height: orbSize)
            .shadow(
                color: (isSuccess ? PureMacTheme.emerald : PureMacTheme.logoBlue).opacity(colorScheme == .dark ? 0.48 : 0.30),
                radius: 26,
                y: 14
            )
            .offset(y: floatY)
            .scaleEffect(breath)

            // 4. FRONT Hemisphere (z >= 0): Orbital light ring + glowing particles passing IN FRONT of the 3D sphere!
            orbitalFieldCanvas(time: t, phase: phase, isSuccess: isSuccess, drawFront: true)
                .offset(y: floatY * 0.45)
        }
    }

    /// Renders true 3D perspective-projected orbital rings & particles split cleanly at z = 0
    /// so back segments are occluded behind the glass sphere and front segments glide smoothly across it.
    private func orbitalFieldCanvas(time t: Double, phase: Double, isSuccess: Bool, drawFront: Bool) -> some View {
        Canvas { ctx, canvasSize in
            let cx = canvasSize.width * 0.5
            let cy = canvasSize.height * 0.5
            let maxR = Double(min(canvasSize.width, canvasSize.height)) * 0.44
            let focal = 300.0

            // Tilted 3D primary orbital ring passing genuinely behind & in front of the sphere
            let ringConfigs: [(radius: Double, tiltX: Double, tiltZ: Double, rot: Double, width: CGFloat, alpha: Double)] = {
                switch mode {
                case .idle:
                    return [(maxR * 0.94, 1.16, -0.26, phase * 1.1, 2.0, 0.58)]
                case .ready:
                    return [(maxR * 0.95, 1.14, -0.24, phase * 1.35, 2.3, 0.74)]
                case .scanning:
                    return [
                        (maxR * 0.95, 1.16, -0.28, phase * 1.55, 2.4, 0.85),
                        (maxR * 0.90, 1.12, 0.52, -phase * 1.25, 1.8, 0.62)
                    ]
                case .cleaning:
                    return [
                        (maxR * 0.96, 1.14, -0.26, phase * 2.2, 3.0, 0.95),
                        (maxR * 0.90, 1.10, 0.48, -phase * 1.9, 2.3, 0.78)
                    ]
                case .completed:
                    return [(maxR * 0.94, 1.16, -0.22, phase * 0.9, 2.2, 0.70)]
                }
            }()

            for cfg in ringConfigs {
                let segments = 96
                let cosTX = cos(cfg.tiltX), sinTX = sin(cfg.tiltX)
                let cosTZ = cos(cfg.tiltZ), sinTZ = sin(cfg.tiltZ)

                for s in 0..<segments {
                    let frac = Double(s) / Double(segments)
                    let a0 = cfg.rot + frac * 6.283185
                    let a1 = cfg.rot + (Double(s + 1) / Double(segments)) * 6.283185

                    // Sweep gradient intensity (bright comet head fading gracefully around the orbit)
                    let trail = sin(frac * .pi)
                    let sweepAlpha = pow(max(0.0, trail), 1.35) * cfg.alpha
                    if sweepAlpha < 0.04 { continue }

                    let p0 = projectOrbit(angle: a0, radius: cfg.radius, cosTX: cosTX, sinTX: sinTX, cosTZ: cosTZ, sinTZ: sinTZ, focal: focal, cx: cx, cy: cy)
                    let p1 = projectOrbit(angle: a1, radius: cfg.radius, cosTX: cosTX, sinTX: sinTX, cosTZ: cosTZ, sinTZ: sinTZ, focal: focal, cx: cx, cy: cy)
                    let zMid = (p0.z + p1.z) * 0.5

                    if (drawFront && zMid < 0) || (!drawFront && zMid >= 0) { continue }

                    var seg = Path()
                    seg.move(to: p0.pt)
                    seg.addLine(to: p1.pt)

                    let depthBoost = drawFront ? 1.0 : 0.48
                    let segColor: Color = isSuccess
                        ? (frac > 0.5 ? PureMacTheme.logoAqua : PureMacTheme.emerald)
                        : (frac > 0.55 ? Color.white : (frac > 0.25 ? PureMacTheme.logoAqua : PureMacTheme.logoSky))

                    ctx.stroke(
                        seg,
                        with: .color(segColor.opacity(sweepAlpha * depthBoost)),
                        style: StrokeStyle(lineWidth: cfg.width * CGFloat(p0.scale), lineCap: .round)
                    )
                }

                // Signature glowing orbital bead (echoing PureMac App Icon's 3-o'clock satellite dot)
                let head = projectOrbit(angle: cfg.rot + .pi * 0.5, radius: cfg.radius, cosTX: cosTX, sinTX: sinTX, cosTZ: cosTZ, sinTZ: sinTZ, focal: focal, cx: cx, cy: cy)
                if (drawFront && head.z >= 0) || (!drawFront && head.z < 0) {
                    let dotR = CGFloat(3.4 * head.scale)
                    let dotColor = isSuccess ? PureMacTheme.emerald : PureMacTheme.logoAqua
                    ctx.fill(
                        Path(ellipseIn: CGRect(x: head.pt.x - dotR, y: head.pt.y - dotR, width: dotR * 2, height: dotR * 2)),
                        with: .color(dotColor.opacity(drawFront ? 0.95 : 0.45))
                    )
                }
            }

            // Depth-sorted 3D ambient / vortex particles
            let count: Int = switch mode {
            case .idle: 8
            case .ready: 14
            case .scanning: 24
            case .cleaning: 34
            case .completed: 18
            }

            for i in 0..<count {
                let seed = Double(i) * 1.61803398875
                let baseAngle = seed * 6.283185
                let tilt = sin(seed * 3.1) * 0.85

                let radiusNorm: Double
                let angle: Double
                let alphaFactor: Double

                switch mode {
                case .idle:
                    radiusNorm = 0.86 + 0.12 * sin(t * 0.8 + seed * 2.5)
                    angle = baseAngle + t * 0.36
                    alphaFactor = 0.40
                case .ready:
                    radiusNorm = 0.80 + 0.16 * sin(t * 1.2 + seed * 3.0)
                    angle = baseAngle + t * 0.62
                    alphaFactor = 0.62
                case .scanning:
                    radiusNorm = 0.74 + 0.24 * sin(t * 1.8 + seed * 3.4)
                    angle = baseAngle + t * (1.4 + Double(i % 3) * 0.32)
                    alphaFactor = 0.80
                case .cleaning:
                    let life = (t * 0.95 + seed).truncatingRemainder(dividingBy: 1.0)
                    radiusNorm = max(0.14, (1.0 - life) * 1.08)
                    angle = baseAngle + t * (3.9 + (1.0 - radiusNorm) * 4.8)
                    alphaFactor = sin(life * .pi)
                case .completed:
                    let life = (t * 0.50 + seed).truncatingRemainder(dividingBy: 1.0)
                    radiusNorm = 0.66 + life * 0.42
                    angle = baseAngle + t * 0.48
                    alphaFactor = (1.0 - life) * 0.82
                }

                let r3D = maxR * radiusNorm
                let x3D = cos(angle) * r3D
                let y3D = sin(angle) * r3D * cos(tilt)
                let z3D = sin(angle) * r3D * sin(tilt)

                if (drawFront && z3D < 0) || (!drawFront && z3D >= 0) { continue }

                let perspective = focal / (focal - z3D)
                let sx = cx + x3D * perspective
                let sy = cy + y3D * perspective
                let depthAlpha = (drawFront ? 0.92 : 0.36) * alphaFactor
                let dotR = max(1.3, (1.7 + Double(i % 3) * 0.7) * perspective)

                let dotColor: Color = {
                    if isSuccess { return i % 2 == 0 ? PureMacTheme.emerald : PureMacTheme.logoAqua }
                    switch i % 3 {
                    case 0: return PureMacTheme.logoBlue
                    case 1: return PureMacTheme.logoSky
                    default: return PureMacTheme.logoAqua
                    }
                }()

                ctx.fill(
                    Path(ellipseIn: CGRect(x: sx - dotR, y: sy - dotR, width: dotR * 2, height: dotR * 2)),
                    with: .color(dotColor.opacity(depthAlpha))
                )
            }
        }
    }

    private func projectOrbit(
        angle: Double,
        radius: Double,
        cosTX: Double,
        sinTX: Double,
        cosTZ: Double,
        sinTZ: Double,
        focal: Double,
        cx: CGFloat,
        cy: CGFloat
    ) -> (pt: CGPoint, z: Double, scale: Double) {
        let x0 = cos(angle) * radius
        let y0 = sin(angle) * radius
        // Tilt around X axis (creates perspective oval)
        let y1 = y0 * cosTX
        let z1 = y0 * sinTX
        // Tilt around Z axis (diagonal slant)
        let x2 = x0 * cosTZ - y1 * sinTZ
        let y2 = x0 * sinTZ + y1 * cosTZ
        let scale = focal / (focal - z1)
        return (CGPoint(x: cx + x2 * scale, y: cy + y2 * scale), z1, scale)
    }

    @ViewBuilder
    private func centerOverlay(orbSize: CGFloat) -> some View {
        if mode == .completed {
            // Ultra-crisp minimalist Apple geometric checkmark
            Path { p in
                let w = orbSize * 0.34
                let h = orbSize * 0.24
                p.move(to: CGPoint(x: 0, y: h * 0.52))
                p.addLine(to: CGPoint(x: w * 0.38, y: h))
                p.addLine(to: CGPoint(x: w, y: 0))
            }
            .stroke(Color.white, style: StrokeStyle(lineWidth: 4.5, lineCap: .round, lineJoin: .round))
            .frame(width: orbSize * 0.34, height: orbSize * 0.24)
            .shadow(color: Color.black.opacity(0.16), radius: 5, y: 2)
        } else if let centerValue {
            VStack(spacing: 1) {
                Text(centerValue)
                    .font(.system(size: orbSize * 0.24, weight: .bold, design: .rounded))
                    .foregroundStyle(.white)
                    .lineLimit(1)
                    .minimumScaleFactor(0.55)
                    .monospacedDigit()
                    .contentTransition(.numericText())
                if let centerCaption {
                    Text(centerCaption)
                        .font(.system(size: max(9.5, orbSize * 0.092), weight: .semibold))
                        .foregroundStyle(Color.white.opacity(0.88))
                        .lineLimit(1)
                        .minimumScaleFactor(0.75)
                }
            }
            .padding(.horizontal, orbSize * 0.16)
            .shadow(color: Color(red: 0.0, green: 0.14, blue: 0.40).opacity(0.26), radius: 5, y: 1)
        } else if let centerIcon {
            SolarIconView(centerIcon, size: orbSize * 0.34, color: .white)
                .shadow(color: Color(red: 0.0, green: 0.14, blue: 0.40).opacity(0.24), radius: 6, y: 2)
        }
    }
}
