import SwiftUI
import Charts
import SwiftData
import UniformTypeIdentifiers

struct LabOrder: Decodable {
    let date:String
    let blood:[String]
    let cardiac:[String]
    static func load() -> LabOrder? {
        if TestSession.isolated { return LabOrder(date:"Synthetic",blood:["00000001|FAKE sample"],cardiac:[]) }
        let path = URL.applicationSupportDirectory.appending(path:"lab-order.json")
        guard let bytes = try? Data(contentsOf:path) else { return nil }
        return try? JSONDecoder().decode(Self.self,from:bytes)
    }
    static func number(_ text:String) -> Double? {
        let s = text.trimmingCharacters(in:.whitespacesAndNewlines).replacingOccurrences(of:",",with:".")
        guard s.allSatisfy({ $0.isNumber || $0 == "." }), let v = Double(s), v.isFinite else { return nil }
        return v
    }
}

struct BloodTestsView:View {
    var scope:StudyScope = .history
    @AppStorage("plotTheme") private var theme = PlotTheme.ocean

    @Query(sort: \LabResult.collectedAt,order:.reverse) private var results:[LabResult]
    @Environment(\.modelContext) private var context
    @State private var pickingReport = false
    @State private var reportURLs:[URL] = []
    @State private var reviewing = false
    @State private var importMessage = ""
    @State private var order = LabOrder.load()
    @State private var selected = ""
    @State private var search = ""
    @State private var component = ""
    @State private var value = ""
    @State private var unit = ""
    @State private var collected = Date.now
    @State private var editing:LabResult?
    @State private var message = ""
    @State private var series = ""
    @State private var cursor:Date?
    @State private var pendingOnly = false
    private var tests:[String] { order?.blood ?? [] }
    private var current:String { selected.isEmpty ? tests.first ?? "" : selected }
    private var code:String { String(current.prefix(8)) }
    private func entries(_ test:String) -> [LabResult] {
        results.filter { $0.analyte.hasPrefix(String(test.prefix(8))+"|") }
    }
    private var rows:[LabResult] { entries(current) }
    private var visible:[String] {
        tests.filter { (search.isEmpty || $0.localizedStandardContains(search)) && (!pendingOnly || entries($0).isEmpty) }
    }
    private func label(_ r:LabResult) -> String {
        String(r.analyte.dropFirst(9)) + " · " + r.unit
    }
    private var groups:[String] { Set(rows.map(label)).sorted() }
    private var active:String { groups.contains(series) ? series : groups.first ?? "" }
    private var points:[LabResult] { rows.filter { label($0) == active && scope.includes(LocalDay.key($0.collectedAt)) }.reversed() }
    private var panel:Bool { ["40304361","40301397"].contains(code) }
    private var cleaned:String { component.trimmingCharacters(in:.whitespacesAndNewlines) }
    private var units:String { unit.trimmingCharacters(in:.whitespacesAndNewlines) }
    var body: some View {
        VStack(alignment:.leading,spacing:14) {
            HStack {
                Label("Blood Tests",systemImage:"drop.fill").font(.title.bold()).foregroundStyle(.mint)
                    .accessibilityIdentifier("blood-title")
                Button("Import PDF or photos…") { pickingReport = true }
                    .disabled(tests.isEmpty || editing != nil).accessibilityIdentifier("import-report")
                Spacer()
                Text("Order · " + (order?.date ?? "Unavailable")).foregroundStyle(.secondary)
                Text("\(tests.filter { !entries($0).isEmpty }.count) / \(tests.count) with entries").monospacedDigit()
            }
            Text("Order date and collection date are separate. Pending means no result has been entered here.").foregroundStyle(.secondary)
            if !importMessage.isEmpty { Text(importMessage).foregroundStyle(.mint) }
            if tests.isEmpty {
                ContentUnavailableView("No local order",systemImage:"doc.text")
            } else {
                HStack(alignment:.top,spacing:18) {
                    VStack(alignment:.leading) {
                        TextField("Search by name or code",text:$search).textFieldStyle(.roundedBorder)
                        Toggle("Pending only",isOn:$pendingOnly).toggleStyle(.checkbox)
                        ScrollView {
                            LazyVStack(spacing:4) {
                                ForEach(visible,id:\.self) { test in
                                    Button {
                                        selected = test
                                        clear()
                                        series = ""
                                        cursor = nil
                                    } label: {
                                        VStack(alignment:.leading,spacing:5) {
                                            Text(String(test.dropFirst(9))).metricHover(entries(test).isEmpty ? "Lab order only • No result" : MetricOrigin.lab).font(.headline).multilineTextAlignment(.leading)
                                            HStack {
                                                Text(String(test.prefix(8))).monospacedDigit()
                                                Spacer()
                                                Text(entries(test).isEmpty ? "Pending" : "Entered").foregroundStyle(entries(test).isEmpty ? Color.secondary : .mint)
                                            }.font(.caption)
                                        }.padding(10).background(test == current ? Color.teal.opacity(0.22) : Color.white.opacity(0.04),in:RoundedRectangle(cornerRadius:9))
                                    }.buttonStyle(.plain)
                                }
                                if visible.isEmpty { Text("No matching tests").padding() }
                            }
                        }
                    }.frame(width:270)
                    Divider()
                    ScrollView {
                        VStack(alignment:.leading,spacing:15) {
                            Text(String(current.dropFirst(9))).font(.title2.bold()).metricHover(rows.isEmpty ? "Lab order only • No result" : MetricOrigin.lab)
                            Text("Code \(code)  •  Local entries  •  All dates").font(.caption).foregroundStyle(.secondary)
                            entryForm
                            if !rows.isEmpty { history }
                            else { ContentUnavailableView("Awaiting results",systemImage:"chart.xyaxis.line",description:Text("The request contains no measurement. Enter a result from your laboratory report.")) }
                            Divider()
                            DisclosureGroup("Separate cardiac exams  ·  \(order?.cardiac.count ?? 0)") {
                                ForEach(order?.cardiac ?? [],id:\.self) { exam in Text(exam).frame(maxWidth:.infinity,alignment:.leading).padding(.vertical,4) }
                            }
                        }.padding(.trailing,8)
                    }
                }
            }
        }.padding(18).background(Color(red:0.025,green:0.048,blue:0.064))
        .fileImporter(isPresented:$pickingReport,allowedContentTypes:[.pdf,.image],allowsMultipleSelection:true) { result in
            switch result {
            case .success(let urls):
                guard !urls.isEmpty else { return }
                reportURLs = urls
                reviewing = true
                importMessage = ""
            case .failure: importMessage = "File selection failed. Try selecting a local PDF or image."
            }
        }
        .sheet(isPresented:$reviewing,onDismiss:{ reportURLs = [] }) {
            LabReportReview(urls:reportURLs,tests:tests) { test,count in
                pendingOnly = false
                search = ""
                selected = test
                cursor = nil
                series = ""
                clear()
                importMessage = "Saved \(count) reviewed result(s) on this Mac."
            }
        }
    }
    private var entryForm: some View {
        VStack(alignment:.leading,spacing:12) {
            DatePicker("Collection date",selection:$collected,in:...Date.now,displayedComponents:.date)
            if panel { TextField("Component name as reported",text:$component) }
            HStack {
                TextField("Numeric result",text:$value)
                TextField("Unit on report",text:$unit)
                Button(editing == nil ? "Save result" : "Update result") { save() }
                    .buttonStyle(.borderedProminent)
                    .disabled(LabOrder.number(value) == nil || units.isEmpty || (panel && cleaned.isEmpty))
                if editing != nil { Button("Cancel") { clear() } }
            }
            Text("Use a decimal point or comma, without thousands separators. Do not drop < or > signs to enter a number.").font(.caption).foregroundStyle(.secondary)
            if !message.isEmpty { Text(message).foregroundStyle(.orange) }
        }.textFieldStyle(.roundedBorder).padding().background(.white.opacity(0.05),in:RoundedRectangle(cornerRadius:12))
    }
    private var history:some View {
        VStack(alignment:.leading,spacing:12) {
            Text("Trend: "+scope.rawValue+" • Record history remains available below.").font(.caption).foregroundStyle(.secondary)
            Picker("Trend",selection:Binding(get:{ active },set:{ series = $0; cursor = nil })) {
                ForEach(groups,id:\.self) { Text($0).tag($0) }
            }
            GraphExplanation(active) {
                let numeric = points.compactMap(\.value)
                return "Read collection dates across and the saved result vertically. Each dot is a result. Lines connect visits and do not fill missing dates.\n\n" +
                    GraphReading.stats(numeric,points.first?.unit ?? "") + "\n\n" + FeynmanNotes.chart(.lab)
            }
            ChartGuide("Collection date runs left to right. Height is the saved value for the selected component and unit.")
            Chart(points) { r in
                if let v = r.value {
                    LineMark(x:.value("Date",r.collectedAt),y:.value("Value",v)).foregroundStyle(theme.ink)
                    PointMark(x:.value("Date",r.collectedAt),y:.value("Value",v)).foregroundStyle(.mint)
                }
                if let cursor, r === points.first { RuleMark(x:.value("Cursor",cursor)).foregroundStyle(.orange) }
            }.metricHover(MetricOrigin.lab).chartXSelection(value:$cursor).frame(height:170)
            if let cursor, let r = points.min(by:{ abs($0.collectedAt.timeIntervalSince(cursor)) < abs($1.collectedAt.timeIntervalSince(cursor)) }) {
                Text(r.collectedAt.formatted(date:.abbreviated,time:.omitted) + " · " + String(r.value ?? 0) + " " + r.unit)
            }
            ForEach(rows) { r in
                HStack {
                    Text(r.collectedAt.formatted(date:.abbreviated,time:.omitted))
                    Text(String(r.analyte.dropFirst(9))).metricHover(MetricOrigin.lab)
                    Spacer()
                    Text(r.value.map { String($0) } ?? "—").monospacedDigit()
                    Text(r.unit)
                    Button("Edit") {
                        editing = r
                        collected = r.collectedAt
                        component = String(r.analyte.dropFirst(9))
                        value = r.value.map { String($0) } ?? ""
                        unit = r.unit
                        message = ""
                    }
                }
            }
        }
    }
    private func clear() {
        value = ""; component = ""; unit = ""; editing = nil; message = ""; collected = .now
    }
    private func save() {
        guard let v = LabOrder.number(value), !units.isEmpty, !panel || !cleaned.isEmpty else { return }
        let key = code + "|" + (panel ? cleaned : String(current.dropFirst(9)))
        if rows.contains(where:{ $0 !== editing && $0.analyte.localizedCaseInsensitiveCompare(key) == .orderedSame && Calendar.current.isDate($0.collectedAt,inSameDayAs:collected) }) {
            message = "This component already has an entry for this date. Use Edit to correct it."
            return
        }
        let record = editing ?? LabResult(analyte:key,unit:units,collectedAt:collected,dataStatus:.unverifiedEntry)
        if editing == nil { context.insert(record) }
        record.analyte = key
        record.collectedAt = Calendar.current.startOfDay(for:collected)
        record.value = v
        record.unit = units
        record.dataStatus = .unverifiedEntry
        do {
            try context.save()
            series = label(record)
            cursor = nil
            clear()
        } catch {
            context.rollback()
            message = "Could not save this result. Check the local database."
        }
    }
}
