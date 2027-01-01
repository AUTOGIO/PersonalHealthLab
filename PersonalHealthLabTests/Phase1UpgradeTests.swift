import Foundation
import Testing
@testable import PersonalHealthLab

@Test func globalRangeFiltersSnapshotAndDrills() {
    let snapshot = HealthSnapshot(
        series: ["HRV": ["2026-12-30": 40, "2027-01-01": 42, "2027-01-02": 44]],
        ecgs: ["2026-12-30 10:00": [1, 2], "2027-01-02 10:00": [3, 4]])
    let range = GlobalDateRange(startDay: "2027-01-01", endDay: "2027-01-02")
    let filtered = range.snapshot(snapshot)
    #expect(filtered.series["HRV"]?.count == 2)
    #expect(filtered.ecgs.count == 1)
    #expect(range.includes("2027-01-01 09:00"))
    #expect(!range.includes("not-a-date"))
    let drilled = GlobalDateRange.all.drilled(days: 7, anchor: "2027-01-07")
    #expect(drilled.startDay == "2027-01-01")
    #expect(drilled.endDay == "2027-01-07")
    #expect(GlobalDateRange.all.label == "All in scope")
}

@Test func ecgPrintGeometryIsClinical() {
    #expect(abs(ECGPrintGeometry.pointsPerSecond - 70.866) < 0.01) // 25 mm/s
    #expect(abs(ECGPrintGeometry.pointsPerMillivolt - 28.346) < 0.01) // 10 mm/mV
    #expect(ECGPrintGeometry.rowCount(sampleCount: 512 * 30, widthPoints: 760) >= 2)
    let pulse = ECGPrintGeometry.calibrationPulse(origin: CGPoint(x: 0, y: 100))
    #expect(pulse.count == 6)
    #expect(abs((100 - pulse[2].y) - ECGPrintGeometry.pointsPerMillivolt) < 0.001) // 1 mV tall
}

@MainActor
@Test func doctorPDFRendersWithECGPage() {
    var snapshot = HealthSnapshot(
        series: ["HRV": ["2027-01-01": 42], "Sleep": ["2027-01-01": 7.5]],
        ecgs: ["2027-01-01 10:00": (0..<(512 * 10)).map { Double($0 % 100) }])
    snapshot.ecgDetails = ["2027-01-01 10:00": ECGDetails(classification: "Sinus Rhythm", symptoms: "")]
    let review = StudyReview.build(snapshot: snapshot, scope: .study2027, timeframe: .all)
    let data = DoctorReportData(
        scopeLabel: "2027 Study", rangeLabel: "All in scope", generated: Date(), zone: "America/Fortaleza",
        review: review, labs: [], ecgKey: "2027-01-01 10:00",
        ecgSamples: snapshot.ecgs["2027-01-01 10:00"] ?? [],
        ecgClassification: "Sinus Rhythm", ecgSymptoms: "", ecgContext: "Resting",
        seriesCount: 2, observedDays: 1, ecgCount: 1)
    let pdf = DoctorReportPDF.make(data: data, includeECG: true, includeSymptoms: false)
    #expect(pdf != nil)
    #expect(pdf?.prefix(4) == Data("%PDF".utf8))
    #expect(DisclaimerText.short.contains("Not a medical diagnosis"))
}
