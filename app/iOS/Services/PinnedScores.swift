import ActivityKit
import SwiftUI

/// iOS implementation of the pin control shared with the Mac score list.
@MainActor
final class PinnedCapsuleManager: ObservableObject {
    static let shared = PinnedCapsuleManager()
    @Published private(set) var pinnedMatchIds: Set<Int> = []
    @Published var errorMessage: String?
    private var observers: [String: Task<Void, Never>] = [:]

    func isPinned(_ id: Int) -> Bool { pinnedMatchIds.contains(id) }

    func restore() {
        let active = Activity<ScoreActivityAttributes>.activities.filter {
            $0.activityState == .active || $0.activityState == .stale
        }
        pinnedMatchIds = Set(active.map { $0.attributes.matchId })
        for activity in active { observe(activity) }
    }

    func toggle(matchId: Int) {
        if isPinned(matchId) {
            AppAnalytics.capsuleUnpinned(sport: AppSession.shared.matches.first { $0.id == matchId }?.sport ?? "")
            unpin(matchId: matchId)
            return
        }
        guard ActivityAuthorizationInfo().areActivitiesEnabled else {
            errorMessage = "Live Activities are disabled. Enable them for this app in Settings to pin scores."
            return
        }
        let session = AppSession.shared
        guard let match = session.matches.first(where: { $0.id == matchId }), session.isOn(match) else {
            errorMessage = "You can pin a match once it is live."
            return
        }
        let versus = match.layout == .versus
        let look = session.prefs.settings.look
        let wash = look.wash(WashSource(match))
        if versus {
            ActivityBadges.removeAll(except: pinnedMatchIds)
            ActivityBadges.save(TeamLogoStore.shared.image(for: match.sides[0].logo ?? ""), for: matchId, .home)
            ActivityBadges.save(TeamLogoStore.shared.image(for: match.sides[1].logo ?? ""), for: matchId, .away)
        }
        let attributes = ScoreActivityAttributes(
            matchId: matchId, icon: Symbol.safe(session.catalog.sport(match.sport)?.icon ?? ""),
            home: versus ? match.sides[0].name : match.name, away: versus ? match.sides[1].name : "",
            homeCode: versus ? match.sides[0].short : "", awayCode: versus ? match.sides[1].short : "",
            competition: match.league,
            glass: look.glass, leadingTints: wash?.leading.map { [Self.hex($0)] }, trailingTints: wash?.trailing.map { [Self.hex($0)] }
        )
        do {
            // The app still polls while open; ActivityKit receives background updates directly.
            let activity = try Activity.request(attributes: attributes, content: content(for: match), pushType: PushRegistration.isConfigured && !DemoMode.isActive ? .token : nil)
            pinnedMatchIds.insert(matchId)
            AppAnalytics.capsulePinned(sport: match.sport)
            observe(activity)
        } catch {
            errorMessage = "Couldn't pin this score. Try again or remove another pinned match."
            AppLog.error(.app, "live_activity_start_failed", error: error)
        }
    }

    func unpin(matchId: Int) {
        pinnedMatchIds.remove(matchId)
        for activity in Activity<ScoreActivityAttributes>.activities where activity.attributes.matchId == matchId {
            PushRegistration.shared.removeActivity(activity.id)
            Task { await activity.end(nil, dismissalPolicy: .immediate) }
        }
    }

    func synchronize() async {
        restore()
        let session = AppSession.shared
        let matches = session.matches + session.neighborMatches.values.flatMap { $0 }
        for activity in Activity<ScoreActivityAttributes>.activities {
            guard !Task.isCancelled else { return }
            guard activity.activityState == .active || activity.activityState == .stale else { continue }
            // A demo score outlives the app, but not the demo.
            if !DemoMode.isActive, DemoScript.matches.contains(where: { $0.id == activity.attributes.matchId }) {
                await activity.end(nil, dismissalPolicy: .immediate)
                pinnedMatchIds.remove(activity.attributes.matchId)
                continue
            }
            guard let match = matches.first(where: { $0.id == activity.attributes.matchId }) else {
                if session.scheduleState == .ready {
                    await activity.end(nil, dismissalPolicy: .immediate)
                    pinnedMatchIds.remove(activity.attributes.matchId)
                }
                continue
            }
            let content = content(for: match)
            if !session.isOn(match) {
                await activity.end(content, dismissalPolicy: .after(Date().addingTimeInterval(3600)))
                pinnedMatchIds.remove(match.id)
            } else {
                await activity.update(content)
            }
        }
    }

    private static func hex(_ color: Color) -> String {
        let rgb = color.resolve(in: EnvironmentValues())
        return [rgb.red, rgb.green, rgb.blue].map { String(format: "%02X", Int(min(max($0, 0), 1) * 255)) }.joined()
    }

    private func content(for match: Match) -> ActivityContent<ScoreActivityAttributes.ContentState> {
        let session = AppSession.shared
        let read = session.freshness[match.sport]?.readAt ?? .distantPast
        let delayed = session.liveStatus(of: match) == .delayed
        // The demo is paused while the app is away, which isn't a delay.
        let staleDate = DemoMode.isActive ? nil : delayed ? Date() : Date().addingTimeInterval(Freshness.maxScoreAge)
        return ActivityContent(
            state: .init(score: match.scoreline, clock: match.statusText ?? "Live", note: match.scoreNote,
                         updatedAt: read, finished: !session.isOn(match)),
            staleDate: staleDate
        )
    }

    private func observe(_ activity: Activity<ScoreActivityAttributes>) {
        PushRegistration.shared.observe(activity)
        guard observers[activity.id] == nil else { return }
        observers[activity.id] = Task { [weak self] in
            for await state in activity.activityStateUpdates {
                if state == .dismissed || state == .ended {
                    self?.pinnedMatchIds.remove(activity.attributes.matchId)
                    self?.observers[activity.id] = nil
                    PushRegistration.shared.removeActivity(activity.id)
                    return
                }
            }
        }
    }
}
