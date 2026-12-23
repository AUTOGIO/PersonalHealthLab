// Layer: Importers — streaming Apple Health XML parser and importer.
// Runs entirely off the main thread via a @ModelActor. Never calls fatalError.
//
// SwiftData note: `@Model` types infer `@MainActor` in Swift 6 strict concurrency.
// A `@ModelActor` is the sanctioned way to create and mutate model objects from a
// background context. All deduplication is done against an in-memory set pre-loaded
// at import start (no `#Predicate` on a background thread).

import Foundation
import os
import SwiftData

// MARK: - Importer

/// Streams an Apple Health XML export, deduplicates against the store, and inserts in bounded batches.
/// The class is `Sendable` because its only stored property (`modelContainer`) is `Sendable`.
nonisolated final class AppleHealthXMLImporter: Sendable {
    nonisolated static let batchSize = 10_000
    nonisolated static let progressInterval: TimeInterval = 0.25
    private static let logger = Logger(subsystem: "local.healthlab.PersonalHealthLab", category: "importer")

    let modelContainer: ModelContainer

    init(modelContainer: ModelContainer) {
        self.modelContainer = modelContainer
    }

    /// Import the file at `url`.
    /// - Parameters:
    ///   - url: Security-scoped file URL from `.fileImporter`.
    ///   - progressHandler: Called periodically from the import actor's thread.
    ///   - checkCancellation: Optional external cancellation check (for tests). Returns `true` to request cancellation.
    func importFile(
        url: URL,
        progressHandler: @Sendable @escaping (ImportProgressSnapshot) -> Void,
        checkCancellation: (@Sendable () -> Bool)? = nil
    ) async -> ImportBatchResult {
        let container = self.modelContainer
        let delegate = HealthExportParserDelegate()
        let worker = ImportWorkerActor(modelContainer: container)
        return await worker.performImport(
            url: url,
            delegate: delegate,
            isCancelled: checkCancellation ?? { false },
            progressHandler: progressHandler
        )
    }
}

// MARK: - Fast date parser

/// Parses the fixed Apple Health date format `yyyy-MM-dd HH:mm:ss ±HHMM` without DateFormatter
/// or Calendar overhead. Computes `TimeInterval` directly from components using a Gregorian
/// day-count algorithm. Single-threaded use only (actor + synchronous parse loop).
nonisolated private enum FastDateParser {
    // Cumulative days before each month in a non-leap year (index 0 unused).
    private nonisolated static let cumDays: [Int] = [0, 0, 31, 59, 90, 120, 151, 181, 212, 243, 273, 304, 334]

    /// Parse `2026-01-01 00:00:00 +0000` → Date. Returns nil on malformed input.
    nonisolated static func parse(_ s: String) -> Date? {
        let u = s.utf8
        guard u.count >= 25 else { return nil }

        var it = u.makeIterator()

        @inline(__always) func digit() -> Int? {
            guard let b = it.next(), b >= 0x30, b <= 0x39 else { return nil }
            return Int(b &- 0x30)
        }
        @inline(__always) func twoDigits() -> Int? {
            guard let d1 = digit(), let d0 = digit() else { return nil }
            return d1 &* 10 &+ d0
        }
        @inline(__always) func fourDigits() -> Int? {
            guard let d3 = digit(), let d2 = digit(), let d1 = digit(), let d0 = digit() else { return nil }
            return d3 &* 1000 &+ d2 &* 100 &+ d1 &* 10 &+ d0
        }
        @inline(__always) func skip() { _ = it.next() }

        guard let year = fourDigits() else { return nil }; skip()
        guard let month = twoDigits(), month >= 1, month <= 12 else { return nil }; skip()
        guard let day = twoDigits(), day >= 1, day <= 31 else { return nil }; skip()
        guard let hour = twoDigits() else { return nil }; skip()
        guard let min = twoDigits() else { return nil }; skip()
        guard let sec = twoDigits() else { return nil }; skip()

        guard let signByte = it.next() else { return nil }
        let tzSign: Int = signByte == 0x2D ? -1 : 1
        guard let tzH = twoDigits(), let tzM = twoDigits() else { return nil }
        let tzOffset = tzSign * (tzH * 3600 + tzM * 60)

        // Days from 2001-01-01 (Apple reference date) to the target date, Gregorian.
        let y = year - 2001
        // Leap years between 2001 and year (exclusive of year).
        let leaps = leapDayCount(from: 2001, to: year)
        var totalDays = y * 365 + leaps + cumDays[month] + (day - 1)
        // Add Feb 29 if the target year is leap and month > 2.
        if month > 2 && isLeap(year) { totalDays += 1 }

        let ti = TimeInterval(totalDays) * 86400.0
            + TimeInterval(hour) * 3600.0
            + TimeInterval(min) * 60.0
            + TimeInterval(sec)
            - TimeInterval(tzOffset)

        return Date(timeIntervalSinceReferenceDate: ti)
    }

    @inline(__always)
    private nonisolated static func isLeap(_ y: Int) -> Bool {
        (y & 3) == 0 && (y % 100 != 0 || y % 400 == 0)
    }

    /// Count of Feb 29s in [from, to) where from < to.
    private nonisolated static func leapDayCount(from: Int, to: Int) -> Int {
        @inline(__always) func leapsBefore(_ y: Int) -> Int {
            let p = y - 1
            return p / 4 - p / 100 + p / 400
        }
        return leapsBefore(to) - leapsBefore(from)
    }
}

// MARK: - Import state box

/// Holds all mutable import state in a single reference type. Marked `@unchecked Sendable`
/// because a single thread (the ImportWorkerActor's serial executor) owns the instance
/// for the entire import. Closures assigned to the XMLParser delegate's `nonisolated(unsafe)`
/// properties capture this box, avoiding Swift 6 region-isolation errors while remaining
/// safe in practice (single-threaded access guaranteed by the actor + synchronous parse loop).
private final class ImportStateBox: @unchecked Sendable {
    // nonisolated(unsafe) on all stored properties: the class holds references to
    // @Model objects (ImportBatch, Source) which infer @MainActor. All access is on
    // a single thread (the ImportWorkerActor's serial executor). @unchecked Sendable
    // + nonisolated(unsafe) opt out of both Sendable and actor-isolation checks.

    // ---- SwiftData context (rotated between batches to bound memory) ----
    nonisolated(unsafe) var container: ModelContainer!
    nonisolated(unsafe) var context: ModelContext!
    nonisolated(unsafe) var batchID: PersistentIdentifier!
    nonisolated(unsafe) var sourceID: PersistentIdentifier!
    // Lazy-fetched from current context. Nilled on context rotation.
    nonisolated(unsafe) var _batch: ImportBatch?
    nonisolated(unsafe) var _source: Source?
    /// Comparison keys of the records stored before this import.
    nonisolated(unsafe) var existingKeys = Set<String>()
    /// The part of `existingKeys` that the file has not shown yet.
    nonisolated(unsafe) var unseenKeys = Set<String>()
    nonisolated(unsafe) var workoutKeys = Set<String>()
    /// False when the stored records could not be read, so there is nothing to compare with.
    nonisolated(unsafe) var canCompare = false

    nonisolated var batch: ImportBatch {
        if let b = _batch { return b }
        let b = context.model(for: batchID) as! ImportBatch
        _batch = b
        return b
    }

    nonisolated var source: Source {
        if let s = _source { return s }
        let s = context.model(for: sourceID) as! Source
        _source = s
        return s
    }

    // ---- Counters ----
    nonisolated(unsafe) var recordsRead = 0
    nonisolated(unsafe) var recordsImported = 0
    nonisolated(unsafe) var duplicateCount = 0
    nonisolated(unsafe) var unsupportedCount = 0
    nonisolated(unsafe) var invalidCount = 0
    nonisolated(unsafe) var workoutsImported = 0
    nonisolated(unsafe) var perType: [String: PerTypeCounts] = [:]
    nonisolated(unsafe) var exportDate: Date?

    // ---- Timing ----
    nonisolated(unsafe) var startTime: CFAbsoluteTime
    nonisolated(unsafe) var lastProgressTime: CFAbsoluteTime
    nonisolated(unsafe) var peakMemory: Int64 = 0

    // ---- Dedup ----
    nonisolated(unsafe) var seenInFile = Set<String>()

    // ---- Buffers ----
    nonisolated(unsafe) var recordBuffer: [ParsedRecord] = []
    nonisolated(unsafe) var workoutBuffer: [ParsedWorkout] = []
    nonisolated(unsafe) var cancelled = false

    nonisolated init() {
        let now = CFAbsoluteTimeGetCurrent()
        self.startTime = now
        self.lastProgressTime = now
        recordBuffer.reserveCapacity(AppleHealthXMLImporter.batchSize + 100)
    }

    // ---- Batch processing ----
    nonisolated func processBatch(isFinal: Bool) {
        guard !recordBuffer.isEmpty || (isFinal && !workoutBuffer.isEmpty) else { return }
        autoreleasepool {
            for parsed in recordBuffer {
                guard let (recordKey, obs) = ImportWorkerActor.resolveAndMakeObservation(from: parsed) else {
                    invalidCount += 1
                    perType[parsed.metricID, default: PerTypeCounts()].invalid += 1
                    continue
                }

                let key = ObservationIdentity.comparisonKey(recordKey)
                unseenKeys.remove(key)
                if seenInFile.contains(key) || existingKeys.contains(key) {
                    duplicateCount += 1
                    perType[parsed.metricID, default: PerTypeCounts()].duplicate += 1
                } else {
                    seenInFile.insert(key)
                    context.insert(obs)
                    recordsImported += 1
                    perType[parsed.metricID, default: PerTypeCounts()].imported += 1
                }
            }

            if isFinal {
                for pw in workoutBuffer {
                    if let w = ImportWorkerActor.makeWorkout(from: pw),
                       workoutKeys.insert(ObservationIdentity.workoutKey(activityType: w.activityType, start: w.start, end: w.end)).inserted {
                        context.insert(w)
                        w.source = source
                        workoutsImported += 1
                    }
                }
                workoutBuffer.removeAll()
            }

            do {
                try context.save()
            } catch {
                ImportWorkerActor.importLogger.error("Batch save failed: \(error.localizedDescription, privacy: .public)")
            }
        }

        recordBuffer.removeAll(keepingCapacity: true)

        let mem = ImportWorkerActor.currentResidentMemoryBytes()
        if mem > peakMemory { peakMemory = mem }

        // Rotate context: release tracked objects to bound memory at ~batchSize objects.
        if !isFinal {
            let fresh = ModelContext(container)
            fresh.autosaveEnabled = false
            context = fresh
            _batch = nil
            _source = nil
        }
    }
}

// MARK: - Import worker (@ModelActor — can safely create @Model instances)

/// Performs the actual import work on a background actor with its own `ModelContext`.
/// `XMLParser.parse()` runs synchronously on the actor's serial executor, so delegate
/// callbacks fire on the same thread — no cross-thread data races.
@ModelActor
actor ImportWorkerActor {
    static let importLogger = Logger(subsystem: "local.healthlab.PersonalHealthLab", category: "importer")
    private static let metadataMaxBytes = 4_096

    func performImport(
        url: URL,
        delegate: HealthExportParserDelegate,
        isCancelled: @Sendable @escaping () -> Bool,
        progressHandler: @Sendable @escaping (ImportProgressSnapshot) -> Void
    ) -> ImportBatchResult {
        let batchSize = AppleHealthXMLImporter.batchSize
        let progressInterval = AppleHealthXMLImporter.progressInterval

        // ---- Disable autosave: saves happen only at explicit batch boundaries ----
        modelContext.autosaveEnabled = false

        // ---- State box (single owner: this actor thread) ----
        let state = ImportStateBox()
        state.container = modelContainer
        state.context = modelContext

        // ---- Pre-load existing record keys ----
        do {
            var descriptor = FetchDescriptor<HealthObservation>()
            descriptor.propertiesToFetch = [\.recordKey]
            let observations = try modelContext.fetch(descriptor)
            state.existingKeys = Set(observations.map { ObservationIdentity.comparisonKey($0.recordKey) })
            state.unseenKeys = state.existingKeys
            state.canCompare = true
            state.workoutKeys = Set(try modelContext.fetch(FetchDescriptor<Workout>()).map {
                ObservationIdentity.workoutKey(activityType: $0.activityType, start: $0.start, end: $0.end)
            })
        } catch {
            Self.importLogger.error("Key preload failed: \(error.localizedDescription, privacy: .public)")
        }

        // ---- File access ----
        let didAccess = url.startAccessingSecurityScopedResource()
        defer { if didAccess { url.stopAccessingSecurityScopedResource() } }

        let fileSize = (try? FileManager.default.attributesOfItem(atPath: url.path)[.size] as? Int64) ?? 0

        // ---- Source & batch ----
        let source = Source(name: "Apple Health", kind: "export", createdAt: Date())
        modelContext.insert(source)

        let batch = ImportBatch(
            startedAt: Date(),
            note: "Apple Health XML import",
            fileName: url.lastPathComponent,
            fileSizeBytes: fileSize,
            status: .running,
            source: source
        )
        modelContext.insert(batch)
        try? modelContext.save()

        // Store persistent IDs for context rotation.
        state.sourceID = source.persistentModelID
        state.batchID = batch.persistentModelID
        state._source = source
        state._batch = batch

        // ---- Wire delegate to state box ----
        delegate.onRecord = { parsed in
            state.recordsRead += 1
            state.perType[parsed.metricID, default: PerTypeCounts()].read += 1
            state.recordBuffer.append(parsed)

            if state.recordBuffer.count >= batchSize {
                state.processBatch(isFinal: false)
                if isCancelled() { state.cancelled = true }
            }
        }
        delegate.onUnsupported = { _ in
            state.unsupportedCount += 1
        }
        delegate.onInvalidRecord = {
            state.invalidCount += 1
        }
        delegate.onWorkout = { pw in
            state.workoutBuffer.append(pw)
        }
        delegate.onExportDate = { dateString in
            state.exportDate = FastDateParser.parse(dateString)
        }
        delegate.isCancelledCheck = {
            state.cancelled || isCancelled()
        }
        delegate.onProgress = {
            let now = CFAbsoluteTimeGetCurrent()
            if now - state.lastProgressTime >= progressInterval {
                state.lastProgressTime = now
                progressHandler(ImportProgressSnapshot(
                    recordsRead: state.recordsRead,
                    recordsImported: state.recordsImported,
                    duplicateCount: state.duplicateCount,
                    unsupportedCount: state.unsupportedCount,
                    invalidCount: state.invalidCount,
                    bytesProcessed: 0,
                    totalBytes: fileSize
                ))
            }
        }

        // ---- Parse ----
        guard let parser = XMLParser(contentsOf: url) else {
            let b = state.batch
            b.status = .failed
            b.errorDescription = "Could not open file"
            b.finishedAt = Date()
            try? state.context.save()
            let dur = CFAbsoluteTimeGetCurrent() - state.startTime
            return ImportBatchResult(recordsRead: 0, recordsImported: 0, duplicateCount: 0,
                                    unsupportedCount: 0, invalidCount: 0, workoutsImported: 0,
                                    durationSeconds: dur, peakMemoryBytes: 0, status: .failed,
                                    errorDescription: "Could not open file")
        }
        parser.shouldResolveExternalEntities = false
        parser.delegate = delegate

        let success = parser.parse()

        // ---- Flush remaining buffer ----
        if !state.cancelled { state.processBatch(isFinal: true) }

        // ---- Determine status ----
        let status: ImportStatus
        if state.cancelled || isCancelled() {
            status = .cancelled
        } else if !success {
            status = .failed
        } else {
            status = .completed
        }

        // ---- Finalize batch (use state.batch — may be in a rotated context) ----
        let duration = CFAbsoluteTimeGetCurrent() - state.startTime
        let finalBatch = state.batch
        finalBatch.finishedAt = Date()
        finalBatch.recordsRead = state.recordsRead
        finalBatch.recordsImported = state.recordsImported
        finalBatch.duplicateCount = state.duplicateCount
        finalBatch.unsupportedCount = state.unsupportedCount
        finalBatch.invalidCount = state.invalidCount
        finalBatch.exportDate = state.exportDate
        finalBatch.durationSeconds = duration
        finalBatch.peakResidentMemoryBytes = state.peakMemory
        finalBatch.status = status
        if status == .failed {
            if let error = parser.parserError {
                finalBatch.errorDescription = "XML parse error at line \(parser.lineNumber), column \(parser.columnNumber): \(error.localizedDescription)"
            } else {
                finalBatch.errorDescription = "XML parse error at line \(parser.lineNumber), column \(parser.columnNumber)"
            }
        }
        if status == .completed, state.canCompare {
            ImportChanges.record(added: state.seenInFile, stored: state.existingKeys, unseen: state.unseenKeys, in: &state.perType)
        }
        finalBatch.perTypeJSON = Self.encodePerType(state.perType)
        do { try state.context.save() } catch {
            Self.importLogger.error("Final batch save failed: \(error.localizedDescription, privacy: .public)")
        }

        // ---- Final progress ----
        progressHandler(ImportProgressSnapshot(
            recordsRead: state.recordsRead,
            recordsImported: state.recordsImported,
            duplicateCount: state.duplicateCount,
            unsupportedCount: state.unsupportedCount,
            invalidCount: state.invalidCount,
            bytesProcessed: fileSize,
            totalBytes: fileSize,
            isComplete: status == .completed,
            isCancelled: status == .cancelled,
            isFailed: status == .failed,
            errorDescription: finalBatch.errorDescription
        ))

        Self.importLogger.info("Import \(status.rawValue, privacy: .public): read=\(state.recordsRead, privacy: .public) imported=\(state.recordsImported, privacy: .public) dup=\(state.duplicateCount, privacy: .public) unsupported=\(state.unsupportedCount, privacy: .public) invalid=\(state.invalidCount, privacy: .public) duration=\(String(format: "%.2f", duration), privacy: .public)s peak_mb=\(state.peakMemory / 1_048_576, privacy: .public)")

        return ImportBatchResult(
            recordsRead: state.recordsRead,
            recordsImported: state.recordsImported,
            duplicateCount: state.duplicateCount,
            unsupportedCount: state.unsupportedCount,
            invalidCount: state.invalidCount,
            workoutsImported: state.workoutsImported,
            durationSeconds: duration,
            peakMemoryBytes: state.peakMemory,
            status: status,
            errorDescription: finalBatch.errorDescription
        )
    }

    // MARK: - Helpers (static — no actor isolation, safe from ImportStateBox)

    /// Resolve the dedup key for a parsed record. Uses FastDateParser for speed.
    static func resolveRecordKey(_ parsed: ParsedRecord) -> String? {
        guard let start = FastDateParser.parse(parsed.startDateString),
              let end = FastDateParser.parse(parsed.endDateString),
              let creation = FastDateParser.parse(parsed.creationDateString)
        else { return nil }

        if let syncID = parsed.syncIdentifier, let syncVer = parsed.syncVersion {
            return ObservationIdentity.syncRecordKey(
                metricID: parsed.metricID,
                sourceName: parsed.sourceName,
                syncIdentifier: syncID,
                syncVersion: syncVer
            )
        }
        return ObservationIdentity.recordKey(
            metricID: parsed.metricID,
            sourceName: parsed.sourceName,
            sourceVersion: parsed.sourceVersion,
            deviceName: parsed.device,
            sourceRecordIdentifier: "",
            originalValue: parsed.value,
            originalUnit: parsed.unit,
            creationDate: creation,
            start: start,
            end: end
        )
    }

    /// Resolve the dedup key AND create the observation in one pass (single date parse).
    /// Returns `nil` if dates are malformed or the value can't be canonicalized.
    /// Relationships are deferred for bulk-import performance.
    static func resolveAndMakeObservation(
        from parsed: ParsedRecord
    ) -> (key: String, observation: HealthObservation)? {
        guard let start = FastDateParser.parse(parsed.startDateString),
              let end = FastDateParser.parse(parsed.endDateString),
              let creation = FastDateParser.parse(parsed.creationDateString)
        else { return nil }

        let key: String
        if let syncID = parsed.syncIdentifier, let syncVer = parsed.syncVersion {
            key = ObservationIdentity.syncRecordKey(
                metricID: parsed.metricID,
                sourceName: parsed.sourceName,
                syncIdentifier: syncID,
                syncVersion: syncVer
            )
        } else {
            key = ObservationIdentity.recordKey(
                metricID: parsed.metricID,
                sourceName: parsed.sourceName,
                sourceVersion: parsed.sourceVersion,
                deviceName: parsed.device,
                sourceRecordIdentifier: "",
                originalValue: parsed.value,
                originalUnit: parsed.unit,
                creationDate: creation,
                start: start,
                end: end
            )
        }

        let canonicalValue: Double
        let canonicalUnit: String
        let categoryValue: String?

        if parsed.isCategory {
            categoryValue = parsed.value
            canonicalValue = end.timeIntervalSince(start) / 3_600
            canonicalUnit = "h"
        } else {
            categoryValue = nil
            guard let result = RecordedQuantity.canonical(
                metricID: parsed.metricID,
                originalValue: parsed.value,
                originalUnit: parsed.unit
            ) else { return nil }
            canonicalValue = result.value
            canonicalUnit = result.unit
        }

        let metadataJSON = serializeMetadata(parsed.metadata)

        let obs = HealthObservation(
            precomputedRecordKey: key,
            metricID: parsed.metricID,
            originalValue: parsed.value,
            originalUnit: parsed.unit,
            value: canonicalValue,
            unit: canonicalUnit,
            start: start,
            end: end,
            creationDate: creation,
            sourceName: parsed.sourceName,
            sourceVersion: parsed.sourceVersion,
            deviceName: parsed.device,
            dataStatus: .verified,
            categoryValue: categoryValue,
            metadataJSON: metadataJSON,
            syncIdentifier: parsed.syncIdentifier
        )
        return (key, obs)
    }

    /// The caller sets `source` after its repeat check. Setting it here would store the workout at once.
    static func makeWorkout(from pw: ParsedWorkout) -> Workout? {
        guard let start = FastDateParser.parse(pw.startDateString),
              let end = FastDateParser.parse(pw.endDateString)
        else { return nil }
        return Workout(
            activityType: pw.activityType,
            start: start,
            end: end,
            durationMinutes: pw.durationMinutes
        )
    }

    private static func serializeMetadata(_ entries: [(key: String, value: String)]) -> String? {
        guard !entries.isEmpty else { return nil }
        var dict: [String: String] = [:]
        for entry in entries { dict[entry.key] = entry.value }
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.sortedKeys]
        guard let data = try? encoder.encode(dict) else { return nil }
        if data.count <= metadataMaxBytes {
            return String(data: data, encoding: .utf8)
        }
        var truncated: [String: String] = ["_truncated": "true"]
        for entry in entries {
            truncated[entry.key] = entry.value
            if let attempt = try? encoder.encode(truncated), attempt.count > metadataMaxBytes {
                truncated.removeValue(forKey: entry.key)
                break
            }
        }
        guard let result = try? encoder.encode(truncated) else { return nil }
        return String(data: result, encoding: .utf8)
    }

    private static func encodePerType(_ counts: [String: PerTypeCounts]) -> String? {
        guard !counts.isEmpty else { return nil }
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.sortedKeys]
        guard let data = try? encoder.encode(counts) else { return nil }
        return String(data: data, encoding: .utf8)
    }

    static func currentResidentMemoryBytes() -> Int64 {
        var info = task_vm_info_data_t()
        var count = mach_msg_type_number_t(MemoryLayout<task_vm_info_data_t>.size / MemoryLayout<natural_t>.size)
        let result = withUnsafeMutablePointer(to: &info) {
            $0.withMemoryRebound(to: integer_t.self, capacity: Int(count)) {
                task_info(mach_task_self_, task_flavor_t(TASK_VM_INFO), $0, &count)
            }
        }
        return result == KERN_SUCCESS ? Int64(info.phys_footprint) : 0
    }
}

// MARK: - Parsed value types

nonisolated struct ParsedRecord: Sendable {
    var hkType: String
    var metricID: String
    var isCategory: Bool
    var sourceName: String
    var sourceVersion: String
    var device: String
    var unit: String
    var value: String
    var creationDateString: String
    var startDateString: String
    var endDateString: String
    var metadata: [(key: String, value: String)]
    var syncIdentifier: String?
    var syncVersion: Int?
}

nonisolated struct ParsedWorkout: Sendable {
    var activityType: String
    var startDateString: String
    var endDateString: String
    var durationMinutes: Double?
    var sourceName: String
}

// MARK: - XMLParser delegate

/// Nonisolated XML parser delegate for Apple Health exports. Created, used, and released on a
/// single thread inside `ImportWorkerActor.performImport`. Not `Sendable` — must not escape
/// the creating context.
nonisolated final class HealthExportParserDelegate: NSObject, XMLParserDelegate {
    var onRecord: ((ParsedRecord) -> Void)?
    var onUnsupported: ((String) -> Void)?
    var onInvalidRecord: (() -> Void)?
    var onWorkout: ((ParsedWorkout) -> Void)?
    var onExportDate: ((String) -> Void)?
    var onProgress: (() -> Void)?
    var isCancelledCheck: (() -> Bool)?

    private var currentRecordAttrs: [String: String]?
    private var currentMetricID: String?
    private var currentIsCategory: Bool = false
    private var currentMetadata: [(key: String, value: String)] = []
    private var insideRecord: Bool = false

    func parser(
        _ parser: XMLParser,
        didStartElement elementName: String,
        namespaceURI: String?,
        qualifiedName qName: String?,
        attributes attrs: [String: String] = [:]
    ) {
        switch elementName {
        case "Record":
            let hkType = attrs["type"] ?? ""
            if let metricID = AppleHealthTypeMap.metricID(for: hkType) {
                insideRecord = true
                currentRecordAttrs = attrs
                currentMetricID = metricID
                currentIsCategory = AppleHealthTypeMap.isCategory(hkType)
                currentMetadata = []
            } else {
                onUnsupported?(hkType)
            }

        case "MetadataEntry":
            if insideRecord, let key = attrs["key"], let value = attrs["value"] {
                currentMetadata.append((key: key, value: value))
            }

        case "Workout":
            let activityType = attrs["workoutActivityType"] ?? ""
            let startStr = attrs["startDate"] ?? ""
            let endStr = attrs["endDate"] ?? ""
            var durationMinutes: Double?
            if let durStr = attrs["duration"], let dur = Double(durStr) {
                let unit = attrs["durationUnit"] ?? "min"
                durationMinutes = unit == "min" ? dur : dur / 60.0
            }
            let sourceName = attrs["sourceName"] ?? ""
            onWorkout?(ParsedWorkout(
                activityType: activityType,
                startDateString: startStr,
                endDateString: endStr,
                durationMinutes: durationMinutes,
                sourceName: sourceName
            ))

        case "ExportDate":
            if let value = attrs["value"] {
                onExportDate?(value)
            }

        default:
            break
        }
    }

    func parser(
        _ parser: XMLParser,
        didEndElement elementName: String,
        namespaceURI: String?,
        qualifiedName qName: String?
    ) {
        guard elementName == "Record", insideRecord,
              let attrs = currentRecordAttrs,
              let metricID = currentMetricID
        else {
            if elementName == "Record" { insideRecord = false }
            return
        }

        insideRecord = false

        let hkType = attrs["type"] ?? ""
        let sourceName = attrs["sourceName"] ?? ""
        let sourceVersion = attrs["sourceVersion"] ?? ""
        let device = attrs["device"] ?? ""
        let unit = attrs["unit"] ?? ""
        let value = attrs["value"] ?? ""
        let creation = attrs["creationDate"] ?? ""
        let start = attrs["startDate"] ?? ""
        let end = attrs["endDate"] ?? ""

        var syncID: String?
        var syncVer: Int?
        for entry in currentMetadata {
            if entry.key == "HKMetadataKeySyncIdentifier" { syncID = entry.value }
            if entry.key == "HKMetadataKeySyncVersion", let v = Int(entry.value) { syncVer = v }
        }

        let parsed = ParsedRecord(
            hkType: hkType,
            metricID: metricID,
            isCategory: currentIsCategory,
            sourceName: sourceName,
            sourceVersion: sourceVersion,
            device: device,
            unit: unit,
            value: value,
            creationDateString: creation,
            startDateString: start,
            endDateString: end,
            metadata: currentMetadata,
            syncIdentifier: syncID,
            syncVersion: syncVer
        )

        onRecord?(parsed)
        onProgress?()

        currentRecordAttrs = nil
        currentMetricID = nil
        currentMetadata = []

        if isCancelledCheck?() == true {
            parser.abortParsing()
        }
    }

    func parser(_ parser: XMLParser, parseErrorOccurred parseError: Error) {
        // Errors from abortParsing() are expected during cancellation.
    }
}
