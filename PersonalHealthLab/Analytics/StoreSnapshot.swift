// Layer: Analytics — builds the Health Terminal's daily view model from the SwiftData store.
// The store, filled by AppleHealthXMLImporter, is the only source. No file parsing here.

import Foundation
import SwiftData

nonisolated enum StoreSnapshot {
    static func coveragePercent(observed:Int, days:Int) -> Int {
        guard days > 0 else { return 0 }
        return Int((100 * Double(observed) / Double(days)).rounded())
    }

    /// Registry metric ID → the series name the Health Terminal shows.
    static let seriesNames: [String: String] = [
        "heartRate": "Pulse",
        "heartRateVariabilitySDNN": "HRV",
        "restingHeartRate": "Resting HR",
        "respiratoryRate": "Respiration",
        "oxygenSaturation": "SpO₂",
        "bodyMass": "Body mass",
        "bloodPressureSystolic": "Systolic",
        "bloodPressureDiastolic": "Diastolic",
        "appleExerciseTime": "Exercise",
        "runningPower": "Power",
        "vo2Max": "VO₂ max",
        "appleSleepingBreathingDisturbances": "Disturbances",
    ]
    /// Series that add up over a day instead of averaging.
    static let summed: Set<String> = ["Exercise"]
    static let asleepPrefix = "HKCategoryValueSleepAnalysisAsleep"

    /// A sample reduced to what the daily view needs. Keeps the build testable without a store.
    struct Sample: Sendable {
        var metricID: String
        var value: Double
        var start: Date
        var end: Date
        var category: String?
        var source = ""
        var device = ""
        var exportUnit = "count"
    }

    /// Reads every stored observation and builds the daily view model.
    /// Day boundaries use `timeZone`. The store keeps instants, not the offset written in the
    /// export, so the caller chooses the zone explicitly. Returns nil when the store holds no samples.
    static func build(container: ModelContainer, timeZone: TimeZone, ecgs: [String: [Double]] = [:]) throws -> HealthSnapshot? {
        let context = ModelContext(container)
        let samples = try context.fetch(FetchDescriptor<HealthObservation>()).map {
            Sample(metricID: $0.metricID, value: $0.value, start: $0.start, end: $0.end, category: $0.categoryValue, source: $0.sourceName, device: $0.deviceName, exportUnit: $0.originalUnit)
        }
        return build(samples: samples, timeZone: timeZone, ecgs: ecgs)
    }

    static func build(samples: [Sample], timeZone: TimeZone, ecgs: [String: [Double]] = [:]) -> HealthSnapshot? {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = timeZone
        let day = DateFormatter()
        day.locale = Locale(identifier: "en_US_POSIX")
        day.calendar = calendar
        day.timeZone = timeZone
        day.dateFormat = "yyyy-MM-dd"
        let hour = DateFormatter()
        hour.locale = day.locale
        hour.calendar = calendar
        hour.timeZone = timeZone
        hour.dateFormat = "yyyy-MM-dd HH"

        var values: [String: [String: [Double]]] = [:]
        var pulse: [String: [Double]] = [:]
        var sleep: [String: [String: [DateInterval]]] = [:]
        var stages: [String: [String: Double]] = [:]

        var origins: [String:[String:Set<String>]] = [:]
        var labelCache: [String:[String:String]] = [:]
        func record(_ sample: Sample, _ name: String, _ key: String) {
            let label = labelCache[sample.source]?[sample.device] ?? MetricOrigin.label(sample.source, sample.device)
            labelCache[sample.source, default: [:]][sample.device] = label
            origins[name, default: [:]][key, default: []].insert(label)
        }
        var nights: [String:[Sample]] = [:]
        var extras: [String:[Sample]] = [:]
        var rejected = 0
        let curated = Set(seriesNames.keys).union(["sleepAnalysis"])
        for s in samples {
            if s.metricID == "sleepAnalysis" {
                guard let raw = s.category, raw.hasPrefix(asleepPrefix), s.end > s.start else { continue }
                var tick = s.start
                while tick < s.end {
                    guard let noon = calendar.nextDate(after:tick,matching:DateComponents(hour:12,minute:0,second:0),matchingPolicy:.nextTime), noon > tick else { break }
                    var part = s
                    part.start = tick
                    part.end = min(noon,s.end)
                    let key = day.string(from:noon)
                    nights[key,default:[]].append(part)
                    record(s,"Sleep",key)
                    tick = part.end
                }
            } else if s.metricID == "appleSleepingBreathingDisturbances" && !RecordedQuantity.breathingUnits.contains(s.exportUnit) {
                rejected += 1
            } else if let name = seriesNames[s.metricID], s.value.isFinite {
                let key = day.string(from: s.start)
                record(s, name, key)
                values[name, default: [:]][key, default: []].append(s.value)
                if name == "Pulse" { pulse[hour.string(from: s.start), default: []].append(s.value) }
            } else if !curated.contains(s.metricID) {
                extras[s.metricID, default: []].append(s)
            }
        }
        for (key, rows) in nights {
            for s in ReviewMath.stages(rows) {
                let stage = String((s.category ?? "").dropFirst(asleepPrefix.count))
                for name in ["Sleep", stage] where !name.isEmpty {
                    if name != "Sleep" { record(s, name, key) }
                    sleep[name, default: [:]][key, default: []].append(DateInterval(start: s.start, end: s.end))
                }
                var tick = s.start
                while tick < s.end, tick.timeIntervalSince(s.start) < 172_800 {
                    guard let bucket = calendar.dateInterval(of: .hour, for: tick), bucket.end > tick else { break }
                    stages[hour.string(from: tick), default: [:]][stage, default: 0] += min(bucket.end, s.end).timeIntervalSince(tick)
                    tick = bucket.end
                }
            }
        }
        var series: [String: [String: Double]] = [:]
        var seriesUnits: [String: String] = [:]
        for (name, days) in values {
            series[name] = days.mapValues { v in
                let total = v.reduce(0, +)
                return summed.contains(name) ? total : total / Double(v.count)
            }
            seriesUnits[name] = HealthSnapshot.units[name] ?? ""
        }
        for (name, nights) in sleep {
            series[name] = nights.mapValues(mergedHours)
            seriesUnits[name] = HealthSnapshot.units[name] ?? "h"
        }
        for (metricID, rows) in extras {
            let name = MetricCatalog.displayName(metricID)
            let detail = MetricCatalog.detail(samples: rows, metricID: metricID, calendar: calendar)
            guard !detail.days.isEmpty else { continue }
            var daily: [String: Double] = [:]
            for item in detail.days {
                daily[day.string(from: item.day)] = item.value
            }
            series[name] = daily
            seriesUnits[name] = detail.unit
            for sample in rows {
                record(sample, name, day.string(from: sample.start))
            }
        }
        guard !series.isEmpty else { return nil }
        return HealthSnapshot(
            series: series,
            ecgs: ecgs, dayZone: timeZone.identifier,
            origins: origins, rejectedUnits: rejected,
            hourlyPulse: pulse.mapValues { $0.reduce(0, +) / Double($0.count) },
            sleepStages: stages.compactMapValues { row in row.max { $0.value < $1.value }?.key },
            seriesUnits: seriesUnits
        )
    }

    /// Hours covered by the union of the intervals. Overlaps count once.
    static func mergedHours(_ intervals: [DateInterval]) -> Double {
        var last = Date.distantPast
        var total = 0.0
        for span in intervals.sorted(by: { $0.start < $1.start }) {
            total += max(0, span.end.timeIntervalSince(max(last, span.start)))
            last = max(last, span.end)
        }
        return total / 3_600
    }
}
