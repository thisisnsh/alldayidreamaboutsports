import SwiftUI

/// A match on the iPhone: everything about it, with the pin in reach while
/// it's on.
struct MatchScreen: View {
    let matchId: Int
    @EnvironmentObject private var session: AppSession

    var body: some View {
        MatchPageView(matchId: matchId)
            .safeAreaInset(edge: .bottom) {
                // Only a live score can be pinned.
                if let match = session.match(matchId), session.isOn(match) {
                    MobilePinButton(matchId: matchId, prominent: true)
                        .padding(.horizontal, 16)
                        .padding(.bottom, 10)
                        .mobileColumn()
                }
            }
    }
}
