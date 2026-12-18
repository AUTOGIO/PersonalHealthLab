// Layer: Views — Data Ingestion workspace. Import Apple Health XML, track progress, view history.

import SwiftData
import SwiftUI
import UniformTypeIdentifiers

struct DataIngestionWorkspace: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(AppState.self) private var appState
    @Query(sort: \ImportBatch.startedAt, order: .reverse) private var batches: [ImportBatch]
    @State private var showingFilePicker = false

    var body: some View {
        AnalyticalSurface {
            ScrollView {
                VStack(alignment: .leading, spacing: 24) {
                    importSection
                    if let progress = appState.importProgress, appState.isImporting {
                        progressSection(progress)
                    }
                    InventoryPanel()
                    historySection
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .scrollContentBackground(.hidden)
        }
        .fileImporter(
            isPresented: $showingFilePicker,
            allowedContentTypes: [UTType.xml],
            onCompletion: handleFileSelection
        )
    }

    // MARK: - Import controls

    private var importSection: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Apple Health Import").font(.title3)
            Text("Select an Apple Health XML export. The file is read in a streaming pass and never copied.")
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
            HStack(spacing: 12) {
                Button("Import Apple Health export…") { showingFilePicker = true }
                    .disabled(appState.isImporting)
                if appState.isImporting {
                    Button("Cancel", role: .destructive) { appState.cancelImport() }
                }
            }
        }
    }

    // MARK: - Progress

    private func progressSection(_ progress: ImportProgressSnapshot) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("Importing…").font(.headline)
            HStack(spacing: 16) {
                label("Read", progress.recordsRead)
                label("Imported", progress.recordsImported)
                label("Duplicates", progress.duplicateCount)
                label("Unsupported", progress.unsupportedCount)
                label("Invalid", progress.invalidCount)
            }
            .monospacedDigit()
            if progress.totalMegabytes > 0 {
                ProgressView(
                    value: max(0, min(progress.megabytesProcessed, progress.totalMegabytes)),
                    total: progress.totalMegabytes
                )
            } else {
                ProgressView().progressViewStyle(.linear)
            }
        }
    }

    // MARK: - History

    private var historySection: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Import History").font(.title3)
            if batches.isEmpty {
                Text("No imports yet.").foregroundStyle(.secondary)
            } else {
                ForEach(batches) { batch in
                    batchRow(batch)
                }
            }
        }
    }

    private func batchRow(_ batch: ImportBatch) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack {
                Text(batch.fileName ?? "Unknown file").font(.headline)
                Spacer()
                statusBadge(batch.status)
            }
            HStack(spacing: 16) {
                if let exportDate = batch.exportDate {
                    Text("Export: \(exportDate.formatted(date: .abbreviated, time: .omitted))")
                }
                Text("Read \(batch.recordsRead)")
                Text("Imported \(batch.recordsImported)")
                Text("Dup \(batch.duplicateCount)")
                Text("Unsupported \(batch.unsupportedCount)")
                Text("Invalid \(batch.invalidCount)")
            }
            .font(.caption.monospacedDigit())
            .foregroundStyle(.secondary)
            HStack(spacing: 16) {
                if let dur = batch.durationSeconds {
                    Text(String(format: "%.2fs", dur))
                    if dur > 0 {
                        Text(String(format: "%.0f rec/s", Double(batch.recordsImported) / dur))
                    }
                }
                if batch.peakResidentMemoryBytes > 0 {
                    Text("\(batch.peakResidentMemoryBytes / 1_048_576) MB peak")
                }
            }
            .font(.caption.monospacedDigit())
            .foregroundStyle(.secondary)
            if let errorDesc = batch.errorDescription {
                Text(errorDesc)
                    .font(.caption)
                    .foregroundStyle(.red)
            }
            HStack {
                Button("Copy summary") { copySummary(batch) }
                    .buttonStyle(.borderless)
                    .font(.caption)
            }
            Divider()
        }
    }

    private func statusBadge(_ status: ImportStatus) -> some View {
        Text(status.rawValue.capitalized)
            .font(.caption.bold())
            .padding(.horizontal, 6)
            .padding(.vertical, 2)
            .background(statusColor(status).opacity(0.2))
            .foregroundStyle(statusColor(status))
            .clipShape(RoundedRectangle(cornerRadius: 4))
    }

    private func statusColor(_ status: ImportStatus) -> Color {
        switch status {
        case .completed: .green
        case .running: .blue
        case .failed: .red
        case .cancelled: .orange
        }
    }

    // MARK: - Actions

    private func handleFileSelection(_ result: Result<URL, Error>) {
        guard case .success(let url) = result else { return }
        appState.startImport(url: url, modelContainer: modelContext.container)
    }

    /// Copy only counts, timing and per-type counts. No values, no dates of samples, no device names.
    private func copySummary(_ batch: ImportBatch) {
        var lines: [String] = []
        lines.append("Import Summary")
        lines.append("File: \(batch.fileName ?? "unknown")")
        lines.append("Status: \(batch.status.rawValue)")
        if let exportDate = batch.exportDate {
            lines.append("Export date: \(exportDate.formatted(date: .abbreviated, time: .omitted))")
        }
        lines.append("Records read: \(batch.recordsRead)")
        lines.append("Records imported: \(batch.recordsImported)")
        lines.append("Duplicates skipped: \(batch.duplicateCount)")
        lines.append("Unsupported types: \(batch.unsupportedCount)")
        lines.append("Invalid records: \(batch.invalidCount)")
        if let dur = batch.durationSeconds {
            lines.append(String(format: "Duration: %.2fs", dur))
            if dur > 0 {
                lines.append(String(format: "Throughput: %.0f records/s", Double(batch.recordsImported) / dur))
            }
        }
        if batch.peakResidentMemoryBytes > 0 {
            lines.append("Peak memory: \(batch.peakResidentMemoryBytes / 1_048_576) MB")
        }
        if let json = batch.perTypeJSON,
           let data = json.data(using: .utf8),
           let perType = try? JSONDecoder().decode([String: PerTypeCounts].self, from: data) {
            lines.append("")
            lines.append("Per-type counts:")
            for key in perType.keys.sorted() {
                let c = perType[key]!
                lines.append("  \(key): read=\(c.read) imported=\(c.imported) dup=\(c.duplicate) invalid=\(c.invalid)")
            }
        }
        let text = lines.joined(separator: "\n")
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(text, forType: .string)
    }

    // MARK: - Formatting

    private func label(_ title: String, _ count: Int) -> some View {
        VStack(alignment: .leading, spacing: 1) {
            Text(title).font(.caption).foregroundStyle(.secondary)
            Text("\(count)")
        }
    }
}
