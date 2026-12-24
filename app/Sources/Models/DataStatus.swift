import Foundation

enum DataLoadState {
    case loading, ready, unavailable
}

/// How current one sport's live scores are.
struct Freshness: Equatable {
    enum Status { case checking, current, delayed }

    /// The last time the live file was read, changed or not.
    var readAt: Date?
    /// When the scores in it were current (seconds since 1970, server time).
    var updatedAt = 0
    var failed = false

    /// Reads can be a minute apart in a quiet spell.
    static let maxReadAge: TimeInterval = 150
    /// While anything is on, the file is refreshed every minute even if
    /// nothing changes. Three missed ones means the scores have stopped.
    static let maxScoreAge: TimeInterval = 180

    /// `serverOffset` corrects for a clock on this device that is off.
    func status(at now: Date, serverOffset: TimeInterval = 0) -> Status {
        guard let readAt else { return failed ? .delayed : .checking }
        if now.timeIntervalSince(readAt) > Self.maxReadAge { return .delayed }
        let age = now.timeIntervalSince1970 + serverOffset - Double(updatedAt)
        return age > Self.maxScoreAge ? .delayed : .current
    }
}
