import SwiftUI

struct SettingsScreen: View {
    static let screen = "settings"
    @EnvironmentObject private var session: AppSession
    @AppStorage("mobileOnboardingComplete", store: AppDefaults.shared) private var onboarded = false
    @AppStorage("mobileKeepAwake", store: AppDefaults.shared) private var keepAwake = false
    @AppStorage("mobileMatchAlerts", store: AppDefaults.shared) private var matchAlerts = false
    @ObservedObject private var push = PushRegistration.shared
    @ObservedObject private var notifications = MatchNotifications.shared
    @ObservedObject private var pins = PinnedCapsuleManager.shared
    @ObservedObject private var demo = DemoMode.shared
    @ObservedObject private var engine = DemoEngine.shared

    private var settings: PrefSettings { session.prefs.settings }

    var body: some View {
        NavigationStack {
            Form {
                Group {
                    alerts
                    live
                    appearance
                    demoSection
                    about
                }
                .listRowBackground(SettingsRowSurface())
            }
            .scrollContentBackground(.hidden)
            .mobileColumn()
            .background(AppBackdrop())
            .navigationTitle("Settings")
            .task { await notifications.refreshPermission() }
        }
    }

    // MARK: Alerts

    private var alerts: some View {
        Section {
            Toggle("Match alerts", isOn: Binding(
                get: { matchAlerts },
                set: { enabled in
                    if enabled { Task { await notifications.enable() } }
                    else { matchAlerts = false; PushRegistration.shared.requestSync() }
                }
            ))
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
            NavigationLink("Choose events") { EventChoices() }
        } footer: {
            VStack(alignment: .leading, spacing: 6) {
                Text(AlertPreset.matching(settings)?.summary ?? "Your own mix of events.")
                Text(notifications.permissionMessage)
            }
        }
    }

    // MARK: Live matches

    private var live: some View {
        Section {
            LabeledContent("Pinned scores", value: pins.pinnedMatchIds.isEmpty ? "None" : "\(pins.pinnedMatchIds.count) on Lock Screen")
            if !pins.pinnedMatchIds.isEmpty {
                Button("Unpin all", role: .destructive) {
                    for id in pins.pinnedMatchIds { pins.unpin(matchId: id) }
                }
            }
            LabeledContent("Background updates", value: !PushRegistration.isConfigured ? "Not available" : push.remoteDeliveryEnabled ? "On" : "Off")
            if PushRegistration.isConfigured, !push.remoteDeliveryEnabled {
                Button("Reconnect") { PushRegistration.shared.start() }
            }
            Toggle("Keep screen awake", isOn: $keepAwake)
        } footer: {
            VStack(alignment: .leading, spacing: 6) {
                Text(push.status)
                Text("Our push service gets the IDs of what you follow, your alert choices and any match you pin. No account is needed.")
                Text("Keeping the screen awake uses more battery.")
            }
        }
    }

    // MARK: Appearance

    private var appearance: some View {
        Section {
            Picker("Theme", selection: Binding(
                get: { settings.theme ?? .system },
                set: { choice in session.updateSettings { $0.theme = choice } }
            )) {
                ForEach(ThemeChoice.allCases, id: \.self) { Text($0.label).tag($0) }
            }
            if Look.isGlassAvailable {
                Toggle("Glass", isOn: Binding(
                    get: { settings.glass ?? true },
                    set: { on in session.updateSettings { $0.glass = on } }
                ))
                if settings.look.glass {
                    GlassTintPicker(selection: Binding(
                        get: { tint },
                        set: { choice in session.updateSettings { $0.glassTint = choice } }
                    ), dot: 32)
                    .padding(.vertical, 4)
                }
            }
        } footer: {
            if Look.isGlassAvailable {
                Text(settings.look.glass ? "\(tint.label): \(tint.summary.prefix(1).lowercased() + tint.summary.dropFirst())"
                    : "Off: plain black or white, everywhere.")
            }
        }
    }

    private var tint: GlassTint { settings.glassTint ?? .matchDay }

    // MARK: Demo

    /// In plain sight rather than behind a gesture: App Review needs matches to
    /// look at on a day without any, and so does anyone curious.
    private var demoSection: some View {
        Section {
            if demo.isActive {
                LabeledContent("Demo matches", value: engine.isPlaying ? "Playing" : "Finished")
                Button("Start again") {
                    AppAnalytics.demoRestart()
                    playDemo()
                }
                #if !DEV_BACKEND
                Button("Back to real scores") {
                    demo.exit()
                    MobileRouter.shared.open(matchId: nil)
                }
                #endif
            } else {
                Button("Show demo matches", action: playDemo)
            }
        } footer: {
            Text(demo.isActive
                ? "These matches are made up. Your own teams come back when you leave the demo or close the app."
                : "Made-up matches in every sport, with goals and results as you watch. Your own teams aren't changed.")
        }
    }

    private func playDemo() {
        demo.activate()
        MobileRouter.shared.open(matchId: nil)
    }

    // MARK: About

    private var about: some View {
        Section {
            Link("System settings", destination: URL(string: UIApplication.openSettingsURLString)!)
            Button("Show the welcome screens") { onboarded = false }
            Link("Contact support", destination: URL(string: "mailto:\(AppEnvironment.supportEmail)")!)
            Link("Privacy policy", destination: URL(string: "https://alldayidreamaboutsports.com/privacy/")!)
        } footer: {
            Text("Version \(AppEnvironment.fullAppVersion)")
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

/// A form row on the same surface as the match cards.
private struct SettingsRowSurface: View {
    @Environment(\.look) private var look
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        look.glass ? Color.white.opacity(scheme == .dark ? 0.08 : 0.55) : Color.primary.opacity(0.06)
    }
}
