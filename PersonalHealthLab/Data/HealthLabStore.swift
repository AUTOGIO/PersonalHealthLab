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
}
