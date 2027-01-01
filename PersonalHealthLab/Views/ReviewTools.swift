import SwiftUI
import SwiftData
import Charts
import UniformTypeIdentifiers

struct EvidencePanel: View {
    let snapshot: HealthSnapshot
    let dates: [String:Date]
    let lower: Date
    let upper: Date
    @State private var first = "Exercise"
    @State private var second = "Sleep"
    @State private var lag = 1
    @State private var excluded: Date?
    @State private var day = Date()
    @State private var raw = "SpO₂"
    @State private var mode = 0
    private var names: [String] {
        if snapshot.series["Usage"] != nil { return TherapyFile.names }
        return Set(StoreSnapshot.seriesNames.values).union(["Sleep","Deep","Core","REM","Unspecified","Conflict"]).union(snapshot.series.keys).sorted()
    }
    private func map(_ name:String) -> [Date:Double] {
        var values = [Date:Double]()
        for (key,x) in snapshot.series[name] ?? [:] {
            if let d = dates[key], d >= lower && d <= upper { values[d] = x }
        }
        return values
    }
    var body: some View {
        VStack(alignment:.leading,spacing:12) {
            Picker("Analysis",selection:$mode) {
                Text("Coverage").tag(0)
                Text("Lag & sensitivity").tag(1)
                if snapshot.series["Usage"] == nil { Text("Raw samples").tag(2) }
                Text("Calendar notes").tag(3)
            }.pickerStyle(.segmented)
            switch mode {
            case 0: coverage
            case 1: comparison
            default:
                DatePicker("Local day",selection:$day,displayedComponents:.date)
                if mode == 2 {
                    Picker("Apple Health metric",selection:$raw) {
                        ForEach(StoreSnapshot.seriesNames.values.sorted() + ["Sleep"],id:\.self) { Text($0).tag($0) }
                    }
                    RawDay(day:day,name:raw)
                } else {
                    LocalText(key:ReviewText.note(day),prompt:"Exercise, medication, travel or context")
                        .id(day)
                }
            }
        }.onAppear {
            day = upper
            if snapshot.series["Usage"] != nil { first = "Usage"; second = "AHI" }
        }
    }
    private var coverage: some View {
        let start = max(lower,dates.values.min() ?? upper)
        let count = max(1,1+(Calendar.current.dateComponents([.day],from:start,to:upper).day ?? 0))
        return VStack(alignment:.leading) {
            Text("\(start.formatted(date:.abbreviated,time:.omitted)) – \(upper.formatted(date:.abbreviated,time:.omitted)) • \(count) calendar days • excludes previews")
            LazyVGrid(columns:[GridItem(.adaptive(minimum:240))],spacing:10) {
                ForEach(names,id:\.self) { name in
                    let n = map(name).count
                    VStack {
                        HStack {
                            Text(name)
                            Spacer()
                            Text("\(n)/\(count) · \(StoreSnapshot.coveragePercent(observed:n,days:count))%").monospacedDigit()
                        }
                        GraphExplanation(name + " coverage") {
                            "\(n) of \(count) calendar days have a value for \(name) • \(StoreSnapshot.coveragePercent(observed:n,days:count))% rounded to the nearest whole percent. The remaining \(count-n) days lack a value. This bar counts days, not samples or hours. Preview values are excluded.\n\n" + FeynmanNotes.metric(name)
                        }
                        ProgressView(value:Double(n)/Double(count))
                    }.padding(8)
                }
            }
            if snapshot.series["Usage"] == nil {
            Text("Conflict • \(map("Conflict").values.reduce(0,+),specifier:"%.2f") h counted once in sleep and left unstaged. Unspecified means no specific stage.")
            Text("Breathing disturbances • Apple estimate in events/h, distinct from AHI. Stored rows excluded for unknown units across all dates: \(snapshot.rejectedUnits ?? 0).")
            }
        }
    }
    private func number(_ value:Double?) -> String {
        value?.formatted(.number.precision(.fractionLength(3))) ?? "—"
    }
    private var comparison: some View {
        let pairs = ReviewMath.pairs(map(first),map(second),lag:lag)
        let kept = pairs.filter { $0.0 != excluded }
        let r = HealthStatistics.pearson(pairs.map(\.1),pairs.map(\.2))
        let adjusted = HealthStatistics.pearson(kept.map(\.1),kept.map(\.2))
        return VStack(alignment:.leading,spacing:10) {
            HStack {
                Picker("X",selection:$first) { ForEach(names,id:\.self) { Text($0).tag($0) } }
                Picker("Y",selection:$second) { ForEach(names,id:\.self) { Text($0).tag($0) } }
                Stepper("Y offset \(lag) \(abs(lag) == 1 ? "day" : "days")",value:$lag,in: -14...14)
            }
            Text("X on day d versus Y on d + offset • both dates must be inside the window.")
            Text("All pairs   r \(number(r))    n \(pairs.count)").font(.headline)
            if let ci = ReviewMath.interval(r,n:pairs.count) {
                Text("Approximate 95% Fisher interval   \(number(ci.lowerBound)) to \(number(ci.upperBound))")
            } else { Text("Interval unavailable • needs ≥4 pairs and |r| < 1.") }
            Text("Assumes independent pairs and approximate bivariate normality. Repeated days can narrow this interval artificially. Exploratory only.").foregroundStyle(.secondary)
            Picker("Omit one X date",selection:$excluded) {
                Text("None").tag(Date?.none)
                ForEach(pairs.map(\.0),id:\.self) { d in Text(d.formatted(date:.abbreviated,time:.omitted)).tag(Optional(d)) }
            }
            Text("Remaining   r \(number(adjusted))    n \(kept.count)    Δr \(number(adjusted.flatMap { a in r.map { a-$0 } }))")
            GraphExplanation(first + " × " + second) {
                "Each dot compares \(first) on one date with \(second) at offset \(lag) days. Positive offsets look forward. Both dates must fall in the window.\n\nAll • " + GraphReading.correlation(r,pairs.count) +
                    (excluded.map { "\n\nOmitting " + $0.formatted(date:.abbreviated,time:.omitted) + " • " + GraphReading.correlation(adjusted,kept.count) } ?? "")
            }
            Chart(kept,id:\.0) { p in
                PointMark(x:.value(first,p.1),y:.value(second,p.2)).foregroundStyle(.mint)
            }.chartXAxisLabel(first).chartYAxisLabel(second).frame(height:210)
            .metricHover("\(first) × \(second) • recorded values • offset \(lag) \(abs(lag) == 1 ? "day" : "days") • \(kept.count) pairs")
        }.onChange(of:first) { excluded = nil }.onChange(of:second) { excluded = nil }.onChange(of:lag) { excluded = nil }
    }
}

private struct RawDay: View {
    @Query var rows:[HealthObservation]
    init(day:Date,name:String) {
        let sleep = name == "Sleep"
        let metric = StoreSnapshot.seriesNames.first { $0.value == name }?.key ?? "sleepAnalysis"
        let calendar = Calendar.current
        let midnight = calendar.startOfDay(for:day)
        let end = sleep ? calendar.date(bySettingHour:12,minute:0,second:0,of:midnight)! : calendar.date(byAdding:.day,value:1,to:midnight)!
        let start = calendar.date(byAdding:.day,value:-1,to:end)!
        _rows = Query(filter:#Predicate<HealthObservation> { row in
            row.metricID == metric && row.start < end && (sleep ? row.end > start : row.start >= start)
        },sort:\.start)
    }
    var body: some View {
        Text("\(rows.count) original observations • before daily aggregation")
        ScrollView {
            LazyVStack(alignment:.leading) {
                ForEach(rows) { row in
                    Text("\(row.start.formatted()) – \(row.end.formatted())   \(RecordedQuantity.display(metricID:row.metricID,raw:row.originalValue,unit:row.originalUnit))   ·   \(MetricOrigin.label(row.sourceName,row.deviceName))")
                }
            }.textSelection(.enabled)
        }.frame(height:220)
    }
}

struct LocalText:View {
    let key:String
    let prompt:String
    @State private var draft = ""
    @State private var status = ""
    @AppStorage(ReviewText.storageKey) private var storage = Data()
    var body: some View {
        let records = ReviewText.read(storage)
        HStack {
            TextField(prompt,text:$draft)
            Button("Save") {
                do {
                    storage = try ReviewText.updated(storage,key:key,text:draft)
                    status = draft.isEmpty ? "Removed" : "Saved"
                } catch { status = "Could not save. Existing entries preserved." }
            }
            Text(status)
        }.onAppear { draft = records[key] ?? "" }.onChange(of:draft) { status = "" }
        if let saved = records[key] { Text(saved).textSelection(.enabled) }
    }
}

struct PeakOverlay:View {
    let samples:[Double]
    var body:some View {
        let peaks = ReviewMath.peaks(samples)
        Text("\(peaks.count) candidate peaks • ±250 ms • approximate R alignment. Motion or other deflections can be selected. Inspect the original trace.")
        GraphExplanation("Aligned candidate peaks") {
            "\(peaks.count) candidates from \(GraphReading.number(Double(samples.count)/512)) seconds of recording. Each trace spans 250 ms on either side of a candidate. Orange marks zero time. Compare voltage in µV at matching offsets. Motion can also produce candidates."
        }
        Chart {
            ForEach(peaks,id:\.self) { peak in
                ForEach(Array(stride(from:-128,through:128,by:4)),id:\.self) { offset in
                    LineMark(x:.value("ms",Double(offset)*1000/512),y:.value("µV",samples[peak+offset]),series:.value("Peak",peak))
                        .foregroundStyle(.mint.opacity(0.45))
                }
            }
            RuleMark(x:.value("Reference",0)).foregroundStyle(.orange)
        }.chartXAxisLabel("Milliseconds from candidate").chartYAxisLabel("µV").frame(height:220)
        .metricHover("Lead I CSV • local voltage excursions • 512 Hz")
    }
}
