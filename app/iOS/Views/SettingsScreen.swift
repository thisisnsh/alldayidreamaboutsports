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
    /// Into "Choose events" and one of its sports.
    @State private var path: [EventPlace] = []

    private var settings: PrefSettings { session.prefs.settings }

    var body: some View {
        NavigationStack(path: $path) {
            Form {
                Group {
                    if demo.isActive { demoSection }
                    alerts
                    general
                    appearance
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
            .navigationDestination(for: EventPlace.self) { place in
                EventList(place: place) { path.append($0) }
                    .mobileColumn()
                    .background(AppBackdrop())
                    .navigationTitle(session.catalog.title(of: place))
                    .navigationBarTitleDisplayMode(.inline)
                    .toolbar {
                        ToolbarItem(placement: .topBarTrailing) { AllEventsButton(place: place) }
                    }
            }
            .task { await notifications.refreshPermission() }
        }
    }

    // MARK: Alerts

    private var alerts: some View {
        Section("Alerts") {
            Toggle(isOn: Binding(
                get: { matchAlerts && !notifications.isBlocked },
                set: { enabled in
                    if enabled { Task { await notifications.enable() } }
                    else {
                        matchAlerts = false
                        AppAnalytics.settingChanged(.matchAlerts, enabled: false)
                        PushRegistration.shared.requestSync()
                    }
                }
            )) {
                Text("Match alerts")
                Text("A notification when something happens in a match you follow.")
            }
            .disabled(notifications.isBlocked)
            if notifications.isBlocked {
                Link("Allow notifications in Settings", destination: URL(string: UIApplication.openNotificationSettingsURLString)!)
            }
            NavigationLink(value: EventPlace.sports) {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Choose events")
                    Text("What to alert you about in each sport.").font(.subheadline).foregroundStyle(.secondary)
                }
            }
        }
    }

    // MARK: General

    private var general: some View {
        Section("General") {
            Toggle("Keep screen awake", isOn: $keepAwake)
                .onChange(of: keepAwake) { _, on in AppAnalytics.settingChanged(.keepAwake, enabled: on) }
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
                Text("Live matches take a color from each team.")
            }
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
