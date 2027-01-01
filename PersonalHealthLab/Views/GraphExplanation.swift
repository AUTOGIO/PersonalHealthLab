import SwiftUI

/// Build summaries on demand so scrolling a dashboard doesn't recalculate every chart.
struct GraphExplanation: View {
    let title:String
    let fake:Bool
    let details:()->String
    @State private var showing = false

    init(_ title:String, fake:Bool = false, details:@escaping ()->String) {
        self.title = title
        self.fake = fake || TestSession.navigation
        self.details = details
    }

    var body:some View {
        Button("Explain this graph") { showing = true }
            .controlSize(.small).buttonStyle(.bordered).tint(.cyan)
            .accessibilityIdentifier("explain-" + title)
            .accessibilityHint("Describe " + title)
            .popover(isPresented:$showing) {
                VStack(alignment:.leading,spacing:12) {
                    HStack {
                        Text(title).font(.title3.bold())
                        Spacer()
                        Button("Done") { showing = false }.keyboardShortcut(.cancelAction)
                    }
                    if fake { Label("FAKE • Synthetic example",systemImage:"exclamationmark.triangle").foregroundStyle(.orange) }
                    ScrollView {
                        Text(details()).accessibilityIdentifier("graph-reading").textSelection(.enabled).font(.body).lineSpacing(3)
                            .fixedSize(horizontal:false,vertical:true)
                            .frame(maxWidth:.infinity,alignment:.leading)
                    }.frame(maxHeight:420)
                }.padding(18).frame(width:420).preferredColorScheme(.dark)
            }
    }
}

enum GraphReading {
    static func number(_ v:Double) -> String {
        v.formatted(.number.precision(.significantDigits(1...4)))
    }
    static func stats(_ data:[Double],_ unit:String) -> String {
        let valid = data.filter(\.isFinite)
        guard let summary = HealthStatistics.summary(valid) else { return "No observations in this view." }
        if valid.count == 1 { return "One value • \(number(summary.mean)) \(unit). No trend to compare." }
        return "\(valid.count) values • \(number(summary.minimum))–\(number(summary.maximum)) \(unit) • mean \(number(summary.mean)) \(unit)."
    }
    static func daily(_ name:String,_ map:[Date:Double],_ focus:Date? = nil, unit:String? = nil) -> String {
        let days = map.keys.sorted()
        let resolved = unit ?? (HealthSnapshot.units[name] ?? "")
        var text = name + " • " + stats(Array(map.values),resolved)
        if let a = days.first, let b = days.last, a != b, let x = map[a], let y = map[b] {
            text += "\n\(a.formatted(date:.abbreviated,time:.omitted)) → \(b.formatted(date:.abbreviated,time:.omitted)) • \(number(x)) → \(number(y)) \(resolved)."
        }
        if let focus {
            text += "\n\(focus.formatted(date:.abbreviated,time:.omitted)) • " + (map[focus].map { number($0) + " " + resolved } ?? "no value")
        }
        return text + "\n\n" + FeynmanNotes.metric(name)
    }
    static func correlation(_ r:Double?,_ n:Int) -> String {
        let note = "\n\n" + FeynmanNotes.chart(.correlation)
        guard let r, r.isFinite else { return "\(n) pairs. A correlation needs at least three pairs and variation in both series." + note }
        let direction = r > 0 ? "Higher X tended to occur with higher Y." : r < 0 ? "Higher X tended to occur with lower Y." : "No linear association in these pairs."
        return "\(n) pairs • Pearson r = \(number(r)). \(direction) Values near zero indicate little linear association. Association does not establish cause." + note
    }
    static func surface(_ axes:[String],_ days:[Date],_ maps:[[Date:Double]], units:[String:String] = [:]) -> String {
        guard !days.isEmpty else {
            return "No shared dates for " + axes.joined(separator:", ") + ". A point requires all three readings on the same day. Try a longer period or another combination.\n\n" + FeynmanNotes.chart(.landscape)
        }
        let lines = axes.indices.map { i in
            ["X","Y","Z"][i] + " • " + axes[i] + "\n" + stats(days.compactMap { maps[i][$0] }, units[axes[i]] ?? HealthSnapshot.units[axes[i]] ?? "")
        }
        let guide = days.count < 3 ? "Fewer than three matched days. Only points are available." : "On Metal, the mesh estimates between and beyond samples. Fading marks sparse regions. Switch to Points for inputs alone."
        return "\(days.count) shared days. Each white point combines three values from one date. Height represents \(axes[2]).\n\n" + lines.joined(separator:"\n\n") + "\n\nAxes scale independently. " + guide + "\n\n" + FeynmanNotes.chart(.landscape)
    }
}
