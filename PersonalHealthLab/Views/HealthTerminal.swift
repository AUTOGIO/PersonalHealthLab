import SwiftUI
import Charts
import Accelerate

/// Header fields of an Apple Watch ECG CSV. The classification is the Watch's own label, shown as written.
nonisolated struct ECGDetails: Codable, Sendable, Equatable {
    var classification: String
    var symptoms: String
}

nonisolated struct HealthSnapshot: Codable, Sendable {
    let series: [String:[String:Double]]
    let ecgs: [String:[Double]]
    var dayZone:String? = nil
    var origins: [String:[String:Set<String>]]? = nil
    var rejectedUnits:Int? = nil
    var hourlyPulse:[String:Double]? = nil
    var sleepStages:[String:String]? = nil
    /// ECG key → the Watch's own label and logged symptoms, from the CSV header.
    var ecgDetails:[String:ECGDetails]? = nil
    /// Units for series that are not in the curated `units` table.
    var seriesUnits:[String:String]? = nil
    func unit(for name:String) -> String {
        if let unit = seriesUnits?[name], !unit.isEmpty { return unit }
        return Self.units[name] ?? ""
    }
    static let examples: [String:[Double]] = {
        let ranges = ["AHI": 1.0...9, "Usage": 3.0...9, "Leak": 1.0...25, "Pressure": 5.0...15,
                      "Glucose": 75.0...125, "Ferritin": 40.0...150, "LDL": 70.0...145, "HbA1c": 4.0...7]
        return ranges.mapValues { range in (0..<90).map { _ in Double.random(in: range) } }
    }()
    static let previews: [String:[Double]] = {
        let ranges:[String:ClosedRange<Double>] = ["Body mass":60...85,"Systolic":100...140,"Diastolic":60...95,"HRV":20...80,"Pulse":60...120,"Resting HR":50...85,"Sleep":4...9,"REM":0.5...2,"Deep":0.4...2,"Core":2...5,"SpO₂":92...100,"Respiration":10...20,"Power":100...300,"Exercise":5...90,"VO₂ max":25...55,"Disturbances":0...15,"Unspecified":1...6]
        return ranges.mapValues { range in (0..<90).map { _ in Double.random(in:range) } }
    }()
    static let units = ["Pulse":"bpm","HRV":"ms","Resting HR":"bpm","Sleep":"h","Core":"h","REM":"h","Deep":"h","Respiration":"breaths/min","SpO₂":"%","Conflict":"h","Disturbances":"events/h","Exercise":"min","Power":"W","Body mass":"kg","Systolic":"mmHg","Diastolic":"mmHg","VO₂ max":"mL/kg/min","AHI":"events/h","Usage":"h","Leak":"L/min","Pressure":"cmH₂O","Glucose":"mg/dL","LDL":"mg/dL","Ferritin":"ng/mL","HbA1c":"%"]
}

struct HealthTerminal: View {
    let snapshot: HealthSnapshot
    let page: Workspace
    let timeframe: Timeframe
    let scope:StudyScope
    let onAISelection:((WorkspaceAISelection)->Void)?
    @State private var hour = 0
    @State private var inspected: String?
    @State private var showDetails = true
    @AppStorage("knowledgeInspectorWidth") private var inspectorWidth = 420.0
    @State private var inspectorDragStart: Double?
    @State private var cursor: Date?
    @State private var size = 0.055
    @State private var selectedPair = ["HRV","Sleep"]
    @AppStorage("therapy-v1") private var therapyData = Data()
    @AppStorage(ReviewText.storageKey) private var notesData = Data()
    private var notes:[Date:String] {
        let rows = ReviewText.read(notesData)
        var output = [Date:String]()
        for (key,text) in rows where key.hasPrefix("note-") {
            if let d = Self.formatter.date(from:String(key.dropFirst(5))) { output[d] = text }
        }
        return output
    }
    private var therapy:[String:[String:Double]] {
        (try? JSONDecoder().decode([String:[String:Double]].self,from:therapyData)) ?? [:]
    }
    @State private var reviewing = false
    @State private var rolling = false
    @State private var bars = false
    /// False keeps the existing 3D plot. True shows the three recorded pair scatters.
    @State private var plotFlat = false
    @State private var axes = ["Sleep","HRV","Resting HR"]
    @State private var overviewSeries = ""
    @AppStorage("plotTheme") private var theme = PlotTheme.ocean
    private var palette: [Color] {
        theme == .ocean ? [.mint,.orange,.cyan,.purple,.pink,.indigo] :
            [theme.ink,.cyan,.pink,.yellow,.mint,.purple]
    }
    private let matrix = ["HRV","Sleep","Pulse","SpO₂","REM","Exercise"]
    private var names: [String] {
        switch page {
        case .sleep: ["Sleep","Deep","REM","Core","HRV"]
        case .cardio: ["Pulse","Resting HR","HRV","Body mass","Systolic","Diastolic"]
        case .respiratory: ["SpO₂","Respiration","Disturbances"]
        case .therapy: ["Usage","AHI","Pressure","Leak"]
        case .training: ["Exercise","Pulse","HRV","Power","VO₂ max"]
        case .labs: ["Glucose","LDL","Ferritin","HbA1c"]
        case .correlation: selectedPair
        case .space: axes
        default: ["HRV","Resting HR","Sleep","SpO₂","Pulse","Exercise"]
        }
    }
    private var extraNames: [String] {
        MetricCatalog.extraSeriesNames(in: snapshot.series, page: page).filter { !values($0).isEmpty }
    }
    private var pickerNames: [String] {
        snapshot.series.keys.sorted()
    }
    /// Charts use recorded snapshot and CSV values only. Generated examples stay unused.
    private var demo: Bool { false }
    private static let formatter: DateFormatter = {
        let f = DateFormatter()
        f.locale = Locale(identifier:"en_US_POSIX")
        f.dateFormat = "yyyy-MM-dd"
        return f
    }()
    let dates: [String:Date]
    init(snapshot:HealthSnapshot,page:Workspace,timeframe:Timeframe,scope:StudyScope = .history,onAISelection:((WorkspaceAISelection)->Void)? = nil) {
        self.onAISelection = onAISelection
        self.scope = scope
        self.snapshot = snapshot
        self.page = page
        self.timeframe = timeframe
        var parsed = [String:Date]()
        for key in Set(snapshot.series.values.flatMap { $0.keys }) {
            parsed[key] = Self.formatter.date(from:key)
        }
        dates = parsed
    }
    private var end: Date { dates.values.max() ?? Calendar.current.startOfDay(for: .now) }
    private var start: Date {
        max(scope.lowerBound ?? .distantPast,Calendar.current.date(byAdding:.day,value:1-(timeframe.dayCount ?? 36500),to:end) ?? .distantPast)
    }
    private func origin(_ name:String, days:[Date]? = nil) -> String {
        if TherapyFile.names.contains(name) && !demo { return name + " • daily CPAP CSV" }
        if demo { return name + " • " + MetricOrigin.simulated }
        let keys: [String]
        if let days {
            let included = Set(days)
            keys = dates.compactMap { included.contains($0.value) ? $0.key : nil }
        } else {
            let lower = start
            keys = dates.compactMap { $0.value >= lower ? $0.key : nil }
        }
        return snapshot.provenance(name, days: keys)
    }
    private func inputs(_ names:[String], _ days:[Date]) -> String {
        names.map { origin($0, days:days) }.joined(separator:"\n")
    }
    private func values(_ name:String) -> [Date:Double] { values(name,all:false) }
    /// Daily values in the selected range, or every recorded day when `all` is true.
    private func values(_ name:String, all:Bool) -> [Date:Double] {
        var output = [Date:Double]()
        if page == .overview && TherapyFile.names.contains(name) {
            let lower = start, upper = end
            for (key,value) in therapy[name] ?? [:] {
                if scope.includes(key), let day = Self.formatter.date(from:key), day >= lower && day <= upper { output[day] = value }
            }
            return output
        }
        let dates = self.dates
        let start = self.start
        for (key,v) in snapshot.series[name] ?? [:] {
            if let d = dates[key], all || d >= start { output[d] = v }
        }
        return output
    }
    var body: some View {
        HStack(alignment:.top,spacing:0) {
            dashboard
            if showDetails {
                Divider()
                    .frame(width:8)
                    .contentShape(Rectangle())
                    .gesture(DragGesture(minimumDistance:1)
                        .onChanged { value in
                            let start = inspectorDragStart ?? inspectorWidth
                            if inspectorDragStart == nil { inspectorDragStart = start }
                            inspectorWidth = min(640,max(300,start - value.translation.width))
                        }
                        .onEnded { _ in inspectorDragStart = nil })
                    .help("Drag to resize the Metric Knowledge Inspector")
                ScrollView { knowledge.padding(15) }
                    .frame(width:min(640,max(300,inspectorWidth)))
                    .background(Color(red:0.045,green:0.059,blue:0.074))
            }
        }
        .toolbar {
            Button { showDetails.toggle() } label: { Image(systemName:"sidebar.right") }.help("Metric Knowledge Inspector")
        }
        .onAppear { publishAISelection() }
        .onChange(of:selectedPair) { publishAISelection() }
        .onChange(of:axes) { publishAISelection() }
    }
    private func publishAISelection() {
        if page == .correlation { onAISelection?(WorkspaceAISelection(workspace:page,metrics:selectedPair)) }
        if page == .space { onAISelection?(WorkspaceAISelection(workspace:page,metrics:axes)) }
    }
    private var knowledge: some View {
        VStack(alignment:.leading,spacing:14) {
            Text("Metric Knowledge Inspector").font(.headline)
            if let zone = snapshot.dayZone {
                Text("Day boundaries • " + zone + " • Sleep uses noon to noon").font(.caption)
            }
            Divider()
            if page == .ecg {
                Text("Lead I • ECG").foregroundStyle(.cyan)
                Text("Apple Health CSV")
                Text("512 samples / second")
                Text("Amplitude in µV")
                Text("Choose a recording, then drag the trace to inspect individual samples.")
                Text("The 3D plot stacks consecutive one-second strips.")
            } else {
                let inspectorNames = names + extraNames.filter { !names.contains($0) }
                let name = inspected.flatMap { inspectorNames.contains($0) ? $0 : nil } ?? inspectorNames[0]
                let map = values(name)
                let day = cursor.map { Calendar.current.startOfDay(for:$0) } ?? map.keys.max() ?? end
                let unit = snapshot.unit(for: name)
                Text(demo ? "FAKE • Demo values" : (page == .therapy ? "CPAP CSV • Daily" : (TestSession.navigation ? "FAKE • Synthetic daily" : "Apple Health • Daily"))).font(.caption.bold()).foregroundStyle((demo || TestSession.navigation) ? Color.orange : .mint)
                Text(name).font(.title2.bold()).metricHover(origin(name))
                Text(origin(name,days:[day])).font(.caption).foregroundStyle(.secondary)
                Text((map[day]?.formatted(.number.precision(.fractionLength(2))) ?? "—") + " " + unit).font(.title.monospacedDigit()).foregroundStyle(.cyan)
                Text(Self.formatter.string(from:day)).foregroundStyle(.secondary)
                Divider()
                Text("Selected range").font(.headline).metricHover(origin(name))
                Text((demo ? "Generated days" : "Observed days") + "  ·  \(map.count)")
                if map.isEmpty { Text("No recorded samples in this range.").foregroundStyle(.orange) }
                if let stats = HealthStatistics.summary(Array(map.values)) {
                    Text("Mean  ·  " + stats.mean.formatted(.number.precision(.fractionLength(2))) + " " + unit)
                    Text("Minimum  ·  " + stats.minimum.formatted(.number.precision(.fractionLength(2))))
                    Text("Maximum  ·  " + stats.maximum.formatted(.number.precision(.fractionLength(2))))
                }
                if !demo, let base = HealthStatistics.baseline(values(name,all:true),before:day) {
                    Text("Own 28-day baseline").font(.headline)
                        .metricHover(origin(name,days:(1...28).compactMap { Calendar.current.date(byAdding:.day,value: -$0,to:day) }))
                    Text("Mean  ·  " + base.mean.formatted(.number.precision(.fractionLength(2))) + " " + unit)
                    Text("SD  ·  " + (base.standardDeviation?.formatted(.number.precision(.fractionLength(2))) ?? "—") + "    n = \(base.count) days")
                }
                Divider()
                Text("Metric Registry").font(.headline)
                ForEach(Array(inspectorNames.enumerated()),id:\.offset) { i,item in
                    Button { inspected = item } label: {
                        HStack {
                            Circle().fill(palette[i%palette.count]).frame(width:7,height:7)
                            Text(item)
                            Spacer()
                            Text(snapshot.unit(for: item)).foregroundStyle(.secondary)
                        }.contentShape(Rectangle())
                    }.buttonStyle(.plain).metricHover(origin(item))
                }
                Divider()
                Text(demo ? "Generated values for interaction testing. Excluded from recorded-data analysis." : "Missing records remain blank. A surface estimates intermediate heights between samples. Daily associations do not establish causation.")
                    .font(.callout).foregroundStyle(.secondary)
            }
        }.frame(maxWidth:.infinity,alignment:.leading).textSelection(.enabled)
    }
    private var dashboard: some View {
        ScrollView {
            VStack(alignment:.leading,spacing:16) {
                HStack {
                    Label(demo ? "FAKE • RANDOM TEST DATA" : (page == .therapy ? "CPAP  /  DAILY CSV" : (TestSession.navigation ? "FAKE  /  SYNTHETIC SESSION" : "APPLE HEALTH  /  LOCAL STORE")),systemImage:(demo || TestSession.navigation) ? "exclamationmark.triangle" : "lock.fill")
                        .foregroundStyle((demo || TestSession.navigation) ? Color.orange : .mint)
                        .accessibilityIdentifier("source-" + page.rawValue)
                    Spacer()
                    if page != .ecg {
                        Toggle("Bars",isOn:$bars).toggleStyle(.switch)
                        Button("Latest") { cursor = nil }
                    }
                }.font(.headline.monospaced())
                if page != .ecg && !demo {
                    HStack {
                        Button("Data quality & analysis") { reviewing.toggle() }
                        Toggle("7-day mean",isOn:$rolling)
                        if rolling { Text("White • 7 consecutive days").font(.caption) }
                    }
                    if reviewing {
                        EvidencePanel(snapshot:snapshot,dates:dates,lower:start,upper:end).panel()
                    }
                }
                if page == .ecg {
                    ECGPanel(snapshot:snapshot,onAISelection:onAISelection)
                } else {
                    Text(demo ? "Generated examples only • separate from recorded data" : page == .therapy ? "Nightly CPAP records • Drag to inspect" : "Through \(end.formatted(date:.abbreviated,time:.omitted)) • Daily means, exercise totals and sleep hours by wake day • Drag to inspect")
                        .foregroundStyle(.secondary)
                    if page == .correlation {
                        HStack {
                            Picker("X", selection: $selectedPair[0]) {
                                ForEach(pickerNames, id: \.self) { Text($0) }
                            }
                            Picker("Y", selection: $selectedPair[1]) {
                                ForEach(pickerNames, id: \.self) { Text($0) }
                            }
                        }
                        HStack(alignment:.top) {
                            terrain
                            scatter
                        }
                        heatmap
                    }
                    if page == .space {
                        HStack {
                            ForEach(0..<3,id:\.self) { i in
                                Picker(["X","Y","Z"][i],selection:$axes[i]) {
                                    ForEach(pickerNames,id:\.self) { Text($0) }
                                }.metricHover(origin(axes[i]))
                            }
                        }
                    }
                    if page == .overview {
                        HStack(alignment:.top,spacing:12) {
                            VStack(spacing:12) {
                                pairedTrend("HRV","Resting HR",fake:false)
                                pairedTrend("AHI","Usage",fake:false)
                            }
                            cloud
                        }
                    } else if page == .labs {
                        HStack(alignment:.top) { trend("Glucose",.orange); labBars }
                    } else if [.sleep,.training,.respiratory,.therapy].contains(page) {
                        HStack(alignment:.top,spacing:12) { cloud; scatter }
                    } else if page == .space {
                        cloud
                    } else {
                        HStack(alignment:.top,spacing:14) {
                            VStack(spacing:12) {
                                ForEach(Array(names.prefix(2).enumerated()),id:\.offset) { i,name in
                                    trend(name,palette[i])
                                }
                            }
                            if page != .correlation { cloud.frame(maxWidth:.infinity) }
                        }
                    }
                    if page == .space || page == .overview || page == .sleep {
                        if let pulse = snapshot.hourlyPulse, !pulse.isEmpty { hourlyGrid(pulse) }
                        else { activityMap }
                    }
                    LazyVGrid(columns:[GridItem(.adaptive(minimum:320),spacing:14)],spacing:14) {
                        ForEach(Array(names.dropFirst(extraStart).enumerated()),id:\.offset) { i,name in
                            trend(name,palette[(i+2)%palette.count])
                        }
                    }
                    if page == .overview, !pickerNames.isEmpty {
                        let chosen = pickerNames.contains(overviewSeries) ? overviewSeries : (pickerNames.first ?? "")
                        VStack(alignment: .leading, spacing: 8) {
                            Picker("Any stored series", selection: Binding(
                                get: { chosen },
                                set: { overviewSeries = $0 }
                            )) {
                                ForEach(pickerNames, id: \.self) { Text($0) }
                            }
                            if !chosen.isEmpty { trend(chosen, theme.ink) }
                        }.panel()
                    }
                    if [.sleep, .cardio, .respiratory, .training, .overview].contains(page), !extraNames.isEmpty {
                        Text("More series").font(.headline)
                        LazyVGrid(columns:[GridItem(.adaptive(minimum:320),spacing:14)],spacing:14) {
                            ForEach(Array(extraNames.enumerated()), id: \.offset) { i, name in
                                trend(name, palette[i % palette.count])
                            }
                        }
                    }
                    ScrollView(.horizontal) { audit }
                }
            }.padding(18)
        }.background(Color(red:0.018,green:0.032,blue:0.047))
    }
    private func pairedTrend(_ first:String,_ second:String,fake:Bool) -> some View {
        let a = fake ? exampleMap(HealthSnapshot.examples[first] ?? []) : values(first)
        let b = fake ? exampleMap(HealthSnapshot.examples[second] ?? []) : values(second)
        let dates = Set(a.keys).union(b.keys).sorted()
        let focus = cursor.map { Calendar.current.startOfDay(for:$0) } ?? dates.last ?? end
        let one = segmentIDs(a.keys.sorted()), two = segmentIDs(b.keys.sorted())
        return VStack(alignment:.leading,spacing:6) {
            Text(fake ? "FAKE • CPAP test data" : first == "AHI" ? "CPAP CSV • AHI & usage" : "HRV SDNN & Resting Heart Rate")
                .font(.headline).foregroundStyle(fake ? Color.orange : .white)
            HStack {
                Text(first + "  " + (a[focus]?.formatted(.number.precision(.fractionLength(1))) ?? "—") + " " + snapshot.unit(for: first)).foregroundStyle(theme.ink)
                Spacer()
                Text(second + "  " + (b[focus]?.formatted(.number.precision(.fractionLength(1))) ?? "—") + " " + snapshot.unit(for: second)).foregroundStyle(.orange)
            }.font(.caption.monospacedDigit()).metricHover(fake ? first + " / " + second + " • " + MetricOrigin.simulated : origin(first) + "\n" + origin(second))
            GraphExplanation(first + " and " + second,fake:fake) {
                "Read dates from left to right. Each series has its own unit. Equal heights do not mean equal quantities.\n\n" +
                GraphReading.daily(first,a,focus, unit: snapshot.unit(for: first)) + "\n\n" + GraphReading.daily(second,b,focus, unit: snapshot.unit(for: second)) +
                "\n\nShared days • " + String(Set(a.keys).intersection(b.keys).count)
            }
            if dates.isEmpty { Text("No shared period. Open CPAP Performance for its own date range.") }
            ChartGuide("Compare changes by date. Read each series in its own unit. Equal heights can represent different quantities.")
            Chart {
                ForEach(dates,id:\.self) { d in
                    if let v = b[d] {
                        if fake || first == "AHI" || bars {
                            BarMark(x:.value("Day",d,unit:.day),y:.value(second,v)).foregroundStyle(.orange.opacity(0.6))
                        } else {
                            LineMark(x:.value("Day",d),y:.value(second,v),series:.value("Series","b\(two[d] ?? 0)")).foregroundStyle(.orange)
                        }
                    }
                    if let v = a[d] {
                        LineMark(x:.value("Day",d),y:.value(first,v),series:.value("Series","a\(one[d] ?? 0)")).foregroundStyle(theme.ink)
                        PointMark(x:.value("Day",d),y:.value(first,v)).symbolSize(d == focus ? 66 : 8).foregroundStyle(theme.ink)
                    }
                }
                if cursor != nil { RuleMark(x:.value("Day",focus)).foregroundStyle(.white.opacity(0.6)) }
            }.chartXSelection(value:$cursor).frame(height:124).metricHover(fake ? first + " / " + second + " • " + MetricOrigin.simulated : origin(first) + "\n" + origin(second))
            Text(Self.formatter.string(from:focus)).font(.caption.monospacedDigit()).foregroundStyle(.secondary)
        }.panel()
    }
    private var extraStart: Int {
        if page == .labs { return 1 }
        return [.sleep,.training,.respiratory,.therapy,.space].contains(page) ? 0 : 2
    }
    private var labBars:some View {
        let date = cursor.map { Calendar.current.startOfDay(for:$0) } ?? end
        return VStack(alignment:.leading) {
            Text("FAKE  /  Biomarker position in demo range").font(.headline)
            ForEach(names,id:\.self) { name in
                let map = values(name)
                let low = map.values.min() ?? 0
                let high = map.values.max() ?? 1
                if let v = map[date] {
                    HStack {
                        Text(name).frame(width:64,alignment:.leading)
                        ProgressView(value:(v-low)/max(0.001,high-low)).tint(.mint)
                        Text(v.formatted(.number.precision(.fractionLength(1)))).monospacedDigit()
                    }.padding(.vertical,6)
                }
            }
            GraphExplanation("Position in demo range",fake:true) {
                "Each bar spans that example’s minimum to maximum.\n\n" + names.map { GraphReading.daily($0,values($0),date, unit: snapshot.unit(for: $0)) }.joined(separator:"\n\n")
            }
            Text("Sample minimum to maximum • No clinical thresholds").font(.caption)
        }.panel()
    }
    private var scatter:some View {
        let pair = page == .sleep ? ["Sleep","HRV"] : Array(names.prefix(2))
        let a = values(pair[0]), b = values(pair[1])
        let days = a.keys.filter { b[$0] != nil }.sorted()
        let r = HealthStatistics.pearson(a,b).r
        return VStack(alignment:.leading,spacing:10) {
            Text((demo ? "FAKE  /  " : "") + pair.joined(separator:" × ")).font(.headline).metricHover(inputs(pair,days))
            Text("Pearson r  " + (r?.formatted(.number.precision(.fractionLength(3))) ?? "—") + "    n = \(days.count)").font(.title3.monospacedDigit()).foregroundStyle(.cyan).metricHover("Pearson r • shared dates only\n" + inputs(pair,days))
            GraphExplanation(pair.joined(separator:" × "),fake:demo) {
                "One dot per shared day. X goes right and Y goes up. Drag to inspect the date.\n\n" +
                GraphReading.correlation(r,days.count) + "\n\n" +
                "X • " + GraphReading.daily(pair[0],a.filter { b[$0.key] != nil }, unit: snapshot.unit(for: pair[0])) + "\n\n" +
                "Y • " + GraphReading.daily(pair[1],b.filter { a[$0.key] != nil }, unit: snapshot.unit(for: pair[1]))
            }
            ChartGuide("Each dot pairs two values on one day. r measures linear association from −1 to +1. n counts shared days. Drag to select.")
            Chart(days,id:\.self) { day in
                PointMark(x:.value(pair[0],a[day]!),y:.value(pair[1],b[day]!))
                    .foregroundStyle(cursor.map { Calendar.current.isDate($0,inSameDayAs:day) } == true ? Color.orange : theme.ink)
                    .symbolSize(36)
            }
            .chartXScale(domain: .automatic(includesZero: false))
            .chartYScale(domain: .automatic(includesZero: false))
            .chartXAxisLabel(pair[0]).chartYAxisLabel(pair[1]).frame(height:308)
                .chartOverlay { proxy in
                    GeometryReader { geo in
                        Color.clear.contentShape(Rectangle()).gesture(DragGesture(minimumDistance:0).onChanged { event in
                            guard let frame = proxy.plotFrame else { return }
                            let origin = geo[frame].origin
                            func distance(_ day:Date) -> Double {
                                guard let pt = proxy.position(for:(x:a[day]!,y:b[day]!)) else { return .infinity }
                                return hypot(pt.x+origin.x-event.location.x,pt.y+origin.y-event.location.y)
                            }
                            cursor = days.min { distance($0) < distance($1) }
                        })
                    }
                }
                .metricHover(inputs(pair,days))
            Text(cursor.map { Self.formatter.string(from:$0) } ?? "Drag to select a day").font(.caption)
        }.panel()
    }
    private var terrain:some View {
        let maps = matrix.map(values)
        var points = [SIMD3<Float>]()
        for i in matrix.indices {
            for j in matrix.indices {
                if let r = HealthStatistics.pearson(maps[i],maps[j]).r {
                    points.append(SIMD3(Float(i),Float(j),Float(r)))
                }
            }
        }
        return VStack(alignment:.leading) {
            Text("Correlation terrain  /  Z = Pearson r").font(.headline).metricHover(matrix.map { origin($0) }.joined(separator:"\n"))
            GraphExplanation("Correlation terrain") {
                let valid = points.map { Double($0.z) }
                return "X and Y index " + matrix.joined(separator:", ") + ". Each white point is a matrix cell, including mirrored cells and self-comparisons.\n\n" +
                    "Available cells • " + String(valid.count) + " of " + String(matrix.count * matrix.count) + " • r from " + (valid.min().map(GraphReading.number) ?? "—") + " to " + (valid.max().map(GraphReading.number) ?? "—") + "\n\nHeight shows Pearson correlation. Peaks on the diagonal compare metrics with themselves. The mesh between categories is illustrative. Select a cell below for exact shared-day counts.\n\n" + FeynmanNotes.chart(.terrain)
            }
            ChartGuide("Both horizontal axes index metrics. Height is their correlation. Only the matrix cells have measured pairings.")
            Text("X, Y  •  " + matrix.joined(separator:" · ")).font(.caption)
            if SurfaceGPU.shared != nil && !points.isEmpty { SurfacePanel(provenance:matrix.map { origin($0) }.joined(separator:"\n"),samples:points,selected:nil) }
            else { Text("Use the matrix below for exact values.") }
        }.panel()
    }
    private var audit: some View {
        let maps = names.map(values)
        let days = Set(maps.flatMap { $0.keys }).sorted(by:>)
        return VStack(alignment:.leading,spacing:10) {
            if let zone = snapshot.dayZone { Text("Local days • " + zone).font(.caption) }
            Text(demo ? "FAKE  /  Generated examples" : "Daily records  /  Select a row to inspect").font(.headline)
            Grid(horizontalSpacing:16,verticalSpacing:6) {
                GridRow {
                    Text("Date").fixedSize().frame(minWidth:108)
                    ForEach(names.indices,id:\.self) { i in
                        Text(names[i] + " · " + snapshot.unit(for: names[i])).fixedSize().metricHover(origin(names[i]))
                    }
                }.foregroundStyle(theme.ink)
                ForEach(days,id:\.self) { day in
                    GridRow {
                        Text(Self.formatter.string(from: day)).fixedSize().frame(minWidth:108)
                        ForEach(maps.indices,id:\.self) { i in
                            Text(maps[i][day]?.formatted(.number.precision(.fractionLength(2))) ?? "—")
                                .frame(maxWidth:.infinity)
                                .metricHover(demo ? MetricOrigin.simulated : page == .therapy ? "Daily CPAP CSV" : snapshot.provenance(names[i],days:[Self.formatter.string(from:day)]))
                        }
                    }
                    .contentShape(Rectangle())
                    .onTapGesture { cursor = day }
                    .foregroundStyle(cursor.map { Calendar.current.isDate($0,inSameDayAs:day) } == true ? Color.orange : .white)
                }
            }.font(.caption.monospacedDigit()).textSelection(.enabled)
        }.panel()
    }
    private func hourlyGrid(_ pulse:[String:Double]) -> some View {
        let first = max(start,dates.values.min() ?? start)
        let count = max(1,1 + (Calendar.current.dateComponents([.day],from:first,to:end).day ?? 0))
        let days = (0..<count).compactMap { Calendar.current.date(byAdding:.day,value:$0,to:first) }
        let keys = days.map { Self.formatter.string(from:$0) }
        let stages = snapshot.sleepStages ?? [:]
        let lo = pulse.values.min() ?? 0
        let span = max(1,(pulse.values.max() ?? 1)-lo)
        let chosen = cursor.map { Self.formatter.string(from:$0) + String(format:" %02d",hour) }
        let colors:[String:Color] = ["Core":.indigo,"Deep":.purple,"REM":.cyan,"Conflict":.yellow,"Unspecified":.gray]
        return VStack(alignment:.leading,spacing:8) {
            HStack {
                Text("Heart rate & sleep stages").font(.headline).metricHover(origin("Pulse") + "\n" + origin("Sleep"))
                Spacer()
                ForEach(["Core","Deep","REM","Conflict","Unspecified"],id:\.self) { key in
                    Text("● " + key).foregroundStyle(colors[key] ?? .gray)
                }
            }
            GraphExplanation("Heart rate and sleep stages") {
                let visible = Set(keys)
                let bpm = pulse.filter { visible.contains(String($0.key.prefix(10))) }
                let hours = stages.keys.filter { visible.contains(String($0.prefix(10))) }.count
                return "\(days.count) date columns • local hours run down from midnight. Warmer cells show higher hourly mean pulse.\n\nHourly pulse • " + GraphReading.stats(Array(bpm.values),"bpm") +
                    "\n\n\(hours) hourly stage stripes show the longest stage in each hour. Yellow stripes show conflicting stage labels. Blank cells have no sample. Drag to inspect an hour.\n\n" + FeynmanNotes.chart(.hourly)
            }
            Text("Local hour  /  Mean pulse · Cool to warm  /  Lower stripe · Longest sleep stage  /  Blank · No sample").foregroundStyle(.secondary)
            HStack {
                VStack { Text("00"); Spacer(); Text("06"); Spacer(); Text("12"); Spacer(); Text("18"); Spacer(); Text("23") }.frame(height:190)
                Canvas { context,size in
                    let w = size.width/Double(count), h = size.height/24
                    for (i,date) in keys.enumerated() {
                        if page == .space, let cursor, Self.formatter.string(from:cursor) == date {
                            context.stroke(Path(CGRect(x:Double(i)*w,y:0,width:w,height:size.height)),with:.color(.orange),lineWidth:2)
                        }
                        for j in 0..<24 {
                            let code = date + String(format:" %02d",j)
                            let cell = CGRect(x:Double(i)*w,y:Double(j)*h,width:max(1,w-0.7),height:h-0.4)
                            if let value = pulse[code] {
                                let t = (value-lo)/span
                                context.fill(Path(cell),with:.color(Color(hue:0.56-0.53*t,saturation:0.84,brightness:0.4+t*0.6)))
                            }
                            if let stage = stages[code] {
                                let stripe = CGRect(x:cell.minX,y:cell.midY,width:cell.width,height:h*0.48)
                                context.fill(Path(stripe),with:.color(colors[stage] ?? .gray))
                            }
                            if code == chosen { context.stroke(Path(cell),with:.color(.white),lineWidth:1.5) }
                        }
                    }
                }.frame(height:192).drawingGroup()
                .overlay {
                    GeometryReader { geo in
                        Color.clear.contentShape(Rectangle()).gesture(DragGesture(minimumDistance:0).onChanged { g in
                            let i = Int(g.location.x/max(1,geo.size.width)*Double(days.count))
                            hour = min(23,max(0,Int(g.location.y/8)))
                            if days.indices.contains(i) { cursor = days[i] }
                        })
                    }
                }
            }
            .metricHover(origin("Pulse") + "\n" + origin("Sleep"))
            HStack {
                Text(keys.first ?? "")
                Spacer()
                if let chosen {
                    Text(chosen + ":00   " + (pulse[chosen]?.formatted(.number.precision(.fractionLength(1))) ?? "—") + " bpm   " + (stages[chosen] ?? "—"))
                } else { Text("Drag to inspect a day and hour") }
                Spacer()
                Text(keys.last ?? "")
            }
        }.font(.caption.monospacedDigit()).panel()
    }
    private var activityMap: some View {
        let maps = matrix.map(values)
        let first = max(start,dates.values.min() ?? start)
        let count = 1 + (Calendar.current.dateComponents([.day],from:first,to:end).day ?? 0)
        let days = (0..<count).compactMap { Calendar.current.date(byAdding:.day,value:$0,to:first) }
        return VStack(alignment:.leading) {
            GraphExplanation("Daily intensity") {
                "Each column is a date. Each row uses its own low and high. Compare color within a row. Blank means missing.\n\n" +
                matrix.indices.map { GraphReading.daily(matrix[$0],maps[$0], unit: snapshot.unit(for: matrix[$0])) }.joined(separator:"\n\n")
            }
            Text("Daily intensity  /  Each row scaled from its own low to high • Blank = missing").font(.headline)
            HStack {
                VStack(spacing:0) { ForEach(matrix,id:\.self) { Text($0).metricHover(origin($0)).frame(height:22) } }.font(.caption)
                Canvas { context, size in
                    let w = size.width/Double(days.count)
                    for (i,map) in maps.enumerated() {
                        let lo = map.values.min() ?? 0
                        let span = max(0.000001,(map.values.max() ?? 0)-lo)
                        for (j,day) in days.enumerated() {
                            guard let v = map[day] else { continue }
                            let f = (v-lo)/span
                            let rect = CGRect(x:Double(j)*w,y:Double(i)*22,width:max(1,w-1),height:20)
                            context.fill(Path(rect),with:.color(Color(hue:0.59-0.48*f,saturation:0.8,brightness:0.45+0.55*f)))
                        }
                    }
                }.frame(height:132).drawingGroup().metricHover(matrix.map { origin($0) }.joined(separator:"\n"))
                .overlay {
                    GeometryReader { geo in
                        Color.clear.contentShape(Rectangle()).gesture(DragGesture(minimumDistance:0).onChanged { g in
                            let i = Int(g.location.x/max(1,geo.size.width)*Double(days.count))
                            if days.indices.contains(i) { cursor = days[i] }
                        })
                    }
                }
            }
            Text(cursor.map { Self.formatter.string(from:$0) } ?? "Drag across the map to select a date").font(.caption)
        }.panel()
    }
    private func segmentIDs(_ days:[Date]) -> [Date:Int] {
        var ids = [Date:Int]()
        var group = 0
        for (i,d) in days.enumerated() {
            if i > 0 && Calendar.current.dateComponents([.day],from:days[i-1],to:d).day != 1 { group += 1 }
            ids[d] = group
        }
        return ids
    }
    private func exampleMap(_ samples:[Double]) -> [Date:Double] {
        let anchor = end
        var result = [Date:Double]()
        for (i,sample) in samples.prefix(timeframe.dayCount ?? 90).enumerated() {
            if let d = Calendar.current.date(byAdding:.day,value: -i,to:anchor) { result[d] = sample }
        }
        return result
    }
    private func trend(_ name:String,_ original:Color) -> some View {
        let tint = theme == .ocean ? original : theme.ink
        let map = values(name)
        let days = map.keys.sorted()
        let segments = segmentIDs(days)
        let means = rolling && !demo ? ReviewMath.rolling(values(name,all:true)) : [:]
        let dayNotes: [Date:String] = demo ? [:] : notes
        let meanGroups = segmentIDs(means.keys.sorted())
        let sourceTip = origin(name,days:days)
        let focus = cursor.map { Calendar.current.startOfDay(for:$0) } ?? days.last ?? end
        return VStack(alignment:.leading,spacing:6) {
            HStack {
                Button((demo ? "FAKE · " : "") + name) { inspected = name }.buttonStyle(.plain).foregroundStyle(tint).metricHover(sourceTip)
                Spacer()
                Text((map[focus]?.formatted(.number.precision(.fractionLength(1))) ?? "—") + " " + snapshot.unit(for: name))
            }.font(.headline.monospacedDigit())
                .metricHover(sourceTip)
            HStack {
                Text("\(focus.formatted(date:.abbreviated,time:.omitted))  /  \(days.count) days").font(.caption).foregroundStyle(.secondary)
                if let note = dayNotes[focus] {
                    Label(note,systemImage:"calendar").font(.caption).foregroundStyle(.yellow).help(note)
                }
            }.lineLimit(1)
            GraphExplanation(name,fake:demo) {
                let overlay = days.contains { means[$0] != nil } ? "\nThe dashed white line averages seven consecutive days. Statistics below use the daily values." : ""
                return ChartGuide.metric(name, unit: snapshot.unit(for: name)) + (bars ? " Bar height shows the daily value." : " Gaps mark missing days.") + overlay +
                    "\n\n" + GraphReading.daily(name,map,focus, unit: snapshot.unit(for: name)) + "\n\n" + sourceTip
            }
            ChartGuide(ChartGuide.metric(name, unit: snapshot.unit(for: name))).metricHover(sourceTip)
            Chart {
                ForEach(days,id:\.self) { d in
                    if dayNotes[d] != nil {
                        RuleMark(x:.value("Note",d)).foregroundStyle(.yellow.opacity(0.55))
                    }
                    if let mean = means[d] {
                        LineMark(x:.value("Date",d),y:.value("7-day mean",mean),series:.value("Run","mean\(meanGroups[d] ?? 0)")).foregroundStyle(.white).lineStyle(StrokeStyle(lineWidth:2,dash:[4,3]))
                    }
                    if let v = map[d] {
                        if bars {
                            BarMark(x:.value("Date",d,unit:.day),y:.value(name,v)).foregroundStyle(tint)
                        } else {
                            LineMark(x:.value("Date",d),y:.value(name,v),series:.value("Run","raw\(segments[d] ?? 0)")).foregroundStyle(tint.opacity(0.7))
                            PointMark(x:.value("Date",d),y:.value(name,v)).symbolSize(d == focus ? 64 : 14).foregroundStyle(tint)
                        }
                    }
                }
                if cursor != nil { RuleMark(x:.value("Day",focus)).foregroundStyle(.white.opacity(0.6)) }
            }.chartXScale(domain:(timeframe == .all ? (dates.values.min() ?? start) : start)...end)
                .chartXSelection(value:$cursor).frame(height:136).metricHover(sourceTip)
                .overlay { if days.isEmpty { Text("No observations in this range") } }
        }.panel()
    }
    private var cloud: some View {
        let keys = page == .overview || page == .sleep ? ["Sleep","HRV","Resting HR"] : Array(names.prefix(3))
        let x = values(keys[0]), y = values(keys[1]), z = values(keys[2])
        let days = x.keys.filter { y[$0] != nil && z[$0] != nil }.sorted()
        return VStack(alignment:.leading,spacing:10) {
            Text((demo ? "FAKE  /  " : "") + "3D  •  \(days.count) matched days").font(.headline.monospaced()).metricHover(inputs(keys,days))
            HStack {
                ForEach(0..<3,id:\.self) { i in
                    let series = [x,y,z][i]
                    let v = days.compactMap { series[$0] }
                    Text(["X","Y","Z"][i] + " " + keys[i] + " " + (v.min() ?? 0).formatted(.number.precision(.fractionLength(1))) + "–" + (v.max() ?? 0).formatted(.number.precision(.fractionLength(1))))
                }
            }.font(.caption).foregroundStyle(.secondary).metricHover(inputs(keys,days))
            Picker("Plot", selection: $plotFlat) {
                Text("3D").tag(false)
                Text("2D").tag(true)
            }.pickerStyle(.segmented).frame(maxWidth: 160).accessibilityIdentifier("plot-dimension")
            if !plotFlat {
            ChartGuide("Each point is one shared day. Height shows " + keys[2] + " (" + snapshot.unit(for: keys[2]) + "). Switch to Points to see only observations.")
            if page != .space || days.isEmpty || SurfaceGPU.shared == nil {
                GraphExplanation("3D • " + keys.joined(separator:" × "),fake:demo) {
                    GraphReading.surface(keys,days,[x,y,z], units: Dictionary(uniqueKeysWithValues: keys.map { ($0, snapshot.unit(for: $0)) }))
                }
            }
            if days.isEmpty { ContentUnavailableView("No shared dates",systemImage:"cube") }
            else if SurfaceGPU.shared != nil {
                if page == .space {
                    let base = HealthStatistics.baseline(values(keys[2],all:true),before:days.last!)
                    let data = ExplorerData(names:keys,days:days,samples:days.map { SIMD3(Float(x[$0]!),Float(y[$0]!),Float(z[$0]!)) },
                                            baseline:base?.mean,fake:demo || TestSession.navigation,
                                            units:Dictionary(uniqueKeysWithValues: keys.map { ($0, snapshot.unit(for: $0)) }))
                    ExplorerPlot(data:data,selected:cursor.flatMap { days.firstIndex(of:Calendar.current.startOfDay(for:$0)) },
                                 pick:{ cursor = days[$0] })
                        .id(keys)
                } else {
                SurfacePanel(provenance:inputs(keys,days),samples:days.map { SIMD3(Float(x[$0]!),Float(y[$0]!),Float(z[$0]!)) },
                             selected:cursor.flatMap { day in days.firstIndex { Calendar.current.isDate($0,inSameDayAs:day) } },
                             pick:{ cursor = days[$0] })
                }
                if let cursor = cursor.map({ Calendar.current.startOfDay(for:$0) }), days.contains(cursor) {
                    Text(Self.formatter.string(from:cursor) + " • " + keys.map { name in
                        name + " " + (values(name)[cursor]?.formatted(.number.precision(.fractionLength(0...2))) ?? "—") + " " + snapshot.unit(for: name)
                    }.joined(separator:" · ")).font(.caption.monospacedDigit())
                }
            } else {
                Chart3D(days,id:\.self) { d in
                    PointMark(x:.value(keys[0],x[d]!),y:.value(keys[1],y[d]!),z:.value(keys[2],z[d]!))
                        .symbol(.sphere).symbolSize(size)
                        .foregroundStyle(cursor.map { Calendar.current.isDate($0,inSameDayAs:d) } == true ? Color.orange : theme.ink)
                }.frame(height:310).metricHover(inputs(keys,days))
            }
            if SurfaceGPU.shared == nil { HStack { Text("Drag to rotate"); Slider(value:$size,in:0.02...0.12).accessibilityLabel("Point size") } }
            } else {
                PairScatterCharts(
                    names: keys,
                    units: Dictionary(keys.map { ($0, snapshot.unit(for: $0)) }, uniquingKeysWith: { first, _ in first }),
                    days: days,
                    series: [x, y, z],
                    fake: demo || TestSession.navigation,
                    selected: cursor.map { Calendar.current.startOfDay(for: $0) },
                    pick: { cursor = $0 }
                )
            }
        }.panel()
    }
    private var heatmap: some View {
        let maps = matrix.map(values)
        return VStack(alignment:.leading) {
            GraphExplanation("Correlation matrix") {
                let result = HealthStatistics.pearson(values(selectedPair[0]),values(selectedPair[1]))
                return "Choose a row and column. Mint shows positive r and orange negative r. More saturated cells are farther from zero. The diagonal compares each series with itself. A dash means insufficient data or variation.\n\nSelected • " + selectedPair.joined(separator:" × ") + "\n" + GraphReading.correlation(result.r,result.sharedDays)
            }
            Text("Pearson r  /  Select a cell to compare daily series • n = shared days • — = insufficient variation or n < 3")
            Grid(horizontalSpacing:5,verticalSpacing:5) {
                GridRow { Text(""); ForEach(matrix,id:\.self) { Text($0).metricHover(origin($0)) } }
                ForEach(matrix.indices,id:\.self) { i in
                    GridRow {
                        Text(matrix[i]).metricHover(origin(matrix[i]))
                        ForEach(matrix.indices,id:\.self) { j in
                            let pairing = HealthStatistics.pearson(maps[i],maps[j])
                            let r = pairing.r
                            Button { selectedPair = [matrix[i],matrix[j]] } label: {
                                Text((r?.formatted(.number.precision(.fractionLength(2))) ?? "—") + "  n=\(pairing.sharedDays)")
                                    .frame(maxWidth:.infinity).padding(.vertical,8)
                                    .background(((r ?? 0) < 0 ? Color.orange : .mint).opacity(0.08+0.58*abs(r ?? 0)),in:RoundedRectangle(cornerRadius:5))
                            }.buttonStyle(.plain)
                            .metricHover(inputs([matrix[i],matrix[j]],maps[i].keys.filter { maps[j][$0] != nil }))
                        }
                    }
                }
            }.font(.caption.monospaced())
        }.panel()
    }
}

private extension View {
    func panel() -> some View {
        modifier(PlotCard())
    }
}

private struct PlotCard: ViewModifier {
    @AppStorage("plotTheme") private var theme = PlotTheme.ocean
    func body(content:Content) -> some View {
        content.padding(14).frame(maxWidth:.infinity,alignment:.leading)
            .background(theme == .piano ? Color.black : Color(red:0.04,green:0.075,blue:0.095),in:RoundedRectangle(cornerRadius:12))
            .overlay(RoundedRectangle(cornerRadius:12).stroke(theme.ink.opacity(0.24)))
    }
}

/// Counts of the Watch's own ECG labels and the selected recording's label. Descriptive only.
struct ECGLabelSummary: View {
    let details: [String:ECGDetails]
    let selected: ECGDetails?
    nonisolated static func counts(_ details:[String:ECGDetails]) -> [(label:String,count:Int)] {
        Dictionary(grouping:details.values) { $0.classification.isEmpty ? "No label" : $0.classification }
            .map { ($0.key,$0.value.count) }
            .sorted { $0.count != $1.count ? $0.count > $1.count : $0.label < $1.label }
    }
    static func tint(_ label:String) -> Color { label.isEmpty ? .secondary : .primary }
    var body: some View {
        VStack(alignment:.leading,spacing:6) {
            HStack(spacing:14) {
                Text("Apple Watch labels").font(.headline)
                ForEach(Self.counts(details),id:\.label) { item in
                    Text("\(item.count) \(item.label)").foregroundStyle(Self.tint(item.label)).monospacedDigit()
                }
            }
            if let selected {
                Text("This recording • " + (selected.classification.isEmpty ? "No label" : selected.classification)
                     + (selected.symptoms.isEmpty ? " • No symptoms logged" : " • Symptoms: " + selected.symptoms))
                    .foregroundStyle(Self.tint(selected.classification))
            }
            Text("Labels are written by the Apple Watch ECG app and shown unchanged. This app does not classify or interpret ECGs.")
                .font(.caption).foregroundStyle(.secondary)
        }.accessibilityIdentifier("ecg-labels")
    }
}

/// Owner-entered context, separate from Apple Watch classification. Nothing is inferred.
nonisolated enum ECGRecordingContext: String, CaseIterable, Codable, Sendable {
    case unlabelled = "Unlabelled"
    case resting = "Resting"
    case postExercise = "Post-exercise"
}

nonisolated enum ECGContextLabels {
    static let storageKey = "ecg-context-v1"
    static func read(_ data:Data) -> [String:ECGRecordingContext] {
        (try? JSONDecoder().decode([String:ECGRecordingContext].self,from:data)) ?? [:]
    }
    static func context(_ key:String,in labels:[String:ECGRecordingContext]) -> ECGRecordingContext {
        labels[key] ?? .unlabelled
    }
    static func filtered(_ keys:[String], by group:ECGRecordingContext?, labels:[String:ECGRecordingContext]) -> [String] {
        keys.sorted(by:>).filter { key in group.map { context(key,in:labels) == $0 } ?? true }
    }
    static func updated(_ data:Data, keys:[String], context:ECGRecordingContext) throws -> Data {
        var labels = read(data)
        for key in keys {
            if context == .unlabelled { labels.removeValue(forKey:key) }
            else { labels[key] = context }
        }
        return try JSONEncoder().encode(labels)
    }
}

private struct ECGPanel: View {
    @AppStorage("plotTheme") private var theme = PlotTheme.ocean
    private func label(_ key:String) -> String {
        guard let text = snapshot.ecgDetails?[key]?.classification, !text.isEmpty else { return "" }
        return "  •  " + text
    }

    let snapshot: HealthSnapshot
    var onAISelection:((WorkspaceAISelection)->Void)? = nil
    @AppStorage(ECGContextLabels.storageKey) private var contextData = Data()
    @State private var group:ECGRecordingContext? = nil
    @State private var selection:String?
    @State private var confirmingBulk = false
    @State private var offset = 0.0
    @State private var seconds = 3.0
    @State private var time: Double?
    private struct Sample {
        var seconds:Double
        var voltage:Double
    }
    var body: some View {
        let labels = ECGContextLabels.read(contextData)
        let available = Array(snapshot.ecgs.keys)
        let keys = ECGContextLabels.filtered(available,by:group,labels:labels)
        let unlabelled = ECGContextLabels.filtered(available,by:.unlabelled,labels:labels)
        let key = selection.flatMap { keys.contains($0) ? $0 : nil } ?? keys.first
        VStack(alignment:.leading,spacing:16) {
            Picker("ECG group",selection:$group) {
                Text("All").tag(nil as ECGRecordingContext?)
                ForEach(ECGRecordingContext.allCases,id:\.self) { Text($0.rawValue).tag(Optional($0)) }
            }.pickerStyle(.segmented).accessibilityIdentifier("ecg-context-filter")
            Text("Recording context is entered by you, not inferred from heart rate or rhythm.").font(.caption).foregroundStyle(.secondary)
            if !unlabelled.isEmpty {
                Button("Mark unlabelled recordings post-exercise…") { confirmingBulk = true }
                    .accessibilityIdentifier("ecg-context-bulk")
            }
            if let key, let samples = snapshot.ecgs[key], samples.count > 1 {
            let limit = max(0,samples.count-Int(seconds*512))
            let first = min(limit,Int(offset))
            let last = min(samples.count,first+Int(seconds*512))
            VStack(alignment:.leading,spacing:16) {
                Picker("Lead I  /  \(keys.count) ECGs",selection:Binding(get:{ key },set:{ selection = $0 })) {
                    ForEach(keys,id:\.self) { Text($0 + label($0)).tag($0) }
                }
                Picker("Recording context",selection:Binding(
                    get:{ ECGContextLabels.context(key,in:labels) },
                    set:{ if let updated = try? ECGContextLabels.updated(contextData,keys:[key],context:$0) { contextData = updated } }
                )) {
                    ForEach(ECGRecordingContext.allCases,id:\.self) { Text($0.rawValue).tag($0) }
                }.pickerStyle(.segmented).accessibilityIdentifier("ecg-context-recording")
                if let details = snapshot.ecgDetails, !details.isEmpty {
                    ECGLabelSummary(details:details.filter { keys.contains($0.key) }, selected:details[key])
                }
                Text("512 Hz  •  µV  /  Drag to inspect voltage").metricHover("Source: Apple Health Lead I ECG CSV. The surface uses every eighth voltage sample.")
                GraphExplanation("Lead I voltage") {
                    "Time runs left to right at 512 samples per second. Height is voltage. Drag to read a sample.\n\nWindow starts at " + GraphReading.number(Double(first)/512) + " s • " + GraphReading.stats(Array(samples[first..<last]),"µV") + "\n\n" + FeynmanNotes.chart(.ecg)
                }
                let trace = (first..<last).map { Sample(seconds:Double($0)/512,voltage:samples[$0]) }
                Chart {
                    LinePlot(trace,x:.value("Seconds",\.seconds),y:.value("µV",\.voltage)).foregroundStyle(theme.ink)
                    if let time {
                        RuleMark(x:.value("Seconds",time)).foregroundStyle(.orange)
                    }
                }.frame(height:280).chartXSelection(value:$time).metricHover("ECG • Apple Health Lead I CSV • 512 Hz • µV")
                if let time, (first..<last).contains(Int(time*512)) {
                    Text("\(time, specifier:"%.3f") s  •  \(samples[Int(time*512)],specifier:"%.1f") µV").monospacedDigit()
                }
                Slider(value:$offset,in:0...Double(max(1,limit))) { Text("Position") }
                Slider(value:$seconds,in:1...6,step:1) { Text("Window • \(Int(seconds)) s") }
                ChartGuide("The trace measures voltage over time. The surface stacks one-second strips to compare waveform shapes. Strips start at the window offset, independent of heartbeat timing.")
                Text("3D ECG • X seconds within strip  /  Y strip index  /  Z µV • Every eighth sample")
                if SurfaceGPU.shared != nil {
                    let sequence = Array(stride(from:first,to:last,by:8))
                    let points = sequence.map { i in
                        SIMD3(Float((i-first)%512)/512,Float((i-first)/512),Float(samples[i]))
                    }
                    GraphExplanation("3D ECG strips") {
                        "X measures seconds within each strip. Y counts consecutive one-second strips from the window start. Z shows voltage. Strips are independent of beat timing.\n\nEvery eighth sample from the visible window • " + GraphReading.stats(sequence.map { samples[$0] },"µV") + "\n\nWhite points are inputs. The mesh estimates between them. Use the original trace for full resolution.\n\n" + FeynmanNotes.chart(.ecg)
                    }
                    SurfacePanel(provenance:"3D ECG • Apple Health Lead I CSV\nEvery eighth sample • stacked one-second strips • µV",samples:points,selected:time.map { (Int($0*512)-first)/8 })
                } else {
                    Text("Metal unavailable • Use the trace above")
                }
                DisclosureGroup("Align candidate R peaks • full recording") { PeakOverlay(samples:samples) }
                Text("ECG recording timeline").font(.headline)
                ForEach(keys,id:\.self) { row in
                    Button { selection = row } label: {
                        HStack {
                            Image(systemName:row == key ? "waveform.circle.fill" : "waveform.circle")
                            Text(row)
                            Text(ECGContextLabels.context(row,in:labels).rawValue).font(.caption)
                            Text(snapshot.ecgDetails?[row]?.classification ?? "")
                                .foregroundStyle(ECGLabelSummary.tint(snapshot.ecgDetails?[row]?.classification ?? ""))
                            Spacer()
                            Text((Double(snapshot.ecgs[row]?.count ?? 0)/512).formatted(.number.precision(.fractionLength(1))) + " s")
                        }.contentShape(Rectangle())
                    }.buttonStyle(.plain).foregroundStyle(row == key ? Color.mint : .secondary)
                }
            }
            } else {
                Text(available.isEmpty ? "No ECG recordings available" : "No ECG recordings in this group")
                    .foregroundStyle(.secondary)
            }
        }.panel()
            .onAppear { onAISelection?(WorkspaceAISelection(workspace:.ecg,ecgGroup:group,ecgKey:key)) }
            .onChange(of:key) { offset = 0; time = nil; onAISelection?(WorkspaceAISelection(workspace:.ecg,ecgGroup:group,ecgKey:key)) }
            .onChange(of:group) { onAISelection?(WorkspaceAISelection(workspace:.ecg,ecgGroup:group,ecgKey:key)) }
            .confirmationDialog("Mark \(unlabelled.count) unlabelled recordings post-exercise?",isPresented:$confirmingBulk) {
                Button("Mark as post-exercise") {
                    if let data = try? ECGContextLabels.updated(contextData,keys:unlabelled,context:.postExercise) { contextData = data }
                }
                Button("Cancel",role:.cancel) {}
            } message: {
                Text("Only confirm if every unlabelled recording was taken after exercise. This changes context labels only, not the ECG files or Apple Watch labels.")
            }
    }
}
