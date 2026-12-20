// Layer: Views — keeps the Health Terminal in step with the SwiftData store.
// A connected export folder is imported through AppleHealthXMLImporter, the same tested path
// as Data Ingestion. The terminal then reads the store. No second XML parser.

import Foundation
import os
import SwiftData
import SwiftUI

/// Finds exports inside a connected folder and reads ECG CSV files, which the store does not hold.
nonisolated enum ExportFolder {
    static func exports(_ root: URL) throws -> [URL] {
        let folders = try FileManager.default.contentsOfDirectory(at: root, includingPropertiesForKeys: nil)
            .filter { $0.lastPathComponent.hasPrefix("apple_health_export_") }
        let files = folders.map { $0.appending(path: "export.xml") }
            .filter { FileManager.default.fileExists(atPath: $0.path) }
        try requireInside(root, files)
        return files.sorted { $0.path < $1.path }
    }

    static func electrocardiograms(_ root: URL) throws -> [URL] {
        let fm = FileManager.default
        var files: [URL] = []
        for folder in try fm.contentsOfDirectory(at: root, includingPropertiesForKeys: nil)
            where folder.lastPathComponent.hasPrefix("apple_health_export_") {
            let ecg = folder.appending(path: "electrocardiograms")
            if fm.fileExists(atPath: ecg.path) {
                files += try fm.contentsOfDirectory(at: ecg, includingPropertiesForKeys: nil)
                    .filter { $0.pathExtension.lowercased() == "csv" }
            }
        }
        try requireInside(root, files)
        return files.sorted { $0.path < $1.path }
    }

    /// Path, size and modification time. A changed file gets a new fingerprint.
    static func fingerprint(_ file: URL) throws -> String {
        let info = try FileManager.default.attributesOfItem(atPath: file.path)
        guard let size = info[.size] as? Int, size > 0, let date = info[.modificationDate] as? Date else {
            throw CocoaError(.fileReadCorruptFile)
        }
        return "\(file.path):\(size):\(date.timeIntervalSince1970)"
    }

    /// Reads one Apple Health ECG CSV (512 Hz, µV). Returns the recording's date label and samples.
    static func electrocardiogram(_ file: URL) throws -> (key: String, samples: [Double]) {
        let rows = try String(contentsOf: file, encoding: .utf8).components(separatedBy: "\n")
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
        guard rows.count > 13, rows[7].contains("512 hertz"), rows[11].contains("µV"),
              let key = rows[2].split(separator: ",").dropFirst().first else { throw CocoaError(.fileReadCorruptFile) }
        let lines = rows.dropFirst(13).filter { !$0.isEmpty }
        let samples = lines.compactMap { Double($0) }
        guard !samples.isEmpty, samples.count == lines.count, samples.allSatisfy(\.isFinite) else {
            throw CocoaError(.fileReadCorruptFile)
        }
        return (String(key), samples)
    }

    private static func requireInside(_ root: URL, _ files: [URL]) throws {
        let base = root.resolvingSymlinksInPath().path + "/"
        guard files.allSatisfy({ $0.resolvingSymlinksInPath().path.hasPrefix(base) }) else {
            throw CocoaError(.fileReadNoSuchFile)
        }
    }
}

@Observable @MainActor final class DashboardFeed {
    var snapshot: HealthSnapshot?
    var status = "Loading"
    var picking = false
    var revision = 0
    var folder: URL?
    private var task: Task<Void, Never>?
    private var container: ModelContainer?
    private let key = "DashboardReadOnlyRoot"
    private let importedKey = "DashboardImportedExports"
    private static let logger = Logger(subsystem: "local.healthlab.PersonalHealthLab", category: "dashboard")

    func connect(_ url: URL) {
        let access = url.startAccessingSecurityScopedResource()
        defer { if access { url.stopAccessingSecurityScopedResource() } }
        if let data = try? url.bookmarkData(options: [.withSecurityScope, .securityScopeAllowOnlyReadAccess], includingResourceValuesForKeys: nil, relativeTo: nil) {
            UserDefaults.standard.set(data, forKey: key)
        }
        folder = url
        start()
    }

    func disconnect() {
        UserDefaults.standard.removeObject(forKey: key)
        folder = nil
        start()
    }

    func stop() { task?.cancel() }

    func start(container: ModelContainer) {
        self.container = container
        start()
    }

    func start() {
        stop()
        guard let container else { return }
        if TestSession.isolated {
            let graphTest = TestSession.navigation && ProcessInfo.processInfo.environment["PHL_GRAPH_TEST"] == "1"
            let traces = graphTest ? ["FAKE waveform":(0..<3072).map { sin(Double($0)/50)*100 }] : [:]
            snapshot = try? StoreSnapshot.build(container:container,timeZone:.current,ecgs:traces)
            status = "FAKE • Temporary session"
            revision += 1
            return
        }
        if folder == nil, let bookmark = UserDefaults.standard.data(forKey: key) {
            var stale = false
            folder = try? URL(resolvingBookmarkData: bookmark, options: [.withSecurityScope, .withoutUI], relativeTo: nil, bookmarkDataIsStale: &stale)
        }
        let root = folder
        task = Task {
            let granted = root?.startAccessingSecurityScopedResource() ?? false
            defer { if granted { root?.stopAccessingSecurityScopedResource() } }
            var ecgs: [String: [Double]] = [:]
            var ecgFingerprint = ""
            var storeCount = -1
            while !Task.isCancelled {
                do {
                    if let root {
                        try await importChanged(root, into: container)
                        let files = try ExportFolder.electrocardiograms(root)
                        let fingerprint = try files.map(ExportFolder.fingerprint).joined(separator: "|")
                        if fingerprint != ecgFingerprint {
                            ecgs = try await Task.detached(priority: .utility) {
                                var traces: [String: [Double]] = [:]
                                for file in files {
                                    let trace = try ExportFolder.electrocardiogram(file)
                                    traces[trace.key] = trace.samples
                                }
                                return traces
                            }.value
                            ecgFingerprint = fingerprint
                            storeCount = -1
                        }
                    }
                    try Task.checkCancellation()
                    let count = try ModelContext(container).fetchCount(FetchDescriptor<HealthObservation>())
                    if count != storeCount || (snapshot != nil && snapshot?.dayZone != TimeZone.current.identifier) {
                        let traces = ecgs
                        let zone = TimeZone.current
                        snapshot = try await Task.detached(priority: .utility) {
                            try StoreSnapshot.build(container: container, timeZone: zone, ecgs: traces)
                        }.value
                        storeCount = count
                        revision += 1
                    }
                    status = root == nil ? (snapshot == nil ? "Choose export folder" : "Store • Connect folder") : "Auto • 60 s"
                } catch {
                    if Task.isCancelled { return }
                    Self.logger.error("Dashboard refresh failed: \(error.localizedDescription, privacy: .public)")
                    status = "Refresh failed • Check folder"
                }
                try? await Task.sleep(for: .seconds(root == nil ? 5 : 60))
            }
        }
    }

    /// Imports each export.xml whose fingerprint is new. The importer skips records already stored.
    private func importChanged(_ root: URL, into container: ModelContainer) async throws {
        var done = Set(UserDefaults.standard.stringArray(forKey: importedKey) ?? [])
        for file in try ExportFolder.exports(root) {
            let fingerprint = try ExportFolder.fingerprint(file)
            guard !done.contains(fingerprint) else { continue }
            try Task.checkCancellation()
            status = "Importing \(file.deletingLastPathComponent().lastPathComponent)…"
            let importer = AppleHealthXMLImporter(modelContainer: container)
            let result = await importer.importFile(url: file, progressHandler: { _ in }, checkCancellation: { Task.isCancelled })
            guard result.status == .completed else {
                throw CocoaError(.fileReadCorruptFile, userInfo: [NSLocalizedDescriptionKey: result.errorDescription ?? "Import \(result.status.rawValue)"])
            }
            done.insert(fingerprint)
            UserDefaults.standard.set(Array(done), forKey: importedKey)
        }
    }
}
