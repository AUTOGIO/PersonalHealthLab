import SwiftUI
import UniformTypeIdentifiers

nonisolated enum LocalDay {
    static func key(_ day:Date) -> String {
        let f = DateFormatter()
        f.calendar = Calendar(identifier:.gregorian)
        f.locale = Locale(identifier:"en_US_POSIX")
        f.dateFormat = "yyyy-MM-dd"
        return f.string(from:day)
    }
}

nonisolated enum TherapyFile {
    static let header = "date,usage_h,ahi_events_h,pressure_cmH2O,leak_L_min"
    static let names = ["Usage","AHI","Pressure","Leak"]
    static func parse(_ text:String) throws -> [String:[String:Double]] {
        let lines = text.split(whereSeparator:\.isNewline)
        guard lines.count > 1, lines.first == Substring(header) else { throw CocoaError(.fileReadCorruptFile) }
        var result = [String:[String:Double]]()
        let f = DateFormatter()
        f.locale = Locale(identifier:"en_US_POSIX")
        f.calendar = Calendar(identifier:.gregorian)
        f.dateFormat = "yyyy-MM-dd"
        for line in lines.dropFirst() {
            let fields = line.split(separator:",",omittingEmptySubsequences:false).map(String.init)
            let day = fields[0]
            guard fields.count == 5, let d = f.date(from:day), f.string(from:d) == day,
                  result["Usage"]?[day] == nil else { throw CocoaError(.fileReadCorruptFile) }
            for (i,name) in names.enumerated() {
                guard let v = Double(fields[i+1]), v.isFinite, v >= 0, i != 0 || v <= 24 else { throw CocoaError(.fileReadCorruptFile) }
                result[name,default:[:]][day] = v
            }
        }
        return result
    }
}

struct TherapyDashboard:View {
    let timeframe:Timeframe
    var scope:StudyScope = .history
    @State private var study = StudyNight.load()
    @State private var studying = true
    @State private var includeFake = false
    @AppStorage("therapy-v1") private var data = Data()
    @State private var picking = false
    @State private var confirming = false
    @State private var pending:Data?
    @State private var error = ""
    @State private var pickingNights = false
    @State private var nightURLs:[URL] = []
    @State private var reviewingNights = false
    @State private var nightMessage = ""
    var body:some View {
        let series = ((try? JSONDecoder().decode([String:[String:Double]].self,from:data)) ?? [:]).mapValues { scope.filter($0) }.filter { !$0.value.isEmpty }
        let scopedStudy = study.filter { scope.includes($0.day) && (scope == .history || $0.recorded) }
        VStack(alignment:.leading) {
            HStack {
                Button("Import myAir screenshots…") { pickingNights = true }.accessibilityIdentifier("import-myair")
                    .fileImporter(isPresented:$pickingNights,allowedContentTypes:[.image],allowsMultipleSelection:true) { result in
                        nightMessage = ""
                        guard case .success(let urls) = result else { nightMessage = "File selection failed."; return }
                        guard !urls.isEmpty else { return }
                        nightURLs = urls
                        reviewingNights = true
                    }
                    .sheet(isPresented:$reviewingNights) {
                        MyAirReview(urls:nightURLs,existing:study) { count in
                            study = StudyNight.load()
                            studying = true
                            nightMessage = "Saved \(count) reviewed night(s) on this Mac."
                        }
                    }
                if !nightMessage.isEmpty { Text(nightMessage).foregroundStyle(.mint) }
                if !study.isEmpty {
                    Picker("View",selection:$studying) {
                        Text("myAir study").tag(true)
                        Text("CPAP CSV").tag(false)
                    }.pickerStyle(.segmented).frame(width:280)
                }
                if !studying || study.isEmpty {
                    Button("Import CPAP CSV") { picking = true }
                    Text(series.isEmpty ? "No imported days" : "\(series["Usage"]?.count ?? 0) imported days")
                    Text(error).foregroundStyle(.orange)
                }
            }
            if studying && !study.isEmpty {
                MyAirStudy(nights:StudyNight.inRange(scopedStudy,days:timeframe.dayCount),all:scopedStudy,fill:$includeFake,allowFake:scope == .history) { day in
                    do {
                        try StudyNight.delete(day,from:StudyNight.fileURL)
                        study = StudyNight.load()
                        nightMessage = "Deleted \(day)."
                    } catch { nightMessage = error.localizedDescription }
                }.id(timeframe.rawValue + String(study.count))
            } else {
                Text(TherapyFile.header).font(.caption.monospaced()).textSelection(.enabled)
                if scope == .study2027 && series.isEmpty {
                    ContentUnavailableView("No CPAP nights in the 2027 study",systemImage:"moon.zzz",description:Text("Import new nights or choose All history to see earlier records."))
                } else {
                    HealthTerminal(snapshot:HealthSnapshot(series:series,ecgs:[:]),page:.therapy,timeframe:timeframe,scope:scope)
                        .id(data).id(timeframe.rawValue)
                }
            }
        }.padding()
        .fileImporter(isPresented:$picking,allowedContentTypes:[.commaSeparatedText]) { result in
            do {
                let url = try result.get()
                let access = url.startAccessingSecurityScopedResource()
                defer { if access { url.stopAccessingSecurityScopedResource() } }
                let parsed = try TherapyFile.parse(String(contentsOf:url,encoding:.utf8))
                pending = try JSONEncoder().encode(parsed)
                confirming = true
                error = ""
            } catch { self.error = "Check header, ISO dates, duplicates and four nonnegative values." }
        }.confirmationDialog("Replace the CPAP series with the selected daily file?",isPresented:$confirming) {
            Button("Use CSV") { if let pending { data = pending } }
            Button("Cancel",role:.cancel) {}
        }
    }
}

nonisolated final class TypeInventory:NSObject,XMLParserDelegate {
    var counts = [String:Int]()
    func parser(_ parser:XMLParser,didStartElement elementName:String,namespaceURI:String?,qualifiedName:String?,attributes attrs:[String:String]) {
        if elementName == "Record", let type = attrs["type"], AppleHealthTypeMap.supportedTypes[type] == nil {
            counts[type + " · " + (attrs["unit"] ?? "no unit"),default:0] += 1
        }
    }
    static func read(_ url:URL) throws -> [String:Int] {
        let access = url.startAccessingSecurityScopedResource()
        defer { if access { url.stopAccessingSecurityScopedResource() } }
        let reader = TypeInventory()
        guard let parser = XMLParser(contentsOf:url) else { throw CocoaError(.fileReadUnknown) }
        parser.delegate = reader
        parser.shouldResolveExternalEntities = false
        guard parser.parse() else { throw CocoaError(.fileReadCorruptFile) }
        return reader.counts
    }
}

struct InventoryPanel: View {
    @State private var picking = false
    @State private var busy = false
    @State private var counts = [String:Int]()
    @State private var message = ""
    var body: some View {
        VStack(alignment:.leading) {
            Button("Inventory types without curated charts…") { picking = true }.disabled(busy)
            Text(message)
            ForEach(counts.keys.sorted { counts[$0,default:0] > counts[$1,default:0] },id:\.self) { key in
                Text("\(counts[key,default:0])   \(key)").textSelection(.enabled)
            }
        }.fileImporter(isPresented:$picking,allowedContentTypes:[.xml]) { result in
            guard let url = try? result.get() else { return }
            busy = true
            counts = [:]
            message = "Scanning without importing…"
            Task {
                defer { busy = false }
                do {
                    counts = try await Task.detached { try TypeInventory.read(url) }.value
                    message = "\(counts.values.reduce(0,+)) records in this file have no curated chart. They appear in All Health Data."
                } catch { message = "Unable to scan this XML." }
            }
        }
    }
}
