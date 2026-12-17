// Layer: Tests — in-memory schema round trip. Values here are probes, not health readings.

import Foundation
import SwiftData
import Testing
@testable import PersonalHealthLab

@MainActor
struct SchemaTests {
    @Test func dataStatusRoundTrip() throws {
        let encoder = JSONEncoder()
        let decoder = JSONDecoder()
        for status in DataStatus.allCases {
            let data = try encoder.encode(status)
            let decoded = try decoder.decode(DataStatus.self, from: data)
            #expect(decoded == status)
        }
        #expect(Set(DataStatus.allCases.map(\.rawValue)) == [
            "recordedZero",
            "unavailable",
            "confirmedNoTherapy",
            "missingRecord",
            "invalidValue",
            "unverifiedEntry",
            "verified",
        ])
    }

    @Test func insertsAndFetchesEveryModel() throws {
        let container = try HealthLabStore.makeContainer(inMemory: true)
        let context = container.mainContext
        let moment = Date(timeIntervalSince1970: 1_700_000_000)
        let later = moment.addingTimeInterval(60)

        let source = Source(name: "Synthetic Probe", kind: "synthetic", createdAt: moment)
        context.insert(source)
        let batch = ImportBatch(startedAt: moment, finishedAt: later, note: "synthetic-batch", source: source)
        context.insert(batch)
        let observation = HealthObservation(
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
        context.insert(observation)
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
        let therapy = TherapySession(
            nightDate: moment,
            entryMethod: .manual,
            verifiedByUser: false,
            dataStatus: .confirmedNoTherapy,
            source: source
        )
        context.insert(therapy)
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

        #expect(try context.fetch(FetchDescriptor<Source>()).count == 1)
        let batches = try context.fetch(FetchDescriptor<ImportBatch>())
        #expect(batches.count == 1)
        #expect(batches[0].duplicateCount == 0)
        let observations = try context.fetch(FetchDescriptor<HealthObservation>())
        #expect(observations.count == 1)
        #expect(observations[0].metricID == "synthetic.probe")
        #expect(observations[0].value == 1)
        #expect(observations[0].unit == "1")
        #expect(observations[0].deviceName == "Synthetic Device")
        #expect(observations[0].dataStatus == .verified)
        #expect(observations[0].source?.name == "Synthetic Probe")
        #expect(observations[0].importBatch?.note == "synthetic-batch")
        #expect(observations[0].sourceName == "Synthetic Probe")
        #expect(observations[0].sourceVersion == "1")
        #expect(observations[0].creationDate == moment)
        #expect(observations[0].originalValue == "1")
        #expect(observations[0].originalUnit == "1")
        #expect(!observations[0].recordKey.isEmpty)
        #expect(try context.fetch(FetchDescriptor<MetricDefinitionRecord>()).count == 1)
        let sleep = try context.fetch(FetchDescriptor<SleepSession>())
        #expect(sleep.count == 1)
        #expect(sleep[0].durationMinutes == nil)
        let fetchedTherapy = try context.fetch(FetchDescriptor<TherapySession>())
        #expect(fetchedTherapy.count == 1)
        #expect(fetchedTherapy[0].usageMinutes == nil)
        #expect(fetchedTherapy[0].maskSealScore == nil)
        #expect(fetchedTherapy[0].eventsPerHour == nil)
        #expect(fetchedTherapy[0].maskOnOffCount == nil)
        #expect(fetchedTherapy[0].pressureCmH2O == nil)
        #expect(fetchedTherapy[0].myAirScore == nil)
        #expect(fetchedTherapy[0].entryMethod == .manual)
        #expect(fetchedTherapy[0].verifiedByUser == false)
        #expect(fetchedTherapy[0].dataStatus == .confirmedNoTherapy)
        #expect(fetchedTherapy[0].source?.name == "Synthetic Probe")
        #expect(fetchedTherapy[0].evidenceFileName == nil)
        #expect(fetchedTherapy[0].evidenceSHA256 == nil)
        #expect(try context.fetch(FetchDescriptor<Workout>()).count == 1)
        let labs = try context.fetch(FetchDescriptor<LabResult>())
        #expect(labs.count == 1)
        #expect(labs[0].value == nil)
        #expect(try context.fetch(FetchDescriptor<AnalysisRun>()).count == 1)
        #expect(try context.fetch(FetchDescriptor<UserAnnotation>()).count == 1)
        #expect(HealthLabSchemaV1.versionIdentifier == Schema.Version(1, 0, 0))
        #expect(HealthLabMigrationPlan.schemas.count == 1)
    }

    @Test func duplicateRecordKeyIsRejected() throws {
        let schema = Schema(versionedSchema: HealthLabSchemaV1.self)
        let entity = try #require(schema.entity(for: HealthObservation.self))
        #expect(entity.uniquenessConstraints.contains { $0.contains("recordKey") })
        #expect(entity.indices.contains { $0.contains("metricID") && $0.contains("start") })
        #expect(entity.indices.contains { $0.contains("metricID") && $0.contains("end") })

        let directory = FileManager.default.temporaryDirectory
            .appendingPathComponent("healthlab-schema-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: directory) }
        let configuration = ModelConfiguration(
            schema: schema,
            url: directory.appendingPathComponent("probe.store"),
            cloudKitDatabase: .none
        )
        let container = try ModelContainer(
            for: schema,
            migrationPlan: HealthLabMigrationPlan.self,
            configurations: [configuration]
        )
        let context = container.mainContext
        let moment = Date(timeIntervalSince1970: 1_700_000_000)
        func make(originalValue: String, value: Double) -> HealthObservation {
            HealthObservation(
                metricID: "synthetic.probe",
                originalValue: originalValue,
                originalUnit: "1",
                value: value,
                unit: "1",
                start: moment,
                end: moment,
                creationDate: moment,
                sourceName: "Synthetic",
                sourceVersion: "1",
                sourceRecordIdentifier: "same-record",
                deviceName: "Synthetic Device",
                dataStatus: .verified
            )
        }
        let first = make(originalValue: "1", value: 1)
        let second = make(originalValue: "1", value: 2)
        #expect(first.recordKey == second.recordKey)
        context.insert(first)
        try context.save()
        context.insert(second)
        try context.save()
        let stored = try context.fetch(FetchDescriptor<HealthObservation>())
        #expect(stored.count == 1)
    }

    @Test func differentOriginalValueKeepsTwoRows() throws {
        let directory = FileManager.default.temporaryDirectory
            .appendingPathComponent("healthlab-schema-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: directory) }
        let schema = Schema(versionedSchema: HealthLabSchemaV1.self)
        let configuration = ModelConfiguration(
            schema: schema,
            url: directory.appendingPathComponent("probe.store"),
            cloudKitDatabase: .none
        )
        let container = try ModelContainer(
            for: schema,
            migrationPlan: HealthLabMigrationPlan.self,
            configurations: [configuration]
        )
        let context = container.mainContext
        let moment = Date(timeIntervalSince1970: 1_700_000_000)
        func make(originalValue: String) -> HealthObservation {
            HealthObservation(
                metricID: "synthetic.probe",
                originalValue: originalValue,
                originalUnit: "count",
                value: 1,
                unit: "count",
                start: moment,
                end: moment,
                creationDate: moment,
                sourceName: "Synthetic",
                sourceVersion: "1",
                sourceRecordIdentifier: "same-record",
                deviceName: "Synthetic Device",
                dataStatus: .verified
            )
        }
        let first = make(originalValue: "4")
        let second = make(originalValue: "5")
        #expect(first.recordKey != second.recordKey)
        context.insert(first)
        context.insert(second)
        try context.save()
        let stored = try context.fetch(FetchDescriptor<HealthObservation>())
        #expect(stored.count == 2)
        #expect(Set(stored.map(\.originalValue)) == ["4", "5"])
    }
}
