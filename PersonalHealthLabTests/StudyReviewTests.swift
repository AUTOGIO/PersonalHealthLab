import Foundation
import Testing
@testable import PersonalHealthLab

struct StudyReviewTests {
    @Test func scopeExcludesEarlierDailyHourlyAndECGRecordsWithoutMutatingHistory() {
        var history = HealthSnapshot(series:["HRV":["2026-12-31":99,"2027-01-01":40],"Sleep":["2026-12-30":7]],ecgs:["2026-12-31 08:00:00 +0000":[1,2],"2027-01-01 08:00:00 +0000":[3,4],"not a date":[0,1]])
        history.hourlyPulse = ["2026-12-31 12":80,"2027-01-01 12":60]
        history.sleepStages = ["2026-12-31 06":"Core","2027-01-01 06":"REM"]
        history.origins = ["HRV":["2026-12-31":["FAKE old"],"2027-01-01":["FAKE new"]]]
        history.ecgDetails = ["2026-12-31 08:00:00 +0000":ECGDetails(classification:"FAKE old",symptoms:""),"2027-01-01 08:00:00 +0000":ECGDetails(classification:"FAKE new",symptoms:"")]
        history.rejectedUnits = 100
        let scoped = StudyScope.study2027.snapshot(history)
        #expect(scoped.series == ["HRV":["2027-01-01":40]])
        #expect(scoped.ecgs.keys.sorted() == ["2027-01-01 08:00:00 +0000"])
        #expect(scoped.hourlyPulse == ["2027-01-01 12":60])
        #expect(scoped.sleepStages == ["2027-01-01 06":"REM"])
        #expect(scoped.origins == ["HRV":["2027-01-01":["FAKE new"]]])
        #expect(scoped.ecgDetails?.count == 1 && scoped.rejectedUnits == nil)
        #expect(StudyScope.history.snapshot(history).series == history.series)
        #expect(history.ecgs.count == 3)
    }

    @Test func studyPacketKeepsGapsAndSourcesSeparate() throws {
        let snapshot = HealthSnapshot(series:["Sleep":["2026-12-31":100,"2027-01-01":6,"2027-01-03":8],"HRV":["2027-01-03":45]],ecgs:["2027-01-01 waveform":[12345,67890]])
        let review = StudyReview.build(snapshot:snapshot,scope:.study2027,timeframe:.all,supplemental:[
            StudyReview.csvUsage:["2026-12-31":88,"2027-01-03":5],
            StudyReview.myAirUsage:["2027-01-01":4]
        ])
        #expect(review.days == 3 && review.from == "2027-01-01" && review.through == "2027-01-03")
        let sleep = try #require(review.metrics.first { $0.id == "Sleep" })
        #expect(sleep.summary?.mean == 7 && sleep.observations.count == 2)
        #expect(sleep.observations["2027-01-02"] == nil)
        #expect(review.metrics.first { $0.id == StudyReview.csvUsage }?.summary?.mean == 5)
        #expect(review.metrics.first { $0.id == StudyReview.myAirUsage }?.summary?.mean == 4)
        #expect(review.relationships.first?.count == 1 && review.relationships.first?.coefficient == nil)
        #expect(!review.report.contains("12345") && !review.report.contains("67890"))
        #expect(review.report.contains("Missing measurements are absent") && review.report.contains("2/3"))
        #expect(!review.report.contains("2026-12-31"))
    }

    @Test func studyCoverageBeginsAtStartAndBaselineNeverUsesEarlierReadings() throws {
        let snapshot = HealthSnapshot(series:["HRV":["2026-12-31":1000,"2027-01-02":10,"2027-01-03":20]],ecgs:[:])
        let review = StudyReview.build(snapshot:snapshot,scope:.study2027,timeframe:.all)
        let metric = try #require(review.metrics.first { $0.id == "HRV" })
        #expect(review.days == 3 && review.from == "2027-01-01")
        #expect(metric.baseline?.mean == 10 && metric.baseline?.count == 1)
        #expect(review.report.contains("insufficient (n=1)"))
    }

    @Test func futureStudyStaysEmptyAndHistoricalRangeWorks() {
        let snapshot = HealthSnapshot(series:["Sleep":["2026-12-01":8,"2026-12-31":6]],ecgs:[:])
        let clean = StudyReview.build(snapshot:snapshot,scope:.study2027,timeframe:.all)
        #expect(!clean.hasData && clean.days == 0)
        let history = StudyReview.build(snapshot:snapshot,scope:.history,timeframe:.sevenDays)
        #expect(history.hasData && history.metrics.first?.observations == ["2026-12-31":6])
    }
}
