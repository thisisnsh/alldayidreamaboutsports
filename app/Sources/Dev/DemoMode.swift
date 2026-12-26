import SwiftUI

/// Made-up matches on demand, in every build and never by themselves. A
/// live-scores app is blank whenever nothing you follow is on, so App Review
/// can tap the version in Settings five times (`VersionLabel`) to swap the real
/// scores for the DemoScript show: every sport, across yesterday, today and
/// tomorrow, with goals, wickets and results firing through the real pipeline.
///
/// It lasts the session: nothing the demo touches is saved (what's followed, the
/// review-prompt count), so leaving it, or quitting, puts the real app back
/// exactly as it was.
@MainActor
final class DemoMode: ObservableObject {
    static let shared = DemoMode()

    @Published private(set) var isActive = false

    static var isActive: Bool { shared.isActive }

    /// Taps on the version in Settings that turn the demo on.
    static let tapsToActivate = 5

    /// Swap in the demo and play it from the top. Already on: restart it, so
    /// the gesture doubles as a replay.
    func activate() {
        if !isActive {
            isActive = true
            LiveStore.shared.stop()
            clearOverlays()
            AppSession.shared.enterDemo(following: DemoScript.followed)
            AppAnalytics.demoActivated()
            AppLog.info(.app, "demo_mode_activated")
        }
        DemoEngine.shared.restart()
    }

    /// Back to real scores and the user's own teams.
    func exit() {
        guard isActive else { return }
        DemoEngine.shared.stop()
        isActive = false
        clearOverlays()
        AppSession.shared.leaveDemo()
        AppAnalytics.demoExited()
        AppLog.info(.app, "demo_mode_exited")
    }

    /// Pills, celebrations and pinned capsules belong to one data source;
    /// none may outlive the switch to the other.
    private func clearOverlays() {
        #if os(macOS)
        OverlayManager.shared.dismissAll()
        #endif
        for matchId in PinnedCapsuleManager.shared.pinnedMatchIds {
            PinnedCapsuleManager.shared.unpin(matchId: matchId)
        }
    }
}

/// The version, at the foot of Settings. Five quick taps start the demo, or
/// replay it. Unmarked on purpose: only App Review is told.
struct VersionLabel: View {
    /// Go to the matches, where the demo plays.
    let showMatches: () -> Void
    @State private var taps: [Date] = []

    var body: some View {
        Text("Version \(AppEnvironment.appVersion) (\(AppEnvironment.buildNumber))\(Self.profile)")
            .font(.footnote)
            .foregroundStyle(.secondary)
            .padding(.horizontal, 20)
            .padding(.vertical, 8)
            .contentShape(Rectangle())
            .onTapGesture {
                // Taps more than 3 seconds apart start over.
                let now = Date()
                taps = taps.filter { now.timeIntervalSince($0) < 3 } + [now]
                guard taps.count >= DemoMode.tapsToActivate else { return }
                taps = []
                DemoMode.shared.activate()
                showMatches()
            }
    }

    #if DEV_BACKEND || STAGING
    private static let profile = " · \(AppEnvironment.profileName)"
    #else
    private static let profile = ""
    #endif
}
