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

/// Real-time Metal 3D Raymarched Apple Liquid Glass Sphere fused with a sleek Z-occluded
/// luminous orbital light ring, signature satellite bead, and 3D depth-sorted floating/vortex particles.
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
        size: CGFloat = 240,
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
            if MetalLiquidOrbRenderer.isSupported {
                MetalLiquidOrbView(mode: mode, isDark: colorScheme == .dark)
                    .allowsHitTesting(false)
            } else {
                fallbackOrb
            }

            centerOverlay(orbDiameter: size * 0.52)
                .allowsHitTesting(false)
        }
        .frame(width: size, height: size)
        .animation(PureMacMotion.smooth, value: mode)
    }

    @ViewBuilder
    private func centerOverlay(orbDiameter: CGFloat) -> some View {
        if mode == .completed {
            Path { p in
                let w = orbDiameter * 0.34
                let h = orbDiameter * 0.24
                p.move(to: CGPoint(x: 0, y: h * 0.52))
                p.addLine(to: CGPoint(x: w * 0.38, y: h))
                p.addLine(to: CGPoint(x: w, y: 0))
            }
            .stroke(Color.white, style: StrokeStyle(lineWidth: 4.2, lineCap: .round, lineJoin: .round))
            .frame(width: orbDiameter * 0.34, height: orbDiameter * 0.24)
            .shadow(color: Color(red: 0.0, green: 0.20, blue: 0.26).opacity(0.32), radius: 6, y: 2)
            .transition(.scale(scale: 0.65).combined(with: .opacity))
        } else if let centerValue {
            VStack(spacing: 1) {
                Text(centerValue)
                    .font(.system(size: orbDiameter * 0.28, weight: .bold, design: .rounded))
                    .foregroundStyle(.white)
                    .lineLimit(1)
                    .minimumScaleFactor(0.55)
                    .monospacedDigit()
                    .contentTransition(.numericText())
                if let centerCaption {
                    Text(centerCaption)
                        .font(.system(size: max(9.5, orbDiameter * 0.105), weight: .semibold))
                        .foregroundStyle(Color.white.opacity(0.92))
                        .lineLimit(1)
                        .minimumScaleFactor(0.75)
                }
            }
            .padding(.horizontal, orbDiameter * 0.14)
            .shadow(color: Color(red: 0.0, green: 0.12, blue: 0.38).opacity(0.35), radius: 6, y: 1)
        } else if let centerIcon {
            SolarIconView(centerIcon, size: orbDiameter * 0.34, color: .white)
                .shadow(color: Color(red: 0.0, green: 0.12, blue: 0.38).opacity(0.28), radius: 6, y: 2)
        }
    }

    private var fallbackOrb: some View {
        Circle()
            .fill(
                RadialGradient(
                    colors: [PureMacTheme.logoAqua, PureMacTheme.logoSky, PureMacTheme.logoBlue],
                    center: UnitPoint(x: 0.34, y: 0.28),
                    startRadius: 4,
                    endRadius: size * 0.36
                )
            )
            .frame(width: size * 0.52, height: size * 0.52)
            .shadow(color: PureMacTheme.logoBlue.opacity(0.28), radius: 20, y: 10)
    }
}

// MARK: - Real-Time Metal 3D Liquid Glass Orb + Sleek Orbital Ring Engine

private struct LiquidOrbUniforms {
    var time: Float
    var scanWeight: Float
    var cleanWeight: Float
    var successWeight: Float
    var readyWeight: Float
    var isDark: Float
    var aspect: Float
    var padding: Float
}

private struct MetalLiquidOrbView: NSViewRepresentable {
    let mode: Cleaning3DMode
    let isDark: Bool

    func makeCoordinator() -> MetalLiquidOrbRenderer {
        MetalLiquidOrbRenderer()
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
private final class MetalLiquidOrbRenderer: NSObject, MTKViewDelegate {
    private static let sharedDevice: MTLDevice? = MTLCreateSystemDefaultDevice()
    private static let sharedPipeline: MTLRenderPipelineState? = {
        guard let dev = MetalLiquidOrbRenderer.sharedDevice,
              let library = try? dev.makeLibrary(source: MetalLiquidOrbRenderer.shaderSource, options: nil),
              let vFunc = library.makeFunction(name: "liquid_orb_vertex"),
              let fFunc = library.makeFunction(name: "liquid_orb_fragment") else {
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

    static var isSupported: Bool { MetalLiquidOrbRenderer.sharedPipeline != nil }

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
        self.device = MetalLiquidOrbRenderer.sharedDevice
        self.commandQueue = MetalLiquidOrbRenderer.sharedDevice?.makeCommandQueue()
        self.pipelineState = MetalLiquidOrbRenderer.sharedPipeline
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

        let speed: Float = 0.65 + readyWeight * 0.25 + scanWeight * 0.92 + cleanWeight * 2.35
        accumTime += dt * speed

        let size = view.drawableSize
        let aspect = size.height > 0 ? Float(size.width / size.height) : 1.0

        var uniforms = LiquidOrbUniforms(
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
        encoder.setFragmentBytes(&uniforms, length: MemoryLayout<LiquidOrbUniforms>.stride, index: 0)
        encoder.drawPrimitives(type: .triangle, vertexStart: 0, vertexCount: 6)
        encoder.endEncoding()
        cmdBuf.present(drawable)
        cmdBuf.commit()
    }

    // MARK: - Raymarched Apple Liquid Glass 3D Sphere + Z-Occluded Sleek Orbital Ring & 3D Particles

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

    vertex VertexOut liquid_orb_vertex(uint vid [[vertex_id]]) {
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

    inline float4 blendOver(float4 src, float4 dst) {
        return float4(src.rgb + dst.rgb * (1.0 - src.a), src.a + dst.a * (1.0 - src.a));
    }

    // Ultra-smooth C-infinity 3D liquid aurora silk field inside the glass sphere
    inline float fluidField(float3 p, float t, float swirl) {
        float twist = swirl * (2.6 - length(p.xz) * 1.4);
        float c = cos(twist + p.y * swirl * 2.2);
        float s = sin(twist + p.y * swirl * 2.2);
        float3 q = float3(p.x * c - p.z * s, p.y, p.x * s + p.z * c);

        float3 w = q * 2.15;
        w += 0.42 * float3(
            sin(q.y * 2.7 + t * 0.95),
            cos(q.z * 2.5 - t * 0.85),
            sin(q.x * 2.6 + t * 0.75)
        );
        w += 0.24 * float3(
            cos(w.z * 3.1 - t * 1.15),
            sin(w.x * 3.3 + t * 1.05),
            cos(w.y * 2.9 - t * 0.90)
        );
        float v = sin(w.x) * cos(w.y) + sin(w.y * 1.25 - w.z * 0.9) * 0.65;
        return 0.5 + 0.5 * sin(v * 2.4 + t * 0.45);
    }

    inline float sphereSDF(float3 p, float r, float t, float energy) {
        float d = length(p) - r;
        float disp = sin(p.x * 5.2 + t * 1.3) * cos(p.y * 4.8 - t * 1.1) * sin(p.z * 5.0 + t * 0.9);
        return d + disp * (0.0035 + energy * 0.012);
    }

    inline float3 calcNormal(float3 p, float r, float t, float energy) {
        const float e = 0.0024;
        return normalize(float3(
            sphereSDF(p + float3(e, 0, 0), r, t, energy) - sphereSDF(p - float3(e, 0, 0), r, t, energy),
            sphereSDF(p + float3(0, e, 0), r, t, energy) - sphereSDF(p - float3(0, e, 0), r, t, energy),
            sphereSDF(p + float3(0, 0, e), r, t, energy) - sphereSDF(p - float3(0, 0, e), r, t, energy)
        ));
    }

    // Evaluates a single sleek, razor-sharp, anti-aliased glowing orbital ring & satellite bead in 3D space
    inline void evalSleekRing(
        float3 ro, float3 rd, float3 center,
        float3x3 basis, float ringR, float halfWidth,
        float t, float speedMult, float opacityScale,
        float3 colSky, float3 colAqua, float3 colIce,
        bool includeBead,
        thread float &outT, thread float4 &outCol
    ) {
        outT = 1e6;
        outCol = float4(0.0);

        float3 n = normalize(basis * float3(0.0, 0.0, 1.0));
        float denom = dot(rd, n);
        if (abs(denom) < 0.0005) return;

        float tr = dot(center - ro, n) / denom;
        if (tr <= 0.0) return;

        float3 p = ro + rd * tr - center;
        float3 uAxis = normalize(basis * float3(1.0, 0.0, 0.0));
        float3 vAxis = normalize(basis * float3(0.0, 1.0, 0.0));
        float rx = dot(p, uAxis);
        float ry = dot(p, vAxis);
        float dist = length(float2(rx, ry));

        float radialDiff = abs(dist - ringR);
        if (radialDiff > halfWidth * 5.5) return;

        float angle = atan2(ry, rx);
        // Smooth comet arc gradient along the orbital ring (luminous sweeping light ribbon)
        float phaseAngle = angle + t * speedMult;
        float arcWave = 0.5 + 0.5 * cos(phaseAngle);
        float sweep = 0.24 + 0.76 * pow(arcWave, 1.65);

        // Crisp core line + soft subtle luminous outer bloom
        float core = exp(-pow(radialDiff / halfWidth, 2.0));
        float glow = exp(-pow(radialDiff / (halfWidth * 3.0), 2.0)) * 0.34;

        float3 ringColor = mix(colSky, colAqua, 0.45 + 0.45 * arcWave);
        ringColor = mix(ringColor, colIce, core * pow(arcWave, 2.4) * 0.78);

        float alpha = clamp((core * 0.86 + glow) * sweep * opacityScale, 0.0, 0.96);

        // Signature luminous bead riding smoothly at the comet head (PureMac logo DNA!)
        if (includeBead) {
            float beadAng = -t * speedMult;
            float2 beadPos = float2(cos(beadAng), sin(beadAng)) * ringR;
            float beadDist = length(float2(rx, ry) - beadPos);
            float beadCore = smoothstep(halfWidth * 3.1, halfWidth * 1.1, beadDist);
            float beadHalo = exp(-pow(beadDist / (halfWidth * 5.0), 2.0)) * 0.55;
            if (beadCore + beadHalo > 0.005) {
                float3 bCol = mix(colAqua, colIce, beadCore * 0.75);
                ringColor = mix(ringColor, bCol, clamp(beadCore + beadHalo, 0.0, 1.0));
                alpha = clamp(max(alpha, beadCore * 0.96 + beadHalo * 0.65) * opacityScale, 0.0, 0.98);
            }
        }

        if (alpha > 0.002) {
            outT = tr;
            outCol = float4(ringColor * alpha, alpha);
        }
    }

    // Evaluates graceful 3D depth-sorted orbital / helical vortex particles split behind or in front of the orb
    inline float4 evalParticles3D(
        float2 uv, float3 center, float radius,
        float t, float scanW, float cleanW, float successW,
        float3 colPrimary, float3 colSky, float3 colAqua, float3 colIce,
        bool drawFront
    ) {
        float3 accCol = float3(0.0);
        float accAlpha = 0.0;

        const float focal = 2.35;
        const int COUNT = 18;
        float activeCount = mix(9.0, 18.0, clamp(scanW + cleanW, 0.0, 1.0));

        for (int i = 0; i < COUNT; i++) {
            float fi = float(i);
            float visibility = smoothstep(activeCount, activeCount - 1.5, fi);
            if (visibility <= 0.01) continue;

            float seed = fi * 1.61803398875;
            float baseAng = seed * 6.2831853;
            float tilt = sin(seed * 3.17) * 0.78;

            // Calm gentle orbit in idle -> inward 3D helical vortex when cleaning!
            float life = fract(t * 0.52 + seed);
            float calmR = radius * (1.42 + 0.34 * sin(t * 0.7 + seed * 3.0));
            float vortexR = radius * mix(1.92, 0.96, life);
            float r3D = mix(calmR, vortexR, cleanW);

            float ang = baseAng + t * (0.42 + scanW * 0.75 + cleanW * (2.6 + (1.0 - life) * 2.2) + fmod(fi, 3.0) * 0.14);

            float x3 = cos(ang) * r3D;
            float y3 = sin(ang) * r3D * cos(tilt) + center.y;
            float z3 = sin(ang) * r3D * sin(tilt);

            // Depth split at sphere center plane (z > 0 is in front of orb; z <= 0 is behind orb)
            if ((drawFront && z3 <= 0.0) || (!drawFront && z3 > 0.0)) continue;

            float persp = focal / (focal - z3);
            float2 screenPt = float2(x3, y3) * persp;
            float d = length(uv - screenPt);

            float dotRadius = (0.014 + 0.007 * fmod(fi, 3.0)) * persp;
            float softDot = exp(-pow(d / dotRadius, 2.0));
            float crispCore = smoothstep(dotRadius * 1.1, dotRadius * 0.35, d);

            float vortexFade = mix(1.0, sin(life * 3.1415926), cleanW);
            float depthAlpha = drawFront ? 0.92 : 0.42;
            float pAlpha = (crispCore * 0.85 + softDot * 0.45) * depthAlpha * vortexFade * visibility * (0.58 + scanW * 0.28 + cleanW * 0.36);

            if (pAlpha > 0.004) {
                float3 pCol = (i % 3 == 0) ? colAqua : ((i % 3 == 1) ? colSky : colPrimary);
                pCol = mix(pCol, colIce, crispCore * 0.45);
                accCol += pCol * pAlpha;
                accAlpha += pAlpha;
            }
        }

        return float4(accCol, clamp(accAlpha, 0.0, 0.95));
    }

    fragment float4 liquid_orb_fragment(VertexOut in [[stage_in]], constant Uniforms &u [[buffer(0)]]) {
        float2 uv = in.uv;
        uv.x *= u.aspect;

        float t = u.time;
        float energy = clamp(u.scanWeight * 0.55 + u.cleanWeight * 1.0 + u.readyWeight * 0.25, 0.0, 1.0);

        // PureMac Logo Palette: Sapphire -> Sky -> Pure Aqua (or Emerald-Mint on completion)
        float3 colDeep    = mix(float3(0.015, 0.20, 0.72), float3(0.02, 0.38, 0.36), u.successWeight);
        float3 colPrimary = mix(float3(0.00,  0.44, 1.00), float3(0.06, 0.72, 0.54), u.successWeight);
        float3 colSky     = mix(float3(0.04,  0.66, 1.00), float3(0.08, 0.84, 0.70), u.successWeight);
        float3 colAqua    = mix(float3(0.08,  0.85, 0.78), float3(0.32, 0.96, 0.82), u.successWeight);
        float3 colIce     = float3(0.94, 0.99, 1.00);

        // Gentle levitation & breathing
        float floatY = 0.04 + sin(t * 1.35) * (0.018 + u.cleanWeight * 0.010);
        float radius = 0.515 + sin(t * 1.6) * (0.005 + u.cleanWeight * 0.010);
        float3 sphereCenter = float3(0.0, floatY, 0.0);

        // 1. Soft studio contact shadow & atmospheric glow
        float2 shadowUV = float2(uv.x * 1.12, (uv.y + 0.76) * 4.5);
        float shadowDist = length(shadowUV);
        float shadowStrength = exp(-shadowDist * shadowDist * 4.2) * (0.16 - floatY * 0.45) * mix(1.0, 0.55, u.isDark);
        float3 shadowColor = mix(float3(0.04, 0.22, 0.56), float3(0.02, 0.34, 0.32), u.successWeight);

        float2 centered = uv - float2(0.0, floatY);
        float dist2D = length(centered);
        float haloDist = max(0.0, dist2D - radius * 0.85);
        float haloAlpha = exp(-haloDist * 5.8) * (0.20 + u.scanWeight * 0.12 + u.cleanWeight * 0.18 + u.isDark * 0.10);
        float3 haloColor = mix(colSky, colAqua, 0.45 + 0.35 * sin(uv.x * 2.0 + t));

        // Soft sonar pulse ring when scanning
        float sonarRing = 0.0;
        if (u.scanWeight > 0.01) {
            float wave = fract(t * 0.42);
            float rWave = radius * (1.02 + wave * 0.68);
            sonarRing = exp(-pow((dist2D - rWave) * 26.0, 2.0)) * (1.0 - wave) * u.scanWeight * 0.52;
        }

        float4 outCol = float4(
            shadowColor * shadowStrength + haloColor * haloAlpha + colAqua * sonarRing,
            clamp(shadowStrength + haloAlpha * 0.80 + sonarRing, 0.0, 1.0)
        );

        // 2. Back-hemisphere 3D floating / vortex particles (behind orb & rings)
        float4 backParticles = evalParticles3D(uv, sphereCenter, radius, t, u.scanWeight, u.cleanWeight, u.successWeight, colPrimary, colSky, colAqua, colIce, false);
        outCol = blendOver(backParticles, outCol);

        // 3. Perspective Ray Setup
        float3 ro = float3(0.0, 0.0, 2.75);
        float3 rd = normalize(float3(uv.x, uv.y, -2.35));

        // 4. Evaluate Primary Sleek Luminous Orbital Ring (+ Secondary Ring fading in smoothly during Scan/Clean)
        float3x3 ring1Basis = rotZ(0.32) * rotX(1.18 + 0.04 * sin(t * 0.8));
        float tRing1; float4 ring1Col;
        evalSleekRing(
            ro, rd, sphereCenter, ring1Basis,
            radius * 1.48, 0.0125 + u.cleanWeight * 0.004,
            t, 1.35 + u.cleanWeight * 2.4, 0.86 + u.scanWeight * 0.10 + u.cleanWeight * 0.14,
            colSky, colAqua, colIce, true,
            tRing1, ring1Col
        );

        float tRing2 = 1e6; float4 ring2Col = float4(0.0);
        float ring2Opacity = clamp(u.scanWeight * 0.62 + u.cleanWeight * 0.82, 0.0, 0.88);
        if (ring2Opacity > 0.01) {
            float3x3 ring2Basis = rotZ(-0.56) * rotX(1.14);
            evalSleekRing(
                ro, rd, sphereCenter, ring2Basis,
                radius * 1.42, 0.010,
                -t, 1.75 + u.cleanWeight * 2.6, ring2Opacity,
                colPrimary, colSky, colIce, false,
                tRing2, ring2Col
            );
        }

        // 5. Raymarch Apple Liquid Glass 3D Sphere (Exact Snell Refraction + Silk Aurora + Softbox Specular)
        float3 roLocal = ro - sphereCenter;
        float b = dot(roLocal, rd);
        float cBound = dot(roLocal, roLocal) - (radius + 0.035) * (radius + 0.035);
        float disc = b * b - cBound;

        float tSphere = 1e6;
        float4 sphereColPremul = float4(0.0);

        if (disc >= 0.0) {
            float tHit = max(0.0, -b - sqrt(disc));
            float minD = 1e5;
            bool hit = false;
            for (int i = 0; i < 36; i++) {
                float3 p = roLocal + rd * tHit;
                float d = sphereSDF(p, radius, t, energy);
                minD = min(minD, d);
                if (d < 0.0008) {
                    hit = true;
                    break;
                }
                tHit += d * 0.88;
                if (tHit > 4.2) break;
            }

            float sphereAlpha = hit ? 1.0 : smoothstep(0.011, 0.0, minD);
            if (sphereAlpha > 0.001) {
                tSphere = tHit;
                float3 pHit = roLocal + rd * tHit;
                float3 N = calcNormal(pHit, radius, t, energy);
                float3 V = -rd;
                float NdotV = clamp(dot(N, V), 0.0, 1.0);

                // Volumetric 3D liquid aurora interior via Snell's law refraction
                float3 refractedDir = refract(rd, N, 1.0 / 1.34);
                float3x3 spin = rotY(t * (0.30 + u.cleanWeight * 0.90)) * rotX(0.24 * sin(t * 0.45));

                float3 volCol = float3(0.0);
                float volDensity = 0.0;
                const int STEPS = 18;
                float stepLen = (radius * 1.85) / float(STEPS);

                for (int s = 0; s < STEPS; s++) {
                    float marchDist = (float(s) + 0.5) * stepLen;
                    float3 sp = pHit + refractedDir * marchDist;
                    float radFrac = length(sp) / radius;
                    if (radFrac > 1.03) break;

                    float3 rp = spin * (sp / radius);
                    float f1 = fluidField(rp * 1.15, t * 0.85, u.cleanWeight * 1.25);
                    float f2 = fluidField(rp * 1.85 + float3(1.3, -0.7, 0.9), -t * 0.65, u.cleanWeight * 1.6);

                    float ribbon = smoothstep(0.32, 0.84, f1) * 0.72 + smoothstep(0.48, 0.92, f2) * 0.48;
                    float coreGlow = exp(-radFrac * radFrac * 2.2) * (0.45 + u.cleanWeight * 0.55);

                    float3 sampleCol = mix(colDeep, colPrimary, smoothstep(-0.7, 0.5, rp.y));
                    sampleCol = mix(sampleCol, colSky, smoothstep(0.25, 0.78, f1));
                    sampleCol = mix(sampleCol, colAqua, smoothstep(0.42, 0.92, f2));
                    sampleCol = mix(sampleCol, colIce, smoothstep(0.76, 0.98, f1 * f2 + coreGlow * 0.55));

                    if (u.scanWeight > 0.01) {
                        float scanY = sin(t * 2.15) * 0.78;
                        float planeGlow = exp(-pow((sp.y / radius - scanY) * 8.5, 2.0));
                        sampleCol += colIce * planeGlow * u.scanWeight * 0.95;
                        ribbon += planeGlow * u.scanWeight * 0.55;
                    }

                    float weight = (0.095 + ribbon * 0.145) * (1.0 - volDensity * 0.82);
                    volCol += sampleCol * weight;
                    volDensity = clamp(volDensity + weight * 0.78, 0.0, 1.0);
                }

                float3 baseGlass = mix(colDeep * 0.88, colPrimary, 0.35 + 0.45 * NdotV);
                float3 sphereCol = mix(baseGlass, volCol / max(volDensity, 0.32), 0.78);

                // Bottom optical caustic focus
                float causticMask = smoothstep(0.15, -0.82, N.y) * smoothstep(0.10, 0.72, NdotV);
                float causticPulse = 0.85 + 0.15 * sin(t * 1.9 + N.x * 3.0);
                sphereCol += mix(colAqua, colIce, 0.35) * causticMask * 0.46 * causticPulse;

                // Studio Softbox Key Reflection + Rim + Fresnel Dispersion
                float3 R = reflect(-V, N);
                float3 softboxDir = normalize(float3(-0.46, 0.62, 0.63));
                float softboxSpec = smoothstep(0.84, 0.965, dot(R, softboxDir)) * 0.62;
                float broadSheen  = pow(max(0.0, dot(N, softboxDir)), 10.0) * 0.24;

                float3 rimLightDir = normalize(float3(0.62, -0.45, 0.64));
                float rimSpec = pow(max(0.0, dot(R, rimLightDir)), 18.0) * 0.34;

                float fresnel = pow(1.0 - NdotV, 3.2);
                float3 fresnelTint = mix(colAqua, colIce, smoothstep(0.0, 0.75, N.y * 0.5 + 0.5));
                fresnelTint.r += fresnel * 0.08 * max(0.0, -N.x);
                fresnelTint.b += fresnel * 0.12 * max(0.0,  N.x);

                sphereCol += colIce * (softboxSpec + broadSheen);
                sphereCol += colAqua * rimSpec;
                sphereCol = mix(sphereCol, fresnelTint, fresnel * 0.72);

                float topRim = pow(1.0 - NdotV, 5.0) * smoothstep(-0.2, 0.85, N.y);
                sphereCol += colIce * topRim * 0.42;

                sphereCol = clamp(sphereCol / (1.0 + sphereCol * 0.14), 0.0, 1.0);
                sphereColPremul = float4(sphereCol * sphereAlpha, sphereAlpha);
            }
        }

        // 6. Exact Back-to-Front 3D Depth Compositing for Rings + Liquid Glass Sphere
        float4 layers[3] = { ring1Col, ring2Col, sphereColPremul };
        float  depths[3] = { tRing1,   tRing2,   tSphere };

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

        // 7. Front-hemisphere 3D floating / vortex particles passing cleanly IN FRONT of the glass sphere
        float4 frontParticles = evalParticles3D(uv, sphereCenter, radius, t, u.scanWeight, u.cleanWeight, u.successWeight, colPrimary, colSky, colAqua, colIce, true);
        outCol = blendOver(frontParticles, outCol);

        return outCol;
    }
    """
}
