// Layer: Views — workspace bodies. Charts come from the viewport registry. This file does not compute statistics.

import SwiftUI

struct AnalyticalSurface<Content: View>: View {
    @ViewBuilder var content: () -> Content

    var body: some View {
        content()
            .padding(16)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            .background(Color.black)
            .foregroundStyle(Color.white)
            .preferredColorScheme(.dark)
    }
}

struct PlaceholderWorkspace: View {
    let title: String
    let message: String

    var body: some View {
        AnalyticalSurface {
            VStack(alignment: .leading, spacing: 8) {
                Text(title).font(.title2)
                Text(message)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }
}

struct OverviewWorkspace: View {
    @Environment(AppState.self) private var appState
    @State private var width: CGFloat = 0

    /// One column per card when the pane is wide enough. An adaptive grid on a 21:9 display
    /// makes four 430 pt columns for two cards and leaves half the pane empty.
    static func columnCount(width: CGFloat, cards: Int, minimum: CGFloat = 430, spacing: CGFloat = 14) -> Int {
        max(1, min(cards, Int((width + spacing) / (minimum + spacing))))
    }

    var body: some View {
        AnalyticalSurface {
            switch appState.dataset {
            case .combined, .appleWatch:
                ScrollView {
                    VStack(alignment: .leading, spacing: 16) {
                        HStack {
                            Label("OVERVIEW TERMINAL", systemImage: "waveform.path.ecg")
                                .font(.headline.monospaced()).foregroundStyle(.mint)
                            Spacer()
                            Text(appState.dataset.title)
                            Text(appState.usingImportedData ? "Imported" : "Synthetic demo")
                                .foregroundStyle(.orange)
                        }
                        .font(.caption.monospaced())
                        LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 14, alignment: .topLeading),
                                                 count: Self.columnCount(width: width, cards: ViewportRegistry.entries.count)),
                                  alignment: .leading, spacing: 14) {
                            ForEach(ViewportRegistry.entries) { entry in
                                VStack(alignment: .leading, spacing: 12) {
                                    Text(entry.title).font(.headline)
                                    Divider()
                                    if appState.usingImportedData && entry.tier == .tier2 {
                                        ContentUnavailableView("Night alignment pending", systemImage: "cube",
                                            description: Text("The 3D plot needs sleep, HRV and resting heart rate matched by night."))
                                    } else {
                                        entry.makeBody()
                                    }
                                }
                                .padding(16)
                                .frame(maxWidth: .infinity, minHeight: 525, alignment: .topLeading)
                                .background(Color(red: 0.035, green: 0.065, blue: 0.085), in: RoundedRectangle(cornerRadius: 14))
                                .overlay(RoundedRectangle(cornerRadius: 14).stroke(.mint.opacity(0.22)))
                            }
                        }
                    }
                    .padding(2)
                    .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { width = $0 }
                }
                .scrollContentBackground(.hidden)
            case .airMini:
                airMiniSummary
            }
        }
    }

    private var airMiniSummary: some View {
        let availability = appState.data.therapyAvailability()
        return VStack(alignment: .leading, spacing: 8) {
            Text("Synthetic demo data")
                .font(.caption)
                .foregroundStyle(.secondary)
            Text("The two proof viewports use Watch sleep and heart-rate series. They are hidden while the dataset filter is AirMini CPAP.")
                .fixedSize(horizontal: false, vertical: true)
            Text("Synthetic AirMini nights: \(availability.nightCount)")
                .monospacedDigit()
            Text("Nights with a usage value: \(availability.measuredUsageCount)")
                .monospacedDigit()
            Text("Confirmed no-therapy nights: \(availability.confirmedNoTherapyCount)")
                .monospacedDigit()
            Text("Unavailable nights: \(availability.unavailableCount)")
                .monospacedDigit()
            Text("Missing-record nights: \(availability.missingRecordCount)")
                .monospacedDigit()
        }
    }
}

struct MetricLibraryView: View {
    @Environment(AppState.self) private var appState

    var body: some View {
        @Bindable var appState = appState
        AnalyticalSurface {
            List(MetricRegistry.mvp.definitions, selection: $appState.selectedMetricID) { metric in
                VStack(alignment: .leading, spacing: 2) {
                    Text(metric.displayName)
                    Text("\(metric.id) · \(metric.canonicalUnit)")
                        .font(.caption.monospacedDigit())
                        .foregroundStyle(.secondary)
                }
                .metricHover("Catalog sources: " + metric.sources.joined(separator:", ") + (metric.formula.map { "\nCalculation: " + $0 } ?? ""))
                .tag(metric.id)
                .listRowBackground(Color.black)
            }
            .listStyle(.plain)
            .scrollContentBackground(.hidden)
            .onChange(of: appState.selectedMetricID) { _, newID in
                if newID != nil {
                    appState.inspectorPresented = true
                }
            }
        }
    }
}
