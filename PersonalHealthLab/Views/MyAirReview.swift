// Layer: Views — review sheet for myAir screenshots. Nothing is saved until a night is checked.

import os
import SwiftUI

extension StudyNight {
    static let logger = Logger(subsystem:"local.healthlab.PersonalHealthLab",category:"myAir")
    enum Failure: LocalizedError {
        case empty, invalid, duplicate, unreadable
        var errorDescription: String? {
            switch self {
            case .empty: "Check at least one reviewed night."
            case .invalid: "Review the checked nights before saving."
            case .duplicate: "A checked night is already saved or appears twice. Uncheck it and save again."
            case .unreadable: "The saved myAir file could not be read, so nothing was changed."
            }
        }
    }

    /// Why this draft repeats a saved or checked night. Nil means it does not.
    static func duplicate(_ draft:NightDraft, in drafts:[NightDraft], existing:[StudyNight]) -> String? {
        let saved = existing.filter(\.recorded)
        if let day = draft.day, saved.contains(where:{ $0.day == day }) { return "\(day) is already saved." }
        if let values = draft.values, let match = saved.first(where:{ $0.values == values }) { return "The same nine values are already saved for \(match.day)." }
        for other in drafts where other.id != draft.id && other.checked {
            if let day = draft.day, other.day == day { return "Another checked picture uses \(day)." }
            if let values = draft.values, other.values == values { return "Another checked picture shows the same night." }
        }
        return nil
    }

    /// Adds the checked drafts in one atomic write. A generated night on the same day gives way to the recorded one.
    @discardableResult
    static func save(_ drafts:[NightDraft], to url:URL) throws -> Int {
        let chosen = drafts.filter(\.checked)
        guard !chosen.isEmpty else { throw Failure.empty }
        var rows = try stored(at:url)
        for draft in chosen {
            guard draft.problem == nil, let day = draft.day, let values = draft.values else { throw Failure.invalid }
            guard duplicate(draft,in:chosen,existing:rows.nights) == nil else { throw Failure.duplicate }
            rows.raw.removeAll { $0["day"] as? String == day }
            rows.raw.append(["day":day,"anchor":day,"values":values,"seal":draft.seal.trimmingCharacters(in:.whitespaces)])
        }
        try write(rows.raw,to:url)
        logger.info("Saved \(chosen.count) reviewed myAir nights")
        return chosen.count
    }

    /// Removes a recorded night and the generated nights based on it.
    static func delete(_ day:String, from url:URL) throws {
        var rows = try stored(at:url)
        rows.raw.removeAll { $0["anchor"] as? String == day }
        try write(rows.raw,to:url)
    }

    /// Raw rows are kept so that keys this version does not know survive a rewrite.
    private static func stored(at url:URL) throws -> (raw:[[String:Any]],nights:[StudyNight]) {
        guard FileManager.default.fileExists(atPath:url.path) else { return ([],[]) }
        guard let data = try? Data(contentsOf:url), let nights = decode(data),
              let raw = try? JSONSerialization.jsonObject(with:data) as? [[String:Any]] else { throw Failure.unreadable }
        return (raw,nights)
    }
    private static func write(_ rows:[[String:Any]], to url:URL) throws {
        let sorted = rows.sorted { ($0["day"] as? String ?? "") < ($1["day"] as? String ?? "") }
        try JSONSerialization.data(withJSONObject:sorted,options:[.prettyPrinted,.sortedKeys]).write(to:url,options:.atomic)
    }
}

struct MyAirReview: View {
    let urls: [URL]
    let existing: [StudyNight]
    let saved: (Int) -> Void
    @Environment(\.dismiss) private var dismiss
    @State private var pages = [ReportPage]()
    @State private var drafts = [NightDraft]()
    @State private var progress = 1
    @State private var failure = ""
    @State private var saveError = ""
    @State private var discard = false
    private var chosen: [NightDraft] { drafts.filter(\.checked) }
    private var ready: Bool {
        !chosen.isEmpty && chosen.allSatisfy { $0.problem == nil && StudyNight.duplicate($0,in:drafts,existing:existing) == nil }
    }
    var body: some View {
        VStack(alignment:.leading,spacing:12) {
            HStack {
                Label("Review myAir nights",systemImage:"moon.zzz").font(.title2.bold()).accessibilityIdentifier("myair-review")
                Spacer()
                Label("On this Mac",systemImage:"lock").foregroundStyle(.mint)
            }
            if !failure.isEmpty {
                ContentUnavailableView("Import unavailable",systemImage:"photo.badge.exclamationmark",description:Text(failure))
            } else if pages.isEmpty {
                ProgressView("Reading picture \(progress) of \(urls.count) with Apple Vision…").frame(maxWidth:.infinity,maxHeight:.infinity)
            } else {
                Text("Compare each number with its picture. The date is filled in only when myAir's own date is visible. Use the date myAir shows for the night.").foregroundStyle(.secondary)
                ScrollView {
                    LazyVStack(spacing:12) {
                        ForEach($drafts) { $draft in
                            NightReviewRow(draft:$draft,page:pages[draft.page],duplicate:StudyNight.duplicate(draft,in:drafts,existing:existing))
                        }
                    }
                }
            }
            Divider()
            if !saveError.isEmpty { Text(saveError).foregroundStyle(.orange) }
            HStack {
                Button("Cancel") { if drafts.isEmpty { dismiss() } else { discard = true } }.keyboardShortcut(.cancelAction)
                Spacer()
                if !pages.isEmpty {
                    Text("\(chosen.count) of \(drafts.count) checked").monospacedDigit()
                    Button("Save reviewed nights") {
                        do {
                            saved(try StudyNight.save(drafts,to:StudyNight.fileURL))
                            dismiss()
                        } catch { saveError = error.localizedDescription }
                    }.buttonStyle(.borderedProminent).disabled(!ready)
                }
            }
        }
        .padding(18).frame(minWidth:820,idealWidth:940,minHeight:530,idealHeight:720)
        .interactiveDismissDisabled()
        .confirmationDialog("Discard all unsaved nights?",isPresented:$discard) {
            Button("Discard drafts",role:.destructive) { dismiss() }
        }
        .task {
            do {
                let scanned = try await LabReportReader.read(urls) { n in
                    await MainActor.run { progress = n }
                }
                try Task.checkCancellation()
                drafts = scanned.map { MyAirReader.parse($0.lines,page:$0.id) }
                pages = scanned
            } catch is CancellationError {} catch { failure = error.localizedDescription }
        }
    }
}

private struct NightReviewRow: View {
    @Binding var draft: NightDraft
    let page: ReportPage
    let duplicate: String?
    var body: some View {
        HStack(alignment:.top,spacing:16) {
            Image(decorative:page.image,scale:1).resizable().scaledToFit().frame(width:270)
            VStack(alignment:.leading,spacing:10) {
                Text(page.title).font(.caption).foregroundStyle(.secondary).textSelection(.enabled)
                HStack(alignment:.bottom) {
                    field("Night date · YYYY-MM-DD",text:$draft.date).frame(width:170)
                    if let day = draft.day { Text(weekday(day)).foregroundStyle(.secondary) }
                }
                LazyVGrid(columns:[GridItem(.adaptive(minimum:115))],alignment:.leading,spacing:10) {
                    ForEach(NightDraft.labels.indices,id:\.self) { i in field(NightDraft.labels[i],text:$draft.fields[i]) }
                    field("Mask seal word",text:$draft.seal)
                }
                if let problem = draft.problem { Text(problem).font(.caption).foregroundStyle(.orange) }
                if let warning = draft.sumWarning { Text(warning).font(.caption).foregroundStyle(.orange) }
                if let duplicate { Text(duplicate).font(.caption).foregroundStyle(.orange) }
                Toggle("Reviewed • include in save",isOn:$draft.checked).toggleStyle(.checkbox)
                    .disabled(!draft.checked && (draft.problem != nil || duplicate != nil))
            }.textFieldStyle(.roundedBorder)
        }
        .padding(12).frame(maxWidth:.infinity,alignment:.leading)
        .background(draft.checked ? Color.mint.opacity(0.1) : Color.secondary.opacity(0.09),in:RoundedRectangle(cornerRadius:12))
        .onChange(of:draft.fields + [draft.date,draft.seal]) { draft.checked = false }
    }
    private func weekday(_ day:String) -> String {
        let parts = day.split(separator:"-").compactMap { Int($0) }
        return Calendar(identifier:.gregorian).date(from:DateComponents(year:parts[0],month:parts[1],day:parts[2]))?
            .formatted(.dateTime.weekday(.wide)) ?? ""
    }
    private func field(_ title:String,text:Binding<String>) -> some View {
        VStack(alignment:.leading) {
            Text(title).font(.caption)
            TextField(title,text:text).labelsHidden()
        }
    }
}
