import Foundation

@main
struct ScorePassTests {
    static func main() {
        func pass(_ text: String, renew: Double = 100, expires: Double = 200) -> ScorePass { ScorePass(pass: text, renewAt: renew, expiresAt: expires) }
        precondition(pass("abc.1800000000-x_Y").isValid)
        for bad in ["", "a b", "a\r\nX-Other: 1", "é", String(repeating: "a", count: 513)] { precondition(!pass(bad).isValid, bad) }
        precondition(!pass("a", renew: 300).isValid)

        // Nothing yet: ask once, then leave the server alone for a while.
        var schedule = PassSchedule(current: nil)
        precondition(schedule.usable(at: 0) == nil && schedule.shouldRenew(at: 0))
        schedule.began(at: 0); schedule.ended(with: nil)
        precondition(!schedule.shouldRenew(at: 899) && schedule.shouldRenew(at: 900))
        precondition(!schedule.shouldReplace(at: 899) && schedule.shouldReplace(at: 900))

        // A good pass is used until it ends and renewed before that.
        schedule = PassSchedule(current: pass("one", renew: 10_000, expires: 20_000))
        precondition(schedule.usable(at: 9_999) == "one" && !schedule.shouldRenew(at: 9_999))
        precondition(schedule.usable(at: 10_000) == "one" && schedule.shouldRenew(at: 10_000))
        precondition(schedule.usable(at: 20_000) == nil)

        // A failed renewal keeps the pass there is.
        schedule.began(at: 10_000); schedule.ended(with: nil)
        precondition(schedule.usable(at: 10_001) == "one")

        // Turned away right after getting one: wait a minute before the next.
        schedule.began(at: 11_000); schedule.ended(with: pass("two", renew: 30_000, expires: 40_000))
        precondition(schedule.usable(at: 11_001) == "two")
        precondition(!schedule.shouldReplace(at: 11_059) && schedule.shouldReplace(at: 11_060))
        print("Score pass checks passed")
    }
}
