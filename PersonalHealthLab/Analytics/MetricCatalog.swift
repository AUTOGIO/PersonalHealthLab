// Layer: Analytics — every record type in the store, with counts, date ranges and daily values.
// Descriptive only. No thresholds, no reference ranges, no interpretation.

import Foundation
import SwiftData

nonisolated struct MetricSummary: Sendable, Identifiable, Hashable {
    var id: String
    var name: String
    var records: Int
    var first: Date
    var last: Date
    var unit: String
    /// Has a curated registry entry and dashboard chart.
    var curated: Bool
}

nonisolated struct DailyValue: Sendable, Identifiable, Hashable {
    var day: Date
    var value: Double
    var records: Int
    var id: Date { day }
}

nonisolated struct MetricDetail: Sendable {
    var rule: String
    var unit: String
    var days: [DailyValue]
    var sources: [(name: String, records: Int)]
    var latest: [(start: Date, value: String, source: String)]
}

nonisolated enum MetricCatalog {
    /// Quantities that add up over a day (steps, energy, distance, time). Everything else is averaged.
    static let cumulative: Set<String> = [
        "stepCount", "distanceWalkingRunning", "distanceCycling", "distanceSwimming",
        "distanceWheelchair", "distanceDownhillSnowSports", "activeEnergyBurned",
        "basalEnergyBurned", "flightsClimbed", "appleExerciseTime", "appleStandTime",
        "appleMoveTime", "swimmingStrokeCount", "pushCount", "nikeFuel",
        "dietaryEnergyConsumed", "dietaryWater", "numberOfTimesFallen",
        "timeInDaylight", "underwaterDepth",
    ]

    static let sleepExtras: Set<String> = [
        "appleSleepingWristTemperature", "sleepDurationGoal",
    ]
    static let cardioExtras: Set<String> = [
        "walkingSpeed", "walkingStepLength", "walkingAsymmetryPercentage",
        "walkingDoubleSupportPercentage", "appleWalkingSteadiness",
        "stairAscentSpeed", "stairDescentSpeed", "walkingHeartRateAverage",
        "heartRateRecoveryOneMinute", "sixMinuteWalkTestDistance",
        "height", "waistCircumference", "hipCircumference",
        "bodyFatPercentage", "leanBodyMass", "bodyMassIndex",
    ]
    static let respiratoryExtras: Set<String> = [
        "headphoneAudioExposure", "environmentalAudioExposure",
        "headphoneAudioExposureEvent", "audioExposureEvent",
        "unsuccessfulBloodOxygenSaturationAnalysisEvent",
    ]
    static let trainingExtras: Set<String> = [
        "stepCount", "activeEnergyBurned", "basalEnergyBurned",
        "distanceWalkingRunning", "distanceCycling", "appleStandTime",
        "appleStandHour", "flightsClimbed", "runningSpeed",
        "physicalEffort", "estimatedWorkoutEffortScore",
    ]

    /// Dashboard page for a stored type that is not already a primary curated chart.
    /// Curated Terminal series return nil. Unknown stored types go to Overview.
    static func dashboardGroup(for metricID: String) -> Workspace? {
        if StoreSnapshot.seriesNames[metricID] != nil || metricID == "sleepAnalysis" { return nil }
        if sleepExtras.contains(metricID) { return .sleep }
        if cardioExtras.contains(metricID) { return .cardio }
        if respiratoryExtras.contains(metricID) { return .respiratory }
        if trainingExtras.contains(metricID) { return .training }
        return .overview
    }

    /// Display names of extra series present in the snapshot for one dashboard page.
    static func extraSeriesNames(in series: [String: [String: Double]], page: Workspace) -> [String] {
        series.keys.filter { name in
            if let id = metricID(forSeriesName: name) {
                return dashboardGroup(for: id) == page
            }
            return page == .overview && !isPrimarySeriesName(name)
        }.sorted()
    }

    static func metricID(forSeriesName name: String) -> String? {
        if let match = StoreSnapshot.seriesNames.first(where: { $0.value == name }) { return match.key }
        if ["Sleep", "Deep", "Core", "REM", "Unspecified", "Conflict"].contains(name) { return "sleepAnalysis" }
        let extras = sleepExtras.union(cardioExtras).union(respiratoryExtras).union(trainingExtras)
        if let match = extras.first(where: { displayName($0) == name }) { return match }
        return nil
    }

    static func isPrimarySeriesName(_ name: String) -> Bool {
        StoreSnapshot.seriesNames.values.contains(name)
            || ["Sleep", "Deep", "Core", "REM", "Unspecified", "Conflict"].contains(name)
    }

    /// Readable name: the registry name when there is one, otherwise the ID split at capitals.
    static func displayName(_ metricID: String, registry: MetricRegistry = .mvp) -> String {
        if let name = registry.definition(id: metricID)?.displayName { return name }
        var words: [String] = []
        var current = ""
        let chars = Array(metricID)
        for (i, c) in chars.enumerated() {
            let startsWord = c.isUppercase && i > 0
                && (chars[i - 1].isLowercase || (i + 1 < chars.count && chars[i + 1].isLowercase))
            if startsWord { words.append(current); current = "" }
            current.append(c)
        }
        words.append(current)
        let text = words.filter { !$0.isEmpty }.joined(separator: " ")
        return text.prefix(1).uppercased() + text.dropFirst()
    }

    /// Metric IDs seen by any import batch, plus the curated ones.
    static func metricIDs(container: ModelContainer) throws -> [String] {
        var ids = Set(AppleHealthTypeMap.supportedTypes.values)
        for batch in try ModelContext(container).fetch(FetchDescriptor<ImportBatch>()) {
            guard let json = batch.perTypeJSON, let data = json.data(using: .utf8),
                  let object = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else { continue }
            ids.formUnion(object.keys)
        }
        return ids.sorted()
    }

    static func summaries(container: ModelContainer, registry: MetricRegistry = .mvp, starting:Date? = nil) throws -> [MetricSummary] {
        let context = ModelContext(container)
        var result: [MetricSummary] = []
        let lower = starting ?? .distantPast
        for id in try metricIDs(container: container) {
            let match = #Predicate<HealthObservation> { $0.metricID == id && $0.start >= lower }
            let count = try context.fetchCount(FetchDescriptor(predicate: match))
            guard count > 0 else { continue }
            var oldest = FetchDescriptor(predicate: match, sortBy: [SortDescriptor(\.start)])
            oldest.fetchLimit = 1
            var newest = FetchDescriptor(predicate: match, sortBy: [SortDescriptor(\.start, order: .reverse)])
            newest.fetchLimit = 1
            guard let first = try context.fetch(oldest).first, let last = try context.fetch(newest).first else { continue }
            result.append(MetricSummary(
                id: id, name: displayName(id, registry: registry), records: count,
                first: first.start, last: last.start,
                unit: last.categoryValue == nil ? last.unit : "entries",
                curated: registry.definition(id: id) != nil
            ))
        }
        return result.sorted { $0.records > $1.records }
    }

    static func detail(container: ModelContainer, metricID: String, calendar: Calendar, starting:Date? = nil) throws -> MetricDetail {
        let context = ModelContext(container)
        let lower = starting ?? .distantPast
        let descriptor = FetchDescriptor<HealthObservation>(
            predicate: #Predicate { $0.metricID == metricID && $0.start >= lower },
            sortBy: [SortDescriptor(\.start)]
        )
        let samples = try context.fetch(descriptor).map {
            StoreSnapshot.Sample(metricID: $0.metricID, value: $0.value, start: $0.start, end: $0.end,
                                 category: $0.categoryValue, source: $0.sourceName, device: $0.deviceName,
                                 exportUnit: $0.unit)
        }
        return detail(samples: samples, metricID: metricID, calendar: calendar)
    }

    /// Daily values for one metric.
    /// - Category types: entries per day, or hours asleep for sleep. Idle stand hours are not counted.
    /// - Cumulative quantities: summed per source, and the largest single source is shown, because
    ///   iPhone and Watch often record the same steps or distance.
    /// - Other quantities: mean of all samples that day.
    static func detail(samples: [StoreSnapshot.Sample], metricID: String, calendar: Calendar) -> MetricDetail {
        let isCategory = samples.contains { $0.category != nil }
        let summed = isCategory || cumulative.contains(metricID)
        let rule: String
        if metricID == "sleepAnalysis" {
            rule = "Hours asleep per day by start time • summed per source • largest source shown"
        } else if isCategory {
            rule = "Entries per day • counted per source • largest source shown"
        } else if summed {
            rule = "Daily total • summed per source • largest source shown"
        } else {
            rule = "Daily mean of all samples"
        }

        var perSource: [Date: [String: Double]] = [:]
        var counts: [Date: Int] = [:]
        var means: [Date: (sum: Double, n: Int)] = [:]
        var sources: [String: Int] = [:]
        for s in samples {
            let day = calendar.startOfDay(for: s.start)
            sources[s.source, default: 0] += 1
            counts[day, default: 0] += 1
            if let category = s.category {
                let amount: Double
                if metricID == "sleepAnalysis" {
                    amount = category.hasPrefix(StoreSnapshot.asleepPrefix) ? s.value : 0
                } else {
                    amount = category.hasSuffix("Idle") ? 0 : 1
                }
                perSource[day, default: [:]][s.source, default: 0] += amount
            } else if summed {
                perSource[day, default: [:]][s.source, default: 0] += s.value
            } else {
                means[day, default: (0, 0)].sum += s.value
                means[day, default: (0, 0)].n += 1
            }
        }
        let days: [DailyValue]
        if summed {
            days = perSource.map { DailyValue(day: $0.key, value: $0.value.values.max() ?? 0, records: counts[$0.key] ?? 0) }
        } else {
            days = means.map { DailyValue(day: $0.key, value: $0.value.sum / Double($0.value.n), records: $0.value.n) }
        }
        let unit: String
        if metricID == "sleepAnalysis" { unit = "h" }
        else if isCategory { unit = "entries" }
        else { unit = samples.last?.exportUnit ?? "" }
        let latest = samples.suffix(25).reversed().map { s in
            (start: s.start,
             value: s.category.map { $0.replacingOccurrences(of: "HKCategoryValue", with: "") } ?? s.value.formatted(.number.precision(.fractionLength(0...3))),
             source: s.source)
        }
        return MetricDetail(
            rule: rule, unit: unit, days: days.sorted { $0.day < $1.day },
            sources: sources.map { (name: $0.key, records: $0.value) }.sorted { $0.records > $1.records },
            latest: latest
        )
    }
}
