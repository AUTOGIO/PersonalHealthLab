import SwiftUI
import SwiftData
import Charts

struct BiomarkerSeries: Identifiable {
    struct Point: Identifiable {
        let date: Date
        let value: Double
        var id: Date { date }
    }
    struct Key: Hashable {
        let analyte: String
        let unit: String
    }
    let id: Key
    let title: String
    let points: [Point]
    let fake: Bool
    static func build(_ results: [LabResult], order: [String]) -> [Self] {
        let entries = results.filter { $0.value?.isFinite == true && [.verified,.unverifiedEntry,.recordedZero].contains($0.dataStatus) }
        let groups = Dictionary(grouping:entries) { Key(analyte:$0.analyte,unit:$0.unit) }
        var output = groups.map { key, rows in
            let pieces = key.analyte.split(separator:"|",maxSplits:1)
            let label = String(pieces.last ?? "")
            let points = rows.compactMap { row in row.value.map { Point(date:row.collectedAt,value:$0) } }.sorted { $0.date < $1.date }
            return Self(id:key,title:label,points:points,fake:false)
        }.sorted { ($0.title,$0.id.unit) < ($1.title,$1.id.unit) }
        let codes = Set(entries.map { String($0.analyte.prefix(8)) })
        for test in order where !codes.contains(String(test.prefix(8))) {
            let seed = Double(Int(test.prefix(8)) ?? 0)
            let samples = (0..<8).map { i in
                Point(date:Date(timeIntervalSince1970:Double(i)*86400),value:50+20*sin(Double(i)*1.6+seed)+10*cos(Double(i)+seed))
            }
            output.append(Self(id:Key(analyte:test,unit:"demo index"),title:String(test.dropFirst(9)),points:samples,fake:true))
        }
        return output
    }
}

struct BiomarkerDashboard: View {
    var scope:StudyScope = .history
    var onAISelection:((WorkspaceAISelection)->Void)? = nil
    @Environment(AppState.self) private var appState
    @Query(sort:\LabResult.collectedAt) private var results:[LabResult]
    @State private var order = LabOrder.load()
    @State private var query = ""
    @State private var previews = false
    @State private var bars = false
    @State private var period: Timeframe = .all
    var body: some View {
        let all = BiomarkerSeries.build(results.filter { scope.includes(LocalDay.key($0.collectedAt)) },order:order?.blood ?? [])
        let real = all.filter { !$0.fake }
        let visible = all.filter { series in
            ((scope == .history && previews) || !series.fake) && (query.isEmpty || series.title.localizedStandardContains(query) || series.id.analyte.hasPrefix(query))
        }
        let latest = real.compactMap { $0.points.last?.date }.max()
        let start = period.dayCount.flatMap { count in latest.flatMap { Calendar.current.date(byAdding:.day,value:1-count,to:$0) } }
        VStack(alignment:.leading,spacing:14) {
            HStack {
                Label("Lab Biomarkers",systemImage:"testtube.2").font(.title.bold()).foregroundStyle(.mint)
                    .accessibilityIdentifier("source-labs")
                Spacer()
                Button("Open Blood Tests") { appState.workspace = .blood }.buttonStyle(.borderedProminent)
            }
            Text(real.isEmpty ? (previews ? "No saved results yet. All previews are FAKE. Import or enter results in Blood Tests." : "No saved results yet. Import or enter results in Blood Tests.") : "\(real.count) saved series • \(all.count-real.count) tests without entries • Date ranges end at the latest collection.")
                .foregroundStyle(real.isEmpty ? Color.orange : .secondary)
            HStack {
                TextField("Search by test or code",text:$query).textFieldStyle(.roundedBorder)
                Picker("Period",selection:$period) {
                    ForEach(Timeframe.allCases) { Text($0.rawValue).tag($0) }
                }.labelsHidden().pickerStyle(.segmented).frame(width:245).disabled(real.isEmpty)
                Toggle("Bars",isOn:$bars)
                if scope == .history { Toggle("Show FAKE previews",isOn:$previews).accessibilityIdentifier("show-fake") }
            }
            ScrollView {
                LazyVGrid(columns:[GridItem(.adaptive(minimum:350),spacing:14)],spacing:14) {
                    ForEach(visible) { series in
                        BiomarkerCard(series:series,start:start,bars:bars)
                            .id(series.id)
                    }
                }
                if visible.isEmpty { ContentUnavailableView("No matching results",systemImage:"magnifyingglass") }
            }
        }.padding(18).background(Color(red:0.02,green:0.04,blue:0.055))
            .onAppear { onAISelection?(WorkspaceAISelection(workspace:.labs,period:period)) }
            .onChange(of:period) { onAISelection?(WorkspaceAISelection(workspace:.labs,period:period)) }
    }
}

private struct BiomarkerCard:View {
    @AppStorage("plotTheme") private var theme = PlotTheme.ocean

    let series:BiomarkerSeries
    let start:Date?
    let bars:Bool
    @State private var cursor:Date?
    private var tint:Color { series.fake ? .orange : theme.ink }
    var body:some View {
        let samples = series.points.filter { series.fake || $0.date >= (start ?? .distantPast) }
        let focus = cursor.flatMap { t in samples.min { abs($0.date.timeIntervalSince(t)) < abs($1.date.timeIntervalSince(t)) } } ?? samples.last
        VStack(alignment:.leading,spacing:9) {
            Text(series.fake ? "FAKE • SIMULATED • NO SAVED RESULT" : "SAVED • BLOOD TESTS").font(.caption.bold()).foregroundStyle(tint)
            Text(series.title).font(.headline).metricHover(series.fake ? MetricOrigin.simulated : MetricOrigin.lab)
            if let focus {
                HStack {
                    Text(focus.value.formatted(.number.precision(.fractionLength(0...8))) + " " + series.id.unit).font(.title3.bold().monospacedDigit())
                    Spacer()
                    if series.fake { Text("Example only") }
                    else { Text(focus.date.formatted(date:.abbreviated,time:.omitted)) }
                }
                if !series.fake {
                    DisclosureGroup("Lab reference interval • selected result") {
                        let key = ReviewText.interval(series.id.analyte,series.id.unit,focus.date)
                        LocalText(key:key,prompt:"Copy the interval from the report (\(series.id.unit))").id(key)
                    }
                }
                GraphExplanation(series.title,fake:series.fake) {
                    let guide = series.fake ? "Dates and demo indices are simulated. They have no medical units." : "Each mark is one saved result for this component and unit. Read collection dates from left to right."
                    return guide + (bars ? " Compare bar heights." : " Lines connect visits. Intermediate dates have no measured value.") +
                        "\n\n" + GraphReading.stats(samples.map(\.value),series.id.unit) +
                        "\n\nSelected • " + focus.date.formatted(date:.abbreviated,time:.omitted) + " • " + GraphReading.number(focus.value) + " " + series.id.unit + "\n\n" + FeynmanNotes.chart(.lab)
                }
                ChartGuide(series.fake ? "Example index only. Dates and values are simulated." : series.title + " by collection date in " + series.id.unit + ". Each mark is a saved result. Lines connect visits.")
                Chart {
                    ForEach(samples) { p in
                        if bars {
                            BarMark(x:.value("Day",p.date),y:.value(series.id.unit,p.value)).foregroundStyle(tint.opacity(0.65))
                        } else {
                            LineMark(x:.value("Day",p.date),y:.value(series.id.unit,p.value)).foregroundStyle(tint)
                            PointMark(x:.value("Day",p.date),y:.value(series.id.unit,p.value)).foregroundStyle(tint).symbolSize(p.date == focus.date ? 80 : 28)
                        }
                    }
                    if cursor != nil { RuleMark(x:.value("Selected",focus.date)).foregroundStyle(.white.opacity(0.5)) }
                }.chartXAxis(series.fake ? .hidden : .automatic).chartXSelection(value:$cursor).frame(height:148).metricHover(series.title + "\n" + (series.fake ? MetricOrigin.simulated : MetricOrigin.lab))
                Text(series.fake ? "FAKE • Illustrative shape only. No medical units." : "\(samples.count) result(s) • Drag to inspect • No simulated points")
                    .font(.caption).foregroundStyle(series.fake ? tint : .secondary)
            } else {
                Text("No readings in this period. Select ALL to view saved results.").frame(height:190)
            }
        }.padding(14).frame(maxWidth:.infinity,minHeight:270,alignment:.topLeading)
            .background(tint.opacity(0.045),in:RoundedRectangle(cornerRadius:12))
            .overlay(RoundedRectangle(cornerRadius:12).stroke(tint.opacity(0.25)))
            .onChange(of:start) { cursor = nil }
    }
}
