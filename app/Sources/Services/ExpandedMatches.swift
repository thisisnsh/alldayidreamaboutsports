import SwiftUI

/// Which live matches are opened into a card and which are a single line. The
/// first one starts open, and after that it's whatever the user clicked, kept
/// while the app runs so closing the menu doesn't lose it.
@MainActor
final class ExpandedMatches: ObservableObject {
    static let shared = ExpandedMatches()

    @Published private var choices: [Int: Bool] = [:]

    func isExpanded(_ matchId: Int, first: Bool) -> Bool { choices[matchId] ?? first }

    func toggle(_ matchId: Int, first: Bool) {
        withAnimation(.easeOut(duration: 0.18)) { choices[matchId] = !isExpanded(matchId, first: first) }
    }
}
