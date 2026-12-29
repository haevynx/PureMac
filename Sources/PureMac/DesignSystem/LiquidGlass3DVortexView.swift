import AppKit
import Metal
import MetalKit
import SwiftUI

/// Pure frameless real-time 120Hz Metal 3D Raymarched Apple Liquid Glass Vortex Sphere.
/// Zero flat icons, zero 2D rings — pure Snell-refracted liquid aurora inside optical crystal glass,
/// with a 3D volumetric light-plane scan wave in scanning mode and a 3D helical whirlpool in cleaning mode.
public struct LiquidGlass3DVortexView: View {
    public let isCleaning: Bool
    public let size: CGFloat

    @Environment(\.colorScheme) private var colorScheme

    public init(isCleaning: Bool, size: CGFloat = 176) {
        self.isCleaning = isCleaning
        self.size = size
    }

    public var body: some View {
        Group {
            if MetalVortexSphereRenderer.isSupported {
                MetalVortexSphereView(isCleaning: isCleaning, isDark: colorScheme == .dark)
                    .allowsHitTesting(false)
            } else {
                Circle()
                    .fill(
                        RadialGradient(
                            colors: isCleaning
                                ? [PureMacTheme.logoAqua, PureMacTheme.emerald, PureMacTheme.logoBlue]
                                : [PureMacTheme.logoAqua, PureMacTheme.logoSky, PureMacTheme.logoBlue],
                            center: UnitPoint(x: 0.34, y: 0.28),
                            startRadius: 4,
                            endRadius: size * 0.44
                        )
                    )
                    .frame(width: size * 0.72, height: size * 0.72)
                    .shadow(color: PureMacTheme.logoBlue.opacity(0.28), radius: 20, y: 10)
            }
        }
        .frame(width: size, height: size)
    }
}

private struct VortexUniforms {
    var time: Float
    var cleanWeight: Float
    var isDark: Float
    var aspect: Float
}

private struct MetalVortexSphereView: NSViewRepresentable {
    let isCleaning: Bool
    let isDark: Bool

    func makeCoordinator() -> MetalVortexSphereRenderer {
        MetalVortexSphereRenderer()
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
        view.preferredFramesPerSecond = 120
        view.wantsLayer = true
        view.layer?.isOpaque = false
        view.layer?.backgroundColor = NSColor.clear.cgColor
        context.coordinator.update(isCleaning: isCleaning, isDark: isDark)
        return view
    }

    func updateNSView(_ nsView: MTKView, context: Context) {
        context.coordinator.update(isCleaning: isCleaning, isDark: isDark)
    }
}

@MainActor
private final class MetalVortexSphereRenderer: NSObject, MTKViewDelegate {
    private static let sharedDevice: MTLDevice? = MTLCreateSystemDefaultDevice()
    private static let sharedPipeline: MTLRenderPipelineState? = {
        guard let dev = MetalVortexSphereRenderer.sharedDevice,
              let library = try? dev.makeLibrary(source: MetalVortexSphereRenderer.shaderSource, options: nil),
              let vFunc = library.makeFunction(name: "vortex_vertex"),
              let fFunc = library.makeFunction(name: "vortex_fragment") else {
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

    static var isSupported: Bool { MetalVortexSphereRenderer.sharedPipeline != nil }

    let device: MTLDevice?
    private let commandQueue: MTLCommandQueue?
    private let pipelineState: MTLRenderPipelineState?

    private var targetCleaning: Bool = false
    private var isDark: Bool = false
    private var lastTimestamp: CFTimeInterval = CACurrentMediaTime()
    private var accumTime: Float = 0.0
    private var cleanWeight: Float = 0.0

    override init() {
        self.device = MetalVortexSphereRenderer.sharedDevice
        self.commandQueue = MetalVortexSphereRenderer.sharedDevice?.makeCommandQueue()
        self.pipelineState = MetalVortexSphereRenderer.sharedPipeline
        super.init()
    }

    func update(isCleaning: Bool, isDark: Bool) {
        self.targetCleaning = isCleaning
        self.isDark = isDark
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
        cleanWeight += ((targetCleaning ? 1.0 : 0.0) - cleanWeight) * smooth
        accumTime += dt * (1.45 + cleanWeight * 1.65)

        let size = view.drawableSize
        let aspect = size.height > 0 ? Float(size.width / size.height) : 1.0

        var uniforms = VortexUniforms(
            time: accumTime,
            cleanWeight: cleanWeight,
            isDark: isDark ? 1.0 : 0.0,
            aspect: aspect
        )

        guard let cmdBuf = commandQueue.makeCommandBuffer(),
              let encoder = cmdBuf.makeRenderCommandEncoder(descriptor: descriptor) else {
            return
        }

        encoder.setRenderPipelineState(pipelineState)
        encoder.setFragmentBytes(&uniforms, length: MemoryLayout<VortexUniforms>.stride, index: 0)
        encoder.drawPrimitives(type: .triangle, vertexStart: 0, vertexCount: 6)
        encoder.endEncoding()
        cmdBuf.present(drawable)
        cmdBuf.commit()
    }

    private static let shaderSource: String = """
    #include <metal_stdlib>
    using namespace metal;

    struct Uniforms {
        float time;
        float cleanWeight;
        float isDark;
        float aspect;
    };

    struct VertexOut {
        float4 position [[position]];
        float2 uv;
    };

    vertex VertexOut vortex_vertex(uint vid [[vertex_id]]) {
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

    inline float fluidField(float3 p, float t, float swirl) {
        float twist = swirl * (2.6 - length(p.xz) * 1.4);
        float c = cos(twist + p.y * swirl * 2.2);
        float s = sin(twist + p.y * swirl * 2.2);
        float3 q = float3(p.x * c - p.z * s, p.y, p.x * s + p.z * c);

        float3 w = q * 2.15;
        w += 0.42 * float3(sin(q.y * 2.7 + t * 0.95), cos(q.z * 2.5 - t * 0.85), sin(q.x * 2.6 + t * 0.75));
        w += 0.24 * float3(cos(w.z * 3.1 - t * 1.15), sin(w.x * 3.3 + t * 1.05), cos(w.y * 2.9 - t * 0.90));
        float v = sin(w.x) * cos(w.y) + sin(w.y * 1.25 - w.z * 0.9) * 0.65;
        return 0.5 + 0.5 * sin(v * 2.4 + t * 0.45);
    }

    inline float sphereSDF(float3 p, float r, float t, float cleanW) {
        float d = length(p) - r;
        float disp = sin(p.x * 5.2 + t * 1.3) * cos(p.y * 4.8 - t * 1.1) * sin(p.z * 5.0 + t * 0.9);
        return d + disp * (0.010 + cleanW * 0.012);
    }

    inline float3 calcNormal(float3 p, float r, float t, float cleanW) {
        const float e = 0.0025;
        return normalize(float3(
            sphereSDF(p + float3(e, 0, 0), r, t, cleanW) - sphereSDF(p - float3(e, 0, 0), r, t, cleanW),
            sphereSDF(p + float3(0, e, 0), r, t, cleanW) - sphereSDF(p - float3(0, e, 0), r, t, cleanW),
            sphereSDF(p + float3(0, 0, e), r, t, cleanW) - sphereSDF(p - float3(0, 0, e), r, t, cleanW)
        ));
    }

    fragment float4 vortex_fragment(VertexOut in [[stage_in]], constant Uniforms &u [[buffer(0)]]) {
        float2 uv = in.uv;
        uv.x *= u.aspect;
        float t = u.time;

        float3 colDeep    = mix(float3(0.015, 0.20, 0.72), float3(0.02, 0.36, 0.36), u.cleanWeight);
        float3 colPrimary = mix(float3(0.00,  0.44, 1.00), float3(0.06, 0.72, 0.54), u.cleanWeight);
        float3 colSky     = mix(float3(0.04,  0.66, 1.00), float3(0.08, 0.84, 0.70), u.cleanWeight);
        float3 colAqua    = mix(float3(0.08,  0.85, 0.78), float3(0.32, 0.96, 0.82), u.cleanWeight);
        float3 colIce     = float3(0.94, 0.99, 1.00);

        float floatY = 0.04 + sin(t * 1.35) * 0.022;
        float radius = 0.62 + sin(t * 1.65) * 0.012;

        float2 shadowUV = float2(uv.x * 1.08, (uv.y + 0.75) * 4.4);
        float shadowDist = length(shadowUV);
        float shadowStrength = exp(-shadowDist * shadowDist * 4.0) * (0.18 - floatY * 0.45) * mix(1.0, 0.55, u.isDark);
        float3 shadowColor = mix(float3(0.04, 0.22, 0.56), float3(0.02, 0.36, 0.34), u.cleanWeight);

        float2 centered = uv - float2(0.0, floatY);
        float dist2D = length(centered);
        float haloDist = max(0.0, dist2D - radius * 0.86);
        float haloAlpha = exp(-haloDist * 5.6) * (0.28 + u.cleanWeight * 0.08 + u.isDark * 0.10);
        float3 haloColor = mix(colSky, colAqua, 0.45 + 0.35 * sin(uv.x * 2.0 + t));

        float wave = fract(t * 0.38);
        float rWave = radius * (0.98 + wave * 0.58);
        float sonarRing = exp(-pow((dist2D - rWave) * 26.0, 2.0)) * (1.0 - wave) * 0.48;

        float3 bgPremul = shadowColor * shadowStrength + haloColor * haloAlpha + colAqua * sonarRing;
        float bgAlpha = clamp(shadowStrength + haloAlpha * 0.80 + sonarRing, 0.0, 1.0);

        float3 ro = float3(0.0, -floatY, 2.55);
        float3 rd = normalize(float3(uv.x, uv.y - floatY, -2.15));

        float b = dot(ro, rd);
        float cBound = dot(ro, ro) - (radius + 0.04) * (radius + 0.04);
        float disc = b * b - cBound;
        if (disc < 0.0) return float4(bgPremul, bgAlpha);

        float tHit = max(0.0, -b - sqrt(disc));
        float minD = 1e5;
        bool hit = false;
        for (int i = 0; i < 36; i++) {
            float3 p = ro + rd * tHit;
            float d = sphereSDF(p, radius, t, u.cleanWeight);
            minD = min(minD, d);
            if (d < 0.0008) { hit = true; break; }
            tHit += d * 0.88;
            if (tHit > 4.0) break;
        }

        float sphereAlpha = hit ? 1.0 : smoothstep(0.011, 0.0, minD);
        if (sphereAlpha <= 0.001) return float4(bgPremul, bgAlpha);

        float3 pHit = ro + rd * tHit;
        float3 N = calcNormal(pHit, radius, t, u.cleanWeight);
        float3 V = -rd;
        float NdotV = clamp(dot(N, V), 0.0, 1.0);

        float3 refractedDir = refract(rd, N, 1.0 / 1.34);
        float3x3 spin = rotY(t * (0.45 + u.cleanWeight * 0.75)) * rotX(0.24 * sin(t * 0.5));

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
            float f1 = fluidField(rp * 1.15, t * 0.85, 0.35 + u.cleanWeight * 1.1);
            float f2 = fluidField(rp * 1.85 + float3(1.3, -0.7, 0.9), -t * 0.65, 0.45 + u.cleanWeight * 1.35);

            float ribbon = smoothstep(0.32, 0.84, f1) * 0.72 + smoothstep(0.48, 0.92, f2) * 0.48;
            float coreGlow = exp(-radFrac * radFrac * 2.2) * (0.48 + u.cleanWeight * 0.45);

            float3 sampleCol = mix(colDeep, colPrimary, smoothstep(-0.7, 0.5, rp.y));
            sampleCol = mix(sampleCol, colSky, smoothstep(0.25, 0.78, f1));
            sampleCol = mix(sampleCol, colAqua, smoothstep(0.42, 0.92, f2));
            sampleCol = mix(sampleCol, colIce, smoothstep(0.76, 0.98, f1 * f2 + coreGlow * 0.55));

            // 3D volumetric scanning light plane sweeping through the crystal glass
            float scanY = sin(t * 1.85) * 0.78;
            float planeGlow = exp(-pow((sp.y / radius - scanY) * 8.5, 2.0)) * (1.0 - u.cleanWeight * 0.55);
            sampleCol += colIce * planeGlow * 0.88;
            ribbon += planeGlow * 0.48;

            float weight = (0.095 + ribbon * 0.145) * (1.0 - volDensity * 0.82);
            volCol += sampleCol * weight;
            volDensity = clamp(volDensity + weight * 0.78, 0.0, 1.0);
        }

        float3 baseGlass = mix(colDeep * 0.88, colPrimary, 0.35 + 0.45 * NdotV);
        float3 sphereCol = mix(baseGlass, volCol / max(volDensity, 0.32), 0.78);

        float causticMask = smoothstep(0.15, -0.82, N.y) * smoothstep(0.10, 0.72, NdotV);
        sphereCol += mix(colAqua, colIce, 0.35) * causticMask * 0.46;

        float3 R = reflect(-V, N);
        float3 softboxDir = normalize(float3(-0.46, 0.62, 0.63));
        float softboxSpec = smoothstep(0.84, 0.965, dot(R, softboxDir)) * 0.62;
        float broadSheen  = pow(max(0.0, dot(N, softboxDir)), 10.0) * 0.24;

        float3 rimLightDir = normalize(float3(0.62, -0.45, 0.64));
        float rimSpec = pow(max(0.0, dot(R, rimLightDir)), 18.0) * 0.34;

        float fresnel = pow(1.0 - NdotV, 3.2);
        float3 fresnelTint = mix(colAqua, colIce, smoothstep(0.0, 0.75, N.y * 0.5 + 0.5));

        sphereCol += colIce * (softboxSpec + broadSheen);
        sphereCol += colAqua * rimSpec;
        sphereCol = mix(sphereCol, fresnelTint, fresnel * 0.72);
        sphereCol += colIce * pow(1.0 - NdotV, 5.0) * smoothstep(-0.2, 0.85, N.y) * 0.42;

        sphereCol = clamp(sphereCol / (1.0 + sphereCol * 0.14), 0.0, 1.0);
        float3 outRGB = sphereCol * sphereAlpha + bgPremul * (1.0 - sphereAlpha);
        float outA = sphereAlpha + bgAlpha * (1.0 - sphereAlpha);
        return float4(outRGB, outA);
    }
    """
}
