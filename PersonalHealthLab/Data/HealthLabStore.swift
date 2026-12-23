// Layer: Data — local SwiftData container. No CloudKit sync.

import Foundation
import os
import SwiftData

enum HealthLabStore {
    static let logger = Logger(subsystem: "local.healthlab.PersonalHealthLab", category: "persistence")

    static func makeContainer(inMemory: Bool) throws -> ModelContainer {
        let schema = Schema(versionedSchema: HealthLabSchemaV1.self)
        let configuration = ModelConfiguration(
            schema: schema,
            isStoredInMemoryOnly: inMemory,
            cloudKitDatabase: .none
        )
        if !inMemory {
            logger.info("SwiftData store URL: \(configuration.url.absoluteString, privacy: .private)")
        }
        return try ModelContainer(
            for: schema,
            migrationPlan: HealthLabMigrationPlan.self,
            configurations: [configuration]
        )
    }

    static func failureMessage(for error: Error) -> String {
        "The local database could not be opened. \(error.localizedDescription)"
    }

    /// Removes every SwiftData record. Original export files on disk are not touched.
    @MainActor
    static func eraseAll(in container: ModelContainer) throws {
        let context = container.mainContext
        // Fetch-and-delete avoids SwiftData batch-delete failures on inverse relationships.
        try deleteAll(HealthObservation.self, in: context)
        try deleteAll(ImportBatch.self, in: context)
        try deleteAll(SleepSession.self, in: context)
        try deleteAll(TherapySession.self, in: context)
        try deleteAll(Workout.self, in: context)
        try deleteAll(LabResult.self, in: context)
        try deleteAll(AnalysisRun.self, in: context)
        try deleteAll(UserAnnotation.self, in: context)
        try deleteAll(MetricDefinitionRecord.self, in: context)
        try deleteAll(Source.self, in: context)
        try context.save()
        logger.info("Local store erased")
    }

    /// Forgets which export.xml files were already imported, so a later scan can fill an empty store.
    static func forgetImportedExports(defaults: UserDefaults = .standard) {
        defaults.removeObject(forKey: DashboardFeed.importedExportsKey)
    }

    @MainActor
    private static func deleteAll<T: PersistentModel>(_ type: T.Type, in context: ModelContext) throws {
        for model in try context.fetch(FetchDescriptor<T>()) {
            context.delete(model)
        }
    }
}
