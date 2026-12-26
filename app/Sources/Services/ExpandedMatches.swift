import SwiftUI

/// Which live matches are opened into a card and which are a single line. The
/// first one starts open, and after that it's whatever the user clicked, kept
/// while the app runs so closing the menu doesn't lose it.
@MainActor
final class ExpandedMatches: ObservableObject {
    static let shared = ExpandedMatches()

    @Published private var choices: [Int: Bool] = [:]

    func isExpanded(_ matchId: Int, first: Bool) -> Bool { choices[matchId] ?? first }

    func toggle(_ match: Match, first: Bool) {
        let open = !isExpanded(match.id, first: first)
        withAnimation(.easeOut(duration: 0.18)) { choices[match.id] = open }
        if open { AppAnalytics.matchOpened(sport: match.sport, status: match.status.rawValue) }
    }
}
