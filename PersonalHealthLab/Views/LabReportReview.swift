import SwiftUI
import SwiftData

@MainActor enum LabBatch {
    enum Failure: LocalizedError {
        case invalid, duplicate, empty
        var errorDescription:String? {
            switch self {
            case .empty: "Check at least one reviewed result."
            case .invalid: "Review the selected rows before saving."
            case .duplicate: "A selected test and component already has a result on this date. Uncheck it or edit the saved result in Blood Tests."
            }
        }
    }
    static func duplicate(_ row:LabDraft, in rows:[LabDraft], existing:[LabResult]) -> Bool {
        guard let day = row.day, !row.test.isEmpty else { return false }
        return existing.contains { $0.analyte.localizedCaseInsensitiveCompare(row.analyte) == .orderedSame && Calendar.current.isDate($0.collectedAt,inSameDayAs:day) }
            || rows.contains { $0.id != row.id && $0.checked && $0.day == day && $0.analyte.localizedCaseInsensitiveCompare(row.analyte) == .orderedSame }
    }
    static func save(_ drafts:[LabDraft], tests:[String], container:ModelContainer) throws {
        let chosen = drafts.filter(\.checked)
        guard !chosen.isEmpty else { throw Failure.empty }
        let context = ModelContext(container)
        context.autosaveEnabled = false
        let existing = try context.fetch(FetchDescriptor<LabResult>())
        var records = [LabResult]()
        for row in chosen {
            guard tests.contains(row.test), row.problem == nil, let day = row.day, let value = LabOrder.number(row.value) else { throw Failure.invalid }
            guard !duplicate(row,in:chosen,existing:existing) else { throw Failure.duplicate }
            records.append(LabResult(analyte:row.analyte,value:value,unit:row.cleanUnit,collectedAt:day,dataStatus:.unverifiedEntry))
        }
        for record in records { context.insert(record) }
        try context.save()
    }
}

struct LabReportReview:View {
    let urls:[URL]
    let tests:[String]
    let saved:(String,Int) -> Void
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var context
    @Query private var existing:[LabResult]
    @State private var pages = [ReportPage]()
    @State private var rows = [LabDraft]()
    @State private var page = 0
    @State private var progress = 1
    @State private var zoom = 1.0
    @State private var showText = false
    @State private var failure = ""
    @State private var saveError = ""
    @State private var discard = false
    @State private var saving = false
    private var chosen:[LabDraft] { rows.filter(\.checked) }
    private var ready: Bool {
        !chosen.isEmpty && chosen.allSatisfy { $0.problem == nil && !LabBatch.duplicate($0,in:rows,existing:existing) }
    }
    var body: some View {
        VStack(alignment:.leading,spacing:12) {
            HStack {
                Label("Review blood test results",systemImage:"doc.text.viewfinder").font(.title2.bold())
                Spacer()
                Label("On this Mac",systemImage:"lock").foregroundStyle(.mint)
            }
            if !failure.isEmpty {
                ContentUnavailableView("Import unavailable",systemImage:"doc.badge.ellipsis",description:Text(failure))
            } else if pages.isEmpty {
                ProgressView("Reading page \(progress) with Apple Vision…").frame(maxWidth:.infinity,maxHeight:.infinity)
            } else {
                Text("Check the patient, test, numeric result, unit and collection date against the original. Select only rows you have verified.").foregroundStyle(.secondary)
                HStack(alignment:.top,spacing:14) {
                    preview.frame(minWidth:340,maxWidth:.infinity)
                    Divider()
                    VStack(alignment:.leading,spacing:10) {
                        HStack {
                            Text("Page \(page+1) · \(rows.filter { $0.page == page }.count) drafts").font(.headline)
                            Spacer()
                            Button("Add missing result") {
                                rows.insert(LabDraft(page:page,evidence:"Manual correction",date:LabReportParser.collectionDate(pages[page].lines)),at:0)
                            }
                        }
                        Text("DD/MM/YYYY • Decimal comma or point • No thousands separators. Exclude results marked < or >.").font(.caption).foregroundStyle(.secondary)
                        ScrollView {
                            LazyVStack(alignment:.leading,spacing:12) {
                                if !rows.contains(where:{ $0.page == page }) {
                                    Text("No numeric results recognized here. Compare the page with the extracted text. You can add a row manually, or move to another page.").padding()
                                }
                                ForEach($rows) { $row in
                                    if row.page == page {
                                        LabReviewRow(row:$row,tests:tests,duplicate:LabBatch.duplicate(row,in:rows,existing:existing))
                                    }
                                }
                            }
                        }.id(page)
                    }.frame(width:450)
                }
            }
            Divider()
            if !saveError.isEmpty { Text(saveError).foregroundStyle(.orange) }
            HStack {
                Button("Cancel") { if rows.isEmpty { dismiss() } else { discard = true } }.keyboardShortcut(.cancelAction)
                Spacer()
                if !pages.isEmpty {
                    Text("\(chosen.count) checked across \(pages.count) pages").monospacedDigit()
                    Button("Save reviewed results") { save() }
                        .buttonStyle(.borderedProminent).disabled(!ready || saving)
                }
            }
        }
        .padding(18).frame(minWidth:890,idealWidth:1070,minHeight:530,idealHeight:690)
        .interactiveDismissDisabled()
        .confirmationDialog("Discard all unsaved results?",isPresented:$discard) {
            Button("Discard drafts",role:.destructive) { dismiss() }
        }
        .task {
            do {
                let scanned = try await LabReportReader.read(urls) { n in
                    await MainActor.run { progress = n }
                }
                try Task.checkCancellation()
                rows = scanned.flatMap { LabReportParser.parse($0.lines,page:$0.id,tests:tests) }
                pages = scanned
            } catch is CancellationError {} catch { failure = error.localizedDescription }
        }
    }
    private var preview:some View {
        VStack(alignment:.leading,spacing:8) {
            HStack {
                Button { page -= 1 } label:{ Image(systemName:"chevron.left") }.disabled(page == 0).accessibilityLabel("Previous page")
                Picker("Page",selection:$page) {
                    ForEach(pages) { item in
                        Text("\(item.id+1) · \(item.title) · \(rows.filter { $0.page == item.id && $0.checked }.count) checked").tag(item.id)
                    }
                }.labelsHidden()
                Button { page += 1 } label:{ Image(systemName:"chevron.right") }.disabled(page+1 == pages.count).accessibilityLabel("Next page")
            }
            HStack {
                Picker("Source",selection:$showText) {
                    Text("Original").tag(false)
                    Text("Vision text").tag(true)
                }.pickerStyle(.segmented).labelsHidden().frame(width:180)
                if !showText { Slider(value:$zoom,in:1...4).accessibilityLabel("Zoom source page") }
            }
            if showText {
                ScrollView { Text(pages[page].lines.joined(separator:"\n")).textSelection(.enabled).frame(maxWidth:.infinity,alignment:.leading) }
            } else {
                GeometryReader { geo in
                    ScrollView([.horizontal,.vertical]) {
                        Image(decorative:pages[page].image,scale:1).resizable().scaledToFit()
                            .frame(width:geo.size.width*zoom)
                    }
                }
            }
        }.id(page)
    }
    private func save() {
        guard ready, !saving, let first = chosen.first else { return }
        saving = true
        do {
            try LabBatch.save(rows,tests:tests,container:context.container)
            saved(first.test,chosen.count)
            dismiss()
        } catch { saveError = error.localizedDescription; saving = false }
    }
}

private struct LabReviewRow:View {
    @Binding var row:LabDraft
    let tests:[String]
    let duplicate:Bool
    var body:some View {
        VStack(alignment:.leading,spacing:8) {
            Text(row.evidence).font(.caption).foregroundStyle(.secondary).textSelection(.enabled)
            Picker("Test",selection:$row.test) {
                Text("Choose matching test").tag("")
                ForEach(tests,id:\.self) { Text(String($0.dropFirst(9))).tag($0) }
            }
            if row.isPanel { TextField("Component on report",text:$row.component) }
            HStack {
                field("Result",text:$row.value)
                field("Unit",text:$row.unit)
                field("Collection date",text:$row.date)
            }
            if row.value.range(of:#"[.,]\d{3}$"#,options:.regularExpression) != nil {
                Text("Check the separator. A comma or point is treated as a decimal.").font(.caption).foregroundStyle(.orange)
            }
            if let issue = row.problem { Text(issue).font(.caption).foregroundStyle(.orange) }
            if duplicate { Text("Duplicate component and day • check existing entries and other pages.").font(.caption).foregroundStyle(.orange) }
            Toggle("Reviewed • include in save",isOn:$row.checked).toggleStyle(.checkbox)
                .disabled(!row.checked && (row.problem != nil || duplicate))
        }.textFieldStyle(.roundedBorder).padding(12)
            .background(row.checked ? Color.mint.opacity(0.1) : Color.secondary.opacity(0.09),in:RoundedRectangle(cornerRadius:12))
            .onChange(of:[row.test,row.component,row.unit,row.value,row.date]) { row.checked = false }
            .onChange(of:row.test) { row.component = "" }
    }
    private func field(_ title:String,text:Binding<String>) -> some View {
        VStack(alignment:.leading) {
            Text(title).font(.caption)
            TextField(title,text:text).labelsHidden()
        }
    }
}
