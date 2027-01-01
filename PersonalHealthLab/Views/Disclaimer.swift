// Persistent, dismissible disclaimer. Reset in Settings.
import SwiftUI

struct DisclaimerBanner: View {
    @AppStorage(DisclaimerText.storageKey) private var dismissed = false
    var body: some View {
        if !dismissed {
            HStack(alignment: .top, spacing: 10) {
                Image(systemName: "exclamationmark.triangle.fill").foregroundStyle(.yellow)
                VStack(alignment: .leading, spacing: 2) {
                    Text("Not a diagnosis").font(.headline)
                    Text(DisclaimerText.long).font(.caption).foregroundStyle(.secondary)
                }
                Spacer()
                Button("I understand — dismiss everywhere") { dismissed = true }
                    .accessibilityIdentifier("disclaimer-dismiss")
            }
            .padding(10)
            .background(Color.yellow.opacity(0.12), in: RoundedRectangle(cornerRadius: 10))
            .overlay(RoundedRectangle(cornerRadius: 10).stroke(Color.yellow.opacity(0.45)))
            .padding(.horizontal, 12).padding(.top, 8)
        }
    }
}

struct DisclaimerFooter: View {
    var body: some View {
        Text(DisclaimerText.short)
            .font(.caption2).foregroundStyle(.secondary)
            .fixedSize(horizontal: false, vertical: true)
    }
}
