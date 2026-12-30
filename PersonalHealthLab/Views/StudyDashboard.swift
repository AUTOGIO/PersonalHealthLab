// Native SwiftUI and Swift Charts: the clean study front door. AI handoff is user-controlled.
import AppKit
import Charts
import SwiftUI

struct StudyDashboard: View {
    let snapshot:HealthSnapshot
    @Binding var scope:StudyScope
    let timeframe:Timeframe
    let feedStatus:String
    var renderWithoutScroll = false
    @Environment(AppState.self) private var appState
    @AppStorage("therapy-v1") private var therapyData = Data()
    @State private var myAir = StudyNight.load()
    @State private var showingReport = false
    @State private var reportText = ""
    @State private var copied = false

    private let ink = Color(red:0.22,green:0.93,blue:0.84)
    private let panel = Color(red:0.065,green:0.105,blue:0.15)
    private let canvas = Color(red:0.025,green:0.045,blue:0.075)

    private var supplemental:[String:[String:Double]] {
        if TestSession.isolated { return [:] }
        let csv = (try? JSONDecoder().decode([String:[String:Double]].self,from:therapyData)) ?? [:]
        let actual = myAir.filter(\.recorded)
        var usage = [String:Double](), events = [String:Double]()
        for night in actual { usage[night.day] = night.values[0]/60; events[night.day] = night.values[1] }
        return [StudyReview.csvUsage:csv["Usage"] ?? [:],StudyReview.csvEvents:csv["AHI"] ?? [:],
                StudyReview.myAirUsage:usage,StudyReview.myAirEvents:events]
    }

    var body: some View {
        let review = StudyReview.build(snapshot:snapshot,scope:scope,timeframe:timeframe,supplemental:supplemental)
        let content = VStack(alignment:.leading,spacing:22) {
                hero(review)
                HStack(spacing:14) {
                    statusCard("Window",review.from.map { $0+"  →  "+(review.through ?? $0) } ?? "No recorded days",icon:"calendar",tint:ink)
                    statusCard("Evidence",String(review.metrics.filter { !$0.observations.isEmpty }.count)+" of "+String(review.metrics.count)+" series",icon:"chart.bar.xaxis",tint:.cyan)
                    statusCard("Import",feedStatus,icon:"externaldrive.connected.to.line.below",tint:.indigo)
                }
                if !review.hasData {
                    VStack(alignment:.leading,spacing:8) {
                        Label(scope == .study2027 ? "Your 2027 study is ready" : "No recorded data yet",systemImage:"checkmark.seal").font(.title2.bold())
                        Text(scope == .study2027 ? "The study begins January 1. No 2026 readings or synthetic points will enter its charts or baseline." : "Connect your export folder and refresh to see verified daily measurements.")
                            .foregroundStyle(.secondary)
                        if scope == .study2027 { Button("Explore historical measurements") { scope = .history }.buttonStyle(.borderedProminent).tint(ink) }
                    }.frame(maxWidth:.infinity,alignment:.leading).padding(20).background(panel,in:RoundedRectangle(cornerRadius:18))
                }
                Text("Daily evidence").font(.title2.bold())
                Text("Latest recorded value, observed-day average, coverage and prior 28-day baseline. Gaps are not filled.").font(.subheadline).foregroundStyle(.secondary)
                LazyVGrid(columns:[GridItem(.adaptive(minimum:320),spacing:14)],spacing:14) {
                    ForEach(Array(review.metrics.prefix(6).enumerated()),id:\.element.id) { i,metric in
                        metricCard(metric,days:review.days,tint:[ink,.cyan,.purple,.orange,.mint,.blue][i])
                    }
                }
                Text("Therapy evidence").font(.title2.bold())
                Text("CPAP CSV and myAir are separate recorded sources.").font(.subheadline).foregroundStyle(.secondary)
                LazyVGrid(columns:[GridItem(.adaptive(minimum:260),spacing:14)],spacing:14) {
                    ForEach(Array(review.metrics.dropFirst(6).enumerated()),id:\.element.id) { i,metric in
                        metricCard(metric,days:review.days,tint:[.teal,.pink,.indigo,.yellow][i])
                    }
                }
                HStack(alignment:.top,spacing:14) {
                    VStack(alignment:.leading,spacing:12) {
                        Label("Relationships",systemImage:"point.3.connected.trianglepath.dotted").font(.title3.bold())
                        Text("Shared recorded dates only. At least 14 pairs before showing r.").font(.caption).foregroundStyle(.secondary)
                        ForEach(Array(review.relationships.enumerated()),id:\.offset) { _,pair in
                            HStack {
                                Text(pair.name).font(.callout)
                                Spacer()
                                Text("n = \(pair.count)").font(.caption.monospacedDigit()).foregroundStyle(.secondary)
                                Text(pair.coefficient.map { $0.formatted(.number.precision(.fractionLength(2))) } ?? "—").font(.system(.body,design:.monospaced).weight(.semibold)).foregroundStyle(ink)
                            }
                            Divider().opacity(0.28)
                        }
                        Button("Open correlation matrix") { appState.workspace = .correlation }.buttonStyle(.bordered)
                    }.frame(maxWidth:.infinity,alignment:.leading).padding(18).background(panel,in:RoundedRectangle(cornerRadius:18))
                    VStack(alignment:.leading,spacing:12) {
                        Label("AI Analyst",systemImage:"sparkles").font(.title3.bold()).foregroundStyle(ink)
                        Text("Review a prepared evidence packet with ChatGPT or Claude. Statistics are calculated on this Mac; AI receives only what you explicitly copy and share.").font(.callout).foregroundStyle(.secondary)
                        Button {
                            reportText = (TestSession.isolated ? "FAKE • SYNTHETIC SESSION\n" : "") + review.report
                            copied = false
                            showingReport = true
                        } label: {
                            Label("Preview AI review",systemImage:"sparkles.rectangle.stack")
                                .frame(maxWidth:.infinity)
                        }.buttonStyle(.borderedProminent).tint(ink).disabled(!review.hasData).accessibilityIdentifier("study-ai-preview")
                        Button("Open Metal 3D Explorer") { appState.workspace = .space }.buttonStyle(.bordered)
                    }.frame(maxWidth:.infinity,alignment:.leading).padding(18).background(panel,in:RoundedRectangle(cornerRadius:18))
                }
        }.padding(24)
            .foregroundStyle(Color.white)
        Group {
            if renderWithoutScroll { content }
            else { ScrollView { content } }
        }
        .background(canvas)
        .sheet(isPresented:$showingReport) {
            VStack(alignment:.leading,spacing:15) {
                Label("Review before sharing",systemImage:"lock.shield").font(.title2.bold())
                Text("This contains personal health summaries. Nothing has been transmitted. Copy only if you want to share with your chosen AI provider.").foregroundStyle(.secondary)
                ScrollView { Text(reportText).font(.system(.body,design:.monospaced)).textSelection(.enabled).frame(maxWidth:.infinity,alignment:.leading).padding() }
                    .background(canvas,in:RoundedRectangle(cornerRadius:12))
                HStack {
                    Button("Copy report") {
                        NSPasteboard.general.clearContents()
                        NSPasteboard.general.setString(reportText,forType:.string)
                        copied = true
                    }.buttonStyle(.borderedProminent).tint(ink)
                    if copied { Label("Copied",systemImage:"checkmark.circle.fill").foregroundStyle(ink) }
                    Button("Open ChatGPT") { NSWorkspace.shared.open(URL(string:"https://chatgpt.com/")!) }
                    Button("Open Claude") { NSWorkspace.shared.open(URL(string:"https://claude.ai/")!) }
                    Spacer()
                    Button("Done") { showingReport = false }
                }
            }.padding(22).frame(minWidth:730,minHeight:500).foregroundStyle(Color.white).preferredColorScheme(.dark)
        }
    }

    private func hero(_ review:StudyReview) -> some View {
        VStack(alignment:.leading,spacing:13) {
            HStack {
                Label("PERSONAL HEALTH LAB",systemImage:"waveform.path.ecg").font(.system(.caption,design:.monospaced).weight(.semibold)).tracking(3).foregroundStyle(ink)
                Spacer()
                Text(TestSession.isolated ? "FAKE • SYNTHETIC" : "APPLE SILICON · LOCAL ANALYTICS").font(.caption.monospaced()).foregroundStyle(TestSession.isolated ? .orange : .secondary)
            }
            Text(scope == .study2027 ? "2027 / Study" : "Historical review").font(.system(size:46,weight:.bold,design:.rounded)).tracking(-1.5)
            Text(scope == .study2027 ? "A new baseline. Real observations only." : "Explore the observations collected before and during the study.").font(.title3).foregroundStyle(.secondary)
            HStack(spacing:12) {
                HStack(spacing:4) {
                    ForEach(StudyScope.allCases,id:\.self) { item in
                        Button {
                            scope = item
                        } label: {
                            Text(item.rawValue).font(.callout.weight(.semibold))
                                .foregroundStyle(scope == item ? canvas : Color.white.opacity(0.82))
                                .padding(.horizontal,14).padding(.vertical,8)
                                .background(scope == item ? ink : Color.clear,in:RoundedRectangle(cornerRadius:8))
                        }.buttonStyle(.plain).accessibilityAddTraits(scope == item ? .isSelected : []).accessibilityIdentifier(item == .study2027 ? "study-scope-2027" : "study-scope-history")
                    }
                }.padding(4).background(canvas.opacity(0.68),in:RoundedRectangle(cornerRadius:12))
                Button {
                    reportText = (TestSession.isolated ? "FAKE • SYNTHETIC SESSION\n" : "") + review.report
                    copied = false
                    showingReport = true
                } label: {
                    Label("AI review",systemImage:"sparkles").font(.callout.weight(.semibold))
                }.buttonStyle(.borderedProminent).tint(ink).disabled(!review.hasData)
                    .accessibilityIdentifier("study-ai-hero")
                Spacer()
            }
        }.padding(24)
            .background {
                ZStack(alignment:.trailing) {
                    LinearGradient(colors:[Color(red:0.04,green:0.18,blue:0.23),panel,canvas],startPoint:.topLeading,endPoint:.bottomTrailing)
                    Image("DashboardLogo").resizable().scaledToFit().frame(height:200).padding(.trailing,32)
                        .opacity(0.30).accessibilityHidden(true).allowsHitTesting(false)
                }.clipShape(RoundedRectangle(cornerRadius:22))
            }
            .overlay(RoundedRectangle(cornerRadius:22).strokeBorder(ink.opacity(0.24),lineWidth:1))
    }
    private func statusCard(_ title:String,_ value:String,icon:String,tint:Color) -> some View {
        VStack(alignment:.leading,spacing:8) {
            Label(title,systemImage:icon).font(.caption.weight(.semibold)).foregroundStyle(tint)
            Text(value).font(.headline.monospacedDigit()).lineLimit(2)
        }.padding(18).frame(maxWidth:.infinity,alignment:.leading).background(panel,in:RoundedRectangle(cornerRadius:15))
    }

    private struct Point:Identifiable {
        let date:Date
        let value:Double
        let segment:Int
        var id:Date { date }
    }

    private func metricCard(_ metric:StudyReview.Metric,days:Int,tint:Color) -> some View {
        let ordered = metric.observations.keys.sorted()
        let points:[Point] = {
            var last:Date?, segment = 0, result = [Point]()
            for day in ordered {
                guard let date = StudyScope.date(day),let value = metric.observations[day] else { continue }
                if let last,Calendar.current.dateComponents([.day],from:last,to:date).day != 1 { segment += 1 }
                result.append(Point(date:date,value:value,segment:segment)); last = date
            }
            return result
        }()
        let coverage = StoreSnapshot.coveragePercent(observed:ordered.count,days:days)
        let summary = metric.summary
        let low = points.map(\.value).min() ?? 0
        let high = points.map(\.value).max() ?? 1
        let padding = max(0.1,(high-low)*0.18,abs((high+low)/2)*0.008)
        return VStack(alignment:.leading,spacing:11) {
            HStack {
                Text(metric.name).font(.headline)
                Spacer()
                Circle().fill(points.isEmpty ? Color.gray : tint).frame(width:7,height:7)
            }
            HStack(alignment:.firstTextBaseline,spacing:4) {
                Text(metric.latest.map { $0.formatted(.number.precision(.fractionLength(0...1))) } ?? "—")
                    .font(.system(size:31,weight:.semibold,design:.rounded)).monospacedDigit().foregroundStyle(tint)
                Text(metric.unit).font(.subheadline).foregroundStyle(.secondary)
            }
            Text(metric.source).font(.caption).foregroundStyle(.secondary).lineLimit(2)
            Text(metric.latestDay.map { "Recorded "+$0 } ?? "No observation").font(.caption.monospacedDigit()).foregroundStyle(.secondary)
            if points.isEmpty {
                RoundedRectangle(cornerRadius:10).fill(canvas.opacity(0.8))
                    .overlay(Text("Awaiting recorded data").font(.caption).foregroundStyle(.secondary)).frame(height:100)
            } else {
                Chart(points) { point in
                    LineMark(x:.value("Date",point.date),y:.value(metric.unit,point.value),series:.value("Continuous segment",point.segment))
                        .foregroundStyle(tint).lineStyle(StrokeStyle(lineWidth:2))
                    PointMark(x:.value("Date",point.date),y:.value(metric.unit,point.value)).foregroundStyle(tint).symbolSize(15)
                    if let mean = summary?.mean, let first = points.first, point.id == first.id {
                        RuleMark(y:.value("Observed mean",mean)).lineStyle(StrokeStyle(lineWidth:1,dash:[4,4])).foregroundStyle(.secondary)
                    }
                }.chartYScale(domain:(low-padding)...(high+padding))
                    .chartXAxis {
                        AxisMarks(values:.automatic(desiredCount:4)) {
                            AxisGridLine().foregroundStyle(Color.white.opacity(0.07))
                            AxisValueLabel().foregroundStyle(Color.white.opacity(0.6))
                        }
                    }
                    .chartYAxis {
                        AxisMarks(position:.trailing,values:.automatic(desiredCount:3)) {
                            AxisGridLine().foregroundStyle(Color.white.opacity(0.07))
                            AxisValueLabel().foregroundStyle(Color.white.opacity(0.6))
                        }
                    }.frame(height:114)
                    .accessibilityLabel(metric.name+" recorded daily values")
            }
            HStack {
                Text("Mean "+(summary.map { $0.mean.formatted(.number.precision(.fractionLength(0...1))) } ?? "—")).font(.caption.monospacedDigit())
                Spacer()
                Text("\(ordered.count)/\(days) days").font(.caption.monospacedDigit()).foregroundStyle(.secondary)
            }
            GeometryReader { proxy in
                ZStack(alignment:.leading) {
                    Capsule().fill(Color.white.opacity(0.08))
                    Capsule().fill(tint.opacity(0.82)).frame(width:proxy.size.width*CGFloat(coverage)/100)
                }
            }.frame(height:5).accessibilityLabel("Coverage").accessibilityValue("\(coverage) percent")
            if let base = metric.baseline, base.count >= 7, let latest = metric.latest {
                let delta = latest-base.mean
                Text("vs prior 28d  "+delta.formatted(.number.sign(strategy:.always()).precision(.fractionLength(1)))+"  "+metric.unit+"  · n="+String(base.count)).font(.caption.monospacedDigit()).foregroundStyle(.secondary)
            } else {
                Text("Baseline building · \(metric.baseline?.count ?? 0)/7 observed days").font(.caption).foregroundStyle(.secondary)
            }
        }.padding(16).frame(maxWidth:.infinity,alignment:.leading)
            .background(panel,in:RoundedRectangle(cornerRadius:16))
            .overlay(RoundedRectangle(cornerRadius:16).strokeBorder(tint.opacity(0.15),lineWidth:1))
    }
}
