// Layer: Views — metric inspector. It shows registry text and does not interpret a person's numbers.

import SwiftUI

struct MetricInspector: View {
    @Environment(AppState.self) private var appState

    var body: some View {
        AnalyticalSurface {
            if let metric = selected {
                ScrollView {
                    VStack(alignment: .leading, spacing: 12) {
                        Text(metric.displayName).font(.title3)
                        labeled("ID", metric.id)
                        labeled("Category", metric.category.rawValue)
                        labeled("Unit", metric.canonicalUnit)
                        labeled("Sources", metric.sources.joined(separator: ", "))
                        labeled("Formula", metric.formula ?? "None")
                        labeled("Definition", metric.definition)
                        labeled("In plain words", FeynmanNotes.metricID(metric.id))
                        labeled("Interpretation", metric.interpretationGuideline)
                        labeled("Limitations", metric.limitations)
                        labeled("Validation", metric.validationStatus.rawValue)
                        labeled("Personal baseline only", metric.personalBaselineOnly ? "Yes" : "No")
                        labeled("Clinical reference range", metric.clinicalReferenceRange ?? metric.clinicalReferenceRangeNote)
                        VStack(alignment: .leading, spacing: 4) {
                            Text("References").font(.caption).foregroundStyle(.secondary)
                            ForEach(metric.references, id: \.url) { reference in
                                Text(reference.url.absoluteString)
                                    .font(.caption)
                                    .textSelection(.enabled)
                                Text(reference.confirmation.rawValue)
                                    .font(.caption2)
                                    .foregroundStyle(.secondary)
                            }
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
                .scrollContentBackground(.hidden)
            } else {
                VStack(alignment: .leading, spacing: 8) {
                    Text("Metric Inspector").font(.title3)
                    Text("Select a metric in Metric Library. Command-I shows or hides this column.")
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
        }
    }

    private var selected: MetricDefinition? {
        guard let id = appState.selectedMetricID else { return nil }
        return MetricRegistry.mvp.definition(id: id)
    }

    private func labeled(_ title: String, _ value: String) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(title).font(.caption).foregroundStyle(.secondary)
            Text(value)
                .font(.body.monospacedDigit())
                .textSelection(.enabled)
                .fixedSize(horizontal: false, vertical: true)
        }
    }
}
