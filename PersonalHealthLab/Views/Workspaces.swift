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

    var body: some View {
        AnalyticalSurface {
            switch appState.dataset {
            case .combined, .appleWatch:
                ScrollView {
                    VStack(alignment: .leading, spacing: 24) {
                        Text(appState.dataset.title)
                            .font(.caption)
                            .foregroundStyle(.secondary)
                        ForEach(ViewportRegistry.entries) { entry in
                            VStack(alignment: .leading, spacing: 6) {
                                Text(entry.title).font(.title3)
                                Text("Tier \(entry.tier.rawValue)")
                                    .font(.caption.monospacedDigit())
                                    .foregroundStyle(.secondary)
                                entry.makeBody()
                            }
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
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
