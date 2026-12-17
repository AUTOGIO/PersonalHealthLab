// Layer: Models — SwiftData schema version 1 and its migration plan.

import Foundation
import SwiftData

nonisolated enum HealthLabSchemaV1: VersionedSchema {
    nonisolated static var versionIdentifier: Schema.Version { Schema.Version(1, 0, 0) }

    nonisolated static var models: [any PersistentModel.Type] {
        [
            Source.self,
            ImportBatch.self,
            HealthObservation.self,
            MetricDefinitionRecord.self,
            SleepSession.self,
            TherapySession.self,
            Workout.self,
            LabResult.self,
            AnalysisRun.self,
            UserAnnotation.self,
        ]
    }
}

/// SchemaV1 is the only version, so `stages` is empty.
/// A `MigrationStage` maps one version onto a later version. The first stage is added with SchemaV2.
nonisolated enum HealthLabMigrationPlan: SchemaMigrationPlan {
    nonisolated static var schemas: [any VersionedSchema.Type] { [HealthLabSchemaV1.self] }

    nonisolated static var stages: [MigrationStage] { [] }
}

@Model
final class Source {
    var name: String
    var kind: String
    var createdAt: Date

    @Relationship(deleteRule: .cascade, inverse: \ImportBatch.source)
    var importBatches: [ImportBatch]

    @Relationship(deleteRule: .nullify, inverse: \HealthObservation.source)
    var observations: [HealthObservation]

    init(name: String, kind: String, createdAt: Date) {
        self.name = name
        self.kind = kind
        self.createdAt = createdAt
        self.importBatches = []
        self.observations = []
    }
}

@Model
final class ImportBatch {
    var startedAt: Date
    var finishedAt: Date?
    var note: String
    /// Records skipped because their `recordKey` was already stored. The importer sets this. It is not a side effect of saving.
    var duplicateCount: Int
    var source: Source?

    // Phase 2 importer fields
    var fileName: String?
    var fileSizeBytes: Int64
    var exportDate: Date?
    var recordsRead: Int
    var recordsImported: Int
    var unsupportedCount: Int
    var invalidCount: Int
    var durationSeconds: Double?
    var peakResidentMemoryBytes: Int64
    var statusRaw: String
    var errorDescription: String?
    /// Per-type counts encoded as JSON: `{ "heartRate": { "read": N, "imported": N, "duplicate": N, "invalid": N }, … }`.
    var perTypeJSON: String?

    @Relationship(deleteRule: .nullify, inverse: \HealthObservation.importBatch)
    var observations: [HealthObservation]

    var status: ImportStatus {
        get { ImportStatus(rawValue: statusRaw) ?? .running }
        set { statusRaw = newValue.rawValue }
    }

    init(
        startedAt: Date,
        finishedAt: Date? = nil,
        note: String,
        duplicateCount: Int = 0,
        fileName: String? = nil,
        fileSizeBytes: Int64 = 0,
        exportDate: Date? = nil,
        recordsRead: Int = 0,
        recordsImported: Int = 0,
        unsupportedCount: Int = 0,
        invalidCount: Int = 0,
        durationSeconds: Double? = nil,
        peakResidentMemoryBytes: Int64 = 0,
        status: ImportStatus = .running,
        errorDescription: String? = nil,
        perTypeJSON: String? = nil,
        source: Source? = nil
    ) {
        self.startedAt = startedAt
        self.finishedAt = finishedAt
        self.note = note
        self.duplicateCount = duplicateCount
        self.fileName = fileName
        self.fileSizeBytes = fileSizeBytes
        self.exportDate = exportDate
        self.recordsRead = recordsRead
        self.recordsImported = recordsImported
        self.unsupportedCount = unsupportedCount
        self.invalidCount = invalidCount
        self.durationSeconds = durationSeconds
        self.peakResidentMemoryBytes = peakResidentMemoryBytes
        self.statusRaw = status.rawValue
        self.errorDescription = errorDescription
        self.perTypeJSON = perTypeJSON
        self.source = source
        self.observations = []
    }
}

/// Plan entity Observation. The Swift name avoids shadowing the Observation framework, which `@Observable` needs.
@Model
final class HealthObservation {
    #Unique<HealthObservation>([\.recordKey])
    #Index<HealthObservation>([\.metricID, \.start], [\.metricID, \.end])

    var metricID: String
    /// Canonical number used by charts and later math.
    var value: Double
    /// Canonical unit. May differ from `originalUnit` after normalization.
    var unit: String
    /// Value text as recorded, before normalization.
    var originalValue: String
    /// Unit text as recorded, before normalization.
    var originalUnit: String
    var start: Date
    var end: Date
    var creationDate: Date
    var sourceName: String
    var sourceVersion: String
    var sourceRecordIdentifier: String
    var deviceName: String
    /// Identity of the record, including `originalValue` and `originalUnit` exactly as recorded. The canonical number is not part of it.
    var recordKey: String
    var dataStatusRaw: String
    /// Category value string for category-type records (e.g. `HKCategoryValueSleepAnalysisAsleepCore`). Nil for quantity records.
    var categoryValue: String?
    /// JSON of MetadataEntry key/value pairs as recorded. At most 4 KB; truncated entries include a `_truncated` key.
    var metadataJSON: String?
    /// From `HKMetadataKeySyncIdentifier` when present on the record.
    var syncIdentifier: String?
    var source: Source?
    var importBatch: ImportBatch?

    var dataStatus: DataStatus {
        get { DataStatus(rawValue: dataStatusRaw) ?? .invalidValue }
        set { dataStatusRaw = newValue.rawValue }
    }

    init(
        metricID: String,
        originalValue: String,
        originalUnit: String,
        value: Double,
        unit: String,
        start: Date,
        end: Date,
        creationDate: Date,
        sourceName: String,
        sourceVersion: String,
        sourceRecordIdentifier: String,
        deviceName: String,
        dataStatus: DataStatus,
        categoryValue: String? = nil,
        metadataJSON: String? = nil,
        syncIdentifier: String? = nil,
        syncVersion: Int? = nil,
        source: Source? = nil,
        importBatch: ImportBatch? = nil
    ) {
        self.metricID = metricID
        self.originalValue = originalValue
        self.originalUnit = originalUnit
        self.value = value
        self.unit = unit
        self.start = start
        self.end = end
        self.creationDate = creationDate
        self.sourceName = sourceName
        self.sourceVersion = sourceVersion
        self.sourceRecordIdentifier = sourceRecordIdentifier
        self.deviceName = deviceName
        self.categoryValue = categoryValue
        self.metadataJSON = metadataJSON
        self.syncIdentifier = syncIdentifier
        if let syncID = syncIdentifier, let syncVer = syncVersion {
            self.recordKey = ObservationIdentity.syncRecordKey(
                metricID: metricID,
                sourceName: sourceName,
                syncIdentifier: syncID,
                syncVersion: syncVer
            )
        } else {
            self.recordKey = ObservationIdentity.recordKey(
                metricID: metricID,
                sourceName: sourceName,
                sourceVersion: sourceVersion,
                deviceName: deviceName,
                sourceRecordIdentifier: sourceRecordIdentifier,
                originalValue: originalValue,
                originalUnit: originalUnit,
                creationDate: creationDate,
                start: start,
                end: end
            )
        }
        self.dataStatusRaw = dataStatus.rawValue
        self.source = source
        self.importBatch = importBatch
    }

    /// Bulk-import init: accepts a pre-computed `recordKey` to avoid redundant hashing.
    /// Relationships (`source`, `importBatch`) are set after insertion for performance.
    init(
        precomputedRecordKey: String,
        metricID: String,
        originalValue: String,
        originalUnit: String,
        value: Double,
        unit: String,
        start: Date,
        end: Date,
        creationDate: Date,
        sourceName: String,
        sourceVersion: String,
        deviceName: String,
        dataStatus: DataStatus,
        categoryValue: String? = nil,
        metadataJSON: String? = nil,
        syncIdentifier: String? = nil
    ) {
        self.metricID = metricID
        self.originalValue = originalValue
        self.originalUnit = originalUnit
        self.value = value
        self.unit = unit
        self.start = start
        self.end = end
        self.creationDate = creationDate
        self.sourceName = sourceName
        self.sourceVersion = sourceVersion
        self.sourceRecordIdentifier = ""
        self.deviceName = deviceName
        self.categoryValue = categoryValue
        self.metadataJSON = metadataJSON
        self.syncIdentifier = syncIdentifier
        self.recordKey = precomputedRecordKey
        self.dataStatusRaw = dataStatus.rawValue
    }
}

/// Persisted snapshot slot. The live catalog is `MetricRegistry`, not this record.
@Model
final class MetricDefinitionRecord {
    var metricID: String
    var displayName: String
    var category: String
    var canonicalUnit: String
    var definitionText: String
    var validationStatus: String

    init(
        metricID: String,
        displayName: String,
        category: String,
        canonicalUnit: String,
        definitionText: String,
        validationStatus: String
    ) {
        self.metricID = metricID
        self.displayName = displayName
        self.category = category
        self.canonicalUnit = canonicalUnit
        self.definitionText = definitionText
        self.validationStatus = validationStatus
    }
}

@Model
final class SleepSession {
    var nightDate: Date
    var durationMinutes: Double?
    var dataStatusRaw: String
    var source: Source?

    var dataStatus: DataStatus {
        get { DataStatus(rawValue: dataStatusRaw) ?? .invalidValue }
        set { dataStatusRaw = newValue.rawValue }
    }

    init(nightDate: Date, durationMinutes: Double? = nil, dataStatus: DataStatus, source: Source? = nil) {
        self.nightDate = nightDate
        self.durationMinutes = durationMinutes
        self.dataStatusRaw = dataStatus.rawValue
        self.source = source
    }
}

@Model
final class TherapySession {
    var nightDate: Date
    var usageMinutes: Double?
    var maskSealScore: Double?
    var eventsPerHour: Double?
    var maskOnOffCount: Int?
    var pressureCmH2O: Double?
    var myAirScore: Double?
    var entryMethodRaw: String
    var verifiedByUser: Bool
    var dataStatusRaw: String
    var source: Source?
    /// File name of a screenshot kept in the app container. Nil means no screenshot is attached.
    var evidenceFileName: String?
    /// SHA-256 of the screenshot file. Nil means no screenshot is attached.
    var evidenceSHA256: String?

    var entryMethod: EntryMethod {
        get { EntryMethod(rawValue: entryMethodRaw) ?? .manual }
        set { entryMethodRaw = newValue.rawValue }
    }

    var dataStatus: DataStatus {
        get { DataStatus(rawValue: dataStatusRaw) ?? .invalidValue }
        set { dataStatusRaw = newValue.rawValue }
    }

    init(
        nightDate: Date,
        usageMinutes: Double? = nil,
        maskSealScore: Double? = nil,
        eventsPerHour: Double? = nil,
        maskOnOffCount: Int? = nil,
        pressureCmH2O: Double? = nil,
        myAirScore: Double? = nil,
        entryMethod: EntryMethod,
        verifiedByUser: Bool,
        dataStatus: DataStatus,
        source: Source? = nil,
        evidenceFileName: String? = nil,
        evidenceSHA256: String? = nil
    ) {
        self.nightDate = nightDate
        self.usageMinutes = usageMinutes
        self.maskSealScore = maskSealScore
        self.eventsPerHour = eventsPerHour
        self.maskOnOffCount = maskOnOffCount
        self.pressureCmH2O = pressureCmH2O
        self.myAirScore = myAirScore
        self.entryMethodRaw = entryMethod.rawValue
        self.verifiedByUser = verifiedByUser
        self.dataStatusRaw = dataStatus.rawValue
        self.source = source
        self.evidenceFileName = evidenceFileName
        self.evidenceSHA256 = evidenceSHA256
    }
}

@Model
final class Workout {
    var activityType: String
    var start: Date
    var end: Date
    var durationMinutes: Double?
    var source: Source?

    init(activityType: String, start: Date, end: Date, durationMinutes: Double? = nil, source: Source? = nil) {
        self.activityType = activityType
        self.start = start
        self.end = end
        self.durationMinutes = durationMinutes
        self.source = source
    }
}

@Model
final class LabResult {
    var analyte: String
    var value: Double?
    var unit: String
    var collectedAt: Date
    var dataStatusRaw: String

    var dataStatus: DataStatus {
        get { DataStatus(rawValue: dataStatusRaw) ?? .invalidValue }
        set { dataStatusRaw = newValue.rawValue }
    }

    init(analyte: String, value: Double? = nil, unit: String, collectedAt: Date, dataStatus: DataStatus) {
        self.analyte = analyte
        self.value = value
        self.unit = unit
        self.collectedAt = collectedAt
        self.dataStatusRaw = dataStatus.rawValue
    }
}

@Model
final class AnalysisRun {
    var algorithmID: String
    var algorithmVersion: String
    var startedAt: Date
    var finishedAt: Date?
    var sampleCount: Int

    init(algorithmID: String, algorithmVersion: String, startedAt: Date, finishedAt: Date? = nil, sampleCount: Int) {
        self.algorithmID = algorithmID
        self.algorithmVersion = algorithmVersion
        self.startedAt = startedAt
        self.finishedAt = finishedAt
        self.sampleCount = sampleCount
    }
}

@Model
final class UserAnnotation {
    var createdAt: Date
    var body: String
    var metricID: String?
    var nightDate: Date?

    init(createdAt: Date, body: String, metricID: String? = nil, nightDate: Date? = nil) {
        self.createdAt = createdAt
        self.body = body
        self.metricID = metricID
        self.nightDate = nightDate
    }
}
