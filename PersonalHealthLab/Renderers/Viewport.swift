// Layer: Renderers — viewport protocol and the registry views consume. No statistics.

import SwiftUI

nonisolated enum ViewportTier: Int, Sendable, Equatable {
    case tier1 = 1
    case tier2 = 2
    case tier3 = 3
    case tier4 = 4
}

protocol Viewport: View {
    var id: String { get }
    var tier: ViewportTier { get }
    var title: String { get }
}

struct ViewportEntry: Identifiable {
    var id: String
    var tier: ViewportTier
    var title: String
    var makeBody: @MainActor () -> AnyView
}

enum ViewportRegistry {
    static let entries: [ViewportEntry] = [
        ViewportEntry(
            id: HRVRestingHeartRateViewport.viewportID,
            tier: HRVRestingHeartRateViewport.viewportTier,
            title: "HRV SDNN and resting heart rate",
            makeBody: { AnyView(HRVRestingHeartRateViewport()) }
        ),
        ViewportEntry(
            id: SleepRecoveryScatterViewport.viewportID,
            tier: SleepRecoveryScatterViewport.viewportTier,
            title: "Sleep duration, HRV SDNN, resting heart rate",
            makeBody: { AnyView(SleepRecoveryScatterViewport()) }
        ),
    ]
}
