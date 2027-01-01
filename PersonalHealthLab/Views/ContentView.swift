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
    @AppStorage(DisclaimerText.storageKey) private var disclaimerDismissed = false
    @State private var doctorData: DoctorReportData?
    @State private var showingDoctor = false
    @State private var showingRange = false
    @State private var rangeStart = Date()
    @State private var rangeEnd = Date()
    @State private var testing = false
    @State private var researchWindow = ResearchCanvasWindow()
    @AppStorage("therapy-v1") private var analystTherapy = Data()
    @AppStorage(ECGContextLabels.storageKey) private var analystECGLabels = Data()
    @State private var analystSelection:WorkspaceAISelection?
    @State private var analystReport:AnalystPresentation?
    @State private var preparingAnalyst = false
    private struct AnalystPresentation:Identifiable {
        let id = UUID()
        let title:String
        let report:String
    }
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
            VStack(spacing: 0) {
                List(Workspace.allCases, selection: $appState.workspace) { workspace in
                    Label(workspace.title, systemImage: workspace.symbolName)
                        .tag(workspace)
                }
                .listStyle(.sidebar)
                Divider()
                sidebarFooter
            }
            .navigationSplitViewColumnWidth(min: 220, ideal: 260, max: 320)
            .navigationTitle("Workspaces")
        } detail: {
            ScaledWorkspace(percent:textPercent) { if !hostedUnitTests { VStack(spacing:0) { DisclaimerBanner(); detail } } }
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
        .sheet(item:$analystReport) { item in AIReviewSheet(title:item.title,report:item.report) }
        .sheet(isPresented:$showingDoctor) { if let doctorData { DoctorReportSheet(data:doctorData) } }
        .toolbar {
            ToolbarItemGroup(placement:.automatic) {
                Button { openResearchCanvas() } label: { Label("Research Canvas",systemImage:"macwindow.on.rectangle") }
                    .accessibilityIdentifier("open-research-canvas").help("Open the companion on your other display").keyboardShortcut("r",modifiers:[.command,.shift])
                Button { prepareAnalyst() } label: { Label("AI Analyst",systemImage:"sparkles") }
                    .disabled(preparingAnalyst).accessibilityIdentifier("workspace-ai-review").help("Prepare evidence for this workspace").keyboardShortcut("a",modifiers:[.command,.shift])
                Button { prepareDoctorReport() } label: { Label("Doctor Report",systemImage:"doc.richtext") }
                    .accessibilityIdentifier("doctor-report").help("Scoped doctor PDF and ECG print")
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
                Menu(appState.globalRange.label) {
                    Button("All in scope") { appState.globalRange = .all }
                    Button("Last 7 days") { setRange(days:7) }
                    Button("Last 30 days") { setRange(days:30) }
                    Button("Last 90 days") { setRange(days:90) }
                    Button("Last 365 days") { setRange(days:365) }
                    Divider()
                    Button("Drill: last week") { appState.globalRange = appState.globalRange.drilled(days:7, anchor:latestDay) }
                    Button("Drill: last month") { appState.globalRange = appState.globalRange.drilled(days:30, anchor:latestDay) }
                    Button("Widen by 30 days") { appState.globalRange = appState.globalRange.widened(days:30) }
                    Divider()
                    Button("Custom range…") { showingRange = true }
                    if appState.globalRange.isActive { Button("Clear range") { appState.globalRange = .all } }
                }
                .accessibilityIdentifier("global-date-range")
                .popover(isPresented:$showingRange) {
                    VStack(alignment:.leading, spacing:12) {
                        Text("Custom date range").font(.headline)
                        DatePicker("From", selection:$rangeStart, displayedComponents:.date)
                        DatePicker("Through", selection:$rangeEnd, displayedComponents:.date)
                        HStack {
                            Button("Apply") {
                                let a = LocalDay.key(min(rangeStart,rangeEnd)), b = LocalDay.key(max(rangeStart,rangeEnd))
                                appState.globalRange = GlobalDateRange(startDay:a, endDay:b)
                                showingRange = false
                            }
                            Button("Cancel") { showingRange = false }
                        }
                    }.padding(16).frame(width:300)
                }
                Menu(feed.status) {
                    Button("Connect personal_health_data folder…") { feed.picking = true }
                    Button("Start empty test session…") { testing = true }
                    Button("Refresh now") { feed.start() }
                    Button("Copy daily table for Excel") {
                        // Tab-separated text pastes into Excel columns. The sandbox keeps
                        // user-selected files read-only, so the export goes to the clipboard.
                        guard let snapshot = feed.snapshot else { return }
                        NSPasteboard.general.clearContents()
                        NSPasteboard.general.setString(DailyTable.make(appState.globalRange.snapshot(studyScope.snapshot(snapshot)), decimal: Locale.current.decimalSeparator ?? "."), forType: .string)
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
        .onDisappear { feed.stop(); appState.researchStatus = "Main workspace closed · last snapshot" }
        .onChange(of:feed.revision) { publishResearch() }
        .onChange(of:feed.status) { publishResearch() }
        .onChange(of:studyScope) { publishResearch() }
        .onChange(of:appState.globalRange) { publishResearch() }
        .task {
            // Unit tests own their data. Don't run real export scans alongside the importer benchmarks.
            if hostedUnitTests { return }
            feed.start(container: modelContext.container)
            appState.refreshViewportData(modelContainer: modelContext.container)
            publishResearch()
            if (ProcessInfo.processInfo.environment["PHL_RESEARCH_CANVAS"] == "1" && !TestSession.isolated) || (ProcessInfo.processInfo.environment["PHL_RESEARCH_CANVAS_TEST"] == "1" && TestSession.navigation) {
                try? await Task.sleep(for:.milliseconds(500))
                openResearchCanvas()
            }
        }
    }
    private func publishResearch() {
        appState.researchSnapshot=feed.snapshot.map { appState.globalRange.snapshot($0) }
        appState.researchScope=studyScope
        appState.researchStatus=feed.status
        appState.researchRevision=feed.revision
    }
    private func openResearchCanvas() {
        publishResearch()
        researchWindow.open(appState:appState)
    }

    @ViewBuilder
    private var detail: some View {
        switch appState.workspace {
        case .study:
            StudyDashboard(snapshot:feed.snapshot.map { appState.globalRange.snapshot($0) } ?? HealthSnapshot(series:[:],ecgs:[:]),scope:$studyScope,timeframe:appState.timeframe,feedStatus:feed.status,openResearchCanvas:{ openResearchCanvas() })
        case .overview where !useSnapshot && studyScope == .history:
            OverviewWorkspace()
        case .therapy:
            TherapyDashboard(timeframe:appState.timeframe,scope:studyScope).id(studyScope.rawValue)
        case .overview, .sleep, .cardio, .correlation, .respiratory, .training, .ecg, .space:
            if let snapshot = feed.snapshot {
                let scoped = appState.globalRange.snapshot(studyScope.snapshot(snapshot))
                if studyScope == .study2027 && scoped.series.isEmpty && appState.workspace != .ecg {
                    ContentUnavailableView("No observations in the 2027 study",systemImage:"calendar.badge.clock",description:Text("The study begins January 1. Choose All history in Scope to explore earlier records."))
                } else {
                    HealthTerminal(snapshot:scoped,page:appState.workspace,timeframe:appState.timeframe,scope:studyScope,onAISelection:{ analystSelection = $0 })
                        .id(appState.workspace.rawValue + appState.timeframe.rawValue + studyScope.rawValue + appState.globalRange.label + String(feed.revision))
                }
            } else {
                ContentUnavailableView("No imported data yet", systemImage: "externaldrive", description: Text("Connect the export folder or import a file in Data Ingestion."))
            }
        case .labs:
            BiomarkerDashboard(scope:studyScope,onAISelection:{ analystSelection = $0 }).id(studyScope.rawValue)
        case .blood:
            BloodTestsView(scope:studyScope)
        case .ingestion:
            DataIngestionWorkspace()
        case .alldata:
            AllHealthDataView(timeframe:appState.timeframe,revision:feed.revision,scope:studyScope,onAISelection:{ analystSelection = $0 }).id(studyScope.rawValue)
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
                Section("Disclaimer") {
                    Text(DisclaimerText.long)
                    Button("Show disclaimer banner again") { disclaimerDismissed = false }
                        .disabled(!disclaimerDismissed)
                    Text(disclaimerDismissed ? "Banner dismissed everywhere. The short footer remains." : "Banner is showing.")
                        .foregroundStyle(.secondary)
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


    private var latestDay: String? {
        feed.snapshot?.series.values.flatMap { $0.keys }.max()
    }
    private func setRange(days:Int) {
        appState.globalRange = GlobalDateRange.last(days:days, anchor:latestDay)
    }
    private var sidebarFooter: some View {
        let snapshot = feed.snapshot.map { appState.globalRange.snapshot(studyScope.snapshot($0)) }
        let days = Set(snapshot?.series.values.flatMap { $0.keys } ?? []).count
        return VStack(alignment:.leading, spacing:4) {
            Text(feed.status).font(.caption).bold().lineLimit(2)
            Text("\(snapshot?.series.count ?? 0) series · \(days) observed days · \(snapshot?.ecgs.count ?? 0) ECGs")
                .font(.caption2).foregroundStyle(.secondary)
            Text("\(studyScope.rawValue) · \(appState.globalRange.label)")
                .font(.caption2).foregroundStyle(.secondary)
            DisclaimerFooter()
        }
        .frame(maxWidth:.infinity, alignment:.leading)
        .padding(10)
    }
    private func prepareDoctorReport() {
        let snapshot = feed.snapshot ?? HealthSnapshot(series:[:],ecgs:[:])
        let filtered = appState.globalRange.snapshot(snapshot)
        let scoped = studyScope.snapshot(filtered)
        var rows = [WorkspaceAIReview.LabRow]()
        let records = (try? modelContext.fetch(FetchDescriptor<LabResult>())) ?? []
        rows = records.compactMap { record in
            guard let number = record.value, number.isFinite,
                  [.verified,.unverifiedEntry,.recordedZero].contains(record.dataStatus),
                  studyScope.includes(LocalDay.key(record.collectedAt)),
                  appState.globalRange.includes(LocalDay.key(record.collectedAt)) else { return nil }
            let component = String(record.analyte.split(separator:"|",maxSplits:1).last ?? "")
            return WorkspaceAIReview.LabRow(name:component, unit:record.unit, day:LocalDay.key(record.collectedAt), value:number, verified:record.dataStatus != .unverifiedEntry)
        }.sorted { $0.day < $1.day }
        var supplemental = [String:[String:Double]]()
        if !TestSession.isolated {
            let csv = (try? JSONDecoder().decode([String:[String:Double]].self, from:analystTherapy)) ?? [:]
            supplemental[StudyReview.csvUsage] = csv["Usage"]
            supplemental[StudyReview.csvEvents] = csv["AHI"]
            supplemental["CPAP CSV pressure"] = csv["Pressure"]
            supplemental["CPAP CSV leak"] = csv["Leak"]
            for night in StudyNight.load() where night.recorded {
                supplemental[StudyReview.myAirUsage,default:[:]][night.day] = night.values[0]/60
                supplemental[StudyReview.myAirEvents,default:[:]][night.day] = night.values[1]
                supplemental["myAir pressure",default:[:]][night.day] = night.values[2]
                supplemental["myAir score",default:[:]][night.day] = night.values[8]
                supplemental["myAir seal points",default:[:]][night.day] = night.values[5]
            }
            supplemental = supplemental.mapValues { appState.globalRange.filter($0) }
        }
        let review = StudyReview.build(snapshot:filtered, scope:studyScope, timeframe:.all, supplemental:supplemental)
        let ecgKey = scoped.ecgs.keys.max()
        let labels = ECGContextLabels.read(analystECGLabels)
        doctorData = DoctorReportData(
            scopeLabel: studyScope.rawValue,
            rangeLabel: appState.globalRange.label,
            generated: Date(),
            zone: scoped.dayZone ?? TimeZone.current.identifier,
            review: review,
            labs: rows,
            ecgKey: ecgKey,
            ecgSamples: ecgKey.flatMap { scoped.ecgs[$0] } ?? [],
            ecgClassification: ecgKey.flatMap { scoped.ecgDetails?[$0]?.classification },
            ecgSymptoms: ecgKey.flatMap { scoped.ecgDetails?[$0]?.symptoms },
            ecgContext: ecgKey.map { ECGContextLabels.context($0, in:labels).rawValue },
            seriesCount: scoped.series.count,
            observedDays: Set(scoped.series.values.flatMap { $0.keys }).count,
            ecgCount: scoped.ecgs.count)
        showingDoctor = true
    }
    private func prepareAnalyst() {
        guard !preparingAnalyst else { return }
        preparingAnalyst = true
        let workspace = appState.workspace
        let snapshot = feed.snapshot ?? HealthSnapshot(series:[:],ecgs:[:])
        let scope = studyScope
        let timeframe = appState.timeframe
        let selection = workspace == .library ? WorkspaceAISelection(workspace:.library,definitionID:appState.selectedMetricID) : analystSelection
        let synthetic = TestSession.isolated
        let labels = ECGContextLabels.read(analystECGLabels)
        var rows = [WorkspaceAIReview.LabRow]()
        if workspace == .labs || workspace == .blood {
            let records = (try? modelContext.fetch(FetchDescriptor<LabResult>())) ?? []
            rows = records.compactMap { record in
                guard let number = record.value,number.isFinite,[.verified,.unverifiedEntry,.recordedZero].contains(record.dataStatus),scope.includes(LocalDay.key(record.collectedAt)) else { return nil }
                let component = String(record.analyte.split(separator:"|",maxSplits:1).last ?? "")
                return WorkspaceAIReview.LabRow(name:component,unit:record.unit,day:LocalDay.key(record.collectedAt),value:number,verified:record.dataStatus != .unverifiedEntry)
            }
        }
        var supplemental = [String:[String:Double]]()
        if !synthetic && [.study,.overview,.sleep,.respiratory,.therapy].contains(workspace) {
            let csv = (try? JSONDecoder().decode([String:[String:Double]].self,from:analystTherapy)) ?? [:]
            supplemental[StudyReview.csvUsage] = csv["Usage"]
            supplemental[StudyReview.csvEvents] = csv["AHI"]
            supplemental["CPAP CSV pressure"] = csv["Pressure"]
            supplemental["CPAP CSV leak"] = csv["Leak"]
            for night in StudyNight.load() where night.recorded {
                supplemental[StudyReview.myAirUsage,default:[:]][night.day] = night.values[0]/60
                supplemental[StudyReview.myAirEvents,default:[:]][night.day] = night.values[1]
                supplemental["myAir pressure",default:[:]][night.day] = night.values[2]
                supplemental["myAir score",default:[:]][night.day] = night.values[8]
                supplemental["myAir seal points",default:[:]][night.day] = night.values[5]
            }
        }
        let packetRows = rows, therapy = supplemental
        Task {
            let report = await Task.detached(priority:.userInitiated) {
                WorkspaceAIReview.report(workspace:workspace,snapshot:snapshot,scope:scope,timeframe:timeframe,selection:selection,supplemental:therapy,ecgContexts:labels,labs:packetRows,synthetic:synthetic)
            }.value
            preparingAnalyst = false
            analystReport = AnalystPresentation(title:workspace.title,report:report)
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
