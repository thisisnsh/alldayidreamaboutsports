import SwiftUI

/// A match on the iPhone: everything about it, with the pin at the top right
/// while it's on.
struct MatchScreen: View {
    let matchId: Int
    @EnvironmentObject private var session: AppSession
    @ObservedObject private var pins = PinnedCapsuleManager.shared

    var body: some View {
        MatchPageView(matchId: matchId)
            .toolbar {
                // Only a live score can be pinned.
                if let match = session.match(matchId), session.isOn(match) {
                    ToolbarItem(placement: .topBarTrailing) {
                        let pinned = pins.isPinned(matchId)
                        Button { pins.toggle(matchId: matchId) } label: {
                            Label(pinned ? "Unpin" : "Pin to Lock Screen", systemImage: pinned ? "pin.slash" : "pin")
                        }
                    }
                }
            }
    }
}
