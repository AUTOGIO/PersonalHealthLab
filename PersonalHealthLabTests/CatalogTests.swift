// SYNTHETIC — not real health data
// Layer: Tests — registry, fixtures, synthetic XML, and viewport registry.

import Foundation
import Testing
@testable import PersonalHealthLab

@MainActor
struct CatalogTests {
    @Test func registryIdsAreUniqueAndDescriptive() throws {
        let definitions = MetricRegistry.mvp.definitions
        let ids = definitions.map(\.id)
        #expect(Set(ids).count == ids.count)
        #expect(Set(ids) == [
            "heartRate",
            "restingHeartRate",
            "heartRateVariabilitySDNN",
            "respiratoryRate",
            "oxygenSaturation",
            "sleepAnalysis",
            "vo2Max",
            "appleSleepingBreathingDisturbances",
            "appleSleepingWristTemperature",
            "bodyMass",
            "bloodPressureSystolic",
            "bloodPressureDiastolic",
            "appleExerciseTime",
            "runningPower",
            "usage",
            "maskSeal",
            "eventsPerHour",
            "maskOnOff",
            "pressure",
            "myAirScore",
        ])

        for metric in definitions {
            #expect(!metric.definition.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
            #expect(!metric.canonicalUnit.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
            #expect(!metric.limitations.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
            #expect(!metric.references.isEmpty)
            #expect(metric.references.allSatisfy { $0.url.scheme == "https" })
            #expect(metric.clinicalReferenceRange == nil)
            #expect(metric.clinicalReferenceRangeNote == "not set")
            #expect(metric.personalBaselineOnly)
            let prose = [
                metric.definition,
                metric.interpretationGuideline,
                metric.limitations,
                metric.formula ?? "",
            ].joined(separator: "\n").lowercased()
            #expect(!prose.contains("normal"))
            #expect(!prose.contains("abnormal"))
        }

        #expect(
            MetricRegistry.mvp.definition(id: "eventsPerHour")?.definition
                .contains("not a clinical diagnostic AHI") == true
        )
        #expect(
            MetricRegistry.mvp.definition(id: "appleSleepingWristTemperature")?.validationStatus
                == .unavailableInCurrentExports
        )
        #expect(MetricRegistry.mvp.definition(id: "appleSleepingBreathingDisturbances")?.canonicalUnit == "count")
        let score = try #require(MetricRegistry.mvp.definition(id: "myAirScore"))
        #expect(score.references.allSatisfy { $0.confirmation == .unconfirmed })
        #expect(!score.definition.localizedCaseInsensitiveContains("does not take"))
        #expect(!score.definition.localizedCaseInsensitiveContains("myair service"))

        let document = try String(contentsOf: registryDocumentURL, encoding: .utf8)
        for id in ids {
            #expect(document.contains("## \(id)"))
        }
        #expect(document.contains("SYNTHETIC"))
    }

    @Test func sameSeedProducesTheSameCatalog() {
        let first = SyntheticFixtures.catalog(seed: 42)
        let second = SyntheticFixtures.catalog(seed: 42)
        let other = SyntheticFixtures.catalog(seed: 99)
        #expect(first == second)
        #expect(first.nights.count == 120)
        #expect(first.intradayHeartRate.count == 288)
        #expect(first.nights[0].sleepDurationHours != other.nights[0].sleepDurationHours)
        #expect(first.nights.contains { $0.therapy.dataStatus == .confirmedNoTherapy && $0.therapy.usageMinutes == nil })
        #expect(first.nights.contains { $0.therapy.dataStatus == .unavailable && $0.therapy.usageMinutes == nil })
        #expect(first.nights.contains { $0.therapy.dataStatus == .recordedZero && $0.therapy.usageMinutes == 0 })
    }

    @Test func syntheticExportParsesAndContainsOneDuplicate() throws {
        let text = try String(contentsOf: exportURL, encoding: .utf8)
        #expect(text.contains("SYNTHETIC — not real health data"))
        let parser = XMLParser(data: Data(text.utf8))
        let collector = SyntheticExportCollector()
        parser.delegate = collector
        #expect(parser.parse())
        #expect(collector.signatures.count == 50)
        let counts = Dictionary(grouping: collector.signatures, by: { $0 }).mapValues(\.count)
        #expect(counts.values.filter { $0 > 1 }.count == 1)
        #expect(counts.values.contains(2))
        let oxygen = collector.records.filter { $0.type == "HKQuantityTypeIdentifierOxygenSaturation" }
        #expect(oxygen.count == 5)
        #expect(oxygen.allSatisfy { $0.unit == "%" && (Double($0.value) ?? 2) <= 1 })
        let breathing = collector.records.filter { $0.type == "HKQuantityTypeIdentifierAppleSleepingBreathingDisturbances" }
        #expect(breathing.count == 1)
        #expect(breathing.allSatisfy { $0.unit == "count" })
    }

    @Test func nightDateFollowsTheEndCalendarDay() {
        let utc = TimeZone(secondsFromGMT: 0)!
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = utc
        let start = calendar.date(from: DateComponents(timeZone: utc, year: 2026, month: 1, day: 1, hour: 22))!
        let end = calendar.date(from: DateComponents(timeZone: utc, year: 2026, month: 1, day: 2, hour: 6, minute: 30))!
        let night = NightDateAssignment.nightDate(start: start, end: end, timeZone: utc)
        let nightParts = calendar.dateComponents([.year, .month, .day], from: night)
        #expect(nightParts.year == 2026)
        #expect(nightParts.month == 1)
        #expect(nightParts.day == 2)
        let openEnded = NightDateAssignment.nightDate(start: start, end: nil, timeZone: utc)
        #expect(calendar.dateComponents([.day], from: openEnded).day == 1)
    }

    @Test func oxygenFractionBecomesAPercent() {
        let canonical = RecordedQuantity.canonical(metricID: "oxygenSaturation", originalValue: "0.97", originalUnit: "%")
        #expect(canonical?.value == 97)
        #expect(canonical?.unit == "%")
        let counted = RecordedQuantity.canonical(
            metricID: "appleSleepingBreathingDisturbances",
            originalValue: "4",
            originalUnit: "count"
        )
        #expect(counted?.value == 4)
        #expect(counted?.unit == "count")
    }

    @Test func providerMatchesTheSeriesBuilder() {
        let provider = SyntheticViewportData(seed: 42)
        let direct = SyntheticSeries.alignedNights(in: SyntheticFixtures.catalog(seed: 42), timeframe: .all)
        #expect(provider.alignedNights(timeframe: .all) == direct)
    }

    @Test func viewportRegistryListsTheProofViewports() {
        let entries = ViewportRegistry.entries
        #expect(entries.count == 2)
        #expect(entries.contains { $0.id == "synthetic.hrv-resting-hr" && $0.tier == .tier1 })
        #expect(entries.contains { $0.id == "synthetic.sleep-recovery-scatter" && $0.tier == .tier2 })
        #expect(HRVRestingHeartRateViewport.viewportID == "synthetic.hrv-resting-hr")
        #expect(HRVRestingHeartRateViewport.viewportTier == .tier1)
        #expect(SleepRecoveryScatterViewport.viewportID == "synthetic.sleep-recovery-scatter")
        #expect(SleepRecoveryScatterViewport.viewportTier == .tier2)
    }

    private var registryDocumentURL: URL {
        URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .appendingPathComponent("METRIC_REGISTRY.md")
    }

    private var exportURL: URL {
        URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent()
            .appendingPathComponent("Fixtures/synthetic_apple_health_export.xml")
    }
}

nonisolated final class SyntheticExportCollector: NSObject, XMLParserDelegate {
        var signatures: [String] = []
        var records: [(type: String, unit: String, value: String)] = []

        func parser(
        _ parser: XMLParser,
        didStartElement elementName: String,
        namespaceURI: String?,
        qualifiedName qName: String?,
        attributes attributeDict: [String: String] = [:]
    ) {
        guard elementName == "Record" else { return }
        let signature = [
            attributeDict["type"] ?? "",
            attributeDict["startDate"] ?? "",
            attributeDict["endDate"] ?? "",
            attributeDict["value"] ?? "",
            attributeDict["sourceName"] ?? "",
            attributeDict["unit"] ?? "",
        ].joined(separator: "|")
        signatures.append(signature)
        records.append((
            attributeDict["type"] ?? "",
            attributeDict["unit"] ?? "",
            attributeDict["value"] ?? ""
        ))
    }
}
