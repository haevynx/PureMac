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

/// Real-time Metal 3D Raymarched Apple Liquid Glass Planet surrounded by 3 delicate tilted
/// orbital paths and 4 true 3D raytraced orbiting mini-planets/moons with exact Z-depth occlusion.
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
        size: CGFloat = 252,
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
            if MetalOrbitalSystemRenderer.isSupported {
                MetalOrbitalSystemView(mode: mode, isDark: colorScheme == .dark)
                    .allowsHitTesting(false)
            } else {
                fallbackOrb
            }

            centerOverlay(orbDiameter: size * 0.44)
                .allowsHitTesting(false)
        }
        .frame(width: size, height: size)
        .animation(PureMacMotion.smooth, value: mode)
    }

    @ViewBuilder
    private func centerOverlay(orbDiameter: CGFloat) -> some View {
        if mode == .completed {
            Path { p in
                let w = orbDiameter * 0.36
                let h = orbDiameter * 0.25
                p.move(to: CGPoint(x: 0, y: h * 0.52))
                p.addLine(to: CGPoint(x: w * 0.38, y: h))
                p.addLine(to: CGPoint(x: w, y: 0))
            }
            .stroke(Color.white, style: StrokeStyle(lineWidth: 4.2, lineCap: .round, lineJoin: .round))
            .frame(width: orbDiameter * 0.36, height: orbDiameter * 0.25)
            .shadow(color: Color(red: 0.0, green: 0.20, blue: 0.26).opacity(0.32), radius: 6, y: 2)
            .transition(.scale(scale: 0.65).combined(with: .opacity))
        } else if let centerValue {
            VStack(spacing: 1) {
                Text(centerValue)
                    .font(.system(size: orbDiameter * 0.30, weight: .bold, design: .rounded))
                    .foregroundStyle(.white)
                    .lineLimit(1)
                    .minimumScaleFactor(0.55)
                    .monospacedDigit()
                    .contentTransition(.numericText())
                if let centerCaption {
                    Text(centerCaption)
                        .font(.system(size: max(9.5, orbDiameter * 0.11), weight: .semibold))
                        .foregroundStyle(Color.white.opacity(0.92))
                        .lineLimit(1)
                        .minimumScaleFactor(0.75)
                }
            }
            .padding(.horizontal, orbDiameter * 0.12)
            .shadow(color: Color(red: 0.0, green: 0.12, blue: 0.38).opacity(0.38), radius: 6, y: 1)
        } else if let centerIcon {
            SolarIconView(centerIcon, size: orbDiameter * 0.36, color: .white)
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
                    endRadius: size * 0.34
                )
            )
            .frame(width: size * 0.44, height: size * 0.44)
            .shadow(color: PureMacTheme.logoBlue.opacity(0.28), radius: 20, y: 10)
    }
}

// MARK: - Real-Time Metal 3D Planetary Orbital System Engine

private struct OrbitalSystemUniforms {
    var time: Float
    var scanWeight: Float
    var cleanWeight: Float
    var successWeight: Float
    var readyWeight: Float
    var isDark: Float
    var aspect: Float
    var padding: Float
}

private struct MetalOrbitalSystemView: NSViewRepresentable {
    let mode: Cleaning3DMode
    let isDark: Bool

    func makeCoordinator() -> MetalOrbitalSystemRenderer {
        MetalOrbitalSystemRenderer()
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
private final class MetalOrbitalSystemRenderer: NSObject, MTKViewDelegate {
    private static let sharedDevice: MTLDevice? = MTLCreateSystemDefaultDevice()
    private static let sharedPipeline: MTLRenderPipelineState? = {
        guard let dev = MetalOrbitalSystemRenderer.sharedDevice,
              let library = try? dev.makeLibrary(source: MetalOrbitalSystemRenderer.shaderSource, options: nil),
              let vFunc = library.makeFunction(name: "orbital_vertex"),
              let fFunc = library.makeFunction(name: "orbital_fragment") else {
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

    static var isSupported: Bool { MetalOrbitalSystemRenderer.sharedPipeline != nil }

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
        self.device = MetalOrbitalSystemRenderer.sharedDevice
        self.commandQueue = MetalOrbitalSystemRenderer.sharedDevice?.makeCommandQueue()
        self.pipelineState = MetalOrbitalSystemRenderer.sharedPipeline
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

        let smooth = 1.0 - exp(-dt * 4.2)
        scanWeight += ((targetMode == .scanning ? 1.0 : 0.0) - scanWeight) * smooth
        cleanWeight += ((targetMode == .cleaning ? 1.0 : 0.0) - cleanWeight) * smooth
        successWeight += ((targetMode == .completed ? 1.0 : 0.0) - successWeight) * smooth
        readyWeight += ((targetMode == .ready ? 1.0 : 0.0) - readyWeight) * smooth

        let speed: Float = 0.62 + readyWeight * 0.25 + scanWeight * 1.05 + cleanWeight * 2.45
        accumTime += dt * speed

        let size = view.drawableSize
        let aspect = size.height > 0 ? Float(size.width / size.height) : 1.0

        var uniforms = OrbitalSystemUniforms(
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
        encoder.setFragmentBytes(&uniforms, length: MemoryLayout<OrbitalSystemUniforms>.stride, index: 0)
        encoder.drawPrimitives(type: .triangle, vertexStart: 0, vertexCount: 6)
        encoder.endEncoding()
        cmdBuf.present(drawable)
        cmdBuf.commit()
    }

    // MARK: - Raymarched Apple Liquid Glass Planet + 3 Orbital Paths + 4 Raytraced 3D Orbiting Mini-Planets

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

    vertex VertexOut orbital_vertex(uint vid [[vertex_id]]) {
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

    // Smooth 3D liquid aurora silk field inside the central planet
    inline float fluidField(float3 p, float t, float swirl) {
        float twist = swirl * (2.6 - length(p.xz) * 1.4);
        float c = cos(twist + p.y * swirl * 2.2);
        float s = sin(twist + p.y * swirl * 2.2);
        float3 q = float3(p.x * c - p.z * s, p.y, p.x * s + p.z * c);

        float3 w = q * 2.2;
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
        return d + disp * (0.003 + energy * 0.011);
    }

    inline float3 calcNormal(float3 p, float r, float t, float energy) {
        const float e = 0.0022;
        return normalize(float3(
            sphereSDF(p + float3(e, 0, 0), r, t, energy) - sphereSDF(p - float3(e, 0, 0), r, t, energy),
            sphereSDF(p + float3(0, e, 0), r, t, energy) - sphereSDF(p - float3(0, e, 0), r, t, energy),
            sphereSDF(p + float3(0, 0, e), r, t, energy) - sphereSDF(p - float3(0, 0, e), r, t, energy)
        ));
    }

    // Evaluates a sleek anti-aliased 3D orbital track ring
    inline void evalOrbitTrack(
        float3 ro, float3 rd, float3 center,
        float3x3 basis, float orbitR, float halfWidth,
        float moonAngle, float opacityScale,
        float3 colPrimary, float3 colAqua, float3 colIce,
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

        float radialDiff = abs(dist - orbitR);
        if (radialDiff > halfWidth * 5.0) return;

        float ang = atan2(ry, rx);
        // Subtle luminous comet tail trailing smoothly behind the orbiting mini-planet
        float dAng = fmod(moonAngle - ang + 6.2831853 * 4.0, 6.2831853);
        float tail = exp(-dAng * 0.95);
        float trackBase = 0.28 + 0.72 * tail;

        float core = exp(-pow(radialDiff / halfWidth, 2.0));
        float glow = exp(-pow(radialDiff / (halfWidth * 2.8), 2.0)) * 0.28;

        float3 rCol = mix(colPrimary, colAqua, 0.45 + 0.55 * tail);
        rCol = mix(rCol, colIce, core * tail * 0.72);

        float alpha = clamp((core * 0.78 + glow) * trackBase * opacityScale, 0.0, 0.90);
        if (alpha > 0.002) {
            outT = tr;
            outCol = float4(rCol * alpha, alpha);
        }
    }

    // Raytraces a photorealistic 3D Liquid Glass Mini-Planet orbiting around the central planet
    inline void evalMiniPlanet(
        float3 ro, float3 rd,
        float3 moonCenter, float moonR,
        float3 colDark, float3 colMid, float3 colBright, float3 colIce,
        float3 sunDir,
        thread float &outT, thread float4 &outCol
    ) {
        outT = 1e6;
        outCol = float4(0.0);

        float3 oc = ro - moonCenter;
        float b = dot(oc, rd);
        float c = dot(oc, oc) - moonR * moonR;
        float disc = b * b - c;

        // Soft luminous aura tightly hugging each mini-planet
        float closestDist = sqrt(max(0.0, dot(oc, oc) - b * b));
        if (disc < 0.0) {
            if (closestDist < moonR * 1.95 && -b > 0.0) {
                float glow = exp(-pow((closestDist - moonR * 0.85) / (moonR * 0.58), 2.0)) * 0.30;
                if (glow > 0.004) {
                    outT = max(0.01, -b);
                    outCol = float4(colBright * glow, glow);
                }
            }
            return;
        }

        float tHit = -b - sqrt(disc);
        if (tHit <= 0.0) return;

        float3 pHit = ro + rd * tHit;
        float3 N = normalize(pHit - moonCenter);
        float3 V = -rd;
        float NdotV = clamp(dot(N, V), 0.0, 1.0);

        // Smooth Retina anti-aliased edge
        float aa = smoothstep(moonR, moonR - 0.0065, closestDist);

        // 3D studio planet shading: sunlit hemisphere + soft ambient + glossy glass softbox + Fresnel rim
        float NdotL = dot(N, sunDir);
        float diff = smoothstep(-0.25, 0.92, NdotL);
        float3 baseCol = mix(colDark, colMid, 0.28 + 0.72 * diff);
        baseCol = mix(baseCol, colBright, smoothstep(0.30, 0.95, diff) * 0.75);

        // Crisp specular reflection & glass Fresnel edge
        float3 R = reflect(-V, N);
        float spec = smoothstep(0.82, 0.96, dot(R, sunDir)) * 0.75 + pow(max(0.0, dot(N, sunDir)), 12.0) * 0.30;
        float fresnel = pow(1.0 - NdotV, 2.8);

        // Subtle bottom caustic bounce inside the mini-planet glass
        float caustic = smoothstep(0.15, -0.80, N.y) * smoothstep(0.10, 0.70, NdotV) * 0.38;

        float3 col = baseCol + colBright * caustic + colIce * spec;
        col = mix(col, mix(colBright, colIce, 0.55), fresnel * 0.68);
        col = clamp(col / (1.0 + col * 0.12), 0.0, 1.0);

        outT = tHit;
        outCol = float4(col * aa, aa);
    }

    fragment float4 orbital_fragment(VertexOut in [[stage_in]], constant Uniforms &u [[buffer(0)]]) {
        float2 uv = in.uv;
        uv.x *= u.aspect;

        float t = u.time;
        float energy = clamp(u.scanWeight * 0.55 + u.cleanWeight * 1.0 + u.readyWeight * 0.25, 0.0, 1.0);

        // PureMac Logo Palette (Sapphire -> Sky -> Pure Aqua -> Emerald-Mint on completion)
        float3 colDeep    = mix(float3(0.015, 0.20, 0.74), float3(0.02, 0.38, 0.36), u.successWeight);
        float3 colPrimary = mix(float3(0.00,  0.44, 1.00), float3(0.06, 0.72, 0.54), u.successWeight);
        float3 colSky     = mix(float3(0.04,  0.67, 1.00), float3(0.08, 0.84, 0.70), u.successWeight);
        float3 colAqua    = mix(float3(0.08,  0.86, 0.78), float3(0.32, 0.96, 0.82), u.successWeight);
        float3 colIce     = float3(0.94, 0.99, 1.00);
        // Subtle complementary violet-sapphire accent for the 4th mini-planet
        float3 colIndigo  = mix(float3(0.28,  0.44, 1.00), float3(0.14, 0.80, 0.68), u.successWeight);

        float floatY = 0.03 + sin(t * 1.25) * (0.016 + u.cleanWeight * 0.008);
        float R = 0.435 + sin(t * 1.55) * (0.005 + u.cleanWeight * 0.010);
        float3 center = float3(0.0, floatY, 0.0);

        // Key studio sun light (upper-left front)
        float3 sunDir = normalize(float3(-0.50, 0.62, 0.60));

        // 1. Soft studio ambient glow & subtle grounded shadow
        float2 shadowUV = float2(uv.x * 1.15, (uv.y + 0.79) * 4.8);
        float shadowDist = length(shadowUV);
        float shadowStrength = exp(-shadowDist * shadowDist * 4.4) * (0.14 - floatY * 0.40) * mix(1.0, 0.50, u.isDark);
        float3 shadowColor = mix(float3(0.04, 0.22, 0.56), float3(0.02, 0.34, 0.32), u.successWeight);

        float2 centered = uv - float2(0.0, floatY);
        float dist2D = length(centered);
        float haloDist = max(0.0, dist2D - R * 0.82);
        float haloAlpha = exp(-haloDist * 5.8) * (0.19 + u.scanWeight * 0.12 + u.cleanWeight * 0.16 + u.isDark * 0.10);
        float3 haloColor = mix(colSky, colAqua, 0.45 + 0.35 * sin(uv.x * 2.0 + t));

        // Expanding sonar wave when scanning
        float sonarRing = 0.0;
        if (u.scanWeight > 0.01) {
            float wave = fract(t * 0.44);
            float rWave = R * (1.05 + wave * 1.05);
            sonarRing = exp(-pow((dist2D - rWave) * 26.0, 2.0)) * (1.0 - wave) * u.scanWeight * 0.50;
        }

        float4 outCol = float4(
            shadowColor * shadowStrength + haloColor * haloAlpha + colAqua * sonarRing,
            clamp(shadowStrength + haloAlpha * 0.78 + sonarRing, 0.0, 1.0)
        );

        // 2. Perspective Camera Ray
        float3 ro = float3(0.0, 0.0, 2.85);
        float3 rd = normalize(float3(uv.x, uv.y, -2.42));

        // Pull orbits subtly tighter during high-energy cleaning vortex!
        float orbitPull = 1.0 - u.cleanWeight * 0.10;

        // 3. Define 3 Harmonious 3D Orbital Planes & 4 Orbiting 3D Mini-Planets
        float3x3 basis1 = rotZ(0.28)  * rotX(1.18);
        float3x3 basis2 = rotZ(-0.46) * rotX(1.12);
        float3x3 basis3 = rotZ(0.68)  * rotX(1.24);

        float orbitR1 = 0.72 * orbitPull;
        float orbitR2 = 0.80 * orbitPull;
        float orbitR3 = 0.64 * orbitPull;

        float ang1 = -0.35 + t * 0.92;
        float ang2 =  2.15 - t * 0.72;
        float ang3 =  0.95 + t * 1.24;
        float ang4 =  ang3 + 3.1415926; // Counter-balancing moon on inner orbit 3

        // Evaluate 3 delicate translucent orbital tracks
        float tR1, tR2, tR3;
        float4 cR1, cR2, cR3;
        evalOrbitTrack(ro, rd, center, basis1, orbitR1, 0.0095, ang1, 0.78 + energy * 0.18, colSky,     colAqua, colIce, tR1, cR1);
        evalOrbitTrack(ro, rd, center, basis2, orbitR2, 0.0085, ang2, 0.62 + energy * 0.24, colPrimary, colSky,  colIce, tR2, cR2);
        evalOrbitTrack(ro, rd, center, basis3, orbitR3, 0.0075, ang3, 0.48 + energy * 0.26, colSky,     colAqua, colIce, tR3, cR3);

        // Compute 3D world positions of the 4 orbiting mini-planets along their exact orbital tracks
        float3 u1 = normalize(basis1 * float3(1, 0, 0)), v1 = normalize(basis1 * float3(0, 1, 0));
        float3 u2 = normalize(basis2 * float3(1, 0, 0)), v2 = normalize(basis2 * float3(0, 1, 0));
        float3 u3 = normalize(basis3 * float3(1, 0, 0)), v3 = normalize(basis3 * float3(0, 1, 0));

        float3 mPos1 = center + (u1 * cos(ang1) + v1 * sin(ang1)) * orbitR1;
        float3 mPos2 = center + (u2 * cos(ang2) + v2 * sin(ang2)) * orbitR2;
        float3 mPos3 = center + (u3 * cos(ang3) + v3 * sin(ang3)) * orbitR3;
        float3 mPos4 = center + (u3 * cos(ang4) + v3 * sin(ang4)) * orbitR3;

        // Raytrace all 4 3D Liquid Glass Mini-Planets
        float tM1, tM2, tM3, tM4;
        float4 cM1, cM2, cM3, cM4;
        // Moon 1: Largest Pure Aqua Crystal Planet
        evalMiniPlanet(ro, rd, mPos1, 0.068, colPrimary, colAqua, colIce,    colIce, sunDir, tM1, cM1);
        // Moon 2: Medium Sapphire-Sky Planet
        evalMiniPlanet(ro, rd, mPos2, 0.055, colDeep,    colPrimary, colSky, colIce, sunDir, tM2, cM2);
        // Moon 3: Petite Ice-Aqua Pearl Moon
        evalMiniPlanet(ro, rd, mPos3, 0.043, colSky,     colAqua, colIce,    colIce, sunDir, tM3, cM3);
        // Moon 4: Accent Indigo-Sky Mini-Moon
        evalMiniPlanet(ro, rd, mPos4, 0.036, colDeep,    colIndigo, colSky,  colIce, sunDir, tM4, cM4);

        // 4. Raymarch Central Apple Liquid Glass 3D Planet
        float3 roLocal = ro - center;
        float b = dot(roLocal, rd);
        float cBound = dot(roLocal, roLocal) - (R + 0.03) * (R + 0.03);
        float disc = b * b - cBound;

        float tSphere = 1e6;
        float4 cSphere = float4(0.0);

        if (disc >= 0.0) {
            float tHit = max(0.0, -b - sqrt(disc));
            float minD = 1e5;
            bool hit = false;
            for (int i = 0; i < 36; i++) {
                float3 p = roLocal + rd * tHit;
                float d = sphereSDF(p, R, t, energy);
                minD = min(minD, d);
                if (d < 0.0008) {
                    hit = true;
                    break;
                }
                tHit += d * 0.88;
                if (tHit > 4.2) break;
            }

            float sphereAlpha = hit ? 1.0 : smoothstep(0.010, 0.0, minD);
            if (sphereAlpha > 0.001) {
                tSphere = tHit;
                float3 pHit = roLocal + rd * tHit;
                float3 N = calcNormal(pHit, R, t, energy);
                float3 V = -rd;
                float NdotV = clamp(dot(N, V), 0.0, 1.0);

                // Volumetric 3D liquid aurora interior via Snell refraction
                float3 refractedDir = refract(rd, N, 1.0 / 1.34);
                float3x3 spin = rotY(t * (0.34 + u.cleanWeight * 0.95)) * rotX(0.22 * sin(t * 0.45));

                float3 volCol = float3(0.0);
                float volDensity = 0.0;
                const int STEPS = 16;
                float stepLen = (R * 1.85) / float(STEPS);

                for (int s = 0; s < STEPS; s++) {
                    float marchDist = (float(s) + 0.5) * stepLen;
                    float3 sp = pHit + refractedDir * marchDist;
                    float radFrac = length(sp) / R;
                    if (radFrac > 1.03) break;

                    float3 rp = spin * (sp / R);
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
                        float planeGlow = exp(-pow((sp.y / R - scanY) * 8.5, 2.0));
                        sampleCol += colIce * planeGlow * u.scanWeight * 0.95;
                        ribbon += planeGlow * u.scanWeight * 0.55;
                    }

                    float weight = (0.105 + ribbon * 0.155) * (1.0 - volDensity * 0.82);
                    volCol += sampleCol * weight;
                    volDensity = clamp(volDensity + weight * 0.80, 0.0, 1.0);
                }

                float3 baseGlass = mix(colDeep * 0.88, colPrimary, 0.35 + 0.45 * NdotV);
                float3 sphereCol = mix(baseGlass, volCol / max(volDensity, 0.32), 0.78);

                // Bottom lens caustic glow
                float causticMask = smoothstep(0.15, -0.82, N.y) * smoothstep(0.10, 0.72, NdotV);
                float causticPulse = 0.85 + 0.15 * sin(t * 1.9 + N.x * 3.0);
                sphereCol += mix(colAqua, colIce, 0.35) * causticMask * 0.46 * causticPulse;

                // Apple Studio Softbox Key Reflection + Rim + Fresnel
                float3 Rref = reflect(-V, N);
                float softboxSpec = smoothstep(0.84, 0.965, dot(Rref, sunDir)) * 0.62;
                float broadSheen  = pow(max(0.0, dot(N, sunDir)), 10.0) * 0.24;

                float3 rimLightDir = normalize(float3(0.62, -0.45, 0.64));
                float rimSpec = pow(max(0.0, dot(Rref, rimLightDir)), 18.0) * 0.34;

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
                cSphere = float4(sphereCol * sphereAlpha, sphereAlpha);
            }
        }

        // 5. Exact Back-to-Front 3D Depth Compositing across ALL 8 Objects (3 Rings + 4 Mini-Planets + Central Planet)
        float4 layers[8] = { cR1, cR2, cR3, cSphere, cM1, cM2, cM3, cM4 };
        float  depths[8] = { tR1, tR2, tR3, tSphere, tM1, tM2, tM3, tM4 };

        for (int i = 0; i < 7; i++) {
            for (int j = i + 1; j < 8; j++) {
                if (depths[i] < depths[j]) {
                    float td = depths[i]; depths[i] = depths[j]; depths[j] = td;
                    float4 tc = layers[i]; layers[i] = layers[j]; layers[j] = tc;
                }
            }
        }

        for (int i = 0; i < 8; i++) {
            if (depths[i] < 1e5 && layers[i].a > 0.001) {
                outCol = blendOver(layers[i], outCol);
            }
        }

        return outCol;
    }
    """
}
