// Layer: App — process entry, local store, and workspace commands.

import os
import SwiftData
import SwiftUI

enum StoreLaunch {
    case ready(ModelContainer)
    case failed(String)
}

@main
struct PersonalHealthLabApp: App {
    @State private var appState = AppState()
    private let launch: StoreLaunch

    init() {
        launch = StoreLaunch.open()
    }

    var body: some Scene {
        WindowGroup {
            switch launch {
            case .ready(let container):
                ContentView()
                    .defaultAppStorage(TestSession.preferences)
                    .environment(appState)
                    .modelContainer(container)
            case .failed(let message):
                StoreFailureView(message: message)
            }
        }
        .defaultSize(width: 2400, height: 960)
        .commands {
            WorkspaceCommands(appState: appState)
        }
    }
}

extension StoreLaunch {
    static func open() -> StoreLaunch {
        do {
            if TestSession.isolated { return .ready(try TestSession.make(seeded:TestSession.navigation)) }
            return .ready(try HealthLabStore.makeContainer(inMemory: false))
        } catch {
            HealthLabStore.logger.error("ModelContainer failed: \(error.localizedDescription, privacy: .public)")
            return .failed(HealthLabStore.failureMessage(for: error))
        }
    }
}

struct WorkspaceCommands: Commands {
    let appState: AppState

    var body: some Commands {
        CommandMenu("Workspace") {
            Button("2027 Study") { appState.workspace = .study }
            Divider()
            Button("Overview Terminal") { appState.workspace = .overview }
                .keyboardShortcut("1", modifiers: .command)
            Button("Sleep & CPAP Lab") { appState.workspace = .sleep }
                .keyboardShortcut("2", modifiers: .command)
            Button("Cardio & HRV") { appState.workspace = .cardio }
                .keyboardShortcut("3", modifiers: .command)
            Button("Correlation Matrix") { appState.workspace = .correlation }
                .keyboardShortcut("4", modifiers: .command)
            Button("Data Ingestion") { appState.workspace = .ingestion }
                .keyboardShortcut("5", modifiers: .command)
            Divider()
            Button("Toggle Metric Inspector") { appState.inspectorPresented.toggle() }
                .keyboardShortcut("i", modifiers: .command)
        }
    }
}
