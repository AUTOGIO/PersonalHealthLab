import SwiftUI
import SwiftData

struct ScaledWorkspace<Content:View>: View {
    let percent:Int
    @ViewBuilder var content: () -> Content
    var body: some View {
        let scale = CGFloat(min(150,max(80,percent))) / 100
        GeometryReader { geo in
            ScrollView(.horizontal) {
                content()
                    .frame(width:max(830,geo.size.width/scale),height:geo.size.height/scale)
                    .scaleEffect(scale,anchor:.topLeading)
                    .frame(width:max(830*scale,geo.size.width),height:geo.size.height,alignment:.topLeading)
            }
        }
    }
}

struct ImportSandbox: View {
    let percent:Int
    @Environment(\.dismiss) private var dismiss
    @State private var session = AppState()
    @State private var container:ModelContainer?
    @State private var failed = false
    @State private var inspecting = false

    var body:some View {
        VStack(spacing:12) {
            HStack {
                Label("Temporary test • in memory",systemImage:"testtube.2").font(.headline).foregroundStyle(.orange)
                Spacer()
                if session.usingImportedData {
                    Button(inspecting ? "Import history" : "View heart charts") { inspecting.toggle() }
                }
                Button("Start over") { reset() }.disabled(session.isImporting)
                Button("Done") { dismiss() }.disabled(session.isImporting)
            }
            Text("Only this session’s imports appear here. Start over or Done discards them. Your saved data stays intact.")
                .frame(maxWidth:.infinity,alignment:.leading)
            if let container {
                ScaledWorkspace(percent:percent) {
                    Group {
                        if inspecting { OverviewWorkspace() }
                        else { DataIngestionWorkspace() }
                    }.modelContainer(container).environment(session).id(ObjectIdentifier(container))
                }
            } else if failed {
                ContentUnavailableView("Unable to create temporary database",systemImage:"exclamationmark.triangle")
            } else { ProgressView() }
        }.padding().frame(minWidth:820,idealWidth:960,minHeight:480,idealHeight:620)
            .interactiveDismissDisabled(session.isImporting)
            .onAppear { if container == nil { reset() } }
    }
    private func reset() {
        inspecting = false
        session = AppState()
        container = try? HealthLabStore.makeContainer(inMemory:true)
        failed = container == nil
    }
}
