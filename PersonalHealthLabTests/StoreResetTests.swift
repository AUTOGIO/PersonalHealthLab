// SYNTHETIC — not real health data
// Layer: Tests — local store erase. Values here are probes, not health readings.

import Foundation
import SwiftData
import Testing
@testable import PersonalHealthLab

@MainActor
struct StoreResetTests {
    @Test func eraseRemovesEveryStoredModel() throws {
        let container = try HealthLabStore.makeContainer(inMemory: true)
        try insertProbeRecords(into: container.mainContext)
        try HealthLabStore.eraseAll(in: container)
        try expectEmptyStore(container.mainContext)
    }

    @Test func eraseClearsImportedExportMemoryAndLeavesOtherPreferences() throws {
        let name = "healthlab-reset-\(UUID().uuidString)"
        let defaults = try #require(UserDefaults(suiteName: name))
        defer { defaults.removePersistentDomain(forName: name) }
        defaults.set(["synthetic-fingerprint"], forKey: DashboardFeed.importedExportsKey)
        defaults.set(Data([1, 2, 3]), forKey: DashboardFeed.folderBookmarkKey)
        defaults.set(100, forKey: "dashboardTextPercent")

        HealthLabStore.forgetImportedExports(defaults: defaults)

        #expect(defaults.stringArray(forKey: DashboardFeed.importedExportsKey) == nil)
        #expect(defaults.data(forKey: DashboardFeed.folderBookmarkKey) != nil)
        #expect(defaults.integer(forKey: "dashboardTextPercent") == 100)
    }

    @Test func erasedStoreAcceptsTheSameSyntheticRecordAgain() throws {
        let container = try HealthLabStore.makeContainer(inMemory: true)
        let context = container.mainContext
        let first = probeObservation()
        context.insert(first)
        try context.save()
        #expect(try context.fetchCount(FetchDescriptor<HealthObservation>()) == 1)

        try HealthLabStore.eraseAll(in: container)
        #expect(try context.fetchCount(FetchDescriptor<HealthObservation>()) == 0)

        context.insert(probeObservation())
        try context.save()
        #expect(try context.fetchCount(FetchDescriptor<HealthObservation>()) == 1)
    }

    private func insertProbeRecords(into context: ModelContext) throws {
        let moment = Date(timeIntervalSince1970: 1_700_000_000)
        let later = moment.addingTimeInterval(60)
        let source = Source(name: "Synthetic Probe", kind: "synthetic", createdAt: moment)
        context.insert(source)
        let batch = ImportBatch(startedAt: moment, finishedAt: later, note: "synthetic-batch", source: source)
        context.insert(batch)
        context.insert(probeObservation(source: source, batch: batch, moment: moment, later: later))
        context.insert(
            MetricDefinitionRecord(
                metricID: "synthetic.probe",
                displayName: "Synthetic probe",
                category: "synthetic",
                canonicalUnit: "1",
                definitionText: "Probe record",
                validationStatus: "descriptiveOnly"
            )
        )
        context.insert(SleepSession(nightDate: moment, durationMinutes: nil, dataStatus: .missingRecord, source: source))
        context.insert(
            TherapySession(
                nightDate: moment,
                entryMethod: .manual,
                verifiedByUser: false,
                dataStatus: .confirmedNoTherapy,
                source: source
            )
        )
        context.insert(Workout(activityType: "synthetic", start: moment, end: later, durationMinutes: nil, source: source))
        context.insert(LabResult(analyte: "synthetic-probe", value: nil, unit: "1", collectedAt: moment, dataStatus: .unavailable))
        context.insert(
            AnalysisRun(
                algorithmID: "none",
                algorithmVersion: "0",
                startedAt: moment,
                finishedAt: nil,
                sampleCount: 0
            )
        )
        context.insert(UserAnnotation(createdAt: moment, body: "synthetic note", metricID: nil, nightDate: nil))
        try context.save()
        #expect(try context.fetchCount(FetchDescriptor<HealthObservation>()) == 1)
        #expect(try context.fetchCount(FetchDescriptor<LabResult>()) == 1)
    }

    private func expectEmptyStore(_ context: ModelContext) throws {
        #expect(try context.fetchCount(FetchDescriptor<Source>()) == 0)
        #expect(try context.fetchCount(FetchDescriptor<ImportBatch>()) == 0)
        #expect(try context.fetchCount(FetchDescriptor<HealthObservation>()) == 0)
        #expect(try context.fetchCount(FetchDescriptor<MetricDefinitionRecord>()) == 0)
        #expect(try context.fetchCount(FetchDescriptor<SleepSession>()) == 0)
        #expect(try context.fetchCount(FetchDescriptor<TherapySession>()) == 0)
        #expect(try context.fetchCount(FetchDescriptor<Workout>()) == 0)
        #expect(try context.fetchCount(FetchDescriptor<LabResult>()) == 0)
        #expect(try context.fetchCount(FetchDescriptor<AnalysisRun>()) == 0)
        #expect(try context.fetchCount(FetchDescriptor<UserAnnotation>()) == 0)
    }

    private func probeObservation(
        source: Source? = nil,
        batch: ImportBatch? = nil,
        moment: Date = Date(timeIntervalSince1970: 1_700_000_000),
        later: Date = Date(timeIntervalSince1970: 1_700_000_060)
    ) -> HealthObservation {
        HealthObservation(
            metricID: "synthetic.probe",
            originalValue: "1",
            originalUnit: "1",
            value: 1,
            unit: "1",
            start: moment,
            end: later,
            creationDate: moment,
            sourceName: "Synthetic Probe",
            sourceVersion: "1",
            sourceRecordIdentifier: "synthetic-record-1",
            deviceName: "Synthetic Device",
            dataStatus: .verified,
            source: source,
            importBatch: batch
        )
    }
}
