import SwiftUI
import MetalKit

nonisolated enum SurfaceFit {
    static func normalize(_ samples:[SIMD3<Float>]) -> [SIMD3<Float>] {
        guard let first = samples.first else { return [] }
        let lo = samples.reduce(first,simd_min)
        let hi = samples.reduce(first,simd_max)
        return samples.map { p in
            var q = SIMD3<Float>(repeating:0.5)
            for i in 0..<3 where hi[i] > lo[i] { q[i] = (p[i]-lo[i])/(hi[i]-lo[i]) }
            return q
        }
    }
    // n counts cells. The default has 48 × 48 vertices including both endpoints.
    // Mesh w is nearest XY distance squared (0...2). Negative tags identify
    // the axes (-1), observed points (-2) and selected points (-3).
    static func mesh(_ samples:[SIMD3<Float>], resolution n:Int = 47) -> [SIMD4<Float>] {
        guard samples.count >= 3, n > 0 else { return [] }
        var grid = [SIMD4<Float>]()
        for j in 0...n {
            for i in 0...n {
                let x = Float(i)/Float(n), y = Float(j)/Float(n)
                var sum:Float = 0, weight:Float = 0, nearest = Float.infinity
                for p in samples {
                    let dx = p.x-x, dy = p.y-y
                    let d2 = dx*dx + dy*dy
                    nearest = min(nearest,d2)
                    let w = 1/(0.006 + d2)
                    sum += w*w*p.z
                    weight += w*w
                }
                grid.append(SIMD4(x,y,min(1,max(0,sum/weight)),nearest))
            }
        }
        var triangles = [SIMD4<Float>]()
        triangles.reserveCapacity(n*n*6)
        for j in 0..<n {
            for i in 0..<n {
                let a = j*(n+1)+i, b = a+n+1
                for k in [a,a+1,b,b,a+1,b+1] { triangles.append(grid[k]) }
            }
        }
        return triangles
    }
}

@MainActor final class SurfaceGPU {
    static let shared = try? SurfaceGPU()
    let device:MTLDevice
    let queue:MTLCommandQueue
    let pipeline:MTLRenderPipelineState
    let depth:MTLDepthStencilState
    let markerDepth:MTLDepthStencilState
    init() throws {
        guard let gpu = MTLCreateSystemDefaultDevice(), let commands = gpu.makeCommandQueue() else { throw CocoaError(.featureUnsupported) }
        device = gpu
        queue = commands
        let lib = try gpu.makeLibrary(source:"""
        #include <metal_stdlib>
        using namespace metal;
        struct V { float4 pos [[position]]; float4 uv; float radius [[point_size]]; };
        vertex V project(uint id [[vertex_id]], const device float4 *p [[buffer(0)]], constant float4 &c [[buffer(1)]]) {
            float4 s = p[id];
            float3 v = s.xyz - 0.5;
            float a = v.x*cos(c.x)-v.y*sin(c.x);
            float b = v.x*sin(c.x)+v.y*cos(c.x);
            float h = v.z*0.72;
            float2 screen = float2(a,b*sin(c.y)+h*cos(c.y));
            V out;
            out.pos = float4(screen*float2(c.w,1)*c.z,0.5+0.48*(b*cos(c.y)-h*sin(c.y)),1);
            out.uv = s;
            out.radius = s.w < -2.5 ? 14 : 6;
            return out;
        }
        fragment float4 shade(V in [[stage_in]], constant float4 &accent [[buffer(0)]]) {
            float t = in.uv.z;
            float3 cold = float3(0.045,0.20,0.52);
            float3 mid = float3(0.01,0.83,0.80);
            float3 hot = float3(1,0.63,0.16);
            float3 color = mix(mix(cold,mid,smoothstep(0.0,0.6,t)),hot,smoothstep(0.56,1.0,t));
            if(accent.w > 0.5) color = mix(accent.xyz * (0.18 + 0.82*t),float3(1),0.45*t*t*t);
            if(in.uv.w < -1.5) return float4(in.uv.w < -2.5 ? float3(1,0.5,0.02) : float3(0.92,1,1),1);
            if(in.uv.w < -0.1) return float4(0.12,0.22,0.26,1);
            float sparse = smoothstep(0.15*0.15,0.35*0.35,in.uv.w);
            float2 uv = in.uv.xy * 24;
            float2 line = abs(fract(uv+0.5)-0.5)/max(fwidth(uv),float2(0.001));
            float mesh = 1-smoothstep(0.1,0.95,min(line.x,line.y));
            float3 lit = color*(0.54+0.42*mesh)+0.12*mesh;
            return float4(mix(lit,float3(0.055,0.07,0.085),0.90*sparse),1);
        }
        """,options:nil)
        let descriptor = MTLRenderPipelineDescriptor()
        descriptor.vertexFunction = lib.makeFunction(name:"project")
        descriptor.fragmentFunction = lib.makeFunction(name:"shade")
        descriptor.colorAttachments[0].pixelFormat = .bgra8Unorm
        descriptor.depthAttachmentPixelFormat = .depth32Float
        pipeline = try gpu.makeRenderPipelineState(descriptor:descriptor)
        let z = MTLDepthStencilDescriptor()
        z.depthCompareFunction = .lessEqual
        z.isDepthWriteEnabled = true
        guard let d = gpu.makeDepthStencilState(descriptor:z) else { throw CocoaError(.featureUnsupported) }
        depth = d
        // Draw observations over the fitted surface without modifying its depth buffer.
        z.depthCompareFunction = .always
        z.isDepthWriteEnabled = false
        guard let markers = gpu.makeDepthStencilState(descriptor:z) else { throw CocoaError(.featureUnsupported) }
        markerDepth = markers
    }
}

final class SurfaceCanvas: MTKView {
    private let grid: [SIMD4<Float>] = {
        var lines = [SIMD4<Float>]()
        for i in 0...5 {
            let f = Float(i)/5
            lines += [SIMD4(f,0,0,-1),SIMD4(f,1,0,-1),SIMD4(0,f,0,-1),SIMD4(1,f,0,-1)]
        }
        lines += [SIMD4(0,0,0,-1),SIMD4(0,0,1,-1)]
        return lines
    }()
    var samples = [SIMD3<Float>]()
    var buffer:MTLBuffer?
    var count = 0
    var meshResolution = 0
    var meshTask:Task<Void,Never>?
    var points = [SIMD4<Float>]()
    var camera = SIMD4<Float>(0.7,0.54,1.4,1)
    var wire = false
    var visible = true
    var accent = SIMD4<Float>.zero
    override func draw(_ dirtyRect:NSRect) {
        guard let gpu = SurfaceGPU.shared, let drawable = currentDrawable, let pass = currentRenderPassDescriptor,
              let command = gpu.queue.makeCommandBuffer(), let encoder = command.makeRenderCommandEncoder(descriptor:pass) else { return }
        encoder.setRenderPipelineState(gpu.pipeline)
        var shade = accent
        encoder.setFragmentBytes(&shade,length:16,index:0)
        encoder.setDepthStencilState(gpu.depth)
        camera.w = Float(drawableSize.height/max(1,drawableSize.width))
        var c = camera
        encoder.setVertexBytes(&c,length:16,index:1)
        encoder.setVertexBytes(grid,length:grid.count*16,index:0)
        encoder.drawPrimitives(type:.line,vertexStart:0,vertexCount:grid.count)
        if visible, let buffer, count > 0 {
            encoder.setTriangleFillMode(wire ? .lines : .fill)
            encoder.setVertexBuffer(buffer,offset:0,index:0)
            encoder.drawPrimitives(type:.triangle,vertexStart:0,vertexCount:count)
        }
        if !points.isEmpty, let p = device?.makeBuffer(bytes:points,length:points.count*16) {
            encoder.setDepthStencilState(gpu.markerDepth)
            encoder.setVertexBuffer(p,offset:0,index:0)
            encoder.drawPrimitives(type:.point,vertexStart:0,vertexCount:points.count)
        }
        encoder.endEncoding()
        command.present(drawable)
        command.commit()
    }
}

struct MetalPlot:NSViewRepresentable {
    let samples:[SIMD3<Float>]
    let selected:Int?
    let camera:SIMD4<Float>
    let theme:PlotTheme
    let mode:Int
    var resolution:Int = 47
    func makeNSView(context:Context) -> SurfaceCanvas {
        let view = SurfaceCanvas(frame:.zero,device:SurfaceGPU.shared?.device)
        view.depthStencilPixelFormat = .depth32Float
        view.clearColor = MTLClearColorMake(0.014,0.032,0.048,1)
        view.isPaused = true
        view.enableSetNeedsDisplay = true
        return view
    }
    func updateNSView(_ view:SurfaceCanvas,context:Context) {
        let detail = min(95,max(15,resolution))
        if view.samples != samples || view.meshResolution != detail {
            view.meshTask?.cancel()
            view.samples = samples
            view.meshResolution = detail
            view.buffer = nil
            view.count = 0
            if detail <= 47 {
                let mesh = SurfaceFit.mesh(samples,resolution:detail)
                view.count = mesh.count
                view.buffer = mesh.isEmpty ? nil : view.device?.makeBuffer(bytes:mesh,length:mesh.count*16)
            } else {
                let input = samples
                view.meshTask = Task { [weak view] in
                    let mesh = await Task.detached(priority:.userInitiated) { SurfaceFit.mesh(input,resolution:detail) }.value
                    guard !Task.isCancelled,let view,view.samples==input,view.meshResolution==detail else {return}
                    view.count=mesh.count
                    view.buffer=mesh.isEmpty ? nil : view.device?.makeBuffer(bytes:mesh,length:mesh.count*16)
                    view.needsDisplay=true
                }
            }
        }
        view.points = samples.enumerated().map { SIMD4($0.element,$0.offset == selected ? -3 : -2) }
        view.accent = SIMD4(theme.rgb,theme == .ocean ? 0 : 1)
        view.clearColor = theme == .piano ? MTLClearColorMake(0,0,0,1) : MTLClearColorMake(0.014,0.032,0.048,1)
        view.camera = camera
        view.wire = mode == 1
        view.visible = mode != 2
        view.needsDisplay = true
    }
}

struct SurfacePanel:View {
    let provenance:String
    @AppStorage("plotTheme") private var theme = PlotTheme.ocean

    let samples:[SIMD3<Float>]
    let selected:Int?
    var pick: ((Int) -> Void)? = nil
    @State private var yaw = 0.68
    @State private var tilt = 0.52
    @State private var zoom = 1.30
    @State private var mode = 0
    @GestureState private var translation = CGSize.zero
    var body:some View {
        VStack {
            HStack {
                Picker("Metal",selection:$mode) {
                    Text("Surface").tag(0)
                    Text("Wireframe").tag(1)
                    Text("Points").tag(2)
                }.pickerStyle(.segmented)
                Button("Reset") { yaw = 0.68; tilt = 0.52; zoom = 1.30; mode = 0 }
            }
            ChartGuide("White points are inputs. The mesh estimates values between them and beyond the sampled area. Faded regions have fewer nearby samples. Drag to rotate.")
            MetalPlot(samples:SurfaceFit.normalize(samples),selected:selected,
                      camera:SIMD4(Float(yaw+translation.width/125),Float(tilt+translation.height/125),Float(zoom),1),theme:theme,mode:mode)
                .frame(height:280)
                .overlay {
                    Canvas { context,size in
                        let azimuth = yaw + translation.width/125
                        let elevation = tilt + translation.height/125
                        let radius = size.height*zoom/2
                        for (label,x,y,z) in [("X",0.55,-0.5,-0.5),("Y",-0.5,0.55,-0.5),("Z",-0.5,-0.5,0.56)] {
                            let a = x*cos(azimuth)-y*sin(azimuth)
                            let b = x*sin(azimuth)+y*cos(azimuth)
                            let h = b*sin(elevation)+z*0.72*cos(elevation)
                            let p = CGPoint(x:size.width/2+a*radius,y:size.height/2-h*radius)
                            context.draw(Text(label).font(.caption.bold()).foregroundColor(.cyan),at:p)
                        }
                    }.allowsHitTesting(false)
                }
                .overlay {
                    Color.clear.contentShape(Rectangle()).gesture(DragGesture().updating($translation) { value,state,_ in
                        state = value.translation
                    }.onEnded { g in yaw += g.translation.width/125; tilt += g.translation.height/125 })
                }
                .overlay {
                    if let pick {
                        GeometryReader { geo in
                            Color.clear.contentShape(Rectangle())
                                .gesture(SpatialTapGesture().onEnded { event in
                                    let norm = SurfaceFit.normalize(samples)
                                    let radius = geo.size.height * zoom / 2
                                    var best = 16.0
                                    var found:Int?
                                    for (index,p) in norm.enumerated() {
                                        let x = Double(p.x)-0.5, y = Double(p.y)-0.5, z = Double(p.z)-0.5
                                        let a = x*cos(yaw)-y*sin(yaw)
                                        let b = x*sin(yaw)+y*cos(yaw)
                                        let h = b*sin(tilt)+z*0.72*cos(tilt)
                                        let distance = hypot(event.location.x-geo.size.width/2-a*radius,event.location.y-geo.size.height/2+h*radius)
                                        if distance < best { best = distance; found = index }
                                    }
                                    if let found { pick(found) }
                                })
                                .simultaneousGesture(DragGesture().updating($translation) { value,state,_ in
                                    state = value.translation
                                }.onEnded { g in yaw += g.translation.width/125; tilt += g.translation.height/125 })
                        }
                    }
                }
                .metricHover(provenance)
            if pick != nil { Text("Click a white sample to inspect the matched day.").font(.caption) }
            HStack {
                Label("Zoom",systemImage:"magnifyingglass")
                Slider(value:$zoom,in:0.6...3)
                Text("Drag to rotate")
            }.font(.caption)
            Text(mode == 2 || samples.count < 3 ? "Points only" : "Interpolated estimate • White points are input samples • Axes scaled independently")
                .font(.caption).foregroundStyle(.secondary)
        }
    }
}
