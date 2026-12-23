import Testing
import Foundation
@testable import PersonalHealthLab

struct DailyTableTests {
    // Synthetic values only.
    let snapshot = HealthSnapshot(
        series: ["HRV": ["2026-01-02": 41.25, "2026-01-01": 40], "Sleep": ["2026-01-02": 7.5]],
        ecgs: [:]
    )

    @Test func oneRowPerDayOneColumnPerMetric() {
        let text = DailyTable.make(snapshot)
        #expect(text == "Date\tHRV (ms)\tSleep (h)\n2026-01-01\t40\t\n2026-01-02\t41.25\t7.5\n")
    }

    @Test func localeDecimalAndCommaSeparator() {
        let text = DailyTable.make(snapshot, separator: ";", decimal: ",")
        #expect(text.contains("2026-01-02;41,25;7,5"))
        let csv = DailyTable.make(snapshot, separator: ",", decimal: ".")
        #expect(csv.hasPrefix("Date,HRV (ms),Sleep (h)\n"))
    }

    @Test func emptySnapshotKeepsHeaderOnly() {
        let text = DailyTable.make(HealthSnapshot(series: [:], ecgs: [:]))
        #expect(text == "Date\n")
    }

    @Test func uncuratedSeriesUsesSnapshotUnit() {
        let snapshot = HealthSnapshot(
            series: ["Step Count": ["2026-01-01": 150]],
            ecgs: [:],
            seriesUnits: ["Step Count": "count"]
        )
        #expect(DailyTable.make(snapshot).hasPrefix("Date\tStep Count (count)\n"))
    }
}
