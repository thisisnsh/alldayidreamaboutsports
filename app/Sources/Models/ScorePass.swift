import Foundation

/// A short-lived pass sent with every score request. It shows the request comes
/// from a copy of the app Apple handed out. Scores never wait for it: until the
/// server asks for one, everything works without.
struct ScorePass: Codable, Equatable, Sendable {
    static let header = "X-Pass"
    let pass: String
    let renewAt: Double
    let expiresAt: Double

    /// Goes into a request header as it is, so nothing odd may get in.
    var isValid: Bool {
        (1...512).contains(pass.utf8.count) && renewAt < expiresAt
            && pass.utf8.allSatisfy { (0x21...0x7E).contains($0) }
    }
}

/// When to use a pass and when to ask for another.
struct PassSchedule {
    /// A server that's down, or a copy it doesn't accept, is asked again only now and then.
    static let retryAfter: Double = 15 * 60
    /// Being turned away is worth a new pass, but not one per request.
    static let refusedGap: Double = 60

    var current: ScorePass?
    private(set) var lastAttempt = -Double.infinity
    private(set) var failed = false

    init(current: ScorePass?) { self.current = current }

    func usable(at now: Double) -> String? {
        guard let current, current.expiresAt > now else { return nil }
        return current.pass
    }

    func shouldRenew(at now: Double) -> Bool {
        if let current, now < current.renewAt { return false }
        return now - lastAttempt >= Self.retryAfter
    }

    /// The server turned a request away. False when one was just asked for.
    func shouldReplace(at now: Double) -> Bool {
        now - lastAttempt >= (failed ? Self.retryAfter : Self.refusedGap)
    }

    mutating func began(at now: Double) { lastAttempt = now }
    mutating func ended(with pass: ScorePass?) {
        failed = pass == nil
        if let pass { current = pass }
    }
}
