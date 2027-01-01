// A view-only study boundary and deterministic summary. Earlier records stay in the store.
import Foundation

nonisolated enum StudyScope: String, CaseIterable, Sendable {
    case study2027 = "2027 Study"
    case history = "All history"
    static let firstDay = "2027-01-01"

    var lowerBound:Date? { self == .study2027 ? Self.date(Self.firstDay) : nil }

    static func date(_ key:String) -> Date? {
        let parts = key.split(separator:"-")
        guard key.count == 10,parts.count == 3,let year = Int(parts[0]),let month = Int(parts[1]),let day = Int(parts[2]) else { return nil }
        var calendar = Calendar(identifier:.gregorian)
        calendar.timeZone = .current
        guard let result = calendar.date(from:DateComponents(year:year,month:month,day:day)) else { return nil }
        let check = calendar.dateComponents([.year,.month,.day],from:result)
        guard check.year == year,check.month == month,check.day == day else { return nil }
        return result
    }

    /// ECG headers and hourly keys start with the recorded calendar day.
    func includes(_ key:String) -> Bool {
        guard self == .study2027 else { return true }
        let day = String(key.prefix(10))
        guard day.range(of:#"^\d{4}-\d{2}-\d{2}$"#,options:.regularExpression) != nil else { return false }
        return day >= Self.firstDay
    }

    func filter<T>(_ rows:[String:T]) -> [String:T] {
        rows.filter { includes($0.key) }
    }

    func snapshot(_ original:HealthSnapshot) -> HealthSnapshot {
        guard self == .study2027 else { return original }
        var scoped = HealthSnapshot(
            series:original.series.mapValues { filter($0) }.filter { !$0.value.isEmpty },
            ecgs:filter(original.ecgs))
        scoped.dayZone = original.dayZone
        scoped.origins = original.origins?.mapValues { filter($0) }.filter { !$0.value.isEmpty }
        // A full-store rejection count cannot be attributed to this study.
        scoped.rejectedUnits = nil
        scoped.hourlyPulse = original.hourlyPulse.map { filter($0) }
        scoped.sleepStages = original.sleepStages.map { filter($0) }
        scoped.ecgDetails = original.ecgDetails.map { filter($0) }
        scoped.seriesUnits = original.seriesUnits
        return scoped
    }
}

/// Only selected daily measurements and explicitly identified supplemental sources enter the review.
nonisolated struct StudyReview: Sendable {
    struct Metric: Identifiable, Sendable {
        let id:String
        let name:String
        let unit:String
        let source:String
        let observations:[String:Double]
        let baseline:HealthStatistics.Summary?
        var latestDay:String? { observations.keys.max() }
        var latest:Double? { observations.keys.max().flatMap { observations[$0] } }
        var summary:HealthStatistics.Summary? { HealthStatistics.summary(Array(observations.values)) }
    }
    struct Pair: Sendable {
        let name:String
        let count:Int
        let coefficient:Double?
    }
    let scope:StudyScope
    let from:String?
    let through:String?
    let days:Int
    let metrics:[Metric]
    let relationships:[Pair]
    let zone:String

    static let csvUsage = "CPAP CSV usage"
    static let csvEvents = "CPAP CSV events"
    static let myAirUsage = "myAir usage"
    static let myAirEvents = "myAir events"

    static func build(snapshot:HealthSnapshot, scope:StudyScope, timeframe:Timeframe, supplemental:[String:[String:Double]] = [:], selectedMetrics:[String]? = nil, selectedPairs:[(String,String)]? = nil, throughOverride:String? = nil) -> Self {
        let source = scope.snapshot(snapshot)
        let defaultDefinitions = [
            ("Sleep","Sleep","h","Apple Health · asleep duration"),
            ("Resting HR","Resting heart rate","bpm","Apple Health · recorded resting rate"),
            ("HRV","Heart rate variability","ms","Apple Health · SDNN"),
            ("Exercise","Exercise","min","Apple Health · daily minutes"),
            ("Respiration","Respiratory rate","breaths/min","Apple Health · recorded samples"),
            ("SpO₂","Blood oxygen","%","Apple Health · recorded samples"),
            (csvUsage,"CPAP use","h","Imported CPAP CSV"),
            (csvEvents,"CPAP events","events/h","Imported CPAP CSV"),
            (myAirUsage,"myAir use","h","Reviewed myAir screenshots"),
            (myAirEvents,"myAir events","events/h","Reviewed myAir screenshots")
        ]
        let additionalDefinitions = [
            ("CPAP CSV pressure","CPAP pressure","cmH₂O","Imported CPAP CSV"),
            ("CPAP CSV leak","CPAP leak","L/min","Imported CPAP CSV"),
            ("myAir pressure","myAir pressure","cmH₂O","Reviewed myAir screenshots"),
            ("myAir score","myAir score","points","Reviewed myAir screenshots"),
            ("myAir seal points","myAir seal points","points","Reviewed myAir screenshots")
        ]
        let definitions = selectedMetrics.map { ids in
            var seen = Set<String>()
            return ids.filter { seen.insert($0).inserted }.map { id in
                (defaultDefinitions+additionalDefinitions).first { $0.0 == id } ?? (id,id,source.unit(for:id),"Apple Health · daily aggregate")
            }
        } ?? defaultDefinitions
        var raw = [String:[String:Double]]()
        for (id,_,_,_) in definitions {
            raw[id] = scope.filter(supplemental[id] ?? source.series[id] ?? [:]).filter { row in
                row.value.isFinite && Self.isDateKey(row.key) && (throughOverride.map { row.key <= $0 } ?? true)
            }
        }
        let dates = raw.values.flatMap { $0.keys }
        let last = throughOverride ?? dates.max()
        let first = dates.min()
        var lower = first
        if last != nil && scope == .study2027 { lower = StudyScope.firstDay }
        if let last, let end = StudyScope.date(last),
           let count = timeframe.dayCount,
           let floor = Calendar.current.date(byAdding:.day,value:1-count,to:end) {
            let key = LocalDay.key(floor)
            lower = max(lower ?? key,key)
        }
        let days: Int
        if let lower, let last, let a = StudyScope.date(lower), let b = StudyScope.date(last) {
            days = max(0,(Calendar.current.dateComponents([.day],from:a,to:b).day ?? 0)+1)
        } else { days = 0 }
        let metrics = definitions.map { id,name,unit,origin in
            let allValues = raw[id] ?? [:]
            let visible = allValues.filter { key,_ in lower.map { key >= $0 } ?? false }
            var dated = [Date:Double]()
            for (key,value) in allValues { if let date = StudyScope.date(key) { dated[date] = value } }
            let baseline = visible.keys.max().flatMap { StudyScope.date($0) }.flatMap { HealthStatistics.baseline(dated,before:$0) }
            return Metric(id:id,name:name,unit:source.seriesUnits?[id] ?? unit,source:origin,observations:visible,baseline:baseline)
        }
        func values(_ key:String) -> [String:Double] { metrics.first { $0.id == key }?.observations ?? [:] }
        let pairs = (selectedPairs ?? [("Sleep","HRV"),("Sleep","Resting HR"),("Exercise","HRV"),(csvUsage,"Sleep"),(myAirUsage,"Sleep")]).map { a,b in
            let pair = HealthStatistics.pearson(values(a),values(b))
            // A descriptive coefficient with fewer than 14 paired days stays hidden in this review.
            return Pair(name:a+" × "+b,count:pair.sharedDays,coefficient:pair.sharedDays >= 14 ? pair.r : nil)
        }
        return Self(scope:scope,from:lower,through:last,days:days,metrics:metrics,relationships:pairs,zone:source.dayZone ?? TimeZone.current.identifier)
    }

    private static func isDateKey(_ key:String) -> Bool {
        key.range(of:#"^\d{4}-\d{2}-\d{2}$"#,options:.regularExpression) != nil
    }

    var hasData:Bool { metrics.contains { !$0.observations.isEmpty } }
    var report:String {
        let number:(Double)->String = { String(format:"%.2f",locale:Locale(identifier:"en_US_POSIX"),$0) }
        var lines = [
            "PERSONAL HEALTH LAB — DESCRIPTIVE STUDY REVIEW",
            "Scope: "+scope.rawValue,
            "Period: "+(from ?? "no observations")+" through "+(through ?? "no observations"),
            "Calendar days in measured window: "+String(days)+" · Time zone: "+zone,
            "The app computed the statistics locally. Missing measurements are absent, never zero. No raw waveforms, source identifiers, clinical reference intervals or personal identifiers are included.",
            "",
            "Metric | Source | Unit | Observed days | Mean | Sample SD | Latest recorded value | Latest day | Prior 28-day mean (at least 7 observed days)"
        ]
        for metric in metrics {
            let s = metric.summary
            let baseline = metric.baseline.flatMap { $0.count >= 7 ? number($0.mean)+" (n=\($0.count))" : nil } ?? "insufficient (n=\(metric.baseline?.count ?? 0))"
            lines.append([metric.name,metric.source,metric.unit,"\(metric.observations.count)/\(days)",s.map { number($0.mean) } ?? "missing",s?.standardDeviation.map(number) ?? "unavailable",metric.latest.map(number) ?? "missing",metric.latestDay ?? "missing",baseline].joined(separator:" | "))
        }
        lines += ["","Exploratory shared-day relationships (Pearson r; only shown with at least 14 paired dates, not causal):"]
        for pair in relationships {
            lines.append(pair.name+": n="+String(pair.count)+", r="+(pair.coefficient.map(number) ?? "not enough comparable data or no variation"))
        }
        lines += ["","Review the evidence conservatively. Identify important descriptive patterns, uncertainty or missing coverage; propose a small number of measurement or research questions for the owner. Cite the supplied values and sample counts, distinguish association from causation, and do not diagnose, recommend treatment, fabricate values or infer missing measurements. Ask for clarification if the evidence is inadequate."]
        return lines.joined(separator:"\n")
    }
}
