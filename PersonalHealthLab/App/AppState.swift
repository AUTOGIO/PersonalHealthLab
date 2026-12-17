// Layer: App — workspace, timeframe, dataset, and import coordination for the shell.

import Foundation
import Observation
import SwiftData

nonisolated enum Workspace: String, CaseIterable, Identifiable, Hashable, Sendable {
    case overview
    case sleep
    case cardio
    case correlation
    case ingestion
    case library
    case settings

    var id: String { rawValue }

    var title: String {
        switch self {
        case .overview: "Overview Terminal"
        case .sleep: "Sleep & CPAP Lab"
        case .cardio: "Cardio & HRV"
        case .correlation: "Correlation Matrix"
        case .ingestion: "Data Ingestion"
        case .library: "Metric Library"
        case .settings: "Settings"
        }
    }

    var symbolName: String {
        switch self {
        case .overview: "square.grid.2x2"
        case .sleep: "bed.double"
        case .cardio: "heart"
        case .correlation: "square.grid.3x3"
        case .ingestion: "square.and.arrow.down"
        case .library: "books.vertical"
        case .settings: "gearshape"
        }
    }
}

nonisolated enum DatasetFilter: String, CaseIterable, Identifiable, Hashable, Sendable {
    case combined
    case appleWatch
    case airMini

    var id: String { rawValue }

    var title: String {
        switch self {
        case .combined: "Combined"
        case .appleWatch: "Apple Watch"
        case .airMini: "AirMini CPAP"
        }
    }
}

@Observable
@MainActor
final class AppState {
    var workspace: Workspace = .overview
    var timeframe: Timeframe = .thirtyDays
    var dataset: DatasetFilter = .combined
    var inspectorPresented = false
    var selectedMetricID: String?
    var data: any ViewportDataProviding = SyntheticViewportData()
    /// Whether the viewport data comes from the store rather than synthetic fixtures.
    var usingImportedData = false

    // MARK: - Import coordination

    var importProgress: ImportProgressSnapshot?
    var isImporting: Bool {
        guard let p = importProgress else { return false }
        return !p.isComplete && !p.isCancelled && !p.isFailed
    }

    private var importBackgroundTask: Task<Void, Never>?
    private var importConsumptionTask: Task<Void, Never>?

    func startImport(url: URL, modelContainer: ModelContainer) {
        guard !isImporting else { return }
        importProgress = ImportProgressSnapshot()

        let (stream, continuation) = AsyncStream.makeStream(of: ImportProgressSnapshot.self)
        let importer = AppleHealthXMLImporter(modelContainer: modelContainer)

        importBackgroundTask = Task.detached {
            _ = await importer.importFile(url: url) { snapshot in
                continuation.yield(snapshot)
            }
            continuation.finish()
        }

        importConsumptionTask = Task { [weak self] in
            for await snapshot in stream {
                self?.importProgress = snapshot
            }
            // Import finished — check if we should switch to store-backed data
            self?.refreshViewportData(modelContainer: modelContainer)
        }
    }

    func cancelImport() {
        importBackgroundTask?.cancel()
    }

    /// Switch to `StoreViewportData` if the store has imported HRV or resting HR observations.
    func refreshViewportData(modelContainer: ModelContainer) {
        if StoreViewportData.hasImportedData(container: modelContainer) {
            data = StoreViewportData(modelContainer: modelContainer)
            usingImportedData = true
        } else {
            data = SyntheticViewportData()
            usingImportedData = false
        }
    }
}
