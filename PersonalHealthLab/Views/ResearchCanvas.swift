import AppKit
import Charts
import SwiftUI

/// One companion window, no second data importer or database.
@MainActor final class ResearchCanvasWindow {
    private var window:NSWindow?
    func open(appState:AppState,preferredScreen:NSScreen? = nil) {
        if let window,window.isVisible {
            window.makeKeyAndOrderFront(nil)
            return
        }
        let screens=NSScreen.screens
        let source=preferredScreen ?? NSApp.keyWindow?.screen ?? NSScreen.main
        guard let target=screens.first(where:{$0 != source}) ?? source ?? screens.first else{return}
        let frame=target.visibleFrame
        let width=min(2100,frame.width*0.92),height=min(950,frame.height*0.91)
        let rect=NSRect(x:frame.midX-width/2,y:frame.midY-height/2,width:width,height:height)
        let new=window ?? NSWindow(contentRect:rect,styleMask:[.titled,.closable,.miniaturizable,.resizable],backing:.buffered,defer:false,screen:target)
        new.title="Personal Health Lab — Research Canvas"
        new.isReleasedWhenClosed=false
        new.appearance=NSAppearance(named:.darkAqua)
        let root=NSView(frame:NSRect(x:0,y:0,width:width,height:height))
        let host=NSHostingView(rootView:ResearchCanvasView(appState:appState).defaultAppStorage(TestSession.preferences).preferredColorScheme(.dark).frame(minWidth:1000,minHeight:680))
        // Let the explicitly sized native content view drive the hosting view, not its intrinsic ideal size.
        host.sizingOptions=[]
        host.frame=root.bounds
        host.autoresizingMask=[.width,.height]
        root.addSubview(host)
        new.contentView=root
        new.contentMinSize=NSSize(width:1000,height:680)
        new.contentMaxSize=NSSize(width:10000,height:10000)
        self.window=new
        new.makeKeyAndOrderFront(nil)
        new.setFrame(rect,display:true)
        // Apply after the initial AppKit and SwiftUI layout / external tiling pass.
        Task { @MainActor [weak new] in
            try? await Task.sleep(for:.milliseconds(250))
            guard let new,new.isVisible else{return}
            new.setContentSize(NSSize(width:width,height:height-30))
            new.setFrame(rect,display:true)
        }
    }
}

struct ResearchCanvasView: View {
    let appState:AppState
    @AppStorage("therapy-v1") private var therapyData=Data()
    @State private var myAir=StudyNight.load()
    @State private var axes=["Sleep","HRV","Resting HR"]
    @State private var selected:Date?
    @State private var flat=false
    @State private var showingReport=false
    @State private var reportText=""
    @State private var preparingReport=false
    var renderWithoutScroll=false

    private let accent=Color(red:0.22,green:0.93,blue:0.84)
    private let panel=Color(red:0.06,green:0.10,blue:0.15)
    private let canvas=Color(red:0.025,green:0.045,blue:0.075)

    private var data:HealthSnapshot {
        let snapshot=appState.researchSnapshot ?? HealthSnapshot(series:[:],ecgs:[:])
        guard !TestSession.isolated else{return snapshot}
        let csv=(try? JSONDecoder().decode([String:[String:Double]].self,from:therapyData)) ?? [:]
        var actual=[String:[String:Double]]()
        actual[StudyReview.csvUsage]=csv["Usage"]
        actual[StudyReview.csvEvents]=csv["AHI"]
        for night in myAir where night.recorded {
            actual[StudyReview.myAirUsage,default:[:]][night.day]=night.values[0]/60
            actual[StudyReview.myAirEvents,default:[:]][night.day]=night.values[1]
        }
        return ResearchCanvasEvidence.merge(snapshot,supplemental:actual)
    }

    var body:some View {
        let snapshot=data
        let scope=appState.researchScope
        let timeframe=appState.timeframe
        let evidence=ResearchCanvasEvidence.build(snapshot:snapshot,scope:scope,timeframe:timeframe,names:axes)
        let options=Set(scope.snapshot(snapshot).series.keys).union(axes).sorted()
        let selectedDay=selected.flatMap { evidence.days.contains($0) ? $0 : nil } ?? evidence.days.last
        let content=VStack(alignment:.leading,spacing:16) {
            HStack {
                VStack(alignment:.leading,spacing:5) {
                    Label("PERSONAL HEALTH LAB · SECOND DISPLAY",systemImage:"macwindow.on.rectangle").font(.caption.monospaced().weight(.bold)).tracking(2).foregroundStyle(accent)
                    Text("Research Canvas").font(.system(size:36,weight:.bold,design:.rounded)).tracking(-1)
                    Text("Shared study scope, one data source. Select a combination and follow each observed day.").foregroundStyle(.secondary)
                }
                Spacer()
                VStack(alignment:.trailing,spacing:4) {
                    Text(scope.rawValue+"  ·  "+timeframe.rawValue).font(.headline).foregroundStyle(accent).accessibilityLabel(scope.rawValue+" "+timeframe.rawValue).accessibilityIdentifier("research-shared-scope")
                    Text(TestSession.isolated ? "FAKE · SYNTHETIC" : appState.researchStatus).font(.caption.monospaced()).foregroundStyle(.secondary)
                    HStack {
                        Button {
                            if let window=NSApp.keyWindow,let display=window.screen {
                                window.setFrame(display.visibleFrame,display:true,animate:true)
                            }
                        } label:{ Label("Fill display",systemImage:"arrow.up.left.and.arrow.down.right") }
                            .buttonStyle(.bordered).accessibilityIdentifier("research-fill-display")
                        Button { prepareReport(snapshot: snapshot,scope:scope,timeframe:timeframe) } label: { Label("AI review",systemImage:"sparkles") }
                            .buttonStyle(.borderedProminent).tint(accent).disabled(preparingReport || evidence.days.isEmpty).accessibilityIdentifier("research-ai")
                    }
                }
            }.padding(18).background {
                ZStack(alignment:.trailing) {
                    LinearGradient(colors:[Color(red:0.04,green:0.18,blue:0.23),panel,canvas],startPoint:.topLeading,endPoint:.bottomTrailing)
                    Image("DashboardLogo").resizable().scaledToFit().frame(height:122).opacity(0.13).padding(.trailing,160).allowsHitTesting(false)
                }.clipShape(RoundedRectangle(cornerRadius:18))
            }
            HStack(spacing:12) {
                Button("Sleep & recovery") { choose(["Sleep","HRV","Resting HR"]) }.buttonStyle(.bordered)
                Button("Training & recovery") { choose(["Exercise","HRV","Resting HR"]) }.buttonStyle(.bordered)
                Button("Sleep & therapy") {
                    let therapy = options.contains(StudyReview.myAirUsage) ? StudyReview.myAirUsage : StudyReview.csvUsage
                    choose(["Sleep",therapy,"HRV"])
                }.buttonStyle(.bordered)
                Spacer()
                Picker("Geometry",selection:$flat) { Text("3D landscape").tag(false);Text("2D comparisons").tag(true) }
                    .pickerStyle(.segmented).frame(maxWidth:300).accessibilityIdentifier("research-plot-mode")
            }
            HStack(spacing:14) {
                ForEach(0..<3,id:\.self) { i in
                    Picker(["X axis","Y axis","Z · height"][i],selection:$axes[i]) { ForEach(options,id:\.self) { Text($0).tag($0) } }
                        .frame(maxWidth:.infinity)
                }
            }.padding(13).background(panel,in:RoundedRectangle(cornerRadius:14))
            HStack(alignment:.top,spacing:16) {
                VStack(alignment:.leading,spacing:10) {
                    HStack {
                        Label(flat ? "Observed pair comparisons" : "Metal research landscape",systemImage:flat ? "chart.dots.scatter" : "cube").font(.title3.bold())
                        Spacer()
                        Text("\(evidence.matched) matched days").font(.callout.monospacedDigit()).foregroundStyle(accent).accessibilityIdentifier("research-matched-count")
                    }
                    if !evidence.isDistinct {
                        ContentUnavailableView("Choose three different measurements",systemImage:"arrow.triangle.branch",description:Text("Each axis should represent a distinct measured quantity."))
                            .frame(minHeight:420)
                    } else if evidence.days.isEmpty {
                        ContentUnavailableView("Awaiting matched observations",systemImage:"chart.dots.scatter",description:Text("Choose three recorded series in All history, or collect new 2027 data. No points or fitted mesh are invented."))
                            .frame(minHeight:420)
                    } else if flat {
                        PairScatterCharts(names:axes,units:Dictionary(uniqueKeysWithValues:evidence.axes.map { ($0.name,$0.unit) }),days:evidence.days,series:evidence.axes.map(\.values),fake:TestSession.isolated,selected:selectedDay,pick:{selected=$0})
                    } else if SurfaceGPU.shared != nil {
                        let explorer=ExplorerData(names:axes,days:evidence.days,samples:evidence.samples,baseline:evidence.baseline,fake:TestSession.isolated,units:Dictionary(uniqueKeysWithValues:evidence.axes.map { ($0.name,$0.unit) }))
                        ExplorerPlot(data:explorer,selected:selectedDay.flatMap { evidence.days.firstIndex(of:$0) },pick:{selected=evidence.days[$0]},plotHeight:520,showMeshDetail:true)
                            .id(axes.joined(separator:"|")+scope.rawValue+timeframe.rawValue)
                    } else {
                        Chart3D(evidence.days,id:\.self) { day in
                            PointMark(x:.value(axes[0],evidence.axes[0].values[day]!),y:.value(axes[1],evidence.axes[1].values[day]!),z:.value(axes[2],evidence.axes[2].values[day]!))
                                .symbol(.sphere).symbolSize(0.055).foregroundStyle(day == selectedDay ? Color.orange : accent)
                        }.frame(height:520)
                        Text("Metal unavailable · observed 3D points only").font(.caption).foregroundStyle(.secondary)
                    }
                }.padding(15).frame(maxWidth:.infinity,alignment:.leading).background(panel,in:RoundedRectangle(cornerRadius:16))
                evidencePane(evidence,selectedDay:selectedDay).frame(width:340)
            }
        }.padding(20).foregroundStyle(.white)
        Group { if renderWithoutScroll { content } else { ScrollView { content } } }
            .background(canvas).preferredColorScheme(.dark)
            .onChange(of:appState.researchRevision) { myAir=StudyNight.load() }
            .onReceive(NotificationCenter.default.publisher(for:NSWindow.didBecomeKeyNotification)) { _ in myAir=StudyNight.load() }
            .sheet(isPresented:$showingReport) { AIReviewSheet(title:"Research Canvas",report:reportText) }
    }

    private func choose(_ names:[String]) { axes=names;selected=nil }
    private func evidencePane(_ e:ResearchCanvasEvidence,selectedDay:Date?) -> some View {
        VStack(alignment:.leading,spacing:16) {
            Label("Evidence desk",systemImage:"checkmark.shield").font(.title2.bold())
            Text("Recorded days only. Coverage is not measurement accuracy.").font(.caption).foregroundStyle(.secondary)
            ForEach(e.axes.indices,id:\.self) { i in
                let axis=e.axes[i]
                VStack(alignment:.leading,spacing:5) {
                    HStack { Text(["X","Y","Z"][i]+" · "+axis.name).font(.headline);Spacer();Text(axis.unit).font(.caption).foregroundStyle(.secondary) }
                    Text("\(axis.values.count)/\(e.windowDays) observed days").font(.callout.monospacedDigit())
                    GeometryReader { geo in
                        ZStack(alignment:.leading) {
                            Capsule().fill(Color.white.opacity(0.08))
                            Capsule().fill(accent).frame(width:geo.size.width*CGFloat(StoreSnapshot.coveragePercent(observed:axis.values.count,days:e.windowDays))/100)
                        }
                    }.frame(height:5)
                }.padding(12).background(canvas,in:RoundedRectangle(cornerRadius:12))
            }
            Divider().opacity(0.5)
            Label("Selected date",systemImage:"calendar").font(.headline)
            Text(selectedDay?.formatted(date:.abbreviated,time:.omitted) ?? "No matched dates").foregroundStyle(accent).font(.title3.bold())
            ForEach(e.axes.indices,id:\.self) { i in
                let axis=e.axes[i]
                HStack {Text(axis.name);Spacer();Text(selectedDay.flatMap {axis.values[$0]}.map {$0.formatted(.number.precision(.fractionLength(0...2))) } ?? "—").font(.headline.monospacedDigit());Text(axis.unit).font(.caption).foregroundStyle(.secondary)}
            }
            if !e.days.isEmpty {
                HStack {
                    Button { step(e.days,from:selectedDay,by:-1) } label:{Image(systemName:"chevron.left")}
                    Spacer();Text("\((selectedDay.flatMap{e.days.firstIndex(of:$0)} ?? 0)+1) of \(e.matched)").font(.caption.monospacedDigit());Spacer()
                    Button { step(e.days,from:selectedDay,by:1) } label:{Image(systemName:"chevron.right")}
                }.buttonStyle(.bordered)
            }
            Divider().opacity(0.5)
            Text("Shared-day relationships").font(.headline)
            ForEach(e.pairs) { pair in
                HStack {Text(pair.id).font(.caption);Spacer();Text("n=\(pair.count)").font(.caption.monospacedDigit()).foregroundStyle(.secondary);Text(pair.coefficient.map {$0.formatted(.number.precision(.fractionLength(2)))} ?? "—").font(.callout.monospacedDigit()).foregroundStyle(accent)}
            }
            Text("Descriptive r shown with 14+ paired dates; not a causal or medical conclusion.").font(.caption).foregroundStyle(.secondary)
        }.padding(16).background(panel,in:RoundedRectangle(cornerRadius:16))
    }
    private func step(_ days:[Date],from date:Date?,by delta:Int) {
        guard !days.isEmpty else{return}
        let old=date.flatMap{days.firstIndex(of:$0)} ?? days.count-1
        selected=days[min(days.count-1,max(0,old+delta))]
    }
    private func prepareReport(snapshot:HealthSnapshot,scope:StudyScope,timeframe:Timeframe) {
        preparingReport=true
        let names=axes,synthetic=TestSession.isolated
        Task {
            reportText=await Task.detached(priority:.userInitiated) {
                WorkspaceAIReview.report(workspace:.space,snapshot:snapshot,scope:scope,timeframe:timeframe,selection:WorkspaceAISelection(workspace:.space,metrics:names),synthetic:synthetic)
            }.value
            preparingReport=false;showingReport=true
        }
    }
}
