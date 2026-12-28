import Foundation
import FirebaseAnalytics

/// Anonymous product analytics via Firebase Analytics (free, unlimited, and
/// anonymous — it identifies an *app instance* by a random id; the app has no
/// accounts). App version, OS version, device model, first_open and
/// session counts are collected automatically; this layer adds the product, UI
/// and pipeline events we actually want to learn from (do people follow teams?
/// do they tap celebrations? which settings do they toggle? did the goal reach
/// the screen?).
///
/// ANONYMITY IS THE CONTRACT. `Analytics.setUserID` is never called. No event
/// says which team, player or match: together those would describe one person.
/// Sports, leagues, choices and ranges are as close as it gets. No tokens, no
/// free text, and no error's `localizedDescription` (it can carry a URL).
///
/// No-ops whenever Firebase isn't configured, which is every Debug build, so
/// local work never pollutes the data.
///
/// NOTHING HERE FIRES ON A POLL TICK. The live loop reads scores every few
/// seconds for the length of a match; every pipeline event below is gated on
/// something having actually happened (new moments, a match rejected, a set
/// displayed, a fetch failing), so a quiet match emits nothing at all.
@MainActor
enum AppAnalytics {
    private static let appOpenEvent = AnalyticsEventAppOpen
    private static let screenViewEvent = AnalyticsEventScreenView
    private static let screenNameParameter = AnalyticsParameterScreenName

    // MARK: App metadata

    /// Firebase collects its own app version automatically, but this publishes
    /// the exact marketing.build value we use for releases.
    static func configureAppMetadata() {
        let version = AppEnvironment.fullAppVersion
        // Both apps report to one place, which would otherwise call them both iOS.
        let platform = AppEnvironment.platform
        setUserProperty(version, forName: "app_version_full")
        setUserProperty(platform, forName: "app_platform")
        setDefaultEventParameters(["app_version_full": version, "app_platform": platform])
    }

    /// Enough to see whether people follow few or many, without a number that stands out.
    static func range(_ count: Int) -> String {
        switch count {
        case ...0: "0"
        case 1: "1"
        case 2 ... 5: "2-5"
        case 6 ... 20: "6-20"
        case 21 ... 50: "21-50"
        default: "51+"
        }
    }

    // MARK: UI primitives

    /// Fired once per launch from `applicationDidFinishLaunching`, immediately
    /// after `FirebaseApp.configure()`.
    static func appOpen() {
        log(appOpenEvent)
    }

    /// One per surface, from `.onAppear` (or, for the reused menu popover, from
    /// the controller that shows it).
    static func screenView(_ screen: String, _ parameters: [String: Any] = [:]) {
        log(screenViewEvent, parameters.merging([screenNameParameter: screen]) { _, name in name })
    }

    /// How long the menu popover stayed open — whether people read the board or
    /// bounce off it.
    static func menuClosed(openSeconds: Double) {
        log("menu_closed", ["open_seconds": Int(openSeconds.rounded())])
    }

    // MARK: Controls
    //
    // ONE EVENT PER QUESTION, named for what the user did — the shape
    // `team_follow` and `celebration_tap` already set. Not a single
    // `button_click` carrying a `button_name`: an event name shows up in the
    // console's Events list with its own count and can be marked a key event on
    // its own, whereas a parameter is invisible in every standard report until
    // it is registered as a custom dimension. At ~20 controls the 500-name
    // budget is nowhere near binding, so the reporting wins for free.
    //
    // A parameter appears only where the SAME action has several entry points
    // and both the total and the split are worth having — `app_quit`'s
    // `source`. A control whose click is
    // already reported by the thing it triggers gets no event of its own:
    // switching the confetti on is `celebration_preview`.

    /// The last onboarding step's "Show me", or the last tap on an iPhone; the step funnel itself is the `onboarding_*` screen views.
    static func onboardingCompleted(followed: Int, sports: Int) {
        log("onboarding_completed", ["followed": range(followed), "sport_count": sports])
    }

    static func teamPickerOpened() {
        log("team_picker_opened")
    }

    static func settingsOpened() {
        log("settings_opened")
    }

    static func featureRequested() {
        log("feature_requested")
    }

    static func bugReported() {
        log("bug_reported")
    }

    /// A followed team's goal or win hit the review cadence (every 6th, at most
    /// once a week) and we asked StoreKit — which may still decline to show it.
    static func reviewRequested(celebrations: Int) {
        log("review_requested", ["goals": celebrations])
    }

    /// Every Quit in the app. `source` says which one: `menu` (the popover's confirmed Quit) or
    /// `status_menu` (the status item's right-click menu).
    static func appQuit(source: String) {
        log("app_quit", ["source": source])
    }

    // MARK: Capsules

    /// To the screen on a Mac, to the Lock Screen on an iPhone.
    static func capsulePinned(sport: String) {
        log("capsule_pinned", ["sport": sport])
    }

    static func capsuleUnpinned(sport: String) {
        log("capsule_unpinned", ["sport": sport])
    }

    // MARK: Matches

    /// A match opened: its card, its details or its own screen. `status`: is it live scores people come for?
    static func matchOpened(sport: String, status: String) {
        log("match_opened", ["sport": sport, "status": status])
    }

    /// A part of a match, team or league page: line-ups, squad, scorers. Never whose.
    static func pageSectionViewed(page: String, section: String, sport: String) {
        log("page_section_viewed", ["page": page, "section": section, "sport": sport])
    }

    /// The Yesterday / Today / Tomorrow switch.
    static func dayViewed(offset: Int) {
        log("day_viewed", ["day": offset < 0 ? "yesterday" : offset > 0 ? "tomorrow" : "today"])
    }

    // MARK: iPhone alerts

    /// The answer to iOS's own question.
    static func alertPermission(allowed: Bool) {
        log(allowed ? "alert_permission_allowed" : "alert_permission_denied")
    }

    /// A notification or a pinned score was tapped. `source`: `push` (app was
    /// closed), `local` (app was open) or `pinned`.
    static func alertOpened(source: String) {
        log("alert_opened", ["source": source])
    }

    /// Our server knows what to send this phone. Next to `alert_permission_allowed`,
    /// shows how many never get that far.
    static func alertsRegistered() {
        log("alerts_registered")
    }

    // MARK: Following

    /// The league, never the team: a list of teams is one person's.
    static func teamFollow(leagueId: Int?, sport: String, count: Int) {
        log("team_follow", ["league_id": leagueId.map(String.init) ?? "", "sport": sport, "followed": range(count)])
    }

    static func teamUnfollow(leagueId: Int?, sport: String, count: Int) {
        log("team_unfollow", ["league_id": leagueId.map(String.init) ?? "", "sport": sport, "followed": range(count)])
    }

    /// How much is followed now, for comparing people who follow a lot and a little.
    static func syncFollowing(teams: Int, sports: Int) {
        setUserProperty(range(teams), forName: "followed_teams")
        setUserProperty(String(sports), forName: "followed_sports")
    }

    /// "Follow all" / "Unfollow all" on a league header. The per-team
    /// `team_follow` / `team_unfollow` events still fire; these are the marker
    /// that says they came from one bulk action rather than N taps.
    static func leagueFollowAll(leagueId: Int, count: Int) {
        log("league_follow_all", ["league_id": String(leagueId), "count": count])
    }

    static func leagueUnfollowAll(leagueId: Int, count: Int) {
        log("league_unfollow_all", ["league_id": String(leagueId), "count": count])
    }

    // MARK: Celebrations

    /// A followed team scored or won and the confetti fired.
    static func celebrationShown() {
        log("celebration_shown", [:])
    }

    /// Settings → Confetti switched on (plays a sample burst).
    static func celebrationPreview() {
        log("celebration_preview", [:])
    }

    // MARK: Settings
    //
    // One event per setting, for the same reason the controls above are
    // individual: "how many settings got changed" is a number nobody asks for,
    // while every real question — do people turn confetti off, does anyone move
    // the capsule to the bottom — is about ONE setting. A single
    // `setting_changed` made all of them one console row that says nothing
    // until you register `key` as a custom dimension.
    //
    // The per-event-type alert switches are the deliberate exception below:
    // "which events do people mute" is a ranking across every sport's, and a
    // ranking wants one table, not a hundred rows to hunt down.

    /// Every setting the app reports, and the two names it owns: the event
    /// (`setting_<key>_changed`) and the user property (`pref_<key>`). One case
    /// per setting, so the whole reportable settings surface is this list — and
    /// so the event and the property can never drift apart the way two loose
    /// string literals could. The shared `setting_` prefix sorts all of them
    /// together in the console's Events list.
    enum Setting: String {
        case launchAtLogin = "launch_at_login"
        case goalCenter = "goal_center"
        case theme
        case colorTheme = "color_theme"
        case teamColors = "team_colors"
        case capsuleSize = "capsule_size"
        case notchDropSize = "notch_drop_size"
        case alertDuration = "alert_duration"
        case confettiDuration = "confetti_duration"
        case matchAlerts = "match_alerts"
        case keepAwake = "keep_awake"

        var event: String { "setting_\(rawValue)_changed" }
        var property: String { "pref_\(rawValue)" }
    }

    /// A boolean setting was flipped. Also mirrored to a user property so the
    /// *current* state of every install is segmentable, not just the changes.
    static func settingChanged(_ setting: Setting, enabled: Bool) {
        log(setting.event, ["enabled": enabled ? "yes" : "no"])
        setUserProperty(enabled ? "on" : "off", forName: setting.property)
    }

    /// The enum-valued twin of the above (theme, capsule size, …): the choice
    /// rides in `value` rather than a yes/no.
    static func settingChanged(_ setting: Setting, value: String) {
        log(setting.event, ["value": value])
        setUserProperty(value, forName: setting.property)
    }

    /// One event type in one sport ("football.yellow") switched by hand.
    /// Grouped on purpose — see the note above. No user property: there are
    /// more event types than properties allowed.
    static func eventTypeToggled(type: String, enabled: Bool) {
        log("setting_event_type_toggled", ["type": type, "enabled": enabled ? "yes" : "no"])
    }

    /// The overlay display picker. The display *count* only — a display id is
    /// machine-specific and has no meaning off the user's Mac.
    static func overlayDisplayChanged(displayCount: Int) {
        log("setting_overlay_display_changed", ["display_count": displayCount])
    }

    /// Push the current settings up as user properties (called at launch) so an
    /// install that never opens Settings is still counted in "% with confetti on".
    static func syncSettingProperties(_ s: PrefSettings) {
        // Only what each app has a switch for.
        #if os(macOS)
        setUserProperty((s.launchAtLogin ?? false) ? "on" : "off", forName: Setting.launchAtLogin.property)
        setUserProperty((s.matchAlerts ?? true) ? "on" : "off", forName: Setting.matchAlerts.property)
        setUserProperty((s.goalCenter ?? true) ? "on" : "off", forName: Setting.goalCenter.property)
        setUserProperty((s.capsuleSize ?? .medium).rawValue, forName: Setting.capsuleSize.property)
        setUserProperty((s.notchDropSize ?? .medium).rawValue, forName: Setting.notchDropSize.property)
        setUserProperty((s.alertDuration ?? .medium).rawValue, forName: Setting.alertDuration.property)
        setUserProperty((s.confettiDuration ?? .medium).rawValue, forName: Setting.confettiDuration.property)
        #else
        for (setting, key) in [(Setting.matchAlerts, "mobileMatchAlerts"), (.keepAwake, "mobileKeepAwake")] {
            setUserProperty(AppDefaults.shared.bool(forKey: key) ? "on" : "off", forName: setting.property)
        }
        #endif
        setUserProperty((s.theme ?? .system).rawValue, forName: Setting.theme.property)
        setUserProperty(s.look.theme.rawValue, forName: Setting.colorTheme.property)
        setUserProperty(s.look.teamColors ? "on" : "off", forName: Setting.teamColors.property)
    }

    // MARK: Live-scores pipeline

    /// Reading scores failed. DEDUPED PER SPORT PER SESSION: an outage fails on
    /// every tick, and one sustained failure would otherwise swamp every other
    /// event in the property.
    static func pollFailed(stage: String, sport: String, error: Error) {
        guard reportedPollFailures.insert("\(stage):\(sport)").inserted else { return }
        log("poll_failed", ["stage": stage, "sport": sport, "status": AppLog.errorLabel(error)])
    }

    private static var reportedPollFailures: Set<String> = []

    /// Something new happened in a followed match — once per change, never per
    /// read.
    static func matchEventsEmitted(_ alerts: [MatchAlert]) {
        guard !alerts.isEmpty else { return }
        let types = Set(alerts.map(\.key)).sorted().joined(separator: ",")
        log("match_events_emitted", ["count": alerts.count, "event_types": String(types.prefix(100))])
    }

    /// Something in a score file made no sense and was left out. Zero on a
    /// healthy day, which is why it's worth watching.
    static func snapshotRejected(reason: String) {
        log("snapshot_rejected", ["reason": reason])
    }

    // MARK: Event routing

    /// A routed event never reached the screen. Together with `eventShown` this
    /// gives the whole denominator: what fraction of what the feed produced the
    /// user actually saw, and where the rest went.
    static func eventDropped(reason: String, type: String) {
        log("event_dropped", ["reason": reason, "type": type])
    }

    static func eventShown(type: String, presentation: String) {
        log("event_shown", ["type": type, "presentation": presentation])
    }

    // MARK: Overlay

    /// One per displayed set — the unit a user actually perceives.
    static func overlaySetShown(count: Int, hasFanGoal: Bool) {
        log("overlay_set_shown", ["count": count, "has_fan_goal": hasFanGoal ? "yes" : "no"])
    }

    // MARK: Demo controls

    /// The hidden demo was switched on (five taps on the version in Settings) —
    /// in a shipped build that's almost always App Review.
    static func demoActivated() {
        log("demo_activated")
    }

    static func demoExited() {
        log("demo_exited")
    }

    /// Settings → Demo → Start again. In Debug this never reaches real Firebase
    /// (see the type doc), but surfaces through the `AppLog.debug` fallback.
    static func demoRestart() {
        log("demo_restart")
    }

    // MARK: Plumbing

    private static func setUserProperty(_ value: String?, forName name: String) {
        guard FirebaseConfigured.isConfigured else { return }
        Analytics.setUserProperty(value, forName: name)
    }

    private static func setDefaultEventParameters(_ parameters: [String: Any]) {
        guard FirebaseConfigured.isConfigured else { return }
        Analytics.setDefaultEventParameters(parameters)
    }

    private static func log(_ name: String, _ parameters: [String: Any] = [:]) {
        if FirebaseConfigured.isConfigured {
            Analytics.logEvent(name, parameters: parameters.isEmpty ? nil : parameters)
        }
        // Sorted so both the crash trail and the debug log read the same way
        // every time (dictionary order isn't stable).
        let rendered = parameters
            .sorted { $0.key < $1.key }
            .map { "\($0.key)=\($0.value)" }
            .joined(separator: " ")
        let line = "analytics_event name=\(name)\(rendered.isEmpty ? "" : " \(rendered)")"
        // Mirror every event — product, UI and pipeline — into the Crashlytics
        // breadcrumb trail, so a crash report carries the last few things the
        // user did. Doing it here covers the whole event set for one call site.
        AppLog.breadcrumb(line)
        AppLog.debug(.app, line)
    }
}
