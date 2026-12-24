#if os(macOS)
import AppKit
#endif
import Foundation
import SwiftUI

/// Central app state: preferences, the catalog of everything that can be
/// followed, and the matches of whatever is.
@MainActor
final class AppSession: ObservableObject {
    static let shared = AppSession()

    @Published var prefs: AppPrefs = .empty
    @Published private(set) var catalog = CatalogIndex()
    /// Followed matches today, plus any still going from an earlier day.
    @Published private(set) var matches: [Match] = []
    /// Followed matches yesterday (-1) and tomorrow (1).
    @Published private(set) var neighborMatches: [Int: [Match]] = [:]
    @Published private(set) var scheduleState: DataLoadState = .loading
    @Published private(set) var catalogState: DataLoadState = .loading
    /// How current each sport's live scores are.
    @Published private(set) var freshness: [String: Freshness] = [:]
    @Published private(set) var isRefreshing = false
    private var isRefreshingCatalog = false

    private let defaults = AppDefaults.shared

    /// One match with what's needed to tell an older file from a newer one.
    private struct Kept {
        var match: Match
        /// When the file it came from was current.
        var asOf: Int
        /// The last UTC day whose file listed it: when a match that took
        /// several days was last played.
        var lastDay: String?
    }
    private var kept: [Int: Kept] = [:]
    private var tracker = MomentTracker()
    /// The local day `publish()` last sorted matches into.
    private var projectedDay: Date?

    private enum CacheKey {
        static let followed = "followedIds"
        static let settings = "settings"
        /// Left behind by versions that only had football. The ids in them
        /// mean nothing now.
        static let retired = ["fanTeamIds", "cachedFixtures", "matchArchive", "fixtureBootstrapDates", "handledEventIds"]
    }

    // MARK: Following

    var followedIds: Set<Int> { Set(prefs.followedIds) }
    var followedTeams: [Team] { prefs.followedIds.compactMap(catalog.team) }
    /// The sports with something followed in them, in catalog order.
    var followedSports: [Sport] {
        let ids = Set(prefs.followedIds.compactMap(catalog.sportId(ofTeam:)))
        return catalog.sports.filter { ids.contains($0.id) }
    }

    func followedMatches(in sport: String) -> [Match] {
        let followed = followedIds
        return kept.values.lazy.map(\.match).filter { $0.sport == sport && $0.interest(for: followed) != .none }
    }

    // MARK: Lifecycle

    func bootstrap() {
        AppLog.info(.app, "session_bootstrap_start")
        for key in CacheKey.retired { defaults.removeObject(forKey: key) }
        loadLocalPrefs()
        catalog = CatalogIndex(CatalogCache.load())
        #if DEV_BACKEND
        // The demo decides who you follow, so what it plays always shows.
        // Teams picked in a Debug build last until the next launch.
        prefs.followedIds = DemoScript.followed
        #endif
        applyApplicationTheme()
        AppAnalytics.syncSettingProperties(prefs.settings)
        #if DEV_BACKEND
        Task { await refreshCatalog() }
        #else
        // Runs from here on, menu open or not.
        LiveStore.shared.start()
        #endif
        AppLog.info(.app, "session_bootstrap_complete followed=\(prefs.followedIds.count) sports=\(followedSports.count)")
    }

    /// Closes the menu (killing its refresh timer).
    func stopAllActivity() {
        #if os(macOS)
        MenuPopoverController.shared.close()
        #endif
    }

    // MARK: Demo

    /// DemoMode is switching on: drop every real match and follow the demo's
    /// teams for this session only (never saved, see `persistFollowed`).
    /// DemoEngine fills the board from here.
    func enterDemo(following ids: [Int]) {
        clearMatches()
        prefs.followedIds = ids
        scheduleState = .ready
    }

    /// DemoMode is switching off: the user's own teams and real scores back.
    func leaveDemo() {
        clearMatches()
        prefs.followedIds = defaults.array(forKey: CacheKey.followed) as? [Int] ?? []
        LiveStore.shared.start()
        Task { await refresh() }
    }

    // MARK: Prefs

    func setFollowed(_ ids: [Int]) {
        let before = followedIds, sportsBefore = followedSports.count
        var seen: Set<Int> = []
        let ids = ids.filter { seen.insert($0).inserted }
        prefs.followedIds = ids
        persistFollowed()
        AppLog.info(.prefs, "followed_changed old=\(before.count) new=\(ids.count)")
        for id in seen.subtracting(before) {
            AppAnalytics.teamFollow(teamId: id, sport: catalog.sportId(ofTeam: id) ?? "", count: ids.count)
        }
        for id in before.subtracting(seen) {
            AppAnalytics.teamUnfollow(teamId: id, sport: catalog.sportId(ofTeam: id) ?? "", count: ids.count)
        }
        publish()
        // A sport followed for the first time has nothing loaded yet.
        guard !DemoMode.isActive, !seen.subtracting(before).isEmpty else { return }
        if followedSports.count > sportsBefore { scheduleState = .loading }
        Task { await LiveStore.shared.refresh() }
    }

    /// Settings are device-local on Mac; iOS syncs alert preferences with its isolated push service. The anonymous
    /// analytics below see only which toggles flipped, never any identity.
    func updateSettings(_ mutate: (inout PrefSettings) -> Void) {
        let before = prefs.settings
        mutate(&prefs.settings)
        persistSettings()
        if before.theme != prefs.settings.theme {
            // SwiftUI's preferredColorScheme(nil) alone does not immediately
            // clear an existing AppKit window/popover override. Apply the
            // preference at the application level so open window chrome and
            // the menu update when switching back to System.
            applyApplicationTheme()
            // Overlay panels carry their own appearance overrides, so keep
            // them synchronized separately.
            #if os(macOS)
            OverlayManager.shared.applyOverlayTheme()
            PinnedCapsuleManager.shared.applyTheme()
            #endif
        }
        reportSettingsChange(before: before, after: prefs.settings)
    }

    private func applyApplicationTheme() {
        #if os(macOS)
        NSApp.appearance = (prefs.settings.theme ?? .system).appKitAppearance
        #endif
    }

    /// Emit one `setting_changed` per field that actually changed.
    private func reportSettingsChange(before: PrefSettings, after: PrefSettings) {
        if before.launchAtLogin != after.launchAtLogin {
            AppAnalytics.settingChanged(.launchAtLogin, enabled: after.launchAtLogin ?? false)
        }
        if before.goalCenter != after.goalCenter {
            AppAnalytics.settingChanged(.goalCenter, enabled: after.goalCenter ?? true)
        }
        // The enum-valued settings take the `value:` overload; the booleans
        // above take `enabled:`.
        if before.theme != after.theme {
            AppAnalytics.settingChanged(.theme, value: (after.theme ?? .system).rawValue)
        }
        if before.glass != after.glass {
            AppAnalytics.settingChanged(.glass, enabled: after.glass ?? true)
        }
        if before.glassTint != after.glassTint {
            AppAnalytics.settingChanged(.glassTint, value: (after.glassTint ?? .matchDay).rawValue)
        }
        if before.capsuleSize != after.capsuleSize {
            AppAnalytics.settingChanged(.capsuleSize, value: (after.capsuleSize ?? .medium).rawValue)
        }
        if before.notchDropSize != after.notchDropSize {
            AppAnalytics.settingChanged(.notchDropSize, value: (after.notchDropSize ?? .medium).rawValue)
        }
        if before.alertDuration != after.alertDuration {
            AppAnalytics.settingChanged(.alertDuration, value: (after.alertDuration ?? .medium).rawValue)
        }
        if before.confettiDuration != after.confettiDuration {
            AppAnalytics.settingChanged(.confettiDuration, value: (after.confettiDuration ?? .medium).rawValue)
        }
        if before.level != after.level {
            AppAnalytics.settingChanged(.alertLevel, value: String(after.level))
        }
        let old = before.alertChoices ?? [:], new = after.alertChoices ?? [:]
        // Picking a preset clears the lot, which says nothing about each one.
        for key in Set(old.keys).union(new.keys) where old[key] != new[key] && before.level == after.level {
            AppAnalytics.eventTypeToggled(type: key, enabled: new[key] ?? !(old[key] ?? true))
        }
    }

    private func loadLocalPrefs() {
        prefs.followedIds = defaults.array(forKey: CacheKey.followed) as? [Int] ?? []
        if let data = defaults.data(forKey: CacheKey.settings),
           let settings = try? JSONDecoder().decode(PrefSettings.self, from: data) {
            prefs.settings = settings
        }
    }

    private func persistFollowed() {
        // The demo's teams (and any picked during it) last the session only.
        guard !DemoMode.isActive else { return }
        defaults.set(prefs.followedIds, forKey: CacheKey.followed)
    }

    private func persistSettings() {
        if let data = try? JSONEncoder().encode(prefs.settings) {
            defaults.set(data, forKey: CacheKey.settings)
        }
    }

    // MARK: Catalog

    func refreshCatalog() async {
        guard !isRefreshingCatalog else { return }
        isRefreshingCatalog = true
        if catalogState != .ready { catalogState = .loading }
        defer { isRefreshingCatalog = false }
        do {
            let fresh = try await ScoresClient.catalog().validated()
            catalog = CatalogIndex(fresh)
            CatalogCache.save(fresh)
            catalogState = .ready
            AppLog.info(.catalog, "refresh_complete sports=\(catalog.sports.count) teams=\(catalog.teamCount)")
            publish()
        } catch ScoresError.notModified {
            if catalogState == .ready { return }
            // Read once but refused by `validated()`: start over next time.
            ScoresETagStore.shared.remove(for: ScoresPath.catalog)
            catalogState = .unavailable
        } catch {
            AppLog.error(.catalog, "refresh_failed", error: error)
            // The list already loaded this launch is still good.
            if catalogState != .ready { catalogState = .unavailable }
        }
    }

    // MARK: Matches

    /// Read everything again: opening the menu, or its Retry.
    func refresh() async {
        guard !isRefreshing, !DemoMode.isActive else { return }
        isRefreshing = true
        defer { isRefreshing = false }
        await LiveStore.shared.refresh()
    }

    /// Take in one file and alert on what's new in it. `day` is nil for the
    /// live file. Returns whether a followed match changed. The caller
    /// `publish()`es once everything it read is in.
    @discardableResult
    func apply(_ file: MatchFile, sport: String, day: String?) -> Bool {
        if file.rejected > 0 {
            AppLog.info(.fixtures, "matches_rejected sport=\(sport) count=\(file.rejected)")
            AppAnalytics.snapshotRejected(reason: "invalid_match")
        }
        let followed = followedIds
        var changed = false
        var alerts: [MatchAlert] = []
        for match in file.matches where match.sport == sport {
            let old = kept[match.id]
            let lastDay = [old?.lastDay, day].compactMap { $0 }.max()
            // Files are cached separately, so one can arrive with older scores
            // than the other already gave us.
            if let old, old.asOf > file.updatedAt {
                kept[match.id]?.lastDay = lastDay
                continue
            }
            kept[match.id] = Kept(match: match, asOf: file.updatedAt, lastDay: lastDay)
            guard match.interest(for: followed) != .none else { continue }
            if old?.match != match { changed = true }
            for moment in tracker.news(in: match, now: ServerClock.now) {
                guard let sport = catalog.sport(match.sport),
                      let alert = MatchAlert(match: match, moment: moment, sport: sport, followed: followed) else { continue }
                alerts.append(alert)
            }
        }
        // The day's file is the full list: a match it no longer has was moved
        // or withdrawn.
        if let day {
            let listed = Set(file.matches.map(\.id))
            for (id, row) in kept where row.match.sport == sport && row.asOf <= file.updatedAt && !listed.contains(id)
                && (row.lastDay == day || MatchDate.day(row.match.startsAt) == day) {
                kept[id] = nil
            }
        }
        if !alerts.isEmpty {
            // Whatever an alert opens reads the list, so the match goes there first.
            publish()
            AppAnalytics.matchEventsEmitted(alerts)
            for alert in alerts.sorted(by: { $0.moment.seenAt < $1.moment.seenAt }) { AlertRouter.shared.route(alert) }
        }
        return changed
    }

    /// Under way, and not a leftover whose end was never seen.
    func isOn(_ match: Match, at now: Date = Date()) -> Bool {
        let longest: TimeInterval = catalog.sport(match.sport)?.multiDay == true ? 8 * 86400 : 12 * 3600
        return match.isActive && now.timeIntervalSince(match.startsAt) < longest
    }

    /// Sort the followed matches into yesterday, today and tomorrow, by the
    /// user's own calendar.
    func publish() {
        let calendar = Calendar.current
        let now = Date()
        let today = calendar.startOfDay(for: now)
        projectedDay = today

        func offset(_ row: Kept) -> Int? {
            let match = row.match
            if isOn(match, at: now) { return 0 }
            var day = calendar.startOfDay(for: match.startsAt)
            // A match over several days belongs to the day it ended.
            if match.status == .finished, catalog.sport(match.sport)?.multiDay == true,
               let last = row.lastDay?.split(separator: "-").compactMap({ Int($0) }), last.count == 3,
               let ended = calendar.date(from: DateComponents(year: last[0], month: last[1], day: last[2])) {
                day = max(day, min(ended, today))
            }
            return calendar.dateComponents([.day], from: today, to: day).day
        }

        let followed = followedIds
        var days: [Int: [Match]] = [-1: [], 0: [], 1: []]
        var stale: [Int] = []
        for (id, row) in kept {
            guard let offset = offset(row) else { continue }
            if offset < -3 { stale.append(id) }
            guard days[offset] != nil, row.match.interest(for: followed) != .none else { continue }
            days[offset]?.append(row.match)
        }
        for id in stale { kept[id] = nil }
        tracker.forget(except: Set(kept.keys))
        for offset in days.keys {
            days[offset]?.sort { ($0.startsAt, $0.id) < ($1.startsAt, $1.id) }
        }
        let todays = days.removeValue(forKey: 0) ?? []
        // Every view of the app hangs off these: only touch them for a change.
        if matches != todays { matches = todays }
        if neighborMatches != days { neighborMatches = days }
    }

    /// The followed matches on `offset` days from today (-1, 0 or 1).
    func matches(dayOffset offset: Int) -> [Match] {
        offset == 0 ? matches : neighborMatches[offset] ?? []
    }

    /// The lists are sorted by local day, so midnight moves them on by itself.
    func reprojectIfDayChanged() {
        guard projectedDay != Calendar.current.startOfDay(for: Date()) else { return }
        publish()
    }

    /// `false` = at least one file is missing. That only matters to someone
    /// looking at an empty list, so it's not an error while anything shows.
    func scheduleLoaded(_ loaded: Bool) {
        let state: DataLoadState = loaded ? .ready : .unavailable
        if scheduleState != state { scheduleState = state }
    }

    func noteLiveRead(_ sport: String, updatedAt: Int?) {
        freshness[sport] = Freshness(readAt: Date(), updatedAt: updatedAt ?? freshness[sport]?.updatedAt ?? 0)
    }

    func noteLiveFailure(_ sport: String) {
        freshness[sport, default: Freshness()].failed = true
    }

    func liveStatus(of match: Match, at date: Date = Date()) -> Freshness.Status {
        // Demo scores move only on scripted beats, and stop when the script
        // does: a quiet minute there isn't a delayed feed.
        if DemoMode.isActive { return .current }
        return (freshness[match.sport] ?? Freshness()).status(at: date, serverOffset: ServerClock.offset)
    }

    /// Whatever happens before the next read is old news. iPhone only: the
    /// push service has already announced what happened in the background.
    func forgetSeenMoments() {
        // Nothing happens in the demo while the app is away: it's paused.
        guard !DemoMode.isActive else { return }
        tracker.reset()
    }

    func clearMatches() {
        kept = [:]
        tracker.reset()
        matches = []
        neighborMatches = [:]
        freshness = [:]
        scheduleState = .loading
        LiveStore.shared.reset()
        AppLog.info(.fixtures, "matches_cleared")
    }
}

/// The last catalog read, so sports and teams are there before the network
/// is. A short built-in one covers the very first launch.
enum CatalogCache {
    private static var file: URL? {
        guard let folder = FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask).first,
              let bundle = Bundle.main.bundleIdentifier else { return nil }
        return folder.appending(path: bundle, directoryHint: .isDirectory).appending(path: "catalog-v2.json")
    }

    static func load() -> Catalog? {
        for url in [file, Bundle.main.url(forResource: "SeedCatalog", withExtension: "json")] {
            guard let url, let data = try? Data(contentsOf: url),
                  let catalog = try? JSONDecoder().decode(Catalog.self, from: data).validated() else { continue }
            return catalog
        }
        return nil
    }

    static func save(_ catalog: Catalog) {
        guard let file else { return }
        Task.detached(priority: .utility) {
            guard let data = try? JSONEncoder().encode(catalog) else { return }
            try? FileManager.default.createDirectory(at: file.deletingLastPathComponent(), withIntermediateDirectories: true)
            try? data.write(to: file, options: .atomic)
        }
    }
}
