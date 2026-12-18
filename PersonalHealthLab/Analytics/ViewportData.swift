// Layer: Analytics — framework-agnostic series for viewports. No chart types and no statistics.

import Foundation

nonisolated enum Timeframe: String, CaseIterable, Identifiable, Sendable {
    case sevenDays = "7D"
    case thirtyDays = "30D"
    case ninetyDays = "90D"
    case oneYear = "1Y"
    case all = "ALL"

    var id: String { rawValue }

    /// Inclusive day count ending on the last synthetic night. `nil` means the whole series.
    var dayCount: Int? {
        switch self {
        case .sevenDays: 7
        case .thirtyDays: 30
        case .ninetyDays: 90
        case .oneYear: 365
        case .all: nil
        }
    }
}

nonisolated struct TimeSeriesPoint: Equatable, Sendable, Identifiable {
    var date: Date
    var value: Double

    var id: Date { date }
}

nonisolated struct TimeSeries: Equatable, Sendable {
    var metricID: String
    var displayName: String
    var unit: String
    var points: [TimeSeriesPoint]
    var sourceInfo = MetricOrigin.simulated

    func nearest(to date: Date) -> TimeSeriesPoint? {
        points.min { lhs, rhs in
            abs(lhs.date.timeIntervalSince(date)) < abs(rhs.date.timeIntervalSince(date))
        }
    }
}

nonisolated struct AlignedNightPair: Equatable, Sendable {
    var hrv: TimeSeries
    var restingHeartRate: TimeSeries
    var xDomain: ClosedRange<Date>
}

nonisolated struct ScatterPoint3D: Equatable, Sendable, Identifiable {
    var id: Int
    var x: Double
    var y: Double
    var z: Double
}

nonisolated struct ScatterSet3D: Equatable, Sendable {
    var title: String
    var xLabel: String
    var yLabel: String
    var zLabel: String
    var xUnit: String
    var yUnit: String
    var zUnit: String
    var points: [ScatterPoint3D]
}

nonisolated struct TherapyAvailability: Equatable, Sendable {
    var nightCount: Int
    var measuredUsageCount: Int
    var confirmedNoTherapyCount: Int
    var unavailableCount: Int
    var missingRecordCount: Int
}

nonisolated enum SyntheticSeries {
    /// The window ends on the last fixture night so the demo does not depend on the clock.
    static func alignedNights(in catalog: SyntheticCatalog, timeframe: Timeframe) -> AlignedNightPair {
        let nights = nights(in: catalog, timeframe: timeframe)
        let domain = domain(for: nights.map(\.nightDate))
        return AlignedNightPair(
            hrv: TimeSeries(
                metricID: "heartRateVariabilitySDNN",
                displayName: "HRV SDNN",
                unit: "ms",
                points: nights.map { TimeSeriesPoint(date: $0.nightDate, value: $0.hrvSDNNMilliseconds) }
            ),
            restingHeartRate: TimeSeries(
                metricID: "restingHeartRate",
                displayName: "Resting heart rate",
                unit: "count/min",
                points: nights.map { TimeSeriesPoint(date: $0.nightDate, value: $0.restingHeartRateBPM) }
            ),
            xDomain: domain
        )
    }

    static func sleepRecoveryScatter(in catalog: SyntheticCatalog, timeframe: Timeframe) -> ScatterSet3D {
        let nights = nights(in: catalog, timeframe: timeframe)
        return ScatterSet3D(
            title: "Sleep duration, HRV SDNN, resting heart rate",
            xLabel: "Sleep duration",
            yLabel: "HRV SDNN",
            zLabel: "Resting heart rate",
            xUnit: "h",
            yUnit: "ms",
            zUnit: "count/min",
            points: nights.map { night in
                ScatterPoint3D(
                    id: night.index,
                    x: night.sleepDurationHours,
                    y: night.hrvSDNNMilliseconds,
                    z: night.restingHeartRateBPM
                )
            }
        )
    }

    static func therapyAvailability(in catalog: SyntheticCatalog) -> TherapyAvailability {
        TherapyAvailability(
            nightCount: catalog.nights.count,
            measuredUsageCount: catalog.nights.filter { $0.therapy.usageMinutes != nil }.count,
            confirmedNoTherapyCount: catalog.nights.filter { $0.therapy.dataStatus == .confirmedNoTherapy }.count,
            unavailableCount: catalog.nights.filter { $0.therapy.dataStatus == .unavailable }.count,
            missingRecordCount: catalog.nights.filter { $0.therapy.dataStatus == .missingRecord }.count
        )
    }

    private static func nights(in catalog: SyntheticCatalog, timeframe: Timeframe) -> [SyntheticNight] {
        guard let end = catalog.nights.last?.nightDate else { return [] }
        guard let dayCount = timeframe.dayCount,
              let start = SyntheticCalendar.utc.date(byAdding: .day, value: -(dayCount - 1), to: end)
        else {
            return catalog.nights
        }
        return catalog.nights.filter { $0.nightDate >= start && $0.nightDate <= end }
    }

    private static func domain(for dates: [Date]) -> ClosedRange<Date> {
        let sorted = dates.sorted()
        let lower = sorted.first ?? SyntheticCalendar.anchor
        let upper = sorted.last ?? lower
        if lower == upper {
            let padded = SyntheticCalendar.utc.date(byAdding: .day, value: 1, to: upper) ?? upper.addingTimeInterval(86_400)
            return lower...padded
        }
        return lower...upper
    }
}

/// Charts ask this for series. Phase 2 can replace the synthetic provider without editing the charts.
nonisolated protocol ViewportDataProviding: Sendable {
    func alignedNights(timeframe: Timeframe) -> AlignedNightPair
    func sleepRecoveryScatter(timeframe: Timeframe) -> ScatterSet3D
    func therapyAvailability() -> TherapyAvailability
}

nonisolated struct SyntheticViewportData: ViewportDataProviding {
    private let catalog: SyntheticCatalog

    init(seed: UInt64 = SyntheticFixtures.demoSeed) {
        catalog = SyntheticFixtures.catalog(seed: seed)
    }

    func alignedNights(timeframe: Timeframe) -> AlignedNightPair {
        SyntheticSeries.alignedNights(in: catalog, timeframe: timeframe)
    }

    func sleepRecoveryScatter(timeframe: Timeframe) -> ScatterSet3D {
        SyntheticSeries.sleepRecoveryScatter(in: catalog, timeframe: timeframe)
    }

    func therapyAvailability() -> TherapyAvailability {
        SyntheticSeries.therapyAvailability(in: catalog)
    }
}
