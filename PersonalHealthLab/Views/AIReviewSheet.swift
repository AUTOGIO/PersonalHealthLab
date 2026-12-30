import AppKit
import SwiftUI

struct AIReviewSheet: View {
    let title:String
    let report:String
    @Environment(\.dismiss) private var dismiss
    @State private var copied = false
    private let ink = Color(red:0.22,green:0.93,blue:0.84)
    private let canvas = Color(red:0.025,green:0.045,blue:0.075)
    var body: some View {
        VStack(alignment:.leading,spacing:15) {
            Label("AI Analyst • "+title,systemImage:"sparkles").font(.title2.bold()).foregroundStyle(ink)
            Text("Review before sharing. This report may contain personal health summaries. Nothing has been transmitted. Copy only if you want to share with your chosen AI provider.").foregroundStyle(.secondary)
            ScrollView { Text(report).font(.system(.body,design:.monospaced)).textSelection(.enabled).frame(maxWidth:.infinity,alignment:.leading).padding() }
                .background(canvas,in:RoundedRectangle(cornerRadius:12)).accessibilityIdentifier("ai-review-report")
            HStack {
                Button("Copy report") {
                    NSPasteboard.general.clearContents()
                    NSPasteboard.general.setString(report,forType:.string)
                    copied = true
                }.buttonStyle(.borderedProminent).tint(ink)
                if copied { Label("Copied",systemImage:"checkmark.circle.fill").foregroundStyle(ink) }
                Button("Open ChatGPT") { NSWorkspace.shared.open(URL(string:"https://chatgpt.com/")!) }
                Button("Open Claude") { NSWorkspace.shared.open(URL(string:"https://claude.ai/")!) }
                Spacer()
                Button("Done") { dismiss() }.keyboardShortcut(.cancelAction)
            }
        }.padding(22).frame(minWidth:730,minHeight:500).foregroundStyle(Color.white).preferredColorScheme(.dark)
    }
}
