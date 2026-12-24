import AppKit
import StoreKit

/// Asks for an App Store rating when a followed team scores or wins: every 6th
/// time (6th, 12th, 18th, …), but never twice within a week. It's the best
/// moment to ask, and spacing them out keeps it from nagging. StoreKit still decides
/// whether the sheet actually appears (at most 3 times a year in App Store
/// builds).
@MainActor
enum ReviewPrompt {
    /// Keeps its old name so the count carries over.
    private static let countKey = "followedTeamGoals"
    private static let lastRequestKey = "reviewLastRequestedAt"
    private static let interval = 6
    private static let minGap: TimeInterval = 7 * 24 * 60 * 60
    /// Let the pill land before the review sheet takes focus.
    private static let delay: Duration = .seconds(4)

    /// Called once per celebration: a moment is only ever announced once.
    static func recordCelebration(_ alert: MatchAlert) {
        // The demo's goals aren't the user's teams scoring.
        guard !DemoMode.isActive else { return }
        let count = AppDefaults.shared.integer(forKey: countKey) + 1
        AppDefaults.shared.set(count, forKey: countKey)
        guard count % interval == 0 else { return }
        let now = Date()
        if let last = AppDefaults.shared.object(forKey: lastRequestKey) as? Date,
           now.timeIntervalSince(last) < minGap {
            AppLog.info(.fixtures, "review_skipped count=\(count) reason=asked_this_week")
            return
        }
        AppDefaults.shared.set(now, forKey: lastRequestKey)
        AppLog.info(.fixtures, "review_requested count=\(count)")
        AppAnalytics.reviewRequested(celebrations: count)
        Task {
            try? await Task.sleep(for: delay)
            // Menu bar app: nothing of ours is frontmost, so bring the app
            // forward or the sheet can open behind whatever the user is in.
            NSApp.activate(ignoringOtherApps: true)
            SKStoreReviewController.requestReview()
        }
    }
}
