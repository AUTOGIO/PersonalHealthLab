// SYNTHETIC — not real health data
// Layer: Tests — Apple Health XML importer unit tests. All data is synthetic.

import Foundation
import os
import SwiftData
import Testing
@testable import PersonalHealthLab

// MARK: - Test-only types (defined here to avoid @MainActor inference from main target)

struct ObservationSnapshot: Sendable {
    let snapshotMetricID: String
    let snapshotRecordKey: String
    let snapshotValue: Double
    let snapshotUnit: String
    let snapshotCategoryValue: String?
    let snapshotSyncIdentifier: String?
    let snapshotMetadataJSON: String?
}

@ModelActor
actor VerificationActor {
    func observationCount() throws -> Int {
        try modelContext.fetchCount(FetchDescriptor<HealthObservation>())
    }

    func fetchObservations() throws -> [ObservationSnapshot] {
        let observations = try modelContext.fetch(FetchDescriptor<HealthObservation>())
        return observations.map { obs in
            ObservationSnapshot(
                snapshotMetricID: obs.metricID,
                snapshotRecordKey: obs.recordKey,
                snapshotValue: obs.value,
                snapshotUnit: obs.unit,
                snapshotCategoryValue: obs.categoryValue,
                snapshotSyncIdentifier: obs.syncIdentifier,
                snapshotMetadataJSON: obs.metadataJSON
            )
        }
    }
}

// MARK: - Async test helpers (no Thread.sleep busy-wait)

/// Creates an in-memory ModelContainer directly (bypassing HealthLabStore.makeContainer which
/// is inferred @MainActor). The SwiftData initializers themselves are not actor-bound.
nonisolated func makeTestContainer() throws -> ModelContainer {
    let schema = Schema(versionedSchema: HealthLabSchemaV1.self)
    let configuration = ModelConfiguration(
        schema: schema,
        isStoredInMemoryOnly: true,
        cloudKitDatabase: .none
    )
    return try ModelContainer(
        for: schema,
        migrationPlan: HealthLabMigrationPlan.self,
        configurations: [configuration]
    )
}

/// Runs the importer via async/await. No busy-wait.
nonisolated enum SyncTestImport {
    static func run(
        url: URL,
        container: ModelContainer,
        progressHandler: @Sendable @escaping (ImportProgressSnapshot) -> Void = { _ in },
        checkCancellation: (@Sendable () -> Bool)? = nil
    ) async -> ImportBatchResult {
        let importer = AppleHealthXMLImporter(modelContainer: container)
        return await importer.importFile(url: url, progressHandler: progressHandler, checkCancellation: checkCancellation)
    }
}

/// Reads model properties from a @ModelActor context (safe for Swift 6 actor isolation).
nonisolated enum SyncVerify {
    static func observationCount(_ container: ModelContainer) async throws -> Int {
        let actor = VerificationActor(modelContainer: container)
        return try await actor.observationCount()
    }

    static func observations(_ container: ModelContainer) async throws -> [ObservationSnapshot] {
        let actor = VerificationActor(modelContainer: container)
        return try await actor.fetchObservations()
    }
}

// MARK: - Mapping table

@Suite struct AppleHealthTypeMapTests {
    @Test func supportedTypesMapToRegistryIDs() {
        #expect(AppleHealthTypeMap.metricID(for: "HKQuantityTypeIdentifierHeartRate") == "heartRate")
        #expect(AppleHealthTypeMap.metricID(for: "HKQuantityTypeIdentifierRestingHeartRate") == "restingHeartRate")
        #expect(AppleHealthTypeMap.metricID(for: "HKQuantityTypeIdentifierHeartRateVariabilitySDNN") == "heartRateVariabilitySDNN")
        #expect(AppleHealthTypeMap.metricID(for: "HKQuantityTypeIdentifierRespiratoryRate") == "respiratoryRate")
        #expect(AppleHealthTypeMap.metricID(for: "HKQuantityTypeIdentifierOxygenSaturation") == "oxygenSaturation")
        #expect(AppleHealthTypeMap.metricID(for: "HKCategoryTypeIdentifierSleepAnalysis") == "sleepAnalysis")
        #expect(AppleHealthTypeMap.metricID(for: "HKQuantityTypeIdentifierVO2Max") == "vo2Max")
        #expect(AppleHealthTypeMap.metricID(for: "HKQuantityTypeIdentifierAppleSleepingBreathingDisturbances") == "appleSleepingBreathingDisturbances")
        #expect(AppleHealthTypeMap.metricID(for: "HKQuantityTypeIdentifierAppleSleepingWristTemperature") == "appleSleepingWristTemperature")
    }

    @Test func uncuratedTypesGetDerivedIDs() {
        #expect(AppleHealthTypeMap.metricID(for: "HKQuantityTypeIdentifierStepCount") == "stepCount")
        #expect(AppleHealthTypeMap.metricID(for: "HKCategoryTypeIdentifierAppleStandHour") == "appleStandHour")
        #expect(AppleHealthTypeMap.metricID(for: "HKDataTypeSleepDurationGoal") == "sleepDurationGoal")
        #expect(AppleHealthTypeMap.supportedTypes["HKQuantityTypeIdentifierStepCount"] == nil)
    }

    @Test func unknownPrefixesReturnNil() {
        #expect(AppleHealthTypeMap.metricID(for: "SomethingElse") == nil)
        #expect(AppleHealthTypeMap.metricID(for: "HKQuantityTypeIdentifier") == nil)
        #expect(AppleHealthTypeMap.metricID(for: "HKQuantityTypeIdentifierStep Count") == nil)
    }

    @Test func sleepIsCategoryType() {
        #expect(AppleHealthTypeMap.isCategory("HKCategoryTypeIdentifierSleepAnalysis"))
        #expect(!AppleHealthTypeMap.isCategory("HKQuantityTypeIdentifierHeartRate"))
    }

    @Test func allSupportedTypesHaveRegistryEntries() {
        let registryIDs = Set(MetricRegistry.mvp.definitions.map(\.id))
        for (_, metricID) in AppleHealthTypeMap.supportedTypes {
            #expect(registryIDs.contains(metricID), "Missing registry entry for \(metricID)")
        }
    }
}

// MARK: - Date and unit parsing (including percent rule)

@Suite struct DateAndUnitParsingTests {
    @Test func percentRuleMultipliesBy100() {
        let result = RecordedQuantity.canonical(metricID: "oxygenSaturation", originalValue: "0.97", originalUnit: "%")
        #expect(result?.value == 97)
        #expect(result?.unit == "%")
    }

    @Test func percentRuleAppliesRegardlessOfValue() {
        let result = RecordedQuantity.canonical(metricID: "oxygenSaturation", originalValue: "1.5", originalUnit: "%")
        #expect(result?.value == 150)
    }

    @Test func percentRuleAppliesToAllPercentIdentifiers() {
        let result = RecordedQuantity.canonical(metricID: "anyMetric", originalValue: "0.5", originalUnit: "%")
        #expect(result?.value == 50)
    }

    @Test func nonPercentUnitKeptAsIs() {
        let counted = RecordedQuantity.canonical(metricID: "appleSleepingBreathingDisturbances", originalValue: "4", originalUnit: "count")
        #expect(counted?.value == 4)
        #expect(counted?.unit == "count")
    }

    @Test func invalidValueReturnsNil() {
        #expect(RecordedQuantity.canonical(metricID: "heartRate", originalValue: "abc", originalUnit: "count/min") == nil)
    }
}

// MARK: - Record key (both paths)

@MainActor @Suite struct RecordKeyTests {
    @Test func compositeKeyIncludesOriginalValueAndUnit() {
        let moment = Date(timeIntervalSince1970: 1_700_000_000)
        let key1 = ObservationIdentity.recordKey(
            metricID: "heartRate", sourceName: "Watch", sourceVersion: "1",
            deviceName: "Device", sourceRecordIdentifier: "",
            originalValue: "72", originalUnit: "count/min",
            creationDate: moment, start: moment, end: moment
        )
        let key2 = ObservationIdentity.recordKey(
            metricID: "heartRate", sourceName: "Watch", sourceVersion: "1",
            deviceName: "Device", sourceRecordIdentifier: "",
            originalValue: "73", originalUnit: "count/min",
            creationDate: moment, start: moment, end: moment
        )
        #expect(key1 != key2, "Different originalValue must produce different keys")
    }

    @Test func identicalInputsProduceSameKey() {
        let moment = Date(timeIntervalSince1970: 1_700_000_000)
        let a = ObservationIdentity.recordKey(metricID: "hr", sourceName: "W", sourceVersion: "1", deviceName: "D", sourceRecordIdentifier: "", originalValue: "72", originalUnit: "bpm", creationDate: moment, start: moment, end: moment)
        let b = ObservationIdentity.recordKey(metricID: "hr", sourceName: "W", sourceVersion: "1", deviceName: "D", sourceRecordIdentifier: "", originalValue: "72", originalUnit: "bpm", creationDate: moment, start: moment, end: moment)
        #expect(a == b)
    }

    @Test func syncKeyPath() {
        let syncKey = ObservationIdentity.syncRecordKey(metricID: "heartRate", sourceName: "Watch", syncIdentifier: "ABC-123", syncVersion: 2)
        #expect(syncKey.contains("ABC-123"))
        #expect(syncKey.contains("2"))
    }

    @Test func syncKeyDiffersFromCompositeKey() {
        let m = Date(timeIntervalSince1970: 1_700_000_000)
        let composite = ObservationIdentity.recordKey(metricID: "hr", sourceName: "W", sourceVersion: "1", deviceName: "D", sourceRecordIdentifier: "", originalValue: "72", originalUnit: "bpm", creationDate: m, start: m, end: m)
        let sync = ObservationIdentity.syncRecordKey(metricID: "hr", sourceName: "W", syncIdentifier: "X", syncVersion: 1)
        #expect(composite != sync)
    }

    @Test func observationUsesSyncKeyWhenProvided() {
        let m = Date(timeIntervalSince1970: 1_700_000_000)
        let obs = HealthObservation(metricID: "hr", originalValue: "72", originalUnit: "bpm", value: 72, unit: "bpm", start: m, end: m, creationDate: m, sourceName: "W", sourceVersion: "1", sourceRecordIdentifier: "", deviceName: "D", dataStatus: .verified, syncIdentifier: "SYNC-99", syncVersion: 3)
        let expected = ObservationIdentity.syncRecordKey(metricID: "hr", sourceName: "W", syncIdentifier: "SYNC-99", syncVersion: 3)
        #expect(obs.recordKey == expected)
    }
}

// MARK: - Importer integration tests

@Suite(.serialized) struct ImporterIntegrationTests {
    @Test func doctypeWithInternalDTDTolerated() async throws {
        let xml = """
        <?xml version="1.0" encoding="UTF-8"?>
        <!-- SYNTHETIC — not real health data -->
        <!DOCTYPE HealthData [
        <!ATTLIST Record type CDATA #REQUIRED>
        <!ATTLIST Record unit CDATA #IMPLIED>
        <!ATTLIST Record value CDATA #IMPLIED>
        ]>
        <HealthData locale="en_US">
          <ExportDate value="2026-01-20 00:00:00 +0000"/>
          <Record type="HKQuantityTypeIdentifierHeartRate" sourceName="Synthetic" sourceVersion="1" device="Synthetic" unit="count/min" creationDate="2026-01-01 00:00:00 +0000" startDate="2026-01-01 00:00:00 +0000" endDate="2026-01-01 00:00:00 +0000" value="72"/>
        </HealthData>
        """
        let result = try await importXML(xml)
        #expect(result.status == .completed)
        #expect(result.recordsImported == 1)
    }

    @Test func metadataAndSyncIdentifierCaptured() async throws {
        let xml = """
        <?xml version="1.0" encoding="UTF-8"?>
        <!-- SYNTHETIC — not real health data -->
        <HealthData locale="en_US">
          <ExportDate value="2026-01-20 00:00:00 +0000"/>
          <Record type="HKQuantityTypeIdentifierHeartRate" sourceName="Synthetic" sourceVersion="1" device="Synthetic" unit="count/min" creationDate="2026-01-01 00:00:00 +0000" startDate="2026-01-01 00:00:00 +0000" endDate="2026-01-01 00:00:00 +0000" value="72">
            <MetadataEntry key="HKMetadataKeySyncIdentifier" value="sync-uuid-001"/>
            <MetadataEntry key="HKMetadataKeySyncVersion" value="5"/>
            <MetadataEntry key="HKWasUserEntered" value="1"/>
          </Record>
        </HealthData>
        """
        let container = try makeTestContainer()
        let result = try await importXMLWith(xml, container: container)
        #expect(result.status == .completed)
        #expect(result.recordsImported == 1)

        let snapshots = try await SyncVerify.observations(container)
        #expect(snapshots.count == 1)
        let snap = snapshots[0]
        #expect(snap.snapshotSyncIdentifier == "sync-uuid-001")
        #expect(snap.snapshotMetadataJSON?.contains("sync-uuid-001") == true)
        let expected = ObservationIdentity.syncRecordKey(metricID: "heartRate", sourceName: "Synthetic", syncIdentifier: "sync-uuid-001", syncVersion: 5)
        #expect(snap.snapshotRecordKey == expected)
    }

    @Test func inFileDuplicateSkipped() async throws {
        let xml = """
        <?xml version="1.0" encoding="UTF-8"?>
        <!-- SYNTHETIC — not real health data -->
        <HealthData locale="en_US">
          <ExportDate value="2026-01-20 00:00:00 +0000"/>
          <Record type="HKQuantityTypeIdentifierHeartRate" sourceName="Synthetic" sourceVersion="1" device="Synthetic" unit="count/min" creationDate="2026-01-01 00:00:00 +0000" startDate="2026-01-01 00:00:00 +0000" endDate="2026-01-01 00:00:00 +0000" value="72"/>
          <Record type="HKQuantityTypeIdentifierHeartRate" sourceName="Synthetic" sourceVersion="1" device="Synthetic" unit="count/min" creationDate="2026-01-01 00:00:00 +0000" startDate="2026-01-01 00:00:00 +0000" endDate="2026-01-01 00:00:00 +0000" value="72"/>
          <Record type="HKQuantityTypeIdentifierHeartRate" sourceName="Synthetic" sourceVersion="1" device="Synthetic" unit="count/min" creationDate="2026-01-01 01:00:00 +0000" startDate="2026-01-01 01:00:00 +0000" endDate="2026-01-01 01:00:00 +0000" value="80"/>
        </HealthData>
        """
        let container = try makeTestContainer()
        let result = try await importXMLWith(xml, container: container)
        #expect(result.recordsImported == 2)
        #expect(result.duplicateCount == 1)
    }

    @Test func reImportYieldsZeroNew() async throws {
        let xml = """
        <?xml version="1.0" encoding="UTF-8"?>
        <!-- SYNTHETIC — not real health data -->
        <HealthData locale="en_US">
          <ExportDate value="2026-01-20 00:00:00 +0000"/>
          <Record type="HKQuantityTypeIdentifierHeartRate" sourceName="Synthetic" sourceVersion="1" device="Synthetic" unit="count/min" creationDate="2026-01-01 00:00:00 +0000" startDate="2026-01-01 00:00:00 +0000" endDate="2026-01-01 00:00:00 +0000" value="72"/>
          <Record type="HKQuantityTypeIdentifierHeartRate" sourceName="Synthetic" sourceVersion="1" device="Synthetic" unit="count/min" creationDate="2026-01-01 01:00:00 +0000" startDate="2026-01-01 01:00:00 +0000" endDate="2026-01-01 01:00:00 +0000" value="80"/>
          <Record type="HKQuantityTypeIdentifierHeartRate" sourceName="Synthetic" sourceVersion="1" device="Synthetic" unit="count/min" creationDate="2026-01-01 02:00:00 +0000" startDate="2026-01-01 02:00:00 +0000" endDate="2026-01-01 02:00:00 +0000" value="65"/>
        </HealthData>
        """
        let container = try makeTestContainer()
        let url = try writeTempXML(xml)
        defer { try? FileManager.default.removeItem(at: url.deletingLastPathComponent()) }

        let first = await SyncTestImport.run(url: url, container: container)
        #expect(first.recordsImported == 3)
        let second = await SyncTestImport.run(url: url, container: container)
        #expect(second.recordsImported == 0)
        #expect(second.duplicateCount == 3)
        #expect(try await SyncVerify.observationCount(container) == 3)
    }

    @Test func threeOverlappingExportsEqualNewestAlone() async throws {
        let url1 = try writeTempXML(syntheticExport(recordCount: 5))
        let url2 = try writeTempXML(syntheticExport(recordCount: 10))
        let url3 = try writeTempXML(syntheticExport(recordCount: 15))
        defer {
            try? FileManager.default.removeItem(at: url1.deletingLastPathComponent())
            try? FileManager.default.removeItem(at: url2.deletingLastPathComponent())
            try? FileManager.default.removeItem(at: url3.deletingLastPathComponent())
        }

        let cSeq = try makeTestContainer()
        _ = await SyncTestImport.run(url: url1, container: cSeq)
        _ = await SyncTestImport.run(url: url2, container: cSeq)
        _ = await SyncTestImport.run(url: url3, container: cSeq)
        let seqCount = try await SyncVerify.observationCount(cSeq)

        let cSingle = try makeTestContainer()
        _ = await SyncTestImport.run(url: url3, container: cSingle)
        let singleCount = try await SyncVerify.observationCount(cSingle)

        #expect(seqCount == singleCount, "Sequential (\(seqCount)) must equal newest alone (\(singleCount))")
        #expect(singleCount == 15)
    }

    @Test func malformedXMLStatusFailedEarlierBatchesKept() async throws {
        let batchSize = AppleHealthXMLImporter.batchSize
        let recordCount = batchSize + (batchSize / 2) // 1.5× batch size to ensure at least one full batch
        var lines: [String] = [
            #"<?xml version="1.0" encoding="UTF-8"?>"#,
            "<!-- SYNTHETIC — not real health data -->",
            #"<HealthData locale="en_US">"#,
            #"  <ExportDate value="2026-01-20 00:00:00 +0000"/>"#,
        ]
        for i in 0..<recordCount {
            let day = String(format: "%02d", 1 + i / 86400)
            let rem = i % 86400
            let h = String(format: "%02d", rem / 3600)
            let m = String(format: "%02d", (rem % 3600) / 60)
            let s = String(format: "%02d", rem % 60)
            lines.append(#"  <Record type="HKQuantityTypeIdentifierHeartRate" sourceName="Synthetic" sourceVersion="1" device="Synthetic" unit="count/min" creationDate="2026-01-\#(day) \#(h):\#(m):\#(s) +0000" startDate="2026-01-\#(day) \#(h):\#(m):\#(s) +0000" endDate="2026-01-\#(day) \#(h):\#(m):\#(s) +0000" value="\#(60 + i % 40)"/>"#)
        }
        lines.append("  <Record type=\"BROKEN")
        let container = try makeTestContainer()
        let result = try await importXMLWith(lines.joined(separator: "\n"), container: container)
        #expect(result.status == .failed)
        #expect(result.errorDescription != nil)
        let count = try await SyncVerify.observationCount(container)
        #expect(count >= batchSize, "At least one full batch should be saved; got \(count)")
    }

    @Test func cancellationKeepsSavedBatches() async throws {
        let batchSize = AppleHealthXMLImporter.batchSize
        let totalRecords = batchSize * 5
        let url = try writeTempXML(syntheticExport(recordCount: totalRecords))
        defer { try? FileManager.default.removeItem(at: url.deletingLastPathComponent()) }

        let container = try makeTestContainer()
        let cancelLock = OSAllocatedUnfairLock(initialState: false)
        let result = await SyncTestImport.run(
            url: url,
            container: container,
            progressHandler: { snapshot in
                if snapshot.recordsImported >= batchSize * 2 { cancelLock.withLock { $0 = true } }
            },
            checkCancellation: { cancelLock.withLock { $0 } }
        )
        #expect(result.status == .cancelled)
        let count = try await SyncVerify.observationCount(container)
        #expect(count > 0, "At least one batch saved before cancel")
        #expect(count < totalRecords, "Not all records saved")
    }

    @Test func allHealthKitTypesStoredOthersCounted() async throws {
        let xml = """
        <?xml version="1.0" encoding="UTF-8"?>
        <!-- SYNTHETIC — not real health data -->
        <HealthData locale="en_US">
          <ExportDate value="2026-01-20 00:00:00 +0000"/>
          <Record type="HKQuantityTypeIdentifierStepCount" sourceName="Synthetic" sourceVersion="1" device="Synthetic" unit="count" creationDate="2026-01-01 00:00:00 +0000" startDate="2026-01-01 00:00:00 +0000" endDate="2026-01-01 00:00:00 +0000" value="1000"/>
          <Record type="HKQuantityTypeIdentifierActiveEnergyBurned" sourceName="Synthetic" sourceVersion="1" device="Synthetic" unit="kcal" creationDate="2026-01-01 00:00:00 +0000" startDate="2026-01-01 00:00:00 +0000" endDate="2026-01-01 00:00:00 +0000" value="250"/>
          <Record type="HKQuantityTypeIdentifierHeartRate" sourceName="Synthetic" sourceVersion="1" device="Synthetic" unit="count/min" creationDate="2026-01-01 00:00:00 +0000" startDate="2026-01-01 00:00:00 +0000" endDate="2026-01-01 00:00:00 +0000" value="72"/>
          <Record type="HKCategoryTypeIdentifierAppleStandHour" sourceName="Synthetic" sourceVersion="1" device="Synthetic" creationDate="2026-01-01 01:00:00 +0000" startDate="2026-01-01 01:00:00 +0000" endDate="2026-01-01 02:00:00 +0000" value="HKCategoryValueAppleStandHourStood"/>
          <Record type="FAKEVendorType" sourceName="Synthetic" sourceVersion="1" device="Synthetic" unit="count" creationDate="2026-01-01 00:00:00 +0000" startDate="2026-01-01 00:00:00 +0000" endDate="2026-01-01 00:00:00 +0000" value="1"/>
        </HealthData>
        """
        let container = try makeTestContainer()
        let result = try await importXMLWith(xml, container: container)
        #expect(result.unsupportedCount == 1)
        #expect(result.recordsImported == 4)
        let stored = try await SyncVerify.observations(container)
        #expect(Set(stored.map(\.snapshotMetricID)) == ["stepCount", "activeEnergyBurned", "heartRate", "appleStandHour"])
    }

    @Test func invalidValueCountedNotStored() async throws {
        let xml = """
        <?xml version="1.0" encoding="UTF-8"?>
        <!-- SYNTHETIC — not real health data -->
        <HealthData locale="en_US">
          <ExportDate value="2026-01-20 00:00:00 +0000"/>
          <Record type="HKQuantityTypeIdentifierHeartRate" sourceName="Synthetic" sourceVersion="1" device="Synthetic" unit="count/min" creationDate="INVALID" startDate="INVALID" endDate="INVALID" value="72"/>
          <Record type="HKQuantityTypeIdentifierHeartRate" sourceName="Synthetic" sourceVersion="1" device="Synthetic" unit="count/min" creationDate="2026-01-01 00:00:00 +0000" startDate="2026-01-01 00:00:00 +0000" endDate="2026-01-01 00:00:00 +0000" value="abc"/>
          <Record type="HKQuantityTypeIdentifierHeartRate" sourceName="Synthetic" sourceVersion="1" device="Synthetic" unit="count/min" creationDate="2026-01-01 01:00:00 +0000" startDate="2026-01-01 01:00:00 +0000" endDate="2026-01-01 01:00:00 +0000" value="72"/>
        </HealthData>
        """
        let container = try makeTestContainer()
        let result = try await importXMLWith(xml, container: container)
        #expect(result.invalidCount >= 2)
        #expect(result.recordsImported == 1)
    }

    @Test func categoryRecordStoresCategoryValue() async throws {
        let xml = """
        <?xml version="1.0" encoding="UTF-8"?>
        <!-- SYNTHETIC — not real health data -->
        <HealthData locale="en_US">
          <ExportDate value="2026-01-20 00:00:00 +0000"/>
          <Record type="HKCategoryTypeIdentifierSleepAnalysis" sourceName="Synthetic" sourceVersion="1" device="Synthetic" creationDate="2026-01-10 23:00:00 +0000" startDate="2026-01-10 23:00:00 +0000" endDate="2026-01-11 06:30:00 +0000" value="HKCategoryValueSleepAnalysisAsleepCore"/>
        </HealthData>
        """
        let container = try makeTestContainer()
        let result = try await importXMLWith(xml, container: container)
        #expect(result.recordsImported == 1)
        let snapshots = try await SyncVerify.observations(container)
        let snap = snapshots[0]
        #expect(snap.snapshotCategoryValue == "HKCategoryValueSleepAnalysisAsleepCore")
        #expect(snap.snapshotMetricID == "sleepAnalysis")
        #expect(snap.snapshotUnit == "h")
        #expect(snap.snapshotValue > 7 && snap.snapshotValue < 8)
    }

    // MARK: - Regression: delegate init off main actor (crash from Phase 2)

    @Test func importFromDetachedTaskDoesNotCrash() async throws {
        let container = try makeTestContainer()
        let xml = """
        <?xml version="1.0" encoding="UTF-8"?>
        <!-- SYNTHETIC — not real health data -->
        <HealthData locale="en_US">
          <ExportDate value="2026-01-20 00:00:00 +0000"/>
          <Record type="HKQuantityTypeIdentifierHeartRate" sourceName="Synthetic" sourceVersion="1" device="Synthetic" unit="count/min" creationDate="2026-01-01 00:00:00 +0000" startDate="2026-01-01 00:00:00 +0000" endDate="2026-01-01 00:00:00 +0000" value="72"/>
        </HealthData>
        """
        let url = try writeTempXML(xml)
        defer { try? FileManager.default.removeItem(at: url.deletingLastPathComponent()) }

        // Run import from a detached task (off main actor) to verify no isolation trap
        let result = await Task.detached(priority: .userInitiated) {
            let importer = AppleHealthXMLImporter(modelContainer: container)
            return await importer.importFile(url: url, progressHandler: { _ in })
        }.value

        #expect(result.status == .completed)
        #expect(result.recordsImported == 1)
    }

    // MARK: - Helpers

    private func importXML(_ xml: String) async throws -> ImportBatchResult {
        let container = try makeTestContainer()
        return try await importXMLWith(xml, container: container)
    }

    private func importXMLWith(_ xml: String, container: ModelContainer) async throws -> ImportBatchResult {
        let url = try writeTempXML(xml)
        defer { try? FileManager.default.removeItem(at: url.deletingLastPathComponent()) }
        return await SyncTestImport.run(url: url, container: container)
    }

    private func writeTempXML(_ xml: String) throws -> URL {
        let dir = FileManager.default.temporaryDirectory.appendingPathComponent("healthlab-test-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        let url = dir.appendingPathComponent("synthetic_export.xml")
        try xml.write(to: url, atomically: true, encoding: .utf8)
        return url
    }

    private func syntheticExport(recordCount: Int) -> String {
        var lines = [#"<?xml version="1.0" encoding="UTF-8"?>"#, "<!-- SYNTHETIC — not real health data -->", #"<HealthData locale="en_US">"#, #"  <ExportDate value="2026-01-20 00:00:00 +0000"/>"#]
        for i in 0..<recordCount {
            let d = String(format: "%02d", 1 + i / 86400)
            let s = i % 86400
            let h = String(format: "%02d", s / 3600)
            let m = String(format: "%02d", (s % 3600) / 60)
            let ss = String(format: "%02d", s % 60)
            lines.append(#"  <Record type="HKQuantityTypeIdentifierHeartRate" sourceName="Synthetic" sourceVersion="1" device="Synthetic" unit="count/min" creationDate="2026-01-\#(d) \#(h):\#(m):\#(ss) +0000" startDate="2026-01-\#(d) \#(h):\#(m):\#(ss) +0000" endDate="2026-01-\#(d) \#(h):\#(m):\#(ss) +0000" value="\#(60 + i % 40)"/>"#)
        }
        lines.append("</HealthData>")
        return lines.joined(separator: "\n")
    }
}
