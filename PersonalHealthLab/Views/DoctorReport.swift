// Doctor PDF + clinical ECG print. Scoped export only — never the whole database.
// Sandbox keeps user-selected files read-only, so PDFs are written to the app
// container and revealed in Finder; printing uses the system print panel
// (which also offers Save as PDF).
import AppKit
import PDFKit
import SwiftUI
import os

nonisolated struct DoctorReportData: Sendable {
    var scopeLabel: String
    var rangeLabel: String
    var generated: Date
    var zone: String
    var review: StudyReview
    var labs: [WorkspaceAIReview.LabRow]
    var ecgKey: String?
    var ecgSamples: [Double]
    var ecgClassification: String?
    var ecgSymptoms: String?
    var ecgContext: String?
    var seriesCount: Int
    var observedDays: Int
    var ecgCount: Int
}

/// Clinical ECG geometry: 25 mm/s paper speed, 10 mm/mV gain.
nonisolated enum ECGPrintGeometry {
    static let pointsPerMillimeter = 72.0 / 25.4
    static let pointsPerSecond = 25.0 * pointsPerMillimeter   // 25 mm/s
    static let pointsPerMillivolt = 10.0 * pointsPerMillimeter // 10 mm/mV
    static let sampleRate = 512.0

    static func secondsPerRow(widthPoints: Double) -> Double { widthPoints / pointsPerSecond }
    static func rowCount(sampleCount: Int, widthPoints: Double) -> Int {
        guard sampleCount > 0 else { return 0 }
        let perRow = max(1, Int(secondsPerRow(widthPoints: widthPoints) * sampleRate))
        return (sampleCount + perRow - 1) / perRow
    }
    /// 1 mV calibration pulse, 200 ms wide, drawn at the start of the first row.
    static func calibrationPulse(origin: CGPoint) -> [CGPoint] {
        let w = 0.2 * pointsPerSecond, h = pointsPerMillivolt
        return [origin,
                CGPoint(x: origin.x + 4, y: origin.y),
                CGPoint(x: origin.x + 4, y: origin.y - h),
                CGPoint(x: origin.x + 4 + w, y: origin.y - h),
                CGPoint(x: origin.x + 4 + w, y: origin.y),
                CGPoint(x: origin.x + 8 + w, y: origin.y)]
    }
}

@MainActor
enum DoctorReportPDF {
    private static let logger = Logger(subsystem: "local.healthlab.PersonalHealthLab", category: "doctor-report")
    static let portrait = CGSize(width: 595, height: 842)   // A4
    static let landscape = CGSize(width: 842, height: 595)  // A4 landscape

    static func make(data: DoctorReportData, includeECG: Bool, includeSymptoms: Bool) -> Data? {
        var pages: [(CGSize, AnyView)] = []
        pages.append((portrait, AnyView(DoctorSummaryPage(data: data, page: 1))))
        if !data.labs.isEmpty {
            pages.append((portrait, AnyView(DoctorLabsPage(data: data, page: pages.count + 1))))
        }
        if includeECG, !data.ecgSamples.isEmpty {
            pages.append((landscape, AnyView(DoctorECGPage(data: data, includeSymptoms: includeSymptoms, page: pages.count + 1))))
        }
        let pdf = NSMutableData()
        guard let consumer = CGDataConsumer(data: pdf as CFMutableData) else { return nil }
        var mediaBox = CGRect(origin: .zero, size: portrait)
        guard let context = CGContext(consumer: consumer, mediaBox: &mediaBox, nil) else { return nil }
        for (size, view) in pages {
            var box = CGRect(origin: .zero, size: size)
            context.beginPage(mediaBox: &box)
            let renderer = ImageRenderer(content: view.frame(width: size.width, height: size.height))
            renderer.scale = 3
            if let image = renderer.cgImage {
                context.draw(image, in: box)
            }
            context.endPage()
        }
        context.closePDF()
        logger.info("Doctor report PDF rendered, \(pages.count) pages")
        return pdf as Data
    }

    static func save(_ data: Data) throws -> URL {
        let base = try FileManager.default.url(for: .documentDirectory, in: .userDomainMask, appropriateFor: nil, create: true)
        let folder = base.appendingPathComponent("DoctorReports", isDirectory: true)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let stamp = ISO8601DateFormatter().string(from: Date()).replacingOccurrences(of: ":", with: "-")
        let url = folder.appendingPathComponent("PersonalHealthLab-Doctor-Report-\(stamp).pdf")
        try data.write(to: url, options: .atomic)
        return url
    }

    static func print(data: Data) {
        guard let document = PDFDocument(data: data),
              let operation = document.printOperation(for: NSPrintInfo.shared, scalingMode: .pageScaleToFit, autoRotate: true)
        else { return }
        operation.run()
    }
}

private struct PageFooter: View {
    let page: Int
    var body: some View {
        HStack {
            Text(DisclaimerText.short)
            Spacer()
            Text("Personal Health Lab · page \(page)")
        }.font(.caption2).foregroundStyle(.secondary)
    }
}

private struct DoctorHeader: View {
    let data: DoctorReportData
    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text("PERSONAL HEALTH LAB").font(.caption).bold().foregroundStyle(Color(red: 0.85, green: 0.65, blue: 0.2))
            Text("Doctor Report").font(.largeTitle).bold().foregroundStyle(.white)
            Text("\(data.scopeLabel) · \(data.rangeLabel) · \(data.zone)")
                .font(.subheadline).foregroundStyle(.white.opacity(0.85))
            Text("Generated \(data.generated.formatted(date: .abbreviated, time: .shortened)) · scoped export, not the full database")
                .font(.caption).foregroundStyle(.white.opacity(0.7))
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(18)
        .background(Color(red: 0.03, green: 0.08, blue: 0.18), in: RoundedRectangle(cornerRadius: 12))
    }
}

private struct DoctorSummaryPage: View {
    let data: DoctorReportData
    let page: Int
    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            DoctorHeader(data: data)
            Text(DisclaimerText.long).font(.caption).foregroundStyle(.secondary)
            HStack(spacing: 18) {
                Label("\(data.seriesCount) series", systemImage: "chart.xyaxis.line")
                Label("\(data.observedDays) observed days", systemImage: "calendar")
                Label("\(data.ecgCount) ECG recordings in range", systemImage: "waveform.path.ecg")
            }.font(.subheadline)
            Text("Coverage: \(data.review.from ?? "—") through \(data.review.through ?? "—") · \(data.review.days) calendar days. Missing measurements are absent, never zero.")
                .font(.caption).foregroundStyle(.secondary)
            Grid(alignment: .leading, horizontalSpacing: 12, verticalSpacing: 6) {
                GridRow {
                    Text("Metric").bold(); Text("Unit").bold(); Text("Days").bold()
                    Text("Mean").bold(); Text("SD").bold(); Text("Latest").bold(); Text("Latest day").bold()
                }.font(.caption)
                Divider()
                ForEach(data.review.metrics) { metric in
                    GridRow {
                        Text(metric.name)
                        Text(metric.unit)
                        Text("\(metric.observations.count)/\(data.review.days)")
                        Text(metric.summary.map { String(format: "%.2f", $0.mean) } ?? "—")
                        Text(metric.summary?.standardDeviation.map { String(format: "%.2f", $0) } ?? "—")
                        Text(metric.latest.map { String(format: "%.2f", $0) } ?? "—")
                        Text(metric.latestDay ?? "—")
                    }.font(.caption)
                }
            }
            Text("Sources are named in the app's AI Analyst packet. Statistics are descriptive; associations do not establish causation.")
                .font(.caption).foregroundStyle(.secondary)
            Spacer()
            PageFooter(page: page)
        }
        .padding(36)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .background(Color.white)
        .foregroundStyle(Color.black)
    }
}

private struct DoctorLabsPage: View {
    let data: DoctorReportData
    let page: Int
    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            DoctorHeader(data: data)
            Text("Laboratory results in range").font(.title2).bold()
            Text("Values as saved in the app. No clinical reference intervals are shown; interpretation is the physician's.")
                .font(.caption).foregroundStyle(.secondary)
            Grid(alignment: .leading, horizontalSpacing: 14, verticalSpacing: 6) {
                GridRow { Text("Analyte").bold(); Text("Value").bold(); Text("Unit").bold(); Text("Collected").bold(); Text("Entry").bold() }
                    .font(.caption)
                Divider()
                ForEach(Array(data.labs.prefix(45).enumerated()), id: \.offset) { _, row in
                    GridRow {
                        Text(row.name); Text(String(format: "%.3g", row.value)); Text(row.unit)
                        Text(row.day); Text(row.verified ? "verified" : "unverified entry")
                    }.font(.caption)
                }
            }
            if data.labs.count > 45 { Text("Showing first 45 of \(data.labs.count) results in range.").font(.caption).foregroundStyle(.secondary) }
            Spacer()
            PageFooter(page: page)
        }
        .padding(36)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .background(Color.white)
        .foregroundStyle(Color.black)
    }
}

private struct DoctorECGPage: View {
    let data: DoctorReportData
    let includeSymptoms: Bool
    let page: Int
    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            DoctorHeader(data: data)
            HStack {
                Text("ECG — \(data.ecgKey ?? "recording")").font(.title3).bold()
                Spacer()
                Text("25 mm/s · 10 mm/mV · single-lead Apple Watch").font(.caption).foregroundStyle(.secondary)
            }
            if let classification = data.ecgClassification, !classification.isEmpty {
                Text("Watch classification (verbatim): \(classification)").font(.subheadline)
            }
            if let context = data.ecgContext {
                Text("Owner context label: \(context)").font(.caption).foregroundStyle(.secondary)
            }
            if includeSymptoms, let symptoms = data.ecgSymptoms, !symptoms.isEmpty {
                Text("Logged symptoms (owner opted in): \(symptoms)").font(.caption).foregroundStyle(.secondary)
            }
            ECGStripView(samples: data.ecgSamples)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            PageFooter(page: page)
        }
        .padding(30)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .background(Color.white)
        .foregroundStyle(Color.black)
    }
}

/// Pink-grid ECG strip, rows wrapped at paper speed, min/max decimation per column.
struct ECGStripView: View {
    let samples: [Double] // µV at 512 Hz
    var body: some View {
        Canvas { context, size in
            let mm = ECGPrintGeometry.pointsPerMillimeter
            // Grid: 1 mm light, 5 mm stronger.
            var x = 0.0
            while x <= size.width {
                let strong = Int((x / mm).rounded()) % 5 == 0
                var path = Path(); path.move(to: CGPoint(x: x, y: 0)); path.addLine(to: CGPoint(x: x, y: size.height))
                context.stroke(path, with: .color(.pink.opacity(strong ? 0.55 : 0.25)), lineWidth: strong ? 0.7 : 0.35)
                x += mm
            }
            var y = 0.0
            while y <= size.height {
                let strong = Int((y / mm).rounded()) % 5 == 0
                var path = Path(); path.move(to: CGPoint(x: 0, y: y)); path.addLine(to: CGPoint(x: size.width, y: y))
                context.stroke(path, with: .color(.pink.opacity(strong ? 0.55 : 0.25)), lineWidth: strong ? 0.7 : 0.35)
                y += mm
            }
            guard !samples.isEmpty else { return }
            let rows = max(1, ECGPrintGeometry.rowCount(sampleCount: samples.count, widthPoints: size.width))
            let rowHeight = size.height / Double(rows)
            let perRow = max(1, Int(ECGPrintGeometry.secondsPerRow(widthPoints: size.width) * ECGPrintGeometry.sampleRate))
            for row in 0..<rows {
                let baseline = rowHeight * (Double(row) + 0.55)
                if row == 0 {
                    var pulse = Path()
                    let points = ECGPrintGeometry.calibrationPulse(origin: CGPoint(x: 2, y: baseline))
                    pulse.move(to: points[0])
                    for point in points.dropFirst() { pulse.addLine(to: point) }
                    context.stroke(pulse, with: .color(.black), lineWidth: 1)
                }
                let start = row * perRow
                let end = min(samples.count, start + perRow)
                guard start < end else { continue }
                // Min/max per pixel column preserves peaks.
                let columns = max(1, Int(size.width))
                var trace = Path()
                for column in 0..<columns {
                    let lo = start + (end - start) * column / columns
                    let hi = max(lo + 1, start + (end - start) * (column + 1) / columns)
                    let slice = samples[lo..<min(hi, end)]
                    guard let mn = slice.min(), let mx = slice.max() else { continue }
                    let px = Double(column)
                    let yTop = baseline - (mx / 1000.0) * ECGPrintGeometry.pointsPerMillivolt
                    let yBottom = baseline - (mn / 1000.0) * ECGPrintGeometry.pointsPerMillivolt
                    if column == 0 { trace.move(to: CGPoint(x: px, y: yTop)) }
                    trace.addLine(to: CGPoint(x: px, y: yTop))
                    trace.addLine(to: CGPoint(x: px, y: yBottom))
                }
                context.stroke(trace, with: .color(.black), lineWidth: 0.9)
            }
        }
        .background(Color.white)
        .overlay(RoundedRectangle(cornerRadius: 4).stroke(Color.pink.opacity(0.6)))
    }
}

struct DoctorReportSheet: View {
    let data: DoctorReportData
    @Environment(\.dismiss) private var dismiss
    @State private var includeECG = true
    @State private var includeSymptoms = false
    @State private var status = ""
    @State private var savedURL: URL?

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("Doctor Report").font(.title2).bold()
            Text("\(data.scopeLabel) · \(data.rangeLabel)")
            Text("Scoped PDF: cover, coverage, descriptive summary\(data.labs.isEmpty ? "" : ", laboratory results")\(data.ecgSamples.isEmpty ? "" : ", and one ECG strip") — never the whole database.")
                .font(.caption).foregroundStyle(.secondary)
            DisclaimerFooter()
            Toggle("Include latest ECG in range (25 mm/s × 10 mm/mV, calibration pulse)", isOn: $includeECG)
                .disabled(data.ecgSamples.isEmpty)
            Toggle("Include logged ECG symptoms (off by default)", isOn: $includeSymptoms)
                .disabled(data.ecgSamples.isEmpty || !includeECG)
            if !status.isEmpty { Text(status).font(.caption).foregroundStyle(.secondary) }
            HStack {
                Button("Generate PDF") { generate() }.keyboardShortcut(.defaultAction)
                Button("Print…") {
                    if let pdf = DoctorReportPDF.make(data: data, includeECG: includeECG, includeSymptoms: includeSymptoms) {
                        DoctorReportPDF.print(data: pdf)
                    }
                }
                Button("Reveal in Finder") {
                    if let savedURL { NSWorkspace.shared.activateFileViewerSelecting([savedURL]) }
                }.disabled(savedURL == nil)
                Spacer()
                Button("Close") { dismiss() }
            }
        }
        .padding(22)
        .frame(width: 560)
    }

    private func generate() {
        guard let pdf = DoctorReportPDF.make(data: data, includeECG: includeECG, includeSymptoms: includeSymptoms) else {
            status = "PDF rendering failed."; return
        }
        do {
            savedURL = try DoctorReportPDF.save(pdf)
            status = "Saved to \(savedURL?.path ?? "app container"). Use Reveal in Finder to share it."
        } catch {
            status = "Could not save PDF: \(error.localizedDescription)"
        }
    }
}
