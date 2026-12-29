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

/// Studio-grade real-time Metal 3D Raymarched Apple Liquid Glass Sphere.
/// Renders true Snell's-law glass refraction, volumetric 3D silk aurora interior, curved studio softbox
/// reflections, Schlick Fresnel dispersion, bottom glass caustics, and grounded ambient shadow at 60-120fps.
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
        size: CGFloat = 224,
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
            if MetalOrbRenderer.isSupported {
                MetalOrbView(mode: mode, isDark: colorScheme == .dark)
                    .allowsHitTesting(false)
            } else {
                fallbackOrb
            }

            centerOverlay(orbSize: size * 0.62)
                .allowsHitTesting(false)
        }
        .frame(width: size, height: size)
        .animation(PureMacMotion.smooth, value: mode)
    }

    @ViewBuilder
    private func centerOverlay(orbSize: CGFloat) -> some View {
        if mode == .completed {
            Path { p in
                let w = orbSize * 0.30
                let h = orbSize * 0.21
                p.move(to: CGPoint(x: 0, y: h * 0.52))
                p.addLine(to: CGPoint(x: w * 0.38, y: h))
                p.addLine(to: CGPoint(x: w, y: 0))
            }
            .stroke(Color.white, style: StrokeStyle(lineWidth: 4.2, lineCap: .round, lineJoin: .round))
            .frame(width: orbSize * 0.30, height: orbSize * 0.21)
            .shadow(color: Color(red: 0.0, green: 0.22, blue: 0.28).opacity(0.28), radius: 6, y: 2)
            .transition(.scale(scale: 0.65).combined(with: .opacity))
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
                        .foregroundStyle(Color.white.opacity(0.90))
                        .lineLimit(1)
                        .minimumScaleFactor(0.75)
                }
            }
            .padding(.horizontal, orbSize * 0.16)
            .shadow(color: Color(red: 0.0, green: 0.14, blue: 0.42).opacity(0.32), radius: 6, y: 1)
        } else if let centerIcon {
            SolarIconView(centerIcon, size: orbSize * 0.32, color: .white)
                .shadow(color: Color(red: 0.0, green: 0.14, blue: 0.42).opacity(0.24), radius: 6, y: 2)
        }
    }

    private var fallbackOrb: some View {
        Circle()
            .fill(
                RadialGradient(
                    colors: [PureMacTheme.logoAqua, PureMacTheme.logoSky, PureMacTheme.logoBlue],
                    center: UnitPoint(x: 0.34, y: 0.28),
                    startRadius: 4,
                    endRadius: size * 0.38
                )
            )
            .frame(width: size * 0.62, height: size * 0.62)
            .shadow(color: PureMacTheme.logoBlue.opacity(0.28), radius: 20, y: 10)
    }
}

// MARK: - Real-Time Metal 3D Liquid Glass Orb Engine

private struct OrbUniforms {
    var time: Float
    var scanWeight: Float
    var cleanWeight: Float
    var successWeight: Float
    var readyWeight: Float
    var isDark: Float
    var aspect: Float
    var padding: Float
}

private struct MetalOrbView: NSViewRepresentable {
    let mode: Cleaning3DMode
    let isDark: Bool

    func makeCoordinator() -> MetalOrbRenderer {
        MetalOrbRenderer()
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
private final class MetalOrbRenderer: NSObject, MTKViewDelegate {
    private static let sharedDevice: MTLDevice? = MTLCreateSystemDefaultDevice()
    private static let sharedPipeline: MTLRenderPipelineState? = {
        guard let dev = MetalOrbRenderer.sharedDevice,
              let library = try? dev.makeLibrary(source: MetalOrbRenderer.shaderSource, options: nil),
              let vFunc = library.makeFunction(name: "orb_vertex"),
              let fFunc = library.makeFunction(name: "orb_fragment") else {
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

    static var isSupported: Bool { MetalOrbRenderer.sharedPipeline != nil }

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
        self.device = MetalOrbRenderer.sharedDevice
        self.commandQueue = MetalOrbRenderer.sharedDevice?.makeCommandQueue()
        self.pipelineState = MetalOrbRenderer.sharedPipeline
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

        // Smooth exponential weight interpolation between states (zero jarring jumps!)
        let smooth = 1.0 - exp(-dt * 4.5)
        scanWeight += ((targetMode == .scanning ? 1.0 : 0.0) - scanWeight) * smooth
        cleanWeight += ((targetMode == .cleaning ? 1.0 : 0.0) - cleanWeight) * smooth
        successWeight += ((targetMode == .completed ? 1.0 : 0.0) - successWeight) * smooth
        readyWeight += ((targetMode == .ready ? 1.0 : 0.0) - readyWeight) * smooth

        // Time advances smoothly at mode-appropriate energy speed
        let speed: Float = 0.68 + readyWeight * 0.24 + scanWeight * 0.95 + cleanWeight * 2.25
        accumTime += dt * speed

        let size = view.drawableSize
        let aspect = size.height > 0 ? Float(size.width / size.height) : 1.0

        var uniforms = OrbUniforms(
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
        encoder.setFragmentBytes(&uniforms, length: MemoryLayout<OrbUniforms>.stride, index: 0)
        encoder.drawPrimitives(type: .triangle, vertexStart: 0, vertexCount: 6)
        encoder.endEncoding()
        cmdBuf.present(drawable)
        cmdBuf.commit()
    }

    // MARK: - Physically Inspired Apple Liquid Glass 3D Sphere MSL Shader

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

    vertex VertexOut orb_vertex(uint vid [[vertex_id]]) {
        const float2 pos[6] = {
            float2(-1.0, -1.0), float2( 1.0, -1.0), float2(-1.0,  1.0),
            float2(-1.0,  1.0), float2( 1.0, -1.0), float2( 1.0,  1.0)
        };
        VertexOut out;
        out.position = float4(pos[vid], 0.0, 1.0);
        out.uv = pos[vid];
        return out;
    }

    inline float3x3 rotY(float a) {
        float c = cos(a), s = sin(a);
        return float3x3(float3(c, 0, -s), float3(0, 1, 0), float3(s, 0, c));
    }

    inline float3x3 rotX(float a) {
        float c = cos(a), s = sin(a);
        return float3x3(float3(1, 0, 0), float3(0, c, s), float3(0, -s, c));
    }

    // Ultra-smooth organic 3D trigonometric fluid field (infinitely C-infinity smooth, zero grid artifacts)
    inline float fluidField(float3 p, float t, float swirl) {
        // Helical vortex twist around vertical axis when cleaning
        float twist = swirl * (2.6 - length(p.xz) * 1.4);
        float c = cos(twist + p.y * swirl * 2.2);
        float s = sin(twist + p.y * swirl * 2.2);
        float3 q = float3(p.x * c - p.z * s, p.y, p.x * s + p.z * c);

        // Domain-warped 3D silk waves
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

    // Subtle organic liquid glass surface displacement
    inline float sphereSDF(float3 p, float r, float t, float energy) {
        float d = length(p) - r;
        float disp = sin(p.x * 5.2 + t * 1.3) * cos(p.y * 4.8 - t * 1.1) * sin(p.z * 5.0 + t * 0.9);
        return d + disp * (0.004 + energy * 0.014);
    }

    inline float3 calcNormal(float3 p, float r, float t, float energy) {
        const float e = 0.0025;
        float3 n = float3(
            sphereSDF(p + float3(e, 0, 0), r, t, energy) - sphereSDF(p - float3(e, 0, 0), r, t, energy),
            sphereSDF(p + float3(0, e, 0), r, t, energy) - sphereSDF(p - float3(0, e, 0), r, t, energy),
            sphereSDF(p + float3(0, 0, e), r, t, energy) - sphereSDF(p - float3(0, 0, e), r, t, energy)
        );
        return normalize(n);
    }

    fragment float4 orb_fragment(VertexOut in [[stage_in]], constant Uniforms &u [[buffer(0)]]) {
        float2 uv = in.uv;
        uv.x *= u.aspect;

        float t = u.time;
        float energy = clamp(u.scanWeight * 0.55 + u.cleanWeight * 1.0 + u.readyWeight * 0.25, 0.0, 1.0);

        // PureMac Logo Palette: Sapphire -> Sky -> Pure Aqua (or Emerald-Aqua on success)
        float3 colDeep    = mix(float3(0.015, 0.20, 0.72), float3(0.02, 0.36, 0.36), u.successWeight);
        float3 colPrimary = mix(float3(0.00,  0.44, 1.00), float3(0.06, 0.72, 0.54), u.successWeight);
        float3 colSky     = mix(float3(0.04,  0.66, 1.00), float3(0.08, 0.83, 0.70), u.successWeight);
        float3 colAqua    = mix(float3(0.08,  0.84, 0.77), float3(0.32, 0.96, 0.80), u.successWeight);
        float3 colIce     = float3(0.92, 0.98, 1.00);

        // Gentle levitation vertical offset
        float floatY = 0.055 + sin(t * 1.35) * (0.020 + u.cleanWeight * 0.012);
        float radius = 0.625 + sin(t * 1.6) * (0.006 + u.cleanWeight * 0.012);

        // 1. Grounded soft studio contact shadow below the hovering glass sphere
        float2 shadowUV = float2(uv.x * 1.05, (uv.y + 0.74) * 4.2);
        float shadowDist = length(shadowUV);
        float shadowStrength = exp(-shadowDist * shadowDist * 3.8) * (0.20 - floatY * 0.55) * mix(1.0, 0.65, u.isDark);
        float3 shadowColor = mix(float3(0.04, 0.22, 0.56), float3(0.02, 0.34, 0.32), u.successWeight);

        // 2. Soft atmospheric volumetric glow around the sphere
        float2 centered = uv - float2(0.0, floatY);
        float dist2D = length(centered);
        float haloDist = max(0.0, dist2D - radius * 0.88);
        float haloAlpha = exp(-haloDist * 5.8) * (0.22 + u.scanWeight * 0.12 + u.cleanWeight * 0.18 + u.isDark * 0.10);
        float3 haloColor = mix(colSky, colAqua, 0.45 + 0.35 * sin(uv.x * 2.0 + t));

        // Expanding soft sonar light ring outside sphere when scanning
        float sonarRing = 0.0;
        if (u.scanWeight > 0.01) {
            float wave = fract(t * 0.42);
            float rWave = radius * (0.98 + wave * 0.56);
            float ringBand = exp(-pow((dist2D - rWave) * 26.0, 2.0));
            sonarRing = ringBand * (1.0 - wave) * u.scanWeight * 0.55;
        }

        // Accumulate background premultiplied layers (shadow + halo + sonar)
        float3 bgPremul = shadowColor * shadowStrength + haloColor * haloAlpha + colAqua * sonarRing;
        float bgAlpha = clamp(shadowStrength + haloAlpha * 0.82 + sonarRing, 0.0, 1.0);

        // 3. Perspective Ray Setup for 3D Raymarched Crystal Sphere
        float3 ro = float3(0.0, -floatY, 2.55);
        float3 rd = normalize(float3(uv.x, uv.y - floatY, -2.15));

        // Analytic bounding sphere check for fast antialiasing & early-out
        float b = dot(ro, rd);
        float cBound = dot(ro, ro) - (radius + 0.04) * (radius + 0.04);
        float disc = b * b - cBound;

        if (disc < 0.0) {
            return float4(bgPremul, bgAlpha);
        }

        // Raymarch deformed liquid glass sphere surface
        float tHit = max(0.0, -b - sqrt(disc));
        float minD = 1e5;
        bool hit = false;
        for (int i = 0; i < 36; i++) {
            float3 p = ro + rd * tHit;
            float d = sphereSDF(p, radius, t, energy);
            minD = min(minD, d);
            if (d < 0.0008) {
                hit = true;
                break;
            }
            tHit += d * 0.88;
            if (tHit > 4.0) break;
        }

        // Crisp Retina anti-aliased silhouette alpha
        float sphereAlpha = hit ? 1.0 : smoothstep(0.011, 0.0, minD);
        if (sphereAlpha <= 0.001) {
            return float4(bgPremul, bgAlpha);
        }

        float3 pHit = ro + rd * tHit;
        float3 N = calcNormal(pHit, radius, t, energy);
        float3 V = -rd;
        float NdotV = clamp(dot(N, V), 0.0, 1.0);

        // 4. Real Snell's Law Refraction into Volumetric 3D Liquid Aurora Interior
        float3 refractedDir = refract(rd, N, 1.0 / 1.34);
        float3x3 spin = rotY(t * (0.28 + u.cleanWeight * 0.85)) * rotX(0.24 * sin(t * 0.45));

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

            // Silk ribbon ridge concentration inside the liquid crystal
            float ribbon = smoothstep(0.32, 0.84, f1) * 0.72 + smoothstep(0.48, 0.92, f2) * 0.48;
            float coreGlow = exp(-radFrac * radFrac * 2.2) * (0.45 + u.cleanWeight * 0.55);

            // Height + depth tinted PureMac sapphire -> sky -> aqua -> ice palette
            float3 sampleCol = mix(colDeep, colPrimary, smoothstep(-0.7, 0.5, rp.y));
            sampleCol = mix(sampleCol, colSky, smoothstep(0.25, 0.78, f1));
            sampleCol = mix(sampleCol, colAqua, smoothstep(0.42, 0.92, f2));
            sampleCol = mix(sampleCol, colIce, smoothstep(0.76, 0.98, f1 * f2 + coreGlow * 0.55));

            // Scanning mode: crisp luminous 3D volumetric light plane sweeping vertically inside glass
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

        // Rich physical glass base color combining deep sapphire core + volumetric silk aurora
        float3 baseGlass = mix(colDeep * 0.88, colPrimary, 0.35 + 0.45 * NdotV);
        float3 sphereCol = mix(baseGlass, volCol / max(volDensity, 0.32), 0.78);

        // 5. Optical Bottom Caustic Concentration (light focused through curved crystal lens)
        float causticMask = smoothstep(0.15, -0.82, N.y) * smoothstep(0.10, 0.72, NdotV);
        float causticPulse = 0.85 + 0.15 * sin(t * 1.9 + N.x * 3.0);
        sphereCol += mix(colAqua, colIce, 0.35) * causticMask * 0.46 * causticPulse;

        // 6. Photorealistic Apple Studio Glass Reflections (Key Softbox + Top Rim + Fresnel)
        float3 R = reflect(-V, N);

        // Curved studio softbox reflection (upper-left key light — signature Apple glass look!)
        float3 softboxDir = normalize(float3(-0.46, 0.62, 0.63));
        float sbDot = dot(R, softboxDir);
        float softboxSpec = smoothstep(0.84, 0.965, sbDot) * 0.62;
        float broadSheen  = pow(max(0.0, dot(N, softboxDir)), 10.0) * 0.24;

        // Secondary subtle cool studio rim highlight on lower-right edge
        float3 rimLightDir = normalize(float3(0.62, -0.45, 0.64));
        float rimSpec = pow(max(0.0, dot(R, rimLightDir)), 18.0) * 0.34;

        // Schlick Fresnel grazing reflection with subtle optical chromatic prism tint
        float fresnel = pow(1.0 - NdotV, 3.2);
        float3 fresnelTint = mix(colAqua, colIce, smoothstep(0.0, 0.75, N.y * 0.5 + 0.5));
        // Subtle prism warmth/coolness on grazing edge
        fresnelTint.r += fresnel * 0.08 * max(0.0, -N.x);
        fresnelTint.b += fresnel * 0.12 * max(0.0,  N.x);

        sphereCol += colIce * (softboxSpec + broadSheen);
        sphereCol += colAqua * rimSpec;
        sphereCol = mix(sphereCol, fresnelTint, fresnel * 0.72);

        // Crisp delicate top-edge glass bevel glow
        float topRim = pow(1.0 - NdotV, 5.0) * smoothstep(-0.2, 0.85, N.y);
        sphereCol += colIce * topRim * 0.42;

        // Subtle clean tone-mapping curve to keep highlights pearlescent and never clipped/harsh
        sphereCol = sphereCol / (1.0 + sphereCol * 0.14);
        sphereCol = clamp(sphereCol, 0.0, 1.0);

        // Composite anti-aliased sphere cleanly over atmospheric glow & grounded shadow (premultiplied)
        float3 outRGB = sphereCol * sphereAlpha + bgPremul * (1.0 - sphereAlpha);
        float outA = sphereAlpha + bgAlpha * (1.0 - sphereAlpha);

        return float4(outRGB, outA);
    }
    """
}
