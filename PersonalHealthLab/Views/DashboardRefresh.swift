import Foundation
import SwiftUI
import UniformTypeIdentifiers

nonisolated final class SnapshotReader: NSObject, XMLParserDelegate {
    static let url = URL.applicationSupportDirectory.appending(path:"dashboard-v1.json")
    static let metrics = ["HeartRate":"Pulse","HeartRateVariabilitySDNN":"HRV","RestingHeartRate":"Resting HR","RespiratoryRate":"Respiration","OxygenSaturation":"SpO₂","BodyMass":"Body mass","BloodPressureSystolic":"Systolic","BloodPressureDiastolic":"Diastolic","AppleExerciseTime":"Exercise","RunningPower":"Power","VO2Max":"VO₂ max","AppleSleepingBreathingDisturbances":"Disturbances"]
    var seen = Set<[String]>()
    var pulse = [String:[Double]]()
    var stages = [String:[String:Double]]()
    var values = [String:[String:[Double]]]()
    var sleep = [String:[String:[DateInterval]]]()
    let date = DateFormatter()
    let day = DateFormatter()
    override init() {
        super.init()
        for f in [date,day] { f.locale = Locale(identifier:"en_US_POSIX") }
        date.dateFormat = "yyyy-MM-dd HH:mm:ss Z"
        day.dateFormat = "yyyy-MM-dd"
    }
    func parser(_ parser:XMLParser, didStartElement elementName:String, namespaceURI:String?, qualifiedName:String?, attributes a:[String:String]) {
        guard elementName == "Record", let type = a["type"]?.components(separatedBy:"Identifier").last,
              let raw = a["value"], let start = a["startDate"], let end = a["endDate"],
              type == "SleepAnalysis" || Self.metrics[type] != nil,
              seen.insert([type,a["sourceName"] ?? "",start,end,raw,a["unit"] ?? ""]).inserted else { return }
        if type == "SleepAnalysis" {
            let prefix = "HKCategoryValueSleepAnalysisAsleep"
            guard raw.hasPrefix(prefix), let from = date.date(from:start), let to = date.date(from:end), to > from else { return }
            let offset = String(end.suffix(5))
            if let h = Int(offset.dropFirst().prefix(2)), let m = Int(offset.suffix(2)) {
                day.timeZone = TimeZone(secondsFromGMT:(offset.hasPrefix("-") ? -1 : 1)*(h*3600+m*60))
            }
            var calendar = Calendar(identifier:.gregorian)
            calendar.timeZone = day.timeZone
            var tick = from
            let stage = String(raw.dropFirst(prefix.count))
            while tick < to, tick.timeIntervalSince(from) < 172800 {
                guard let bucket = calendar.dateInterval(of:.hour,for:tick), bucket.end > tick else { break }
                let code = day.string(from:tick) + String(format:" %02d",calendar.component(.hour,from:tick))
                stages[code,default:[:]][stage,default:0] += min(bucket.end,to).timeIntervalSince(tick)
                tick = bucket.end
            }
            let key = day.string(from:to.addingTimeInterval(43200))
            for name in ["Sleep",String(raw.dropFirst(prefix.count))] where !name.isEmpty {
                sleep[name,default:[:]][key,default:[]].append(DateInterval(start:from,end:to))
            }
        } else if let name = Self.metrics[type], let v = Double(raw), v.isFinite {
            if name == "Pulse" { pulse[String(start.prefix(13)),default:[]].append(v) }
            values[name,default:[:]][String(start.prefix(10)),default:[]].append(type == "OxygenSaturation" ? v*100 : v)
        }
    }
    static func files(_ root:URL) throws -> [URL] {
        let fm = FileManager.default
        let folders = try fm.contentsOfDirectory(at:root,includingPropertiesForKeys:nil).filter { $0.lastPathComponent.hasPrefix("apple_health_export_") }
        var files = [URL]()
        for folder in folders {
            files.append(folder.appending(path:"export.xml"))
            let ecg = folder.appending(path:"electrocardiograms")
            if fm.fileExists(atPath:ecg.path) {
                files += try fm.contentsOfDirectory(at:ecg,includingPropertiesForKeys:nil).filter { $0.pathExtension.lowercased() == "csv" }
            }
        }
        guard !files.isEmpty, files.allSatisfy({ $0.resolvingSymlinksInPath().path.hasPrefix(root.resolvingSymlinksInPath().path + "/") }) else { throw CocoaError(.fileReadNoSuchFile) }
        return files.sorted { $0.path < $1.path }
    }
    static func signature(_ files:[URL]) throws -> String {
        try files.map { f in
            let info = try FileManager.default.attributesOfItem(atPath:f.path)
            guard let size = info[.size] as? Int, size > 0, let d = info[.modificationDate] as? Date else { throw CocoaError(.fileReadCorruptFile) }
            return "\(f.lastPathComponent):\(size):\(d.timeIntervalSince1970)"
        }.joined(separator:"|")
    }
    func load(_ files:[URL]) throws -> HealthSnapshot {
        var traces = [String:[Double]]()
        for file in files {
            try Task.checkCancellation()
            if file.pathExtension == "xml" {
                guard let xml = XMLParser(contentsOf:file) else { throw CocoaError(.fileReadUnknown) }
                xml.delegate = self
                xml.shouldResolveExternalEntities = false
                guard xml.parse() else { throw CocoaError(.fileReadCorruptFile) }
            } else {
                let rows = try String(contentsOf:file,encoding:.utf8).components(separatedBy:"\n").map { $0.trimmingCharacters(in:.whitespacesAndNewlines) }
                guard rows.count > 13, rows[7].contains("512 hertz"), rows[11].contains("µV"),
                      let key = rows[2].split(separator:",").dropFirst().first else { throw CocoaError(.fileReadCorruptFile) }
                let samples = rows.dropFirst(13).filter { !$0.isEmpty }.compactMap { Double($0) }
                guard !samples.isEmpty, samples.allSatisfy(\.isFinite), samples.count == rows.dropFirst(13).filter({ !$0.isEmpty }).count else { throw CocoaError(.fileReadCorruptFile) }
                traces[String(key)] = samples
            }
        }
        guard !values.isEmpty else { throw CocoaError(.fileReadCorruptFile) }
        var result = [String:[String:Double]]()
        for (name,days) in values {
            result[name] = days.mapValues { $0.reduce(0,+)/(name == "Exercise" ? 1 : Double($0.count)) }
        }
        for (name,days) in sleep {
            result[name] = days.mapValues { intervals in
                var last = Date.distantPast
                var total = 0.0
                for span in intervals.sorted(by:{ $0.start < $1.start }) {
                    total += max(0,span.end.timeIntervalSince(max(last,span.start)))
                    last = max(last,span.end)
                }
                return total/3600
            }
        }
        return HealthSnapshot(series:result,ecgs:traces,
            hourlyPulse:pulse.mapValues { $0.reduce(0,+)/Double($0.count) },
            sleepStages:stages.compactMapValues { row in row.max { $0.value < $1.value }?.key })
    }
}

@Observable @MainActor final class DashboardFeed {
    var snapshot:HealthSnapshot?
    var status = "Loading"
    var picking = false
    var revision = 0
    var folder:URL?
    private var task: Task<Void,Never>?
    private let key = "DashboardReadOnlyRoot"
    func connect(_ url:URL) {
        let access = url.startAccessingSecurityScopedResource()
        defer { if access { url.stopAccessingSecurityScopedResource() } }
        if let data = try? url.bookmarkData(options:[.withSecurityScope,.securityScopeAllowOnlyReadAccess],includingResourceValuesForKeys:nil,relativeTo:nil) {
            UserDefaults.standard.set(data,forKey:key)
        }
        folder = url
        start()
    }
    func disconnect() {
        UserDefaults.standard.removeObject(forKey:key)
        folder = nil
        start()
    }
    func stop() { task?.cancel() }
    func start() {
        stop()
        if folder == nil, let bookmark = UserDefaults.standard.data(forKey:key) {
            var stale = false
            folder = try? URL(resolvingBookmarkData:bookmark,options:[.withSecurityScope,.withoutUI],relativeTo:nil,bookmarkDataIsStale:&stale)
        }
        let root = folder
        task = Task {
            let granted = root?.startAccessingSecurityScopedResource() ?? false
            defer { if granted { root?.stopAccessingSecurityScopedResource() } }
            var previous = ""
            var last:Date?
            while !Task.isCancelled {
                do {
                    let url = SnapshotReader.url
                    let changed = (try? FileManager.default.attributesOfItem(atPath:url.path))?[.modificationDate] as? Date
                    if changed != last {
                        let data = try await Task.detached { try JSONDecoder().decode(HealthSnapshot.self,from:Data(contentsOf:url)) }.value
                        try Task.checkCancellation()
                        snapshot = data
                        last = changed
                        revision += 1
                    }
                    if let root {
                        let files = try SnapshotReader.files(root)
                        let fingerprint = try SnapshotReader.signature(files)
                        if fingerprint != previous {
                            status = "Refreshing…"
                            let updated = try await Task.detached(priority:.utility) { try SnapshotReader().load(files) }.value
                            try Task.checkCancellation()
                            guard try SnapshotReader.signature(SnapshotReader.files(root)) == fingerprint else { throw CocoaError(.fileReadCorruptFile) }
                            try JSONEncoder().encode(updated).write(to:url,options:.atomic)
                            snapshot = updated
                            previous = fingerprint
                            revision += 1
                            last = (try FileManager.default.attributesOfItem(atPath:url.path))[.modificationDate] as? Date
                        }
                        status = "Auto • 60 s"
                    } else { status = snapshot == nil ? "Choose export folder" : "Snapshot • Connect folder" }
                } catch {
                    if Task.isCancelled { return }
                    status = "Refresh failed • Check folder"
                }
                try? await Task.sleep(for:.seconds(root == nil ? 5 : 60))
            }
        }
    }
}
