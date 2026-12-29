import AppKit
import Metal
import MetalKit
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

/// Real-time Raytraced 3D Metal Celestial Planet with Multi-Band Translucent Orbital Ring,
/// Real Planet Shadow on Ring, Rayleigh Atmospheric Limb Glow, and 3D Orbiting Satellite Moon.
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
        size: CGFloat = 232,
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
        ZStack {
            if MetalPlanetRenderer.isSupported {
                MetalPlanetView(mode: mode, isDark: colorScheme == .dark)
                    .allowsHitTesting(false)
            } else {
                fallbackPlanet
            }

            centerOverlay(planetDiameter: size * 0.50)
                .allowsHitTesting(false)
        }
        .frame(width: size, height: size)
        .animation(PureMacMotion.smooth, value: mode)
    }

    @ViewBuilder
    private func centerOverlay(planetDiameter: CGFloat) -> some View {
        if mode == .completed {
            Path { p in
                let w = planetDiameter * 0.34
                let h = planetDiameter * 0.24
                p.move(to: CGPoint(x: 0, y: h * 0.52))
                p.addLine(to: CGPoint(x: w * 0.38, y: h))
                p.addLine(to: CGPoint(x: w, y: 0))
            }
            .stroke(Color.white, style: StrokeStyle(lineWidth: 4.2, lineCap: .round, lineJoin: .round))
            .frame(width: planetDiameter * 0.34, height: planetDiameter * 0.24)
            .shadow(color: Color(red: 0.0, green: 0.20, blue: 0.26).opacity(0.35), radius: 6, y: 2)
            .transition(.scale(scale: 0.65).combined(with: .opacity))
        } else if let centerValue {
            VStack(spacing: 1) {
                Text(centerValue)
                    .font(.system(size: planetDiameter * 0.28, weight: .bold, design: .rounded))
                    .foregroundStyle(.white)
                    .lineLimit(1)
                    .minimumScaleFactor(0.55)
                    .monospacedDigit()
                    .contentTransition(.numericText())
                if let centerCaption {
                    Text(centerCaption)
                        .font(.system(size: max(9.5, planetDiameter * 0.105), weight: .semibold))
                        .foregroundStyle(Color.white.opacity(0.92))
                        .lineLimit(1)
                        .minimumScaleFactor(0.75)
                }
            }
            .padding(.horizontal, planetDiameter * 0.14)
            .shadow(color: Color(red: 0.0, green: 0.10, blue: 0.34).opacity(0.42), radius: 6, y: 1)
        } else if let centerIcon {
            SolarIconView(centerIcon, size: planetDiameter * 0.34, color: .white)
                .shadow(color: Color(red: 0.0, green: 0.12, blue: 0.38).opacity(0.30), radius: 6, y: 2)
        }
    }

    private var fallbackPlanet: some View {
        Circle()
            .fill(
                RadialGradient(
                    colors: [PureMacTheme.logoAqua, PureMacTheme.logoSky, PureMacTheme.logoBlue],
                    center: UnitPoint(x: 0.32, y: 0.26),
                    startRadius: 4,
                    endRadius: size * 0.34
                )
            )
            .frame(width: size * 0.50, height: size * 0.50)
            .shadow(color: PureMacTheme.logoBlue.opacity(0.28), radius: 18, y: 8)
    }
}

// MARK: - Real-Time Raytraced 3D Metal Planet Engine

private struct PlanetUniforms {
    var time: Float
    var scanWeight: Float
    var cleanWeight: Float
    var successWeight: Float
    var readyWeight: Float
    var isDark: Float
    var aspect: Float
    var padding: Float
}

private struct MetalPlanetView: NSViewRepresentable {
    let mode: Cleaning3DMode
    let isDark: Bool

    func makeCoordinator() -> MetalPlanetRenderer {
        MetalPlanetRenderer()
    }

    func makeNSView(context: Context) -> MTKView {
        let view = MTKView()
        view.device = context.coordinator.device
        view.delegate = context.coordinator
        view.colorPixelFormat = .bgra8Unorm
        view.clearColor = MTLClearColor(red: 0, green: 0, blue: 0, alpha: 0)
        view.framebufferOnly = true
        view.isPaused = false
        view.enableSetNeedsDisplay = false
        view.preferredFramesPerSecond = 60
        view.wantsLayer = true
        view.layer?.isOpaque = false
        view.layer?.backgroundColor = NSColor.clear.cgColor
        context.coordinator.update(mode: mode, isDark: isDark, view: view)
        return view
    }

    func updateNSView(_ nsView: MTKView, context: Context) {
        context.coordinator.update(mode: mode, isDark: isDark, view: nsView)
    }
}

@MainActor
private final class MetalPlanetRenderer: NSObject, MTKViewDelegate {
    private static let sharedDevice: MTLDevice? = MTLCreateSystemDefaultDevice()
    private static let sharedPipeline: MTLRenderPipelineState? = {
        guard let dev = MetalPlanetRenderer.sharedDevice,
              let library = try? dev.makeLibrary(source: MetalPlanetRenderer.shaderSource, options: nil),
              let vFunc = library.makeFunction(name: "planet_vertex"),
              let fFunc = library.makeFunction(name: "planet_fragment") else {
            return nil
        }
        let desc = MTLRenderPipelineDescriptor()
        desc.vertexFunction = vFunc
        desc.fragmentFunction = fFunc
        desc.colorAttachments[0].pixelFormat = .bgra8Unorm
        desc.colorAttachments[0].isBlendingEnabled = true
        desc.colorAttachments[0].rgbBlendOperation = .add
        desc.colorAttachments[0].alphaBlendOperation = .add
        desc.colorAttachments[0].sourceRGBBlendFactor = .one
        desc.colorAttachments[0].destinationRGBBlendFactor = .oneMinusSourceAlpha
        desc.colorAttachments[0].sourceAlphaBlendFactor = .one
        desc.colorAttachments[0].destinationAlphaBlendFactor = .oneMinusSourceAlpha
        return try? dev.makeRenderPipelineState(descriptor: desc)
    }()

    static var isSupported: Bool { MetalPlanetRenderer.sharedPipeline != nil }

    let device: MTLDevice?
    private let commandQueue: MTLCommandQueue?
    private let pipelineState: MTLRenderPipelineState?

    private var targetMode: Cleaning3DMode = .idle
    private var isDark: Bool = false

    private var lastTimestamp: CFTimeInterval = CACurrentMediaTime()
    private var accumTime: Float = 0.0
    private var scanWeight: Float = 0.0
    private var cleanWeight: Float = 0.0
    private var successWeight: Float = 0.0
    private var readyWeight: Float = 0.0

    override init() {
        self.device = MetalPlanetRenderer.sharedDevice
        self.commandQueue = MetalPlanetRenderer.sharedDevice?.makeCommandQueue()
        self.pipelineState = MetalPlanetRenderer.sharedPipeline
        super.init()
    }

    func update(mode: Cleaning3DMode, isDark: Bool, view: MTKView) {
        self.targetMode = mode
        self.isDark = isDark
        let desiredFPS = (mode == .scanning || mode == .cleaning) ? 120 : 60
        if view.preferredFramesPerSecond != desiredFPS {
            view.preferredFramesPerSecond = desiredFPS
        }
    }

    nonisolated func mtkView(_ view: MTKView, drawableSizeWillChange size: CGSize) {}

    nonisolated func draw(in view: MTKView) {
        MainActor.assumeIsolated {
            self.renderFrame(in: view)
        }
    }

    private func renderFrame(in view: MTKView) {
        guard let pipelineState,
              let commandQueue,
              let descriptor = view.currentRenderPassDescriptor,
              let drawable = view.currentDrawable else {
            return
        }

        let now = CACurrentMediaTime()
        let dt = Float(min(0.05, max(0.001, now - lastTimestamp)))
        lastTimestamp = now

        let smooth = 1.0 - exp(-dt * 4.5)
        scanWeight += ((targetMode == .scanning ? 1.0 : 0.0) - scanWeight) * smooth
        cleanWeight += ((targetMode == .cleaning ? 1.0 : 0.0) - cleanWeight) * smooth
        successWeight += ((targetMode == .completed ? 1.0 : 0.0) - successWeight) * smooth
        readyWeight += ((targetMode == .ready ? 1.0 : 0.0) - readyWeight) * smooth

        let speed: Float = 0.55 + readyWeight * 0.25 + scanWeight * 0.90 + cleanWeight * 2.40
        accumTime += dt * speed

        let size = view.drawableSize
        let aspect = size.height > 0 ? Float(size.width / size.height) : 1.0

        var uniforms = PlanetUniforms(
            time: accumTime,
            scanWeight: scanWeight,
            cleanWeight: cleanWeight,
            successWeight: successWeight,
            readyWeight: readyWeight,
            isDark: isDark ? 1.0 : 0.0,
            aspect: aspect,
            padding: 0.0
        )

        guard let cmdBuf = commandQueue.makeCommandBuffer(),
              let encoder = cmdBuf.makeRenderCommandEncoder(descriptor: descriptor) else {
            return
        }

        encoder.setRenderPipelineState(pipelineState)
        encoder.setFragmentBytes(&uniforms, length: MemoryLayout<PlanetUniforms>.stride, index: 0)
        encoder.drawPrimitives(type: .triangle, vertexStart: 0, vertexCount: 6)
        encoder.endEncoding()
        cmdBuf.present(drawable)
        cmdBuf.commit()
    }

    // MARK: - Physically-Inspired 3D Raytraced Planet + Planetary Rings + Moon Shader

    private static let shaderSource: String = """
    #include <metal_stdlib>
    using namespace metal;

    struct Uniforms {
        float time;
        float scanWeight;
        float cleanWeight;
        float successWeight;
        float readyWeight;
        float isDark;
        float aspect;
        float padding;
    };

    struct VertexOut {
        float4 position [[position]];
        float2 uv;
    };

    vertex VertexOut planet_vertex(uint vid [[vertex_id]]) {
        const float2 pos[6] = {
            float2(-1.0, -1.0), float2( 1.0, -1.0), float2(-1.0,  1.0),
            float2(-1.0,  1.0), float2( 1.0, -1.0), float2( 1.0,  1.0)
        };
        VertexOut out;
        out.position = float4(pos[vid], 0.0, 1.0);
        out.uv = pos[vid];
        return out;
    }

    inline float3x3 rotX(float a) {
        float c = cos(a), s = sin(a);
        return float3x3(float3(1, 0, 0), float3(0, c, s), float3(0, -s, c));
    }
    inline float3x3 rotY(float a) {
        float c = cos(a), s = sin(a);
        return float3x3(float3(c, 0, -s), float3(0, 1, 0), float3(s, 0, c));
    }
    inline float3x3 rotZ(float a) {
        float c = cos(a), s = sin(a);
        return float3x3(float3(c, s, 0), float3(-s, c, 0), float3(0, 0, 1));
    }

    // Fast, smooth 3D value noise for realistic planetary cloud bands & atmospheric cyclones
    inline float hash31(float3 p) {
        p = fract(p * 0.1031);
        p += dot(p, p.yzx + 33.33);
        return fract((p.x + p.y) * p.z);
    }

    inline float noise3D(float3 p) {
        float3 i = floor(p);
        float3 f = fract(p);
        f = f * f * (3.0 - 2.0 * f);

        float n000 = hash31(i + float3(0, 0, 0));
        float n100 = hash31(i + float3(1, 0, 0));
        float n010 = hash31(i + float3(0, 1, 0));
        float n110 = hash31(i + float3(1, 1, 0));
        float n001 = hash31(i + float3(0, 0, 1));
        float n101 = hash31(i + float3(1, 0, 1));
        float n011 = hash31(i + float3(0, 1, 1));
        float n111 = hash31(i + float3(1, 1, 1));

        float nx00 = mix(n000, n100, f.x);
        float nx10 = mix(n010, n110, f.x);
        float nx01 = mix(n001, n101, f.x);
        float nx11 = mix(n011, n111, f.x);

        float nxy0 = mix(nx00, nx10, f.y);
        float nxy1 = mix(nx01, nx11, f.y);
        return mix(nxy0, nxy1, f.z);
    }

    inline float fbm(float3 p) {
        float sum = 0.0;
        float amp = 0.52;
        for (int i = 0; i < 5; i++) {
            sum += amp * noise3D(p);
            p = p * 2.04 + float3(13.7, -7.3, 5.1);
            amp *= 0.5;
        }
        return sum;
    }

    // Analytic ray-sphere intersection: returns float2(tNear, tFar), or (-1, -1) on miss
    inline float2 intersectSphere(float3 ro, float3 rd, float3 center, float radius) {
        float3 oc = ro - center;
        float b = dot(oc, rd);
        float c = dot(oc, oc) - radius * radius;
        float disc = b * b - c;
        if (disc < 0.0) return float2(-1.0);
        float s = sqrt(disc);
        return float2(-b - s, -b + s);
    }

    // Premultiplied-alpha Porter-Duff "over" blend (src over dst)
    inline float4 blendOver(float4 src, float4 dst) {
        return float4(src.rgb + dst.rgb * (1.0 - src.a), src.a + dst.a * (1.0 - src.a));
    }

    fragment float4 planet_fragment(VertexOut in [[stage_in]], constant Uniforms &u [[buffer(0)]]) {
        float2 uv = in.uv;
        uv.x *= u.aspect;

        float t = u.time;

        // PureMac Logo Cosmic Palette (Sapphire / Sky / Pure Aqua -> Emerald-Mint on completion)
        float3 colMidnight = mix(float3(0.015, 0.09, 0.36), float3(0.015, 0.22, 0.24), u.successWeight);
        float3 colDeep     = mix(float3(0.01,  0.30, 0.82), float3(0.03,  0.46, 0.44), u.successWeight);
        float3 colPrimary  = mix(float3(0.02,  0.48, 0.98), float3(0.06,  0.70, 0.56), u.successWeight);
        float3 colSky      = mix(float3(0.08,  0.72, 1.00), float3(0.10,  0.84, 0.72), u.successWeight);
        float3 colAqua     = mix(float3(0.16,  0.90, 0.84), float3(0.42,  0.97, 0.84), u.successWeight);
        float3 colCloud    = float3(0.93, 0.98, 1.00);

        // Perspective camera setup
        float floatY = sin(t * 1.15) * 0.022;
        float3 planetCenter = float3(0.0, floatY, 0.0);
        float R = 0.49;

        float3 ro = float3(0.0, 0.0, 2.85);
        float3 rd = normalize(float3(uv.x, uv.y, -2.42));

        // Key Sun direction (upper-left front, casting realistic terminator & ring shadow!)
        float3 sunDir = normalize(float3(-0.62, 0.54, 0.57));
        // Soft cool fill bounce from lower-right
        float3 fillDir = normalize(float3(0.65, -0.45, 0.45));

        // Planet & Ring axial tilt (classic iconic Saturn/Neptune tilt: pitched forward & slanted ~20 deg)
        float3x3 ringBasis = rotZ(0.34) * rotX(1.16);
        float3 ringNormal = normalize(ringBasis * float3(0.0, 0.0, 1.0));
        float3 ringAxisU  = normalize(ringBasis * float3(1.0, 0.0, 0.0));
        float3 ringAxisV  = normalize(ringBasis * float3(0.0, 1.0, 0.0));

        float ringInner = R * 1.24;
        float ringOuter = R * 1.76;

        // 1. Background soft atmospheric corona around planet (plus subtle scanning sonar ripple)
        float2 p2d = uv - float2(0.0, floatY * 0.85);
        float dist2D = length(p2d);
        float coronaDist = max(0.0, dist2D - R * 0.82);
        float coronaAlpha = exp(-coronaDist * 6.5) * (0.24 + u.scanWeight * 0.12 + u.cleanWeight * 0.16 + u.isDark * 0.12);
        float3 coronaCol = mix(colSky, colAqua, 0.45 + 0.3 * sin(t * 0.8 + uv.x * 2.0));

        // Delicate ambient cosmic dust / micro-stars floating smoothly around planet
        float3 starGlow = float3(0.0);
        float starAlpha = 0.0;
        for (int s = 0; s < 6; s++) {
            float fs = float(s);
            float ang = fs * 1.047 + t * (0.14 + 0.03 * fs) + (u.cleanWeight * t * 0.5);
            float rad = 0.68 + 0.22 * sin(fs * 2.3 + t * 0.4);
            float2 sp = float2(cos(ang), sin(ang) * 0.78) * rad;
            float d = length(uv - sp);
            float twinkle = 0.55 + 0.45 * sin(t * 2.4 + fs * 3.1);
            float dotA = exp(-d * d * 2800.0) * 0.72 * twinkle;
            float3 sc = (s % 2 == 0) ? colAqua : colSky;
            starGlow += sc * dotA;
            starAlpha += dotA;
        }

        // Scanning outer soft pulse ring
        float sonarA = 0.0;
        if (u.scanWeight > 0.01) {
            float wave = fract(t * 0.45);
            float rWave = R * (1.05 + wave * 0.85);
            sonarA = exp(-pow((dist2D - rWave) * 28.0, 2.0)) * (1.0 - wave) * u.scanWeight * 0.50;
        }

        float4 outCol = float4(
            coronaCol * coronaAlpha + starGlow + colAqua * sonarA,
            clamp(coronaAlpha * 0.80 + starAlpha + sonarA, 0.0, 1.0)
        );

        // 2. Analytic Intersections: Planet, Ring Plane, and Orbiting Satellite Moon
        float2 planetHit = intersectSphere(ro, rd, planetCenter, R);
        bool hasPlanet = planetHit.x > 0.0;
        float tPlanet = hasPlanet ? planetHit.x : 1e5;

        // Ring plane intersection
        float denom = dot(rd, ringNormal);
        bool hasRing = false;
        float tRing = 1e5;
        float4 ringColPremul = float4(0.0);

        if (abs(denom) > 0.0005) {
            float tr = dot(planetCenter - ro, ringNormal) / denom;
            if (tr > 0.0) {
                float3 rp = ro + rd * tr - planetCenter;
                float rx = dot(rp, ringAxisU);
                float ry = dot(rp, ringAxisV);
                float rDist = length(float2(rx, ry));

                if (rDist >= ringInner - 0.02 && rDist <= ringOuter + 0.02) {
                    float rNorm = clamp((rDist - ringInner) / (ringOuter - ringInner), 0.0, 1.0);
                    float rAngle = atan2(ry, rx);

                    // Soft anti-aliased inner and outer ring borders
                    float edgeFade = smoothstep(0.0, 0.11, rNorm) * smoothstep(1.0, 0.84, rNorm);

                    // Realistic Saturn-like multi-band translucent ice ring structure + Cassini division gap
                    float cassiniGap = 1.0 - 0.72 * exp(-pow((rNorm - 0.62) * 18.0, 2.0));
                    float fineBands = 0.72 + 0.28 * sin(rNorm * 46.0 + 0.8) * cos(rNorm * 19.0 - 0.4);
                    float shimmer = 0.84 + 0.16 * sin(rAngle * 5.0 - t * (1.6 + u.cleanWeight * 4.0) + rNorm * 12.0);

                    // Bright orbital energy comet gliding along the ring (stronger when scanning/cleaning)
                    float cometAngle = rAngle + t * (1.4 + u.cleanWeight * 3.6);
                    float comet = pow(0.5 + 0.5 * cos(cometAngle), 5.0) * (0.42 + u.scanWeight * 0.45 + u.cleanWeight * 0.65);

                    // REAL 3D shadow cast by the planet onto the back side of the ring!
                    float2 ringSunCheck = intersectSphere(ro + rd * tr, sunDir, planetCenter, R * 0.99);
                    float ringShadow = (ringSunCheck.x > 0.0) ? 0.26 : 1.0;

                    // Crisp contrast on both Light and Dark canvases (rich sky-aqua-pearl ring bands)
                    float3 rCol = mix(colPrimary, colSky, rNorm * 0.75);
                    rCol = mix(rCol, colAqua, smoothstep(0.20, 0.85, rNorm) * 0.75);
                    rCol = mix(rCol, colCloud, comet * 0.78 + 0.22 * fineBands);
                    rCol *= (0.48 + 0.52 * ringShadow) * shimmer;

                    // Scanning sweep pulse expanding across ring bands
                    if (u.scanWeight > 0.01) {
                        float scanBand = exp(-pow((rNorm - fract(t * 0.75)) * 10.0, 2.0));
                        rCol += colCloud * scanBand * u.scanWeight * 0.65;
                    }

                    float ringAlpha = clamp(edgeFade * cassiniGap * (0.46 + 0.34 * fineBands + comet * 0.25), 0.0, 0.92);
                    ringAlpha *= mix(1.0, 0.58, 1.0 - ringShadow);

                    if (ringAlpha > 0.002) {
                        hasRing = true;
                        tRing = tr;
                        ringColPremul = float4(rCol * ringAlpha, ringAlpha);
                    }
                }
            }
        }

        // 3D Orbiting Satellite Moon along the outer ring plane (echoing PureMac logo dot!)
        float moonOrbitAngle = -0.35 - t * (0.95 + u.cleanWeight * 2.8);
        float moonOrbitR = R * 1.56;
        float3 moonCenter = planetCenter
            + ringAxisU * (cos(moonOrbitAngle) * moonOrbitR)
            + ringAxisV * (sin(moonOrbitAngle) * moonOrbitR);
        float moonR = 0.044;
        float2 moonHit = intersectSphere(ro, rd, moonCenter, moonR);
        bool hasMoon = moonHit.x > 0.0;
        float tMoon = hasMoon ? moonHit.x : 1e5;

        float4 moonColPremul = float4(0.0);
        if (hasMoon) {
            float3 mp = ro + rd * tMoon;
            float3 mN = normalize(mp - moonCenter);
            float mDiff = max(0.0, dot(mN, sunDir));
            float mRim = pow(1.0 - max(0.0, dot(mN, -rd)), 2.5);
            float3 mCol = mix(colDeep, colAqua, 0.35 + 0.65 * mDiff) + colCloud * (pow(mDiff, 4.0) * 0.55 + mRim * 0.45);
            float2 moonShadowHit = intersectSphere(mp, sunDir, planetCenter, R * 0.99);
            if (moonShadowHit.x > 0.0) mCol *= 0.35;
            moonColPremul = float4(mCol, 1.0);
        }

        // 3. Shade Planet Surface (True 3D Rotating Gas/Ocean Planet with Swirling Clouds & Atmosphere!)
        float4 planetColPremul = float4(0.0);
        if (hasPlanet) {
            float3 pHit = ro + rd * tPlanet;
            float3 N = normalize(pHit - planetCenter);
            float3 V = -rd;
            float NdotV = clamp(dot(N, V), 0.0, 1.0);

            // Smooth Retina AA edge for the planet silhouette
            float3 oc = ro - planetCenter;
            float b = dot(oc, rd);
            float closestDist = sqrt(max(0.0, dot(oc, oc) - b * b));
            float planetAA = smoothstep(R, R - 0.0085, closestDist);

            // Transform surface normal into planet's tilted, rotating local space
            float3 localN = rotY(-t * (0.34 + u.cleanWeight * 1.35)) * (rotZ(-0.28) * N);

            // Domain-warped 3D planetary atmosphere bands + swirling ocean/cloud currents (Neptune/Earth fusion)
            float lat = localN.y;
            float3 warpCoord = float3(localN.x * 2.2, lat * 3.8, localN.z * 2.2);
            float swirl1 = fbm(warpCoord + float3(0.0, t * 0.06, 0.0));
            float swirl2 = fbm(warpCoord * 1.9 + float3(swirl1 * 1.6, -swirl1 * 1.1, t * 0.12));

            // Zonal atmospheric cloud belts gently warped by cyclones
            float bandPattern = sin((lat * 5.8 + (swirl1 - 0.5) * 2.2) * 3.14159);
            float bandMix = 0.5 + 0.5 * bandPattern;

            // High-altitude wispy clouds drifting slightly faster than ocean layer
            float3 cloudCoord = rotY(-t * 0.12) * localN;
            float clouds = smoothstep(0.50, 0.78, fbm(cloudCoord * 3.4 + float3(swirl2 * 1.35)));

            // Planetary albedo colors in PureMac palette
            float3 albedo = mix(colDeep, colPrimary, smoothstep(0.15, 0.85, bandMix));
            albedo = mix(albedo, colSky, smoothstep(0.32, 0.78, swirl2) * 0.82);
            albedo = mix(albedo, colAqua, smoothstep(0.54, 0.88, swirl1 * 0.65 + bandMix * 0.45) * 0.85);
            albedo = mix(albedo, colCloud, clouds * 0.62);

            // Realistic planetary day/night terminator diffuse shading (soft atmospheric wrap)
            float NdotL = dot(N, sunDir);
            float diffuse = smoothstep(-0.24, 0.92, NdotL);
            float fillLight = max(0.0, dot(N, fillDir)) * 0.24;

            // Shadowed night side stays rich sapphire-indigo (never muddy black)
            float3 litPlanet = mix(colMidnight * 0.92, albedo, 0.18 + 0.82 * diffuse);
            litPlanet += colAqua * fillLight * (0.45 + 0.55 * (1.0 - diffuse));

            // Subtle specular ocean glint on sunlit side (less where clouds cover)
            float3 H = normalize(sunDir + V);
            float spec = pow(max(0.0, dot(N, H)), 26.0) * (1.0 - clouds * 0.75) * 0.42 * diffuse;
            litPlanet += colCloud * spec;

            // REAL Rayleigh Atmospheric Limb Scattering (signature bright cyan-aqua horizon halo!)
            float fresnel = pow(1.0 - NdotV, 3.0);
            float sunLimb = smoothstep(-0.35, 0.85, NdotL);
            float3 atmoColor = mix(colSky, colAqua, 0.55) + colCloud * 0.35 * sunLimb;
            litPlanet = mix(litPlanet, atmoColor, fresnel * (0.42 + 0.52 * sunLimb));

            // Crisp ultra-thin sunlit atmosphere rim glow
            float thinRim = pow(1.0 - NdotV, 5.2) * (0.35 + 0.65 * sunLimb);
            litPlanet += colCloud * thinRim * 0.55;

            // Subtle ring shadow projected onto the planet surface!
            if (abs(dot(sunDir, ringNormal)) > 0.001) {
                float ts = dot(planetCenter - pHit, ringNormal) / dot(sunDir, ringNormal);
                if (ts > 0.0) {
                    float3 sp = pHit + sunDir * ts - planetCenter;
                    float sd = length(float2(dot(sp, ringAxisU), dot(sp, ringAxisV)));
                    if (sd > ringInner && sd < ringOuter) {
                        float srNorm = (sd - ringInner) / (ringOuter - ringInner);
                        float sBand = smoothstep(0.0, 0.15, srNorm) * smoothstep(1.0, 0.82, srNorm);
                        litPlanet *= (1.0 - 0.24 * sBand);
                    }
                }
            }

            // Scanning mode: luminous holographic latitude scan band sweeping cleanly across planet
            if (u.scanWeight > 0.01) {
                float scanY = sin(t * 2.2) * 0.85;
                float scanLine = exp(-pow((N.y - scanY) * 14.0, 2.0));
                litPlanet += mix(colAqua, colCloud, 0.65) * scanLine * u.scanWeight * 0.78;
            }

            // Cleaning mode: vibrant energized aqua core glow pulsing around equatorial currents
            if (u.cleanWeight > 0.01) {
                float energyBand = exp(-pow(localN.y * 3.2, 2.0)) * (0.5 + 0.5 * sin(t * 5.0 + swirl2 * 6.0));
                litPlanet += colAqua * energyBand * u.cleanWeight * 0.36;
            }

            // Gentle filmic tone curve so highlights stay pearlescent & natural
            litPlanet = litPlanet / (1.0 + litPlanet * 0.12);
            litPlanet = clamp(litPlanet, 0.0, 1.0);

            planetColPremul = float4(litPlanet * planetAA, planetAA);
        }

        // 4. Exact Back-to-Front 3D Depth Compositing (Planet, Back/Front Ring, Back/Front Moon)
        // Sort the 3 hits (ring, planet, moon) by ray distance t (far -> near)
        float4 layers[3] = { ringColPremul, planetColPremul, moonColPremul };
        float  depths[3] = { hasRing ? tRing : 1e6, hasPlanet ? tPlanet : 1e6, hasMoon ? tMoon : 1e6 };

        // Simple 3-element sort descending by depth (farthest first -> nearest last)
        for (int i = 0; i < 2; i++) {
            for (int j = i + 1; j < 3; j++) {
                if (depths[i] < depths[j]) {
                    float td = depths[i]; depths[i] = depths[j]; depths[j] = td;
                    float4 tc = layers[i]; layers[i] = layers[j]; layers[j] = tc;
                }
            }
        }

        for (int i = 0; i < 3; i++) {
            if (depths[i] < 1e5 && layers[i].a > 0.001) {
                outCol = blendOver(layers[i], outCol);
            }
        }

        return outCol;
    }
    """
}
