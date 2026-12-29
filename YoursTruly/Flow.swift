import SwiftUI
import MetalKit

extension Color {
    init(rgb: Int) {
        self.init(red: Double(rgb >> 16) / 255,
                  green: Double(rgb >> 8 & 255) / 255,
                  blue: Double(rgb & 255) / 255)
    }
}

struct Palette: Equatable {
    let theme: String
    let dark: Bool

    var paper: Color { Color(rgb: base) }
    var ink: Color { Color(rgb: dark ? 0xFCF8FF : 0x1E1926) }
    var accent: Color {
        switch theme {
        case "Sage": return Color(rgb: dark ? 0xBCF4E2 : 0x174D45)
        case "Indigo": return Color(rgb: dark ? 0xD8D7FF : 0x373471)
        default: return Color(rgb: dark ? 0xFFCEDD : 0x702342)
        }
    }

    var base: Int {
        switch theme {
        case "Sage": return dark ? 0x081D23 : 0xEBF7EE
        case "Indigo": return dark ? 0x11112D : 0xF0EFFF
        default: return dark ? 0x1F0F21 : 0xFFF2EF
        }
    }

    var pigments: (Int, Int, Int) {
        switch theme {
        case "Sage": return (0x25AF93, 0x69C8DE, 0x9DD78F)
        case "Indigo": return (0x7263FF, 0x61B6F9, 0xDA88EF)
        default: return (0xF26394, 0xFF9964, 0xAA73F0)
        }
    }

    var gradient: LinearGradient {
        let (a, b, c) = pigments
        return LinearGradient(colors: [Color(rgb: a), Color(rgb: b), Color(rgb: c)], startPoint: .topLeading, endPoint: .bottomTrailing)
    }
}

final class FlowInput {
    private(set) var point = SIMD2<Float>(repeating: 0.5)
    private(set) var touched: CFTimeInterval = -.infinity

    func touch(_ location: CGPoint, in size: CGSize) {
        guard size.width > 0, size.height > 0 else { return }
        point = SIMD2(Float(location.x / size.width), Float(location.y / size.height))
        touched = CACurrentMediaTime()
    }
}

enum RibbonShader {
    static let source = """
    #include <metal_stdlib>
    using namespace metal;

    struct Params {
        float4 frame;
        float4 touch;
        float4 step;
        float4 paper;
        float4 a;
        float4 b;
        float4 c;
    };

    vertex float4 fullscreen(uint id [[vertex_id]]) {
        return float4(id == 1 ? 3.0 : -1.0, id == 2 ? 3.0 : -1.0, 0.0, 1.0);
    }

    float hashPoint(float2 p) {
        float3 q = fract(p.xyx * .1031f);
        q += dot(q, q.yzx + 33.33f);
        return fract((q.x + q.y) * q.z);
    }

    float noiseAt(float2 p) {
        float2 i = floor(p), f = fract(p);
        f = f * f * (3.0f - 2.0f * f);
        return mix(mix(hashPoint(i), hashPoint(i + float2(1, 0)), f.x),
                   mix(hashPoint(i + float2(0, 1)), hashPoint(i + 1.0f), f.x), f.y);
    }

    float field(float2 p) {
        float n = 0.0f;
        float amplitude = .5f;
        for (int i = 0; i < 3; ++i) {
            n += amplitude * noiseAt(p);
            p = float2x2(float2(.8f, -.6f), float2(.6f, .8f)) * p * 2.03f + float2(7.1f, 3.7f);
            amplitude *= .5f;
        }
        return n;
    }

    constexpr sampler linearClamp(coord::normalized, address::clamp_to_edge, filter::linear);

    kernel void advect(texture2d<half, access::sample> last [[texture(0)]],
                       texture2d<half, access::write> next [[texture(1)]],
                       constant Params &u [[buffer(0)]], uint2 pixel [[thread_position_in_grid]]) {
        float2 uv = (float2(pixel) + .5f) / float2(next.get_width(), next.get_height());
        float2 aspect = u.frame.xy / min(u.frame.x, u.frame.y);
        float dt = u.step.z;
        float t = u.frame.z * .055f;
        float2 p = (uv - .5f) * aspect;
        float n = field(p * 1.6f + float2(3.7f + t, 8.1f - t * .6f));
        float3 state = 0.0f;
        if (u.step.w > .5f) {
            float2 velocity = float2(last.sample(linearClamp, uv).xy);
            float2 back = uv - velocity * dt / aspect;
            state = float3(last.sample(linearClamp, back).xyz);
            state.xy *= exp(-dt * 1.85f);
            state.z *= exp(-dt * 1.18f);
        }
        float2 stroke = (u.touch.xy - u.step.xy) * aspect;
        float2 local = (uv - u.step.xy) * aspect;
        float along = saturate(dot(local, stroke) / max(dot(stroke, stroke), .000001f));
        float2 d = local - stroke * along;
        float radius = dot(d, d);
        float influence = exp(-radius * 43.0f) * u.touch.z;
        float2 swirl = float2(-d.y, d.x) * (4.4f + n * 4.0f);
        float2 impulse = clamp(stroke / max(dt, .001f), -1.0f, 1.0f) * .55f;
        state.xy = mix(state.xy, swirl + impulse, influence * (1.0f - exp(-dt * 19.0f)));
        state.z = mix(state.z, 1.0f, influence * (1.0f - exp(-dt * 11.0f)));
        next.write(half4(half3(state), half(n)), pixel);
    }

    fragment half4 ribbons(float4 position [[position]], constant Params &u [[buffer(0)]],
                           texture2d<half, access::sample> grid [[texture(0)]]) {
        float2 uv = position.xy / u.frame.xy;
        float2 aspect = u.frame.xy / min(u.frame.x, u.frame.y);
        float4 fluid = float4(grid.sample(linearClamp, uv));
        float2 p = (uv - .5f) * aspect;
        float dye = fluid.z;
        p -= fluid.xy * .22f;
        float t = u.frame.z * .055f;
        p.y = -p.y;
        p = float2x2(float2(.887f, .462f), float2(-.462f, .887f)) * p;
        p += float2(2.28f, 1.35f) + u.touch.w * float2(.08f, -.035f);
        float2 warp = float2(fluid.w, float(grid.sample(linearClamp, 1.0f - uv).w));
        warp += float2(dye * .37f, -dye * .23f);
        float2 q = p + .68f * (warp - .45f);
        float flow = q.x * 2.0f + q.y * 1.1f + .52f * sin(q.y * 2.1f + t) + warp.y;
        float fold = .5f + .5f * sin(flow * 3.2f + t * .6f);
        float light = fold * fold * fold;
        float edge = light * light;
        edge *= edge;
        edge *= edge;
        float lower = .5f + .5f * sin(q.y * 1.7f - q.x * .6f + 2.3f);
        float3 tint = mix(u.a.rgb, u.b.rgb, smoothstep(.12f, .78f, warp.x));
        tint = mix(tint, u.c.rgb, lower * .73f);
        float current = .5f + .5f * sin(4.5f * q.y - 2.5f * q.x + warp.y * 4.0f - t);
        float veil = current * current * current;
        tint = mix(tint, mix(u.c.rgb, u.b.rgb, current), .34f * veil + .42f * dye);
        float2 reading = (uv - .5f) * float2(1.4f, 3.9f);
        float quiet = 1.0f - .70f * exp(-dot(reading, reading));
        float intensity = min(.88f, .07f + quiet * (.11f + .53f * light + .20f * veil + .36f * dye)) * u.frame.w;
        if (u.paper.r > .5f) {
            float detail = (.24f * light + .12f * veil + .32f * dye) * quiet;
            intensity = min(.86f, intensity + u.frame.w * (detail - .05f));
        }
        float3 color = mix(u.paper.rgb, tint, intensity);
        color += (.062f * edge + .075f * dye) * quiet * mix(u.b.rgb, u.c.rgb, lower);
        color += (hashPoint(position.xy) - .5f) * .011f;
        return half4(half3(color), 1.0h);
    }
    """

    struct Pipelines {
        let render: MTLRenderPipelineState
        let simulate: MTLComputePipelineState
    }

    static func pipeline(_ device: MTLDevice) throws -> Pipelines {
        let library = try device.makeLibrary(source: source, options: nil)
        let descriptor = MTLRenderPipelineDescriptor()
        descriptor.vertexFunction = library.makeFunction(name: "fullscreen")
        descriptor.fragmentFunction = library.makeFunction(name: "ribbons")
        descriptor.colorAttachments[0].pixelFormat = .bgra8Unorm
        guard let function = library.makeFunction(name: "advect") else { throw CocoaError(.coderInvalidValue) }
        return try Pipelines(render: device.makeRenderPipelineState(descriptor: descriptor),
                             simulate: device.makeComputePipelineState(function: function))
    }

    static let cached = Task.detached(priority: .userInitiated) { () -> Pipelines? in
        guard let device = MTLCreateSystemDefaultDevice() else { return nil }
        return try? pipeline(device)
    }
}

private struct Parameters {
    var frame = SIMD4<Float>.zero
    var touch = SIMD4<Float>.zero
    var step = SIMD4<Float>.zero
    var paper = SIMD4<Float>.zero
    var a = SIMD4<Float>.zero
    var b = SIMD4<Float>.zero
    var c = SIMD4<Float>.zero

    mutating func set(_ palette: Palette) {
        func rgb(_ value: Int) -> SIMD4<Float> {
            SIMD4(Float(value >> 16), Float(value >> 8 & 255), Float(value & 255), 255) / 255
        }
        paper = rgb(palette.base)
        let pigments = palette.pigments
        a = rgb(pigments.0)
        b = rgb(pigments.1)
        c = rgb(pigments.2)
    }
}

private final class RibbonView: MTKView {
    override func layoutSubviews() {
        super.layoutSubviews()
        let area = bounds.width * bounds.height
        guard area > 0 else { return }
        let scale = min(1.25, sqrt(420000 / area))
        let target = CGSize(width: (bounds.width * scale).rounded(), height: (bounds.height * scale).rounded())
        if drawableSize != target {
            drawableSize = target
            if isPaused { setNeedsDisplay() }
        }
    }
}

struct Flow: UIViewRepresentable {
    let palette: Palette
    let input: FlowInput
    let page: Int
    let active: Bool
    let still: Bool
    let contrast: Bool

    func makeCoordinator() -> Renderer { Renderer(input: input) }

    func makeUIView(context: Context) -> MTKView {
        let view = RibbonView(frame: .zero, device: MTLCreateSystemDefaultDevice())
        view.isPaused = true
        view.autoResizeDrawable = false
        view.enableSetNeedsDisplay = true
        view.framebufferOnly = true
        view.isUserInteractionEnabled = false
        view.isOpaque = false
        view.backgroundColor = .clear
        view.delegate = context.coordinator
        context.coordinator.prepare(view)
        return view
    }

    func updateUIView(_ view: MTKView, context: Context) {
        context.coordinator.configure(view, flow: self)
    }

    static func dismantleUIView(_ view: MTKView, coordinator: Renderer) {
        view.isPaused = true
        view.delegate = nil
    }

    @MainActor
    final class Renderer: NSObject, MTKViewDelegate {
        let input: FlowInput
        private var pipeline: RibbonShader.Pipelines?
        private var grids: [MTLTexture] = []
        private var validGrid = false
        private var queue: MTLCommandQueue?
        private var params = Parameters()
        private var previous: CFTimeInterval?
        private var elapsed: Float = 0
        private var pointer = SIMD2<Float>(repeating: 0.5)
        private var pressure: Float = 0
        private var phase: Float = 0
        private var target: Float = 0
        private var running = false
        private var strength: Float = 1
        private var palette: Palette?

        init(input: FlowInput) { self.input = input }

        func prepare(_ view: MTKView) {
            guard let device = view.device else { return }
            queue = device.makeCommandQueue()
            let descriptor = MTLTextureDescriptor.texture2DDescriptor(pixelFormat: .rgba16Float, width: 144, height: 288, mipmapped: false)
            descriptor.usage = [.shaderRead, .shaderWrite]
            descriptor.storageMode = .private
            grids = (0..<2).compactMap { _ in device.makeTexture(descriptor: descriptor) }
            guard grids.count == 2 else { return }
            Task { [weak self, weak view] in
                let state = await RibbonShader.cached.value
                guard let self, let view, let state else { return }
                self.pipeline = state
                self.setPlayback(view)
            }
        }

        func configure(_ view: MTKView, flow: Flow) {
            let nextStrength: Float = flow.contrast ? 0.35 : flow.palette.dark ? 0.76 : 0.83
            let animate = flow.active && !flow.still
            target = Float(flow.page)
            guard palette != flow.palette || running != animate || nextStrength != strength else { return }
            palette = flow.palette
            params.set(flow.palette)
            strength = nextStrength
            running = animate
            setPlayback(view)
        }

        private func setPlayback(_ view: MTKView) {
            previous = nil
            view.isPaused = !running || pipeline == nil
            view.enableSetNeedsDisplay = view.isPaused
            if view.isPaused { view.setNeedsDisplay() }
        }

        func mtkView(_ view: MTKView, drawableSizeWillChange size: CGSize) {}

        func draw(in view: MTKView) {
            guard let pipeline, let queue, let buffer = queue.makeCommandBuffer(),
                  let pass = view.currentRenderPassDescriptor, let drawable = view.currentDrawable,
                  let compute = buffer.makeComputeCommandEncoder() else { return }
            let now = CACurrentMediaTime()
            let dt = Float(min(now - (previous ?? now), 0.08))
            previous = now
            let engaged = running && now - input.touched < 0.22
            let rate = engaged || pressure > 0.04 || abs(target - phase) > 0.01 ? 60 : 20
            if view.preferredFramesPerSecond != rate { view.preferredFramesPerSecond = rate }
            if pressure < 0.01 && engaged { pointer = input.point }
            let start = pointer
            if running {
                elapsed += dt
                pointer += (input.point - pointer) * (1 - exp(-dt * 15))
                pressure += ((engaged ? 1 : 0) - pressure) * (1 - exp(-dt * (engaged ? 12 : 4)))
                phase += (target - phase) * (1 - exp(-dt * 3))
            }
            let size = view.drawableSize
            params.frame = SIMD4(Float(size.width), Float(size.height), elapsed, strength)
            params.touch = SIMD4(pointer.x, pointer.y, pressure, phase)
            params.step = SIMD4(start.x, start.y, running ? dt : 0, validGrid ? 1 : 0)
            compute.setComputePipelineState(pipeline.simulate)
            compute.setBytes(&params, length: MemoryLayout<Parameters>.stride, index: 0)
            compute.setTexture(grids[0], index: 0)
            compute.setTexture(grids[1], index: 1)
            compute.dispatchThreadgroups(MTLSize(width: grids[1].width / 8, height: grids[1].height / 8, depth: 1),
                                         threadsPerThreadgroup: MTLSize(width: 8, height: 8, depth: 1))
            compute.endEncoding()
            guard let encoder = buffer.makeRenderCommandEncoder(descriptor: pass) else { return }
            encoder.setRenderPipelineState(pipeline.render)
            encoder.setFragmentTexture(grids[1], index: 0)
            encoder.setFragmentBytes(&params, length: MemoryLayout<Parameters>.stride, index: 0)
            encoder.drawPrimitives(type: .triangle, vertexStart: 0, vertexCount: 3)
            encoder.endEncoding()
            buffer.present(drawable)
            buffer.commit()
            grids.swapAt(0, 1)
            validGrid = true
        }
    }
}
