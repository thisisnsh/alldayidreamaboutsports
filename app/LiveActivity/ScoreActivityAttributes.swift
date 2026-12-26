import ActivityKit
import Foundation

/// Shared by the app and widget extension. The push service sends the same
/// `ContentState` (the push service's model), so change both together.
struct ScoreActivityAttributes: ActivityAttributes {
    struct ContentState: Codable, Hashable {
        /// "2 – 1", or the leader of a race.
        var score: String
        var clock: String
        /// Whatever explains the score: overs, sets, the top three.
        var note: String?
        var updatedAt: Date
        var finished: Bool
    }

    var matchId: Int
    /// An SF Symbol.
    var icon: String
    /// The two sides. For a race or a tournament `home` is its name and the
    /// rest are empty.
    var home: String
    var away: String
    var homeCode: String
    var awayCode: String
    var competition: String
    /// The look when it was pinned: glass, and each side's colors as "RRGGBB",
    /// outermost first. Optional, for scores pinned by an older version.
    var glass: Bool?
    var leadingTints: [String]?
    var trailingTints: [String]?

    var isVersus: Bool { !away.isEmpty }
}
