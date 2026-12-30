// Layer: Views — macOS shell. Toolbar and sidebar use the system chrome. Analytical panes stay opaque.

import AppKit
import SwiftData
import UniformTypeIdentifiers
import SwiftUI

struct ContentView: View {
    @Environment(AppState.self) private var appState
    @Environment(\.modelContext) private var modelContext

    @AppStorage("dashboardTextPercent") private var textPercent = 100
    @AppStorage("plotTheme") private var theme = PlotTheme.ocean
    @AppStorage("showChartGuide") private var showGuide = true
    @AppStorage("studyScope-v1") private var studyScope:StudyScope = TestSession.isolated ? .history : .study2027
    @State private var testing = false
    private var hostedUnitTests:Bool {
        ProcessInfo.processInfo.environment["PHL_WORKSPACE"] == nil && Bundle.allBundles.contains(where: { $0.bundleURL.lastPathComponent == "PersonalHealthLabTests.xctest" })
    }
    @State private var feed = DashboardFeed()
    @State private var useSnapshot = true
    @State private var confirmingErase = false
    @State private var eraseMessage = ""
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
            ScaledWorkspace(percent:textPercent) { if !hostedUnitTests { detail } }
                .tint(theme.ink)
                .overlay {
                    GeometryReader { geo in
                        Image("DashboardLogo").resizable().scaledToFit()
                            .frame(width:geo.size.width,height:geo.size.height)
                            .opacity(appState.workspace == .space ? 0.015 : (appState.workspace == .study ? 0.04 : 0.075))
                    }.allowsHitTesting(false).accessibilityHidden(true)
                }
                .navigationTitle(appState.workspace.title)
                .background(Color.black)
                .sourceOverlay().preferredColorScheme(.dark)
        }
        .frame(minWidth:1160,minHeight:580)
        .inspector(isPresented: $appState.inspectorPresented) {
            MetricInspector()
                .inspectorColumnWidth(min: 280, ideal: 360, max: 440)
        }
        .sheet(isPresented:$testing) { ImportSandbox(percent:textPercent) }
        .toolbar {
            ToolbarItemGroup(placement:.automatic) {
                Toggle(isOn:$showGuide) { Label("Chart explanations",systemImage:"info.circle") }
                    .toggleStyle(.button).help("Show or hide chart explanations")
                Menu {
                    Picker("Chart colors",selection:$theme) {
                        ForEach(PlotTheme.allCases,id:\.self) { item in Text(item.rawValue).tag(item) }
                    }
                } label: { Label("Chart colors",systemImage:"paintpalette").foregroundStyle(theme.ink) }
                .help("Chart colors • " + theme.rawValue)
                Button { textPercent = max(80,textPercent-10) } label: { Image(systemName:"minus") }
                    .accessibilityLabel("Decrease text size").help("Decrease text size").disabled(textPercent <= 80)
                    .keyboardShortcut("-",modifiers:.command)
                Button("\(textPercent)%") { textPercent = 100 }
                    .help("Reset text size").keyboardShortcut("0",modifiers:.command)
                Button { textPercent = min(150,textPercent+10) } label: { Image(systemName:"plus") }
                    .accessibilityLabel("Increase text size").help("Increase text size").disabled(textPercent >= 150)
                    .keyboardShortcut("=",modifiers:.command)
            }
            ToolbarItemGroup(placement: .principal) {
                if appState.workspace != .blood && appState.workspace != .labs {
                Picker("Timeframe", selection: $appState.timeframe) {
                    ForEach(Timeframe.allCases) { timeframe in
                        Text(timeframe.rawValue).tag(timeframe)
                    }
                }
                .pickerStyle(.segmented)
                .frame(width: 320)
                .accessibilityLabel("Timeframe")
                }

                Picker("Scope",selection:$studyScope) {
                    ForEach(StudyScope.allCases,id:\.self) { Text($0.rawValue).tag($0) }
                }.pickerStyle(.menu).accessibilityIdentifier("data-study-scope")
                Menu(feed.status) {
                    Button("Connect personal_health_data folder…") { feed.picking = true }
                    Button("Start empty test session…") { testing = true }
                    Button("Refresh now") { feed.start() }
                    Button("Copy daily table for Excel") {
                        // Tab-separated text pastes into Excel columns. The sandbox keeps
                        // user-selected files read-only, so the export goes to the clipboard.
                        guard let snapshot = feed.snapshot else { return }
                        NSPasteboard.general.clearContents()
                        NSPasteboard.general.setString(DailyTable.make(studyScope.snapshot(snapshot), decimal: Locale.current.decimalSeparator ?? "."), forType: .string)
                    }
                    .disabled(feed.snapshot == nil)
                    if feed.folder != nil { Button("Disconnect folder") { feed.disconnect() } }
                }
                if appState.workspace == .overview && studyScope == .history {
                    Toggle("Terminal", isOn: $useSnapshot)
                }
            }
        }
        .fileImporter(isPresented:$feed.picking,allowedContentTypes:[.folder]) { result in
            if case .success(let url) = result { feed.connect(url) }
        }
        .onOpenURL { url in
            if !TestSession.isolated, url.isFileURL && url.lastPathComponent == "personal_health_data" {
                feed.connect(url)
            }
        }
        .onDisappear { feed.stop() }
        .task {
            // Unit tests own their data. Don't run real export scans alongside the importer benchmarks.
            if hostedUnitTests { return }
            feed.start(container: modelContext.container)
            appState.refreshViewportData(modelContainer: modelContext.container)
        }
    }

    @ViewBuilder
    private var detail: some View {
        switch appState.workspace {
        case .study:
            StudyDashboard(snapshot:feed.snapshot ?? HealthSnapshot(series:[:],ecgs:[:]),scope:$studyScope,timeframe:appState.timeframe,feedStatus:feed.status)
        case .overview where !useSnapshot && studyScope == .history:
            OverviewWorkspace()
        case .therapy:
            TherapyDashboard(timeframe:appState.timeframe,scope:studyScope).id(studyScope.rawValue)
        case .overview, .sleep, .cardio, .correlation, .respiratory, .training, .ecg, .space:
            if let snapshot = feed.snapshot {
                let scoped = studyScope.snapshot(snapshot)
                if studyScope == .study2027 && scoped.series.isEmpty && appState.workspace != .ecg {
                    ContentUnavailableView("No observations in the 2027 study",systemImage:"calendar.badge.clock",description:Text("The study begins January 1. Choose All history in Scope to explore earlier records."))
                } else {
                    HealthTerminal(snapshot:scoped,page:appState.workspace,timeframe:appState.timeframe,scope:studyScope)
                        .id(appState.workspace.rawValue + appState.timeframe.rawValue + studyScope.rawValue + String(feed.revision))
                }
            } else {
                ContentUnavailableView("No imported data yet", systemImage: "externaldrive", description: Text("Connect the export folder or import a file in Data Ingestion."))
            }
        case .labs:
            BiomarkerDashboard(scope:studyScope).id(studyScope.rawValue)
        case .blood:
            BloodTestsView(scope:studyScope)
        case .ingestion:
            DataIngestionWorkspace()
        case .alldata:
            AllHealthDataView(timeframe:appState.timeframe,revision:feed.revision,scope:studyScope).id(studyScope.rawValue)
        case .library:
            MetricLibraryView()
        case .settings:
            Form {
                Section("Local database") {
                    Text("Quit the app before copying the store folder. Include the database and all companion files.")
                    Button("Reveal Store Folder") {
                        if let store = modelContext.container.configurations.first?.url {
                            NSWorkspace.shared.activateFileViewerSelecting([store])
                        }
                    }.disabled(modelContext.container.configurations.first?.isStoredInMemoryOnly != false)
                    Text("Erase removes imported Watch records, saved lab results, and import history from this Mac. Original export folders stay unchanged. The connected folder is disconnected so an old export is not imported again immediately.")
                    Button("Erase local store…", role: .destructive) { confirmingErase = true }
                        .disabled(appState.isImporting)
                    if !eraseMessage.isEmpty {
                        Text(eraseMessage).foregroundStyle(.secondary)
                    }
                }
                .confirmationDialog("Erase the local store?", isPresented: $confirmingErase) {
                    Button("Erase local store", role: .destructive) { eraseLocalStore() }
                    Button("Cancel", role: .cancel) {}
                } message: {
                    Text("This cannot be undone from the app. Keep a backup of the original exports if you still need them.")
                }
                Section("Dashboard text size") {
                    Stepper("\(textPercent)%",value:$textPercent,in:80...150,step:10)
                    Button("Reset to 100%") { textPercent = 100 }
                }
                Section("Test an import from zero") {
                    Text("Open a temporary database with no records. Your regular imports, snapshot and export files stay unchanged.")
                    Button("Start empty test session…") { testing = true }
                }
            }.formStyle(.grouped)
        }
    }

    private func eraseLocalStore() {
        do {
            try HealthLabStore.eraseAll(in: modelContext.container)
            HealthLabStore.forgetImportedExports()
            feed.disconnect()
            appState.refreshViewportData(modelContainer: modelContext.container)
            eraseMessage = "Local store is empty. Connect a folder that contains only the new export, then Refresh now."
        } catch {
            eraseMessage = "The local store could not be erased. \(error.localizedDescription)"
        }
    }
}

#Preview {
    ContentView()
        .environment(AppState())
        .modelContainer(try! HealthLabStore.makeContainer(inMemory: true))
}
