import SwiftUI

/// The same groups in the same order as the Mac's (`Mac/Views/SettingsPage.swift`),
/// less what only a Mac has: change both together.
struct SettingsScreen: View {
    static let screen = "settings"
    @EnvironmentObject private var session: AppSession
    @AppStorage("mobileOnboardingComplete", store: AppDefaults.shared) private var onboarded = false
    @AppStorage("mobileKeepAwake", store: AppDefaults.shared) private var keepAwake = false
    @AppStorage("mobileMatchAlerts", store: AppDefaults.shared) private var matchAlerts = false
    @ObservedObject private var notifications = MatchNotifications.shared
    @ObservedObject private var demo = DemoMode.shared

    private var settings: PrefSettings { session.prefs.settings }

    var body: some View {
        NavigationStack {
            Form {
                Group {
                    if demo.isActive { demoSection }
                    appearance
                    alerts
                    general
                    help
                    #if DEBUG
                    Section("Testing") { Button("Show the welcome screens") { onboarded = false } }
                    #endif
                }
                .listRowBackground(SettingsRowSurface())
                Section {
                    VersionLabel { MobileRouter.shared.open(matchId: nil) }.frame(maxWidth: .infinity)
                }
                .listRowBackground(Color.clear)
            }
            .scrollContentBackground(.hidden)
            .mobileColumn()
            .background(AppBackdrop())
            .navigationTitle("Settings")
            .task { await notifications.refreshPermission() }
        }
    }

    // MARK: Appearance

    private var appearance: some View {
        Section("Appearance") {
            ThemePicker(selection: Binding(
                get: { settings.look.theme },
                set: { choice in session.updateSettings { $0.colorTheme = choice } }
            ), height: 58, fontSize: 13)
            .padding(.vertical, 6)
            Picker("Mode", selection: Binding(
                get: { settings.theme ?? .system },
                set: { choice in session.updateSettings { $0.theme = choice } }
            )) {
                ForEach(ThemeChoice.allCases, id: \.self) { Text($0.label).tag($0) }
            }
            // A menu keeps the accent it was made with.
            .id(settings.look.theme)
            Toggle(isOn: Binding(
                get: { settings.look.teamColors },
                set: { on in session.updateSettings { $0.teamColors = on } }
            )) {
                Text("Team colors")
                Text("Live matches glow in the colors of both badges.")
            }
        }
    }

    // MARK: Alerts

    private var alerts: some View {
        Section {
            Toggle("Match alerts", isOn: Binding(
                get: { matchAlerts && !notifications.isBlocked },
                set: { enabled in
                    if enabled { Task { await notifications.enable() } }
                    else {
                        matchAlerts = false
                        AppAnalytics.settingChanged(.matchAlerts, enabled: false)
                        PushRegistration.shared.requestSync()
                    }
                }
            ))
            .disabled(notifications.isBlocked)
            if notifications.isBlocked {
                Link("Allow notifications in Settings", destination: URL(string: UIApplication.openNotificationSettingsURLString)!)
            }
            Picker("Alert me about", selection: Binding(
                get: { AlertPreset.matching(settings) },
                set: { preset in
                    guard let preset else { return }
                    session.updateSettings { preset.apply(to: &$0) }
                }
            )) {
                ForEach(AlertPreset.allCases, id: \.self) { Text($0.label).tag(Optional($0)) }
                if AlertPreset.matching(settings) == nil { Text("Custom").tag(AlertPreset?.none) }
            }
            .id(settings.look.theme)
            NavigationLink("Choose events") { EventChoices() }
        } header: {
            Text("Alerts")
        } footer: {
            Text(AlertPreset.matching(settings)?.summary ?? "Your own mix of events.")
        }
    }

    // MARK: General

    private var general: some View {
        Section("General") {
            Toggle("Keep screen awake", isOn: $keepAwake)
                .onChange(of: keepAwake) { _, on in AppAnalytics.settingChanged(.keepAwake, enabled: on) }
        }
    }

    // MARK: Help

    private var help: some View {
        Section("Help") {
            Button { Feedback.reportBug() } label: { ActionLabel("Report a bug", "ladybug") }
            Button { Feedback.requestFeature() } label: { ActionLabel("Request a feature", "lightbulb") }
            Link(destination: URL(string: "https://alldayidreamaboutsports.com/privacy/")!) {
                ActionLabel("Privacy policy", "hand.raised")
            }
        }
    }

    // MARK: Demo

    /// Only there while the demo is on; see `DemoMode` for how it starts.
    private var demoSection: some View {
        Section("Demo") {
            Button {
                AppAnalytics.demoRestart()
                DemoEngine.shared.restart()
                MobileRouter.shared.open(matchId: nil)
            } label: { ActionLabel("Start again", "arrow.counterclockwise") }
            Button {
                demo.exit()
                MobileRouter.shared.open(matchId: nil)
            } label: { ActionLabel("Back to real scores", "xmark") }
        }
    }
}

/// Every kind of moment in the sports followed, each with its own switch.
private struct EventChoices: View {
    @EnvironmentObject private var session: AppSession

    var body: some View {
        Form {
            ForEach(session.followedSports) { sport in
                Section {
                    ForEach(sport.events, id: \.type) { event in
                        Toggle(isOn: Binding(
                            get: { session.prefs.settings.alerts(on: event, in: sport.id) },
                            set: { on in session.updateSettings { $0.setAlerts(on, for: event, in: sport.id) } }
                        )) {
                            Label {
                                Text(event.label)
                            } icon: {
                                Image(systemName: Symbol.safe(event.icon)).foregroundStyle(Color(eventColor: event.color))
                            }
                        }
                    }
                } header: {
                    Label(sport.name, systemImage: Symbol.safe(sport.icon))
                }
                .listRowBackground(SettingsRowSurface())
            }
        }
        .overlay {
            if session.followedSports.isEmpty {
                ContentUnavailableView("Nothing followed yet", systemImage: "star", description: Text("Pick a team first, then choose its events here."))
            }
        }
        .scrollContentBackground(.hidden)
        .mobileColumn()
        .background(AppBackdrop())
        .navigationTitle("Choose events")
        .navigationBarTitleDisplayMode(.inline)
    }
}

/// A row to tap: the accent on its icon, not on every word.
private struct ActionLabel: View {
    let title: String
    let symbol: String

    init(_ title: String, _ symbol: String) {
        self.title = title
        self.symbol = symbol
    }

    var body: some View {
        Label { Text(title).foregroundStyle(Color.primary) } icon: { Image(systemName: symbol) }
    }
}

/// A form row on the same surface as the match cards.
private struct SettingsRowSurface: View {
    @Environment(\.look) private var look
    @Environment(\.colorScheme) private var scheme

    var body: some View { look.card(scheme) }
}
