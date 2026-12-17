// Layer: Views — shown when the local store cannot be opened. The app stays running.

import SwiftUI

struct StoreFailureView: View {
    let message: String

    var body: some View {
        AnalyticalSurface {
            VStack(alignment: .leading, spacing: 12) {
                Text("Database unavailable")
                    .font(.title2)
                Text(message)
                    .textSelection(.enabled)
                    .fixedSize(horizontal: false, vertical: true)
                Text("No health data was read. Quit and reopen after the store can be created.")
                    .foregroundStyle(.secondary)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}
