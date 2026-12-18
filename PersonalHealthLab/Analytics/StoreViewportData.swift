// Layer: Analytics — store-backed viewport data for imported samples. No statistics. No averaging.

import Foundation
import SwiftData

nonisolated struct StoreViewportData: ViewportDataProviding, Sendable {
    let modelContainer: ModelContainer

    func alignedNights(timeframe: Timeframe) -> AlignedNightPair {
        let context = ModelContext(modelContainer)

        let hrvID = "heartRateVariabilitySDNN"
        let restingID = "restingHeartRate"

        let hrvObs = fetchSorted(metricID: hrvID, timeframe: timeframe, context: context)
        let restingObs = fetchSorted(metricID: restingID, timeframe: timeframe, context: context)

        let hrvPoints = hrvObs.map { TimeSeriesPoint(date: $0.start, value: $0.value) }
        let restingPoints = restingObs.map { TimeSeriesPoint(date: $0.start, value: $0.value) }

        let allDates = hrvPoints.map(\.date) + restingPoints.map(\.date)
        let domain = Self.domain(for: allDates)

        return AlignedNightPair(
            hrv: TimeSeries(metricID: hrvID, displayName: "HRV SDNN", unit: "ms", points: hrvPoints, sourceInfo: "Apple Health XML • " + Set(hrvObs.map { MetricOrigin.label($0.sourceName,$0.deviceName) }).sorted().joined(separator:", ")),
            restingHeartRate: TimeSeries(metricID: restingID, displayName: "Resting heart rate", unit: "count/min", points: restingPoints, sourceInfo: "Apple Health XML • " + Set(restingObs.map { MetricOrigin.label($0.sourceName,$0.deviceName) }).sorted().joined(separator:", ")),
            xDomain: domain
        )
    }

    func sleepRecoveryScatter(timeframe: Timeframe) -> ScatterSet3D {
        // Phase 2 shows raw imported data for Tier 1 only. The 3D scatter requires aligned
        // night-level data across three metrics, which is deferred to Phase 4 statistics.
        ScatterSet3D(
            title: "Sleep duration, HRV SDNN, resting heart rate",
            xLabel: "Sleep duration", yLabel: "HRV SDNN", zLabel: "Resting heart rate",
            xUnit: "h", yUnit: "ms", zUnit: "count/min",
            points: []
        )
    }

    func therapyAvailability() -> TherapyAvailability {
        TherapyAvailability(
            nightCount: 0,
            measuredUsageCount: 0,
            confirmedNoTherapyCount: 0,
            unavailableCount: 0,
            missingRecordCount: 0
        )
    }

    // MARK: - Private

    private func fetchSorted(metricID: String, timeframe: Timeframe, context: ModelContext) -> [HealthObservation] {
        let descriptor = FetchDescriptor<HealthObservation>(
            predicate: #Predicate<HealthObservation> { $0.metricID == metricID },
            sortBy: [SortDescriptor(\HealthObservation.start)]
        )
        guard let all = try? context.fetch(descriptor) else { return [] }
        guard let dayCount = timeframe.dayCount, let last = all.last else { return all }
        let cutoff = last.start.addingTimeInterval(-Double(dayCount) * 86_400)
        return all.filter { $0.start >= cutoff }
    }

    private static func domain(for dates: [Date]) -> ClosedRange<Date> {
        let sorted = dates.sorted()
        let lower = sorted.first ?? Date()
        let upper = sorted.last ?? lower
        if lower == upper {
            return lower...lower.addingTimeInterval(86_400)
        }
        return lower...upper
    }

    /// Returns `true` if the store contains at least one HRV or resting-HR observation.
    static func hasImportedData(container: ModelContainer) -> Bool {
        let context = ModelContext(container)
        let hrvDescriptor = FetchDescriptor<HealthObservation>(
            predicate: #Predicate<HealthObservation> { $0.metricID == "heartRateVariabilitySDNN" }
        )
        let restingDescriptor = FetchDescriptor<HealthObservation>(
            predicate: #Predicate<HealthObservation> { $0.metricID == "restingHeartRate" }
        )
        let hrvCount = (try? context.fetchCount(hrvDescriptor)) ?? 0
        let restingCount = (try? context.fetchCount(restingDescriptor)) ?? 0
        return hrvCount > 0 || restingCount > 0
    }
}
