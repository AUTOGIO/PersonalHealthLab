import SwiftUI
import Charts

struct StudyNight: Decodable, Identifiable {
    let day: String
    let anchor: String
    let values: [Double]
    /// Word myAir shows for the mask seal. Files prepared before the import existed have none.
    var seal: String?
    var id: String { day }
    var recorded: Bool { day == anchor }

    /// Isolated sessions write to a temporary file, never to the real one.
    static let fileURL = TestSession.isolated
        ? URL.temporaryDirectory.appending(path:"PHL-Test-myair-" + UUID().uuidString + ".json")
        : URL.applicationSupportDirectory.appending(path:"myair-study.json")

    static func decode(_ data:Data) -> [StudyNight]? {
        guard let nights = try? JSONDecoder().decode([Self].self,from:data),
              nights.allSatisfy({ $0.values.count == 9 }) else { return nil }
        return nights
    }

    static func load() -> [StudyNight] {
        if TestSession.isolated && !FileManager.default.fileExists(atPath:fileURL.path) {
            return [StudyNight(day:"2001-01-01",anchor:"2001-01-01",values:[240,2,8,2,40,15,4,4,63]),
                    StudyNight(day:"2001-01-02",anchor:"2001-01-01",values:[250,2,8,2,41,15,4,4,64])]
        }
        guard let data = try? Data(contentsOf:fileURL) else { return [] }
        return decode(data) ?? []
    }

    /// The source word is optional; a missing value is never a seal assessment.
    var sealDisplay: String {
        let word = seal?.trimmingCharacters(in:.whitespacesAndNewlines) ?? ""
        return word.isEmpty ? "Unknown (not recorded)" : word
    }

    /// Inclusive calendar window ending on the last date in the study, not the last N rows.
    static func inRange(_ nights:[StudyNight], days:Int?) -> [StudyNight] {
        let ordered = nights.sorted { $0.day < $1.day }
        guard let days else { return ordered }
        guard days > 0, let end = ordered.last?.day else { return [] }
        var calendar = Calendar(identifier:.gregorian)
        calendar.timeZone = TimeZone(secondsFromGMT:0)!
        let formatter = DateFormatter()
        formatter.calendar = calendar
        formatter.locale = Locale(identifier:"en_US_POSIX")
        formatter.timeZone = calendar.timeZone
        formatter.dateFormat = "yyyy-MM-dd"
        guard let last = formatter.date(from:end), formatter.string(from:last) == end,
              let first = calendar.date(byAdding:.day,value:1-days,to:last) else { return [] }
        let start = formatter.string(from:first)
        return ordered.filter { $0.day >= start && $0.day <= end }
    }

    func display(_ index:Int) -> String {
        let n = values[index]
        if index == 0 { return String(format:"%02d:%02d",Int(n)/60,Int(n)%60) }
        if index == 1 || index == 2 { return n.formatted(.number.precision(.fractionLength(1))) }
        return n.formatted()
    }
}

struct MyAirStudy: View {
    let nights: [StudyNight]
    /// Every saved night, so a week is complete even when the chosen range cuts it.
    let all: [StudyNight]
    @State private var selected: Int?
    @Binding var fill: Bool
    var allowFake = true
    let delete: (String) -> Void
    @State private var deleting: String?
    private let titles = ["Usage · hh:mm","Events/h","Pressure · cmH₂O","Mask on/off","Usage /70","Seal /20","Events /5","Mask /5","myAir /100"]

    var body: some View {
        let recorded = nights.filter(\.recorded)
        let rows = fill ? nights : recorded
        let focus = rows.indices.contains(selected ?? -1) ? selected : rows.lastIndex(where:\.recorded) ?? rows.indices.last
        VStack(alignment:.leading,spacing:10) {
            HStack {
                Text("myAir study").font(.title2.bold()).accessibilityIdentifier("source-therapy")
                if allowFake { Toggle("Include FAKE nights",isOn:$fill).toggleStyle(.switch).accessibilityIdentifier("study-fill") }
                Spacer()
                Text("\(recorded.count) recorded • \(rows.count-recorded.count) FAKE").foregroundStyle(fill ? Color.orange : Color.mint).accessibilityIdentifier(fill ? "study-mixed" : "study-recorded")
            }
            Text(fill ? "Mint diamonds • myAir screenshots     Orange dots • FAKE within ±10% of the nearest screenshot. Study only. Leak unavailable." : "Mint diamonds • myAir screenshots only. Select a diamond or table row to inspect a night. Leak unavailable.").font(.callout)
            if let focus {
                let night = rows[focus]
                HStack {
                    Text(night.day + (night.recorded ? "  •  myAir screenshot" + "  •  Mask seal • " + night.sealDisplay : "  •  FAKE  •  Based on " + night.anchor))
                        .foregroundStyle(night.recorded ? Color.mint : Color.orange).font(.headline)
                    if night.recorded { Button("Delete night…") { deleting = night.day } }
                }
                Text("Points   Usage \(night.display(4))/70    Seal \(night.display(5))/20    Events \(night.display(6))/5    Mask \(night.display(7))/5    Total \(night.display(8))/100")
                ScrollView {
                    LazyVGrid(columns:[GridItem(.adaptive(minimum:310))],spacing:12) {
                        ForEach([8,0,1,2,3,5,4,6,7],id:\.self) { metric in
                            VStack(alignment:.leading) {
                                HStack {
                                    Text(titles[metric]).bold().accessibilityIdentifier("study-chart-\(metric)")
                                    Spacer()
                                    Text((night.recorded ? "myAir " : "FAKE ") + night.display(metric))
                                        .foregroundStyle(night.recorded ? Color.mint : Color.orange)
                                }
                                GraphExplanation(titles[metric]) {
                                    let unit = ["decimal hours","events/h","cmH₂O","cycles","points","points","points","points","points"][metric]
                                    let measurements = recorded.map { $0.values[metric] / (metric == 0 ? 60 : 1) }
                                    let guide = metric == 0 ? "Usage height is decimal hours. The card shows hours and minutes." : metric < 4 ? "Height shows the nightly measurement." : "Height is a score out of the maximum in the title, separate from the measurement."
                                    let extras = rows.count-recorded.count
                                    return guide + " Nights run left to right in display order. Mint diamonds mark source nights.\n\nSource nights only • " +
                                        GraphReading.stats(measurements,unit) +
                                        (extras > 0 ? "\n\(extras) orange FAKE nights are excluded from the summary." : "") +
                                        "\n\nSelected • \(night.day) • " + (night.recorded ? "Source " : "FAKE ") + night.display(metric) + "\n\n" + FeynmanNotes.metric(titles[metric])
                                }
                                graph(rows,metric,focus)
                            }.padding().background(.quaternary,in:RoundedRectangle(cornerRadius:12))
                        }
                    }
                    summary(night,recorded)
                    LazyVStack {
                        ForEach(rows.indices.reversed(),id:\.self) { i in
                            let item = rows[i]
                            Button {
                                selected = i
                            } label: {
                                HStack {
                                    Text(item.day)
                                    Text(item.recorded ? "myAir" : "FAKE").foregroundStyle(item.recorded ? Color.mint : Color.orange)
                                    Spacer()
                                    Text("\(item.display(8))/100    \(item.display(0)) h    \(item.display(1)) events/h    \(item.display(2)) cmH₂O    \(item.display(3)) mask cycles")
                                }.monospacedDigit().padding(5).contentShape(Rectangle()).background(i == focus ? Color.secondary.opacity(0.2) : .clear)
                            }.buttonStyle(.plain).accessibilityIdentifier("study-row-\(i)")
                        }
                    }
                }
            } else {
                Text("No screenshot nights in this range. Choose 30D or longer.")
            }
        }.frame(maxHeight:.infinity,alignment:.top).onChange(of:fill) { selected = nil }
        .confirmationDialog("Delete the myAir night \(deleting ?? "")?",isPresented:Binding(get:{ deleting != nil },set:{ if !$0 { deleting = nil } }),presenting:deleting) { day in
            Button("Delete night",role:.destructive) { delete(day) }
        } message: { _ in
            Text("FAKE nights based on it are removed too. The screenshot itself is not touched.")
        }
    }

    private func summary(_ night:StudyNight,_ recorded:[StudyNight]) -> some View {
        VStack(alignment:.leading,spacing:6) {
            Text("Night summary  •  " + night.day).font(.headline)
            if night.recorded {
                ForEach(NightSummary.sentences(for:night,among:recorded),id:\.self) { Text($0) }
                if let week = NightSummary.week(endingOn:night,among:all) {
                    Text("Week ending on this night").font(.headline).padding(.top,6)
                    Text(week)
                }
                Text("Describes the numbers myAir showed. Not medical advice.").font(.caption).foregroundStyle(.secondary)
            } else {
                Text("This is a generated FAKE night, so it has no summary. Select a mint diamond.").foregroundStyle(.orange)
            }
        }
        .textSelection(.enabled).fixedSize(horizontal:false,vertical:true)
        .padding().frame(maxWidth:.infinity,alignment:.leading)
        .background(.quaternary,in:RoundedRectangle(cornerRadius:12)).padding(.vertical,6)
        .accessibilityElement(children:.contain).accessibilityIdentifier("night-summary")
    }

    private func graph(_ rows:[StudyNight],_ metric:Int,_ focus:Int) -> some View {
        let maximum = [0.0,0,0,0,70,20,5,5,100][metric]
        let top = maximum > 0 ? maximum : max(1,(rows.map { $0.values[metric] }.max() ?? 0) / (metric == 0 ? 60 : 1) * 1.1)
        return VStack(spacing:3) {
            Chart {
                ForEach(rows.indices,id:\.self) { i in
                    let item = rows[i]
                    let y = item.values[metric] / (metric == 0 ? 60 : 1)
                    if fill {
                        LineMark(x:.value("Night",i),y:.value("Value",y)).foregroundStyle(.orange.opacity(0.55))
                    }
                    if item.recorded {
                        PointMark(x:.value("Night",i),y:.value("Value",y)).symbol(.diamond).symbolSize(85).foregroundStyle(.mint)
                    } else {
                        PointMark(x:.value("Night",i),y:.value("Value",y)).symbolSize(10).foregroundStyle(.orange)
                    }
                }
                RuleMark(x:.value("Selection",focus)).foregroundStyle(.secondary)
            }.chartXSelection(value:Binding<Int?>(get:{ selected },set:{ value in
                if let value, rows.indices.contains(value) { selected = value }
            }))
            .chartXScale(range:.plotDimension(startPadding:10,endPadding:10))
            .chartYScale(domain:0...top,range:.plotDimension(startPadding:6,endPadding:6))
            .chartXAxis(.hidden)
            .chartYAxisLabel(metric == 0 ? "decimal hours" : "")
            HStack {
                Text(rows.count > 90 ? rows[0].day : String(rows[0].day.suffix(5)))
                Spacer()
                if rows.count > 2 {
                    Text(String(rows[rows.count/2].day.suffix(5)))
                    Spacer()
                }
                if rows.count > 1 { Text(rows.count > 90 ? rows[rows.count-1].day : String(rows[rows.count-1].day.suffix(5))) }
            }.font(.caption.monospacedDigit()).foregroundStyle(.secondary)
        }.frame(height:134)
    }
}
