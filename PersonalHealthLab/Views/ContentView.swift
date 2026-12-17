// Layer: Views — macOS shell. Toolbar and sidebar use the system chrome. Analytical panes stay opaque.

import SwiftData
import SwiftUI

struct ContentView: View {
    @Environment(AppState.self) private var appState
    @Environment(\.modelContext) private var modelContext

    var body: some View {
        @Bindable var appState = appState
        NavigationSplitView {
            List(Workspace.allCases, selection: $appState.workspace) { workspace in
                Label(workspace.title, systemImage: workspace.symbolName)
                    .tag(workspace)
            }
            .listStyle(.sidebar)
            .navigationSplitViewColumnWidth(min: 220, ideal: 260, max: 320)
            .navigationTitle("Workspaces")
        } detail: {
            detail
                .navigationTitle(appState.workspace.title)
                .background(Color.black)
                .preferredColorScheme(.dark)
        }
        .inspector(isPresented: $appState.inspectorPresented) {
            MetricInspector()
                .inspectorColumnWidth(min: 280, ideal: 360, max: 440)
        }
        .toolbar {
            ToolbarItemGroup(placement: .principal) {
                Picker("Timeframe", selection: $appState.timeframe) {
                    ForEach(Timeframe.allCases) { timeframe in
                        Text(timeframe.rawValue).tag(timeframe)
                    }
                }
                .pickerStyle(.segmented)
                .frame(width: 320)
                .accessibilityLabel("Timeframe")

                Picker("Dataset", selection: $appState.dataset) {
                    ForEach(DatasetFilter.allCases) { dataset in
                        Text(dataset.title).tag(dataset)
                    }
                }
                .pickerStyle(.segmented)
                .frame(width: 360)
                .accessibilityLabel("Dataset")
            }
        }
        .task {
            appState.refreshViewportData(modelContainer: modelContext.container)
        }
    }

    @ViewBuilder
    private var detail: some View {
        switch appState.workspace {
        case .overview:
            OverviewWorkspace()
        case .sleep:
            PlaceholderWorkspace(
                title: "Sleep & CPAP Lab",
                message: "Night-level sleep and therapy views are planned for a later phase."
            )
        case .cardio:
            PlaceholderWorkspace(
                title: "Cardio & HRV",
                message: "Further cardio views are planned for a later phase. The Overview proof charts remain available."
            )
        case .correlation:
            PlaceholderWorkspace(
                title: "Correlation Matrix",
                message: "No correlation is computed in this phase."
            )
        case .ingestion:
            DataIngestionWorkspace()
        case .library:
            MetricLibraryView()
        case .settings:
            PlaceholderWorkspace(
                title: "Settings",
                message: "The store stays in the app sandbox. Signing, entitlements, and the App Sandbox are unchanged."
            )
        }
    }
}

#Preview {
    ContentView()
        .environment(AppState())
        .modelContainer(try! HealthLabStore.makeContainer(inMemory: true))
}
