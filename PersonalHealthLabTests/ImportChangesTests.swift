// SYNTHETIC — not real health data
// Layer: Tests — what changed between one import and the next. All data is synthetic.

import Foundation
import SwiftData
import Testing
@testable import PersonalHealthLab

/// Reads batches and workouts, and seeds rows stored by the earlier importer.
@ModelActor
private actor ChangeStore {
    /// The table for each batch, oldest first.
    func tables() throws -> [[ImportChangeRow]] {
        try modelContext.fetch(FetchDescriptor<ImportBatch>(sortBy: [SortDescriptor(\.startedAt)]))
            .map { ImportChanges.rows(perTypeJSON: $0.perTypeJSON) }
    }

    func workoutCount() throws -> Int { try modelContext.fetchCount(FetchDescriptor<Workout>()) }

    /// A row as the earlier importer stored it: the raw device text is part of `recordKey`.
    func seedOldHeartRate(device: String, moment: Date) throws {
        modelContext.insert(HealthObservation(
            metricID: "heartRate", originalValue: "72", originalUnit: "count/min", value: 72, unit: "count/min",
            start: moment, end: moment, creationDate: moment, sourceName: "Synthetic", sourceVersion: "1",
            sourceRecordIdentifier: "", deviceName: device, dataStatus: .verified
        ))
        try modelContext.save()
    }
}

@Suite struct ImportChangesTests {
    private func record(_ hour: Int, _ value: Int, code: String = "0x1a", type: String = "HeartRate", sync: Int? = nil) -> String {
        let t = String(format: "2026-01-01 %02d:00:00 +0000", hour)
        let device = "&lt;&lt;HKDevice: \(code)&gt;, name:FAKE Watch&gt;"
        let open = #"<Record type="HKQuantityTypeIdentifier\#(type)" sourceName="Synthetic" sourceVersion="1" device="\#(device)" unit="count/min" creationDate="\#(t)" startDate="\#(t)" endDate="\#(t)" value="\#(value)""#
        guard let sync else { return open + "/>" }
        return open + #"><MetadataEntry key="HKMetadataKeySyncIdentifier" value="fake-\#(hour)"/><MetadataEntry key="HKMetadataKeySyncVersion" value="\#(sync)"/></Record>"#
    }

    private let workout = #"<Workout workoutActivityType="FAKE" duration="30" durationUnit="min" sourceName="Synthetic" startDate="2026-01-01 08:00:00 +0000" endDate="2026-01-01 08:30:00 +0000"/>"#

    @discardableResult
    private func load(_ rows: [String], into container: ModelContainer, broken: Bool = false) async throws -> ImportBatchResult {
        let dir = FileManager.default.temporaryDirectory.appending(path: "healthlab-test-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: dir) }
        let url = dir.appending(path: "synthetic_export.xml")
        let xml = "<HealthData>\n" + rows.joined(separator: "\n") + (broken ? "\n<Record" : "\n</HealthData>")
        try xml.write(to: url, atomically: true, encoding: .utf8)
        return await SyncTestImport.run(url: url, container: container)
    }

    @Test func aNewDeviceCodeIsNotANewRecord() async throws {
        let container = try makeTestContainer()
        try await load([record(1, 72), record(2, 80)], into: container)
        let second = try await load([record(1, 72, code: "0x2b"), record(2, 80, code: "0x2b"), record(3, 65, code: "0x2b")], into: container)
        #expect(second.recordsImported == 1)
        #expect(second.duplicateCount == 2)
        #expect(try await SyncVerify.observationCount(container) == 3)
        let tables = try await ChangeStore(modelContainer: container).tables()
        #expect(tables[1] == [ImportChangeRow(metricID: "heartRate", added: 1, changed: 0, missing: 0)])
    }

    /// Rows stored before this fix, including repeats, must be recognized and left in place.
    @Test func rowsStoredByTheEarlierImporterAreRecognized() async throws {
        let container = try makeTestContainer()
        let store = ChangeStore(modelContainer: container)
        let moment = Date(timeIntervalSince1970: 1_767_229_200) // 2026-01-01 01:00:00 UTC
        try await store.seedOldHeartRate(device: "<<HKDevice: 0x1a>, name:FAKE Watch>", moment: moment)
        try await store.seedOldHeartRate(device: "<<HKDevice: 0x2b>, name:FAKE Watch>", moment: moment)
        let result = try await load([record(1, 72, code: "0x3c")], into: container)
        #expect(result.recordsImported == 0)
        #expect(result.duplicateCount == 1)
        #expect(try await SyncVerify.observationCount(container) == 2)
        #expect(try await store.tables() == [[]])
    }

    @Test func changedAndMissingRecordsAreCounted() async throws {
        let container = try makeTestContainer()
        try await load([record(1, 72), record(2, 80), record(3, 65), record(4, 50, type: "RestingHeartRate")], into: container)
        let next = [record(1, 72, code: "0x2b"), record(2, 81, code: "0x2b"), record(5, 66, code: "0x2b")]
        try await load(next, into: container)
        try await load(next, into: container)
        let tables = try await ChangeStore(modelContainer: container).tables()
        #expect(tables[0] == [
            ImportChangeRow(metricID: "heartRate", added: 3, changed: 0, missing: 0),
            ImportChangeRow(metricID: "restingHeartRate", added: 1, changed: 0, missing: 0),
        ])
        #expect(tables[1] == [
            ImportChangeRow(metricID: "heartRate", added: 1, changed: 1, missing: 1),
            ImportChangeRow(metricID: "restingHeartRate", added: 0, changed: 0, missing: 1),
        ])
        // The replaced version is not reported as missing. The missing count is a running total.
        #expect(tables[2] == [
            ImportChangeRow(metricID: "heartRate", added: 0, changed: 0, missing: 1),
            ImportChangeRow(metricID: "restingHeartRate", added: 0, changed: 0, missing: 1),
        ])
        #expect(try await SyncVerify.observationCount(container) == 6)
    }

    @Test func aNewSyncVersionIsAChange() async throws {
        let container = try makeTestContainer()
        try await load([record(1, 72, sync: 1)], into: container)
        try await load([record(1, 74, sync: 2)], into: container)
        let tables = try await ChangeStore(modelContainer: container).tables()
        #expect(tables[1] == [ImportChangeRow(metricID: "heartRate", added: 0, changed: 1, missing: 0)])
    }

    @Test func anUnfinishedImportDoesNotReportMissingRecords() async throws {
        let container = try makeTestContainer()
        try await load([record(1, 72), record(2, 80)], into: container)
        let result = try await load([record(3, 65)], into: container, broken: true)
        #expect(result.status == .failed)
        let tables = try await ChangeStore(modelContainer: container).tables()
        #expect(tables[1] == [ImportChangeRow(metricID: "heartRate", added: 1, changed: nil, missing: nil)])
    }

    @Test func aWorkoutIsStoredOnce() async throws {
        let container = try makeTestContainer()
        #expect(try await load([workout, workout], into: container).workoutsImported == 1)
        #expect(try await load([workout], into: container).workoutsImported == 0)
        #expect(try await ChangeStore(modelContainer: container).workoutCount() == 1)
    }

    /// Imports finished before this feature have no changed or missing counts.
    @Test func olderHistoryStillReads() {
        let json = #"{"heartRate":{"read":5,"imported":2,"duplicate":3,"invalid":0},"bodyMass":{"read":1,"imported":0,"duplicate":1,"invalid":0}}"#
        #expect(ImportChanges.rows(perTypeJSON: json) == [ImportChangeRow(metricID: "heartRate", added: 2, changed: nil, missing: nil)])
        #expect(ImportChanges.rows(perTypeJSON: nil).isEmpty)
    }
}
