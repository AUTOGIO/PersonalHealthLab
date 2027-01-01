import SwiftUI
import simd

struct ExplorerData {
    let names:[String]
    let days:[Date]
    let samples:[SIMD3<Float>]
    let baseline:Double?
    let fake:Bool
    var units:[String:String] = [:]
    var unit:String { units[names[2]] ?? HealthSnapshot.units[names[2]] ?? "" }
    func axis(_ i:Int) -> String {
        names[i] + " (" + (units[names[i]] ?? HealthSnapshot.units[names[i]] ?? "") + ")"
    }
    func label(_ i:Int) -> String {
        days[i].formatted(date:.abbreviated,time:.omitted) + "\n" + (0..<3).map {
            names[$0] + " " + Self.number(samples[i][$0]) + " " + (units[names[$0]] ?? HealthSnapshot.units[names[$0]] ?? "")
        }.joined(separator:"\n")
    }
    static func number(_ v:Float) -> String { v.formatted(.number.precision(.fractionLength(0...2))) }
    var explanation:String {
        guard let first = days.first, let last = days.last else { return "No shared days.\n\n" + FeynmanNotes.chart(.landscape) }
        var lines = [(fake ? "FAKE • Synthetic examples only. " : "") + "\(days.count) matched days from \(first.formatted(date:.abbreviated,time:.omitted)) to \(last.formatted(date:.abbreviated,time:.omitted)). Each white square represents one day. Orange marks your selection."]
        for i in 0..<3 {
            let v = samples.map { $0[i] }
            let mean = v.reduce(0,+)/Float(v.count)
            var line = ["X","Y","Z"][i] + " · " + axis(i) + "   " + Self.number(v.min()!) + "–" + Self.number(v.max()!) + "   •   mean " + Self.number(mean)
            if v.count >= 4 {
                let half = v.count/2
                let delta = (v.suffix(half).reduce(0,+) - v.prefix(half).reduce(0,+))/Float(half)
                line += "   •   last vs first \(half) matched days " + (delta > 0 ? "+" : "") + Self.number(delta)
            }
            lines.append(line)
        }
        lines.append("Move across X and Y to compare combinations. Height and color show \(names[2]). The mesh estimates between and beyond observations. Faded areas have fewer nearby samples. Points shows the inputs alone. These comparisons do not establish cause.")
        lines.append(FeynmanNotes.chart(.landscape))
        return lines.joined(separator:"\n\n")
    }
    // Count days per normalized XY cell, including repeated coordinates.
    static func density(_ points:[SIMD3<Float>], bins:Int = 12) -> [Int] {
        var counts = Array(repeating:0,count:bins*bins)
        for p in points {
            let x = min(bins-1,Int(p.x*Float(bins)))
            let y = min(bins-1,Int(p.y*Float(bins)))
            counts[y*bins+x] += 1
        }
        return counts
    }
}

struct ExplorerPlot:View {
    let data:ExplorerData
    let selected:Int?
    let pick:(Int)->Void
    var plotHeight:CGFloat = 490
    var showMeshDetail = false
    @State private var meshDetail = 47
    @AppStorage("plotTheme") private var theme = PlotTheme.ocean
    @State private var mode = 0
    @State private var yaw = 0.68
    @State private var tilt = 0.52
    @State private var zoom = 1.37
    @GestureState private var drag = CGSize.zero
    @State private var hover:Int?
    @State private var density = false
    @State private var plane = false
    @State private var explain = false
    @State private var playing = false
    private var low:SIMD3<Float> { data.samples.reduce(data.samples[0],simd_min) }
    private var high:SIMD3<Float> { data.samples.reduce(data.samples[0],simd_max) }
    private var level:Float? {
        guard let base = data.baseline, base >= Double(low.z)-0.00001, base <= Double(high.z)+0.00001 else { return nil }
        return high.z == low.z ? 0.5 : (Float(base)-low.z)/(high.z-low.z)
    }
    var body:some View {
        let points = SurfaceFit.normalize(data.samples)
        VStack(spacing:10) {
            HStack {
                Picker("Metal",selection:$mode) {
                    Text("Surface").tag(0)
                    Text("Wireframe").tag(1)
                    Text("Points").tag(2)
                }.pickerStyle(.segmented).labelsHidden().frame(maxWidth:260)
                Button("Reset") { camera(0.68,0.52); mode = 0; playing = false; plane = false; density = false }
                Button("Explain this graph") { explain.toggle() }.buttonStyle(.borderedProminent)
                    .popover(isPresented:$explain) {
                        VStack(alignment:.leading,spacing:14) {
                            Text("Reading this landscape").font(.title2.bold())
                            Text(data.explanation).textSelection(.enabled).fixedSize(horizontal:false,vertical:true)
                            Button("Done") { explain = false }
                        }.padding(22).frame(width:480)
                    }
            }.frame(maxWidth:540)
            if showMeshDetail {
                HStack {
                    Picker("Mesh detail",selection:$meshDetail) {
                        Text("48 × 48").tag(47)
                        Text("72 × 72").tag(71)
                        Text("96 × 96").tag(95)
                    }.pickerStyle(.segmented).frame(maxWidth:260).accessibilityIdentifier("research-mesh-detail")
                    Text("Mesh detail only · recorded points stay unchanged").font(.caption).foregroundStyle(.secondary)
                }
            }
            HStack {
                Button("Top") { camera(0,.pi/2) }
                Button("Front") { camera(0,0) }
                Button("Side") { camera(-.pi/2,0) }
                Button("Isometric") { camera(.pi/4,atan(0.72/sqrt(2.0))) }
                Divider().frame(height:14)
                Toggle("Density",isOn:$density)
                Toggle("Baseline",isOn:$plane)
                Button(playing ? "Pause" : "Play") {
                    if !playing && (selected == nil || selected == points.count-1) { pick(0) }
                    playing.toggle()
                }.disabled(points.count < 2)
            }.controlSize(.small).frame(maxWidth:540)
            if plane {
                Text(data.baseline.map { "Prior 28 days before last match • \(data.names[2]) mean \(ExplorerData.number(Float($0))) \(data.unit)" + (level == nil ? " • outside Z range" : "") } ?? "No prior Z observations").foregroundStyle(.yellow)
            }
            if density { Text("Violet floor • days per X/Y cell • empty to \(ExplorerData.density(points).max() ?? 0) • brighter means more days") }
            HStack(spacing:4) {
                GeometryReader { geo in
                    let size = geo.size
                    let scale = min(zoom,1.06*size.width/max(1,size.height))
                    let a = yaw+drag.width/125
                    let b = tilt+drag.height/125
                    let projection = ExplorerProjection(size:size,yaw:a,tilt:b,scale:scale)
                    ZStack {
                        MetalPlot(samples:points,selected:selected,camera:SIMD4(Float(a),Float(b),Float(scale),1),theme:theme,mode:mode,resolution:meshDetail)
                        Canvas { ctx,_ in
                            projection.annotate(&ctx,data:data,points:points,low:low,high:high,density:density,level:plane ? level : nil,selected:selected)
                        }
                        if let hover, points.indices.contains(hover) {
                            let p = projection.position(points[hover])
                            Text(data.label(hover)).font(.callout.monospacedDigit()).padding(9)
                                .background(.regularMaterial,in:RoundedRectangle(cornerRadius:9))
                                .position(x:min(size.width-110,max(110,p.x+115)),y:min(size.height-65,max(65,p.y)))
                        }
                    }.contentShape(Rectangle()).clipped()
                    .onContinuousHover { phase in
                        if case .active(let p) = phase { hover = projection.nearest(p,points) } else { hover = nil }
                    }
                    .gesture(SpatialTapGesture().onEnded { event in
                        if let i = projection.nearest(event.location,points) { playing = false; pick(i) }
                    })
                    .simultaneousGesture(DragGesture().updating($drag) { g,s,_ in s = g.translation }.onEnded { g in
                        yaw += g.translation.width/125
                        tilt += g.translation.height/125
                        hover = nil
                    })
                }
                VStack {
                    Text(data.names[2]).bold()
                    Text(data.unit)
                    Text(ExplorerData.number(high.z))
                    LinearGradient(colors:theme == .ocean ? [Color(red:1,green:0.63,blue:0.16),theme.ink,Color(red:0.045,green:0.2,blue:0.52)] : [.white,theme.ink,theme.ink.opacity(0.18)],startPoint:.top,endPoint:.bottom)
                        .frame(width:12).clipShape(Capsule())
                    Text(ExplorerData.number(low.z))
                }.font(.caption.monospacedDigit()).padding(10).frame(width:100)
            }.frame(height:plotHeight).background(Color.black)
            HStack {
                Text("Zoom")
                Slider(value:$zoom,in:0.6...3)
                Text("Drag to rotate • Hover to inspect • Click to link charts")
            }.font(.caption)
            ChartGuide("White squares are daily inputs. Height is estimated between them and beyond the sampled area. Faded regions have fewer nearby samples. Axes scale independently.")
        }.task(id:playing) {
            guard playing else { return }
            var index = (selected ?? 0) + 1
            while index < points.count {
                do { try await Task.sleep(for:.milliseconds(750)) } catch { return }
                guard !Task.isCancelled else { return }
                pick(index)
                index += 1
            }
            playing = false
        }
    }
    private func camera(_ a:Double,_ b:Double) {
        yaw = a; tilt = b; zoom = b == 0 || b == .pi/2 ? 1.55 : 1.37; hover = nil
    }
}

struct ExplorerProjection {
    let size:CGSize
    let yaw,tilt,scale:Double
    func position(_ p:SIMD3<Float>) -> CGPoint {
        let x = Double(p.x)-0.5, y = Double(p.y)-0.5, z = Double(p.z)-0.5
        let a = x*cos(yaw)-y*sin(yaw), b = x*sin(yaw)+y*cos(yaw)
        let radius = size.height*scale/2
        return CGPoint(x:size.width/2+a*radius,y:size.height/2-(b*sin(tilt)+z*0.72*cos(tilt))*radius)
    }
    func nearest(_ location:CGPoint,_ points:[SIMD3<Float>]) -> Int? {
        var best = 14.0
        var found:Int?
        for (i,p) in points.enumerated() {
            let q = position(p)
            let d = hypot(q.x-location.x,q.y-location.y)
            if d < best { best = d; found = i }
        }
        return found
    }
    func annotate(_ ctx:inout GraphicsContext,data:ExplorerData,points:[SIMD3<Float>],low:SIMD3<Float>,high:SIMD3<Float>,density:Bool,level:Float?,selected:Int?) {
        func tile(_ x:Float,_ y:Float,_ z:Float,_ w:Float) -> Path {
            Path { path in
                path.move(to:position([x,y,z]))
                for p:SIMD3<Float> in [[x+w,y,z],[x+w,y+w,z],[x,y+w,z]] { path.addLine(to:position(p)) }
                path.closeSubpath()
            }
        }
        if density {
            let counts = ExplorerData.density(points)
            let peak = Double(counts.max() ?? 1)
            for (i,n) in counts.enumerated() where n > 0 {
                ctx.fill(tile(Float(i%12)/12,Float(i/12)/12,0,1/12),with:.color(.purple.opacity(0.3+0.55*Double(n)/peak)))
            }
        }
        if let level {
            let path = tile(0,0,level,1)
            ctx.fill(path,with:.color(.yellow.opacity(0.13)))
            ctx.stroke(path,with:.color(.yellow),style:StrokeStyle(lineWidth:1,dash:[5,4]))
        }
        for i in 0..<3 {
            var end = SIMD3<Float>.zero
            end[i] = 1
            let origin:SIMD3<Float> = i == 2 ? [cos(yaw) < 0 ? 1 : 0,sin(yaw) > 0 ? 1 : 0,0] : .zero
            let start = position(origin), finish = position(origin+end)
            let dx = finish.x-start.x, dy = finish.y-start.y
            let length = hypot(dx,dy)
            guard length > 75 else { continue }
            let sign:Double = i == 0 || (i == 1 && sin(yaw) < 0) ? 1 : -1
            let nx = -dy/length*sign, ny = dx/length*sign
            var line = Path()
            line.move(to:start)
            line.addLine(to:finish)
            for j in 0...4 {
                let f = Float(j)/4
                let p = position(origin+end*f)
                line.move(to:p)
                line.addLine(to:CGPoint(x:p.x+nx*6,y:p.y+ny*6))
                if j == 0 && i == 1 && abs(cos(yaw)) > 0.01 && low[i] == low[0] { continue }
                if length < 150 && j % 2 == 1 { continue }
                if high[i] == low[i] && j != 2 { continue }
                let label = ExplorerData.number(low[i]+f*(high[i]-low[i]))
                let gap:Double = i == 2 ? 25 : (j == 0 ? 29 : 18)
                ctx.draw(Text(label).font(.caption.monospacedDigit()).foregroundColor(.white),at:CGPoint(x:p.x+nx*gap+(j == 0 && i != 2 ? (i == 0 ? 14 : -14) : 0),y:min(size.height-10,max(10,p.y+ny*gap))))
            }
            ctx.stroke(line,with:.color(.cyan.opacity(0.7)))
            let title = ["X","Y","Z"][i] + " · " + data.axis(i)
            let x = min(size.width-78,max(78,start.x+dx*0.62+nx*(i == 2 ? 92 : 54)))
            let y = min(size.height-12,max(12,start.y+dy*0.62+ny*43))
            ctx.draw(Text(title).font(.callout.bold()).foregroundColor(.cyan),at:CGPoint(x:x,y:y))
        }
        if let selected,points.indices.contains(selected) {
            let p = position(points[selected])
            ctx.fill(Path(CGRect(x:p.x-5,y:p.y-5,width:10,height:10)),with:.color(.orange))
            let date = data.days[selected].formatted(date:.abbreviated,time:.omitted)
            let x = min(size.width-65,max(65,p.x)), y = max(15,p.y-22)
            ctx.fill(Path(roundedRect:CGRect(x:x-62,y:y-11,width:124,height:22),cornerRadius:6),with:.color(.black.opacity(0.85)))
            ctx.draw(Text(date).font(.caption.bold()).foregroundColor(.orange),at:CGPoint(x:x,y:y))
        }
    }
}
