// SYNTHETIC — not real health data
// Layer: Tests — All Health Data catalog and ECG CSV header fields. All values are synthetic.

import Foundation
import Testing
@testable import PersonalHealthLab

struct AllDataTests {
    private var calendar: Calendar {
        var c = Calendar(identifier: .gregorian)
        c.timeZone = TimeZone(identifier: "UTC")!
        return c
    }
    private func at(_ hour: Double, day: Int = 1) -> Date {
        Date(timeIntervalSince1970: 1_767_225_600 + Double(day - 1) * 86_400 + hour * 3_600) // 2026-01-01 UTC
    }
    private func sample(_ id: String, _ value: Double, _ hour: Double, day: Int = 1, source: String = "FAKE Watch", category: String? = nil) -> StoreSnapshot.Sample {
        StoreSnapshot.Sample(metricID: id, value: value, start: at(hour, day: day), end: at(hour + 0.1, day: day), category: category, source: source, exportUnit: "count")
    }

    @Test func cumulativeTypesUseLargestSourcePerDay() {
        let samples = [
            sample("stepCount", 100, 8), sample("stepCount", 50, 9),
            sample("stepCount", 120, 8, source: "FAKE Phone"),
            sample("stepCount", 10, 8, day: 2),
        ]
        let detail = MetricCatalog.detail(samples: samples, metricID: "stepCount", calendar: calendar)
        #expect(detail.days.map(\.value) == [150, 10])
        #expect(detail.days.first?.records == 3)
        #expect(detail.rule.hasPrefix("Daily total"))
        #expect(detail.sources.first?.name == "FAKE Watch")
    }

    @Test func otherQuantitiesAreDailyMeans() {
        let samples = [sample("walkingSpeed", 4, 8), sample("walkingSpeed", 6, 9)]
        let detail = MetricCatalog.detail(samples: samples, metricID: "walkingSpeed", calendar: calendar)
        #expect(detail.days.map(\.value) == [5])
        #expect(detail.rule.hasPrefix("Daily mean"))
    }

    @Test func categoryEntriesSkipIdleHours() {
        let samples = [
            sample("appleStandHour", 1, 8, category: "HKCategoryValueAppleStandHourStood"),
            sample("appleStandHour", 1, 9, category: "HKCategoryValueAppleStandHourIdle"),
            sample("appleStandHour", 1, 10, category: "HKCategoryValueAppleStandHourStood"),
        ]
        let detail = MetricCatalog.detail(samples: samples, metricID: "appleStandHour", calendar: calendar)
        #expect(detail.days.map(\.value) == [2])
        #expect(detail.unit == "entries")
        #expect(detail.latest.first?.value == "AppleStandHourStood")
    }

    @Test func displayNamesSplitCamelCase() {
        #expect(MetricCatalog.displayName("walkingDoubleSupportPercentage") == "Walking Double Support Percentage")
        #expect(MetricCatalog.displayName("stepCount") == "Step Count")
        #expect(MetricCatalog.displayName("heartRate") == MetricRegistry.mvp.definition(id: "heartRate")!.displayName)
    }

    @Test func snapshotIncludesUncuratedStepsUsingLargestSource() {
        let utc = TimeZone(identifier: "UTC")!
        let samples = [
            sample("stepCount", 100, 8),
            sample("stepCount", 50, 9),
            sample("stepCount", 120, 8, source: "FAKE Phone"),
            sample("heartRate", 60, 8),
        ]
        let snapshot = StoreSnapshot.build(samples: samples, timeZone: utc)
        #expect(snapshot?.series["Pulse"]?["2026-01-01"] == 60)
        #expect(snapshot?.series["Step Count"]?["2026-01-01"] == 150)
        #expect(snapshot?.unit(for: "Step Count") == "count")
        #expect(snapshot?.unit(for: "Pulse") == "bpm")
    }

    @Test func snapshotKeepsCuratedSeriesWhenUncuratedTypesArePresent() {
        let utc = TimeZone(identifier: "UTC")!
        let samples = [
            sample("heartRate", 70, 8),
            sample("walkingSpeed", 4, 8),
            sample("walkingSpeed", 6, 9),
        ]
        let snapshot = StoreSnapshot.build(samples: samples, timeZone: utc)
        #expect(snapshot?.series["Pulse"]?["2026-01-01"] == 70)
        #expect(snapshot?.series["Walking Speed"]?["2026-01-01"] == 5)
        #expect(Set((snapshot?.series ?? [:]).keys) == Set(["Pulse", "Walking Speed"]))
    }

    @Test func uncuratedTypesMapToDashboardGroups() {
        #expect(MetricCatalog.dashboardGroup(for: "stepCount") == .training)
        #expect(MetricCatalog.dashboardGroup(for: "walkingSpeed") == .cardio)
        #expect(MetricCatalog.dashboardGroup(for: "appleSleepingWristTemperature") == .sleep)
        #expect(MetricCatalog.dashboardGroup(for: "headphoneAudioExposure") == .respiratory)
        #expect(MetricCatalog.dashboardGroup(for: "handwashingEvent") == .overview)
        #expect(MetricCatalog.dashboardGroup(for: "heartRate") == nil)
        #expect(MetricCatalog.extraSeriesNames(in: ["Pulse": [:], "Step Count": [:], "Walking Speed": [:]], page: .training) == ["Step Count"])
        #expect(MetricCatalog.extraSeriesNames(in: ["Pulse": [:], "Step Count": [:], "Walking Speed": [:]], page: .cardio) == ["Walking Speed"])
    }

    @Test func ecgHeaderFieldsAreRead() throws {
        let header = [
            "Name,FAKE Person", "Date of Birth,\"Jan 1, 1990\"", "Recorded Date,2026-01-01 08:00:00 +0000",
            "Classification,FAKE Label", "Symptoms,FAKE symptom", "Software Version,1.0", "Device,\"FAKE\"",
            "Sample Rate,512 hertz", "", "", "Lead,Lead I", "Unit,µV", "",
        ]
        let text = (header + (0..<512).map { String(Double($0) / 10) }).joined(separator: "\n")
        let ecg = try ExportFolder.electrocardiogramRecording(text)
        #expect(ecg.key == "2026-01-01 08:00:00 +0000")
        #expect(ecg.samples.count == 512)
        #expect(ecg.details == ECGDetails(classification: "FAKE Label", symptoms: "FAKE symptom"))
    }

    @Test func ecgContextIsOwnerEnteredAndStoredByRecording() throws {
        let keys = ["synthetic-a","synthetic-b","synthetic-c"]
        let empty = Data()
        #expect(ECGContextLabels.filtered(keys,by:.resting,labels:ECGContextLabels.read(empty)).isEmpty)
        let resting = try ECGContextLabels.updated(empty,keys:["synthetic-a"],context:.resting)
        let exercise = try ECGContextLabels.updated(resting,keys:["synthetic-b"],context:.postExercise)
        let labels = ECGContextLabels.read(exercise)
        #expect(ECGContextLabels.filtered(keys,by:.resting,labels:labels) == ["synthetic-a"])
        #expect(ECGContextLabels.filtered(keys,by:.postExercise,labels:labels) == ["synthetic-b"])
        #expect(ECGContextLabels.filtered(keys,by:.unlabelled,labels:labels) == ["synthetic-c"])
        #expect(ECGContextLabels.filtered(keys,by:nil,labels:labels) == keys.sorted(by:>))
        let corrected = try ECGContextLabels.updated(exercise,keys:["synthetic-b"],context:.unlabelled)
        #expect(ECGContextLabels.read(corrected) == ["synthetic-a":.resting])
        #expect(ECGContextLabels.context("new-import",in:labels) == .unlabelled)
    }

    @Test func ecgLabelCountsAreSortedByFrequency() {
        let details = ["a": ECGDetails(classification: "FAKE A", symptoms: ""),
                       "b": ECGDetails(classification: "FAKE B", symptoms: ""),
                       "c": ECGDetails(classification: "FAKE B", symptoms: ""),
                       "d": ECGDetails(classification: "", symptoms: "")]
        let counts = ECGLabelSummary.counts(details)
        #expect(counts.map(\.label) == ["FAKE B", "FAKE A", "No label"])
        #expect(counts.map(\.count) == [2, 1, 1])
    }
}
