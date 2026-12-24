import Foundation

/// Tells which moments in a match are news.
///
/// Every moment has an id that never changes, so this only has to remember
/// which it has seen. The first look at a match says nothing (whatever has
/// happened is on the board already), and neither does a moment that is
/// minutes old by the time the app reads it: after a laptop wakes up, the
/// goals it slept through are history, not alerts.
struct MomentTracker {
    static let maxAge: TimeInterval = 5 * 60
    /// More than this at once is a correction or a glitch, not a match.
    static let maxAtOnce = 10

    private var known: [Int: Set<String>] = [:]

    mutating func news(in match: Match, now: Date) -> [Moment] {
        let ids = Set(match.moments.map(\.id))
        guard let seen = known[match.id] else {
            known[match.id] = ids
            return []
        }
        known[match.id] = seen.union(ids)
        let oldest = now.timeIntervalSince1970 - Self.maxAge
        let news = match.moments.filter { !seen.contains($0.id) && !$0.struck && $0.seenAt > 0 && Double($0.seenAt) >= oldest }
        return Array(news.suffix(Self.maxAtOnce))
    }

    mutating func forget(except ids: Set<Int>) { known = known.filter { ids.contains($0.key) } }
    mutating func reset() { known = [:] }
}

/// Which of a match's moments someone should be told about, and how loudly.
struct MatchAlert: Identifiable, Equatable {
    let match: Match
    let moment: Moment
    let event: EventType
    /// It went a followed side's way: confetti.
    let celebrates: Bool

    var id: String { "\(match.id):\(moment.id)" }
    /// "football.goal": what settings and the push service call it.
    var key: String { "\(match.sport).\(event.type)" }

    init?(match: Match, moment: Moment, sport: Sport, followed: Set<Int>) {
        guard let event = sport.event(moment.type) else { return nil }
        switch match.interest(for: followed) {
        case .none: return nil
        case .result where moment.type != "end": return nil
        default: break
        }
        self.match = match
        self.moment = moment
        self.event = event
        celebrates = event.celebrate && match.isFollowed(side: moment.side, by: followed)
    }

    static func == (a: MatchAlert, b: MatchAlert) -> Bool { a.id == b.id }
}
