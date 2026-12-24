import SwiftUI

/// Something couldn't be read, with a way to try again.
struct DataStatusBanner: View {
    let message: String
    var retrying = false
    let retry: () -> Void

    var body: some View {
        HStack(spacing: 8) {
            Image(systemName: "wifi.exclamationmark").accessibilityHidden(true)
            Text(message).font(.system(size: 12)).fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 0)
            Button(retrying ? "Retrying…" : "Retry", action: retry)
                .buttonStyle(.cardButton).disabled(retrying)
        }
        .foregroundStyle(.secondary)
        .padding(8)
        .cardSurface(radius: 12)
    }
}
