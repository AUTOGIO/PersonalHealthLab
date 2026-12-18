import SwiftUI

@MainActor @Observable
private final class HoverSource {
    var owner: UUID?
    var message: String?
    func leave(_ id: UUID) {
        if owner == id { owner = nil; message = nil }
    }
}

private struct MetricHover: ViewModifier {
    let source: String
    @Environment(HoverSource.self) private var card: HoverSource?
    @State private var id = UUID()

    func body(content: Content) -> some View {
        content.contentShape(Rectangle())
            .onContinuousHover { phase in
                switch phase {
                case .active:
                    if card?.owner != id || card?.message != source {
                        card?.owner = id
                        card?.message = source
                    }
                case .ended: card?.leave(id)
                }
            }
            .onDisappear { card?.leave(id) }
            .accessibilityHint(source)
    }
}

private struct SourceOverlay: ViewModifier {
    @State private var card = HoverSource()
    func body(content: Content) -> some View {
        content.environment(card).overlay(alignment: .topTrailing) {
            if let source = card.message {
                VStack(alignment: .leading, spacing: 6) {
                    Label("Metric sources", systemImage: "point.3.connected.trianglepath.dotted")
                        .font(.headline).foregroundStyle(.mint)
                    Text(source).font(.system(size: 13)).foregroundStyle(.white)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .padding(14).frame(maxWidth: 380, alignment: .leading)
                .background(Color(white: 0.075), in: RoundedRectangle(cornerRadius: 12))
                .overlay(RoundedRectangle(cornerRadius: 12).stroke(.mint.opacity(0.6)))
                .shadow(radius: 8).padding(12)
                .allowsHitTesting(false)
            }
        }
    }
}

extension View {
    func metricHover(_ source: String) -> some View {
        modifier(MetricHover(source: source))
    }
    func sourceOverlay() -> some View { modifier(SourceOverlay()) }
}
