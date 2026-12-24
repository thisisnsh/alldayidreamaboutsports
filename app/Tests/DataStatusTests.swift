import Foundation

@main
struct DataStatusTests {
    static func main() {
        let now = Date(timeIntervalSince1970: 10_000)
        precondition(Freshness().status(at: now) == .checking)
        precondition(Freshness(failed: true).status(at: now) == .delayed)
        precondition(Freshness(readAt: now, updatedAt: 10_000).status(at: now) == .current)
        // One failed read doesn't matter while what's on screen is recent.
        precondition(Freshness(readAt: now, updatedAt: 9_990, failed: true).status(at: now) == .current)
        // Reads work but the scores in them have stopped.
        precondition(Freshness(readAt: now, updatedAt: 10_000 - 180).status(at: now) == .current)
        precondition(Freshness(readAt: now, updatedAt: 10_000 - 181).status(at: now) == .delayed)
        // The scores were fine when last read, but that was a while ago.
        precondition(Freshness(readAt: now.addingTimeInterval(-151), updatedAt: 10_000).status(at: now) == .delayed)
        // This device's clock is an hour fast.
        let fast = now.addingTimeInterval(3600)
        precondition(Freshness(readAt: fast, updatedAt: 10_000).status(at: fast) == .delayed)
        precondition(Freshness(readAt: fast, updatedAt: 10_000).status(at: fast, serverOffset: -3600) == .current)
        print("Live score freshness checks passed")
    }
}
