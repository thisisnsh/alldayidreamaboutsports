import SwiftUI

/// The popover's Settings page. Every change shows on screen right away: the
/// overlays it tunes are on screen beside the popover, not behind a window.
struct SettingsPage: View {
    @EnvironmentObject var session: AppSession
    @State private var launchAtLogin = LaunchAtLogin.isEnabled
    // Local mirror so the SwiftUI content reacts synchronously while the
    // deferred session write updates the application-level AppKit appearance.
    @State private var activeTheme: ThemeChoice = .system
    /// The per-event switches sit behind the presets, folded.
    @State private var customizing = false
    @ObservedObject private var displayTarget = OverlayDisplayTarget.shared
    @ObservedObject private var demo = DemoMode.shared
    /// Recent taps on the page title, for the hidden demo switch.
    @State private var titleTaps: [Date] = []
    static let screen = "settings"

    var body: some View {
        VStack(spacing: 0) {
            PageHeader(title: "Settings", onTitleTap: countTitleTap)
            ScrollView {
                VStack(spacing: 12) {
                    #if DEV_BACKEND
                    Text("🧪 dev session — made-up matches, scripted demo")
                        .font(.caption2)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 4)
                        .background(Capsule().fill(.yellow.opacity(0.25)))
                    #endif

                    if demo.isActive {
                        SettingsCard("Demo") {
                            DemoControls()
                        }
                    }

                    #if DEV_BACKEND || STAGING
                    SettingsCard("Testing") {
                        LaunchTestControls()
                    }
                    #endif

                    SettingsCard("General") {
                        toggleRow("Open at login", isOn: Binding(
                            get: { launchAtLogin },
                            set: { on in
                                launchAtLogin = on
                                LaunchAtLogin.set(enabled: on)
                                session.updateSettings { $0.launchAtLogin = on }
                            }
                        ))
                        if displayTarget.displays.count > 1 {
                            screenPickerRow
                            caption("Alerts, confetti and pinned scores show on this screen.")
                        }
                    }

                    SettingsCard("Alerts") {
                        Picker("Alerts", selection: presetBinding) {
                            ForEach(AlertPreset.allCases, id: \.self) { Text($0.label).tag(Optional($0)) }
                        }
                        .pickerStyle(.segmented)
                        .labelsHidden()
                        caption(presetCaption)
                        pickerRow("Alert time", selection: alertDurationBinding, cases: OverlayDuration.allCases) { $0.label }
                        Button {
                            withAnimation(.easeOut(duration: 0.15)) { customizing.toggle() }
                        } label: {
                            HStack(spacing: 4) {
                                Text("Customize events")
                                Image(systemName: "chevron.right")
                                    .font(.system(size: 9, weight: .bold))
                                    .rotationEffect(.degrees(customizing ? 90 : 0))
                            }
                            .font(.system(size: 12))
                            .foregroundStyle(Color.accentColor)
                        }
                        .buttonStyle(.plain)
                        if customizing { EventSwitches() }

                        Divider()
                        toggleRow("Confetti", isOn: confettiBinding)
                        caption("Bursts across your screen when a team you follow scores or wins.")
                        if session.prefs.settings.goalCenter ?? true {
                            pickerRow("Confetti time", selection: confettiDurationBinding, cases: OverlayDuration.allCases) { $0.label }
                        }
                    }

                    SettingsCard("Appearance") {
                        pickerRow("Theme", selection: themeBinding, cases: ThemeChoice.allCases) { $0.label }
                        if Look.isGlassAvailable {
                            toggleRow("Glass", isOn: glassBinding)
                            if session.prefs.settings.look.glass {
                                GlassTintPicker(selection: glassTintBinding)
                                caption("\(tint.label): \(tint.summary.prefix(1).lowercased() + tint.summary.dropFirst())")
                            } else {
                                caption("Off: plain black or white, everywhere.")
                            }
                        }
                        pickerRow("Size", selection: overlaySizeBinding, cases: CapsuleSize.allCases) { $0.label }
                        caption("Size applies to notch alerts and pinned scores.")
                    }

                    footer
                }
                .padding(.horizontal, 12)
                .padding(.top, 8)
                .padding(.bottom, 12)
            }
            // Cards fade out as they slide up under the heading.
            .mask(
                VStack(spacing: 0) {
                    LinearGradient(colors: [.clear, .black], startPoint: .top, endPoint: .bottom)
                        .frame(height: 12)
                    Rectangle()
                }
            )
        }
        .onAppear {
            activeTheme = session.prefs.settings.theme ?? .system
            launchAtLogin = LaunchAtLogin.isEnabled
        }
    }

    /// Feedback and version — the things that used to crowd the bottom
    /// of the menu.
    private var footer: some View {
        VStack(spacing: 8) {
            HStack(spacing: 8) {
                Button { Feedback.reportBug() } label: {
                    Label("Report a bug", systemImage: "ladybug").frame(maxWidth: .infinity)
                }
                Button { Feedback.requestFeature() } label: {
                    Label("Request a feature", systemImage: "lightbulb").frame(maxWidth: .infinity)
                }
            }
            .buttonStyle(.cardButton)
            Button { PopoverRouter.shared.askToQuit() } label: {
                Label("Quit", systemImage: "power").frame(maxWidth: .infinity)
            }
            .buttonStyle(.cardButton)
            Text("\(AppEnvironment.profileName) v\(AppEnvironment.appVersion) (Build \(AppEnvironment.buildNumber))")
                .font(.caption)
                .foregroundStyle(.secondary)
        }
        .padding(.top, 4)
    }

    // MARK: Rows

    /// A labeled segmented picker — the Appearance card stacks two of these,
    /// so each needs its own visible label and a shared control width so the
    /// segments line up as one column.
    private func pickerRow<Choice: Hashable>(_ label: String, selection: Binding<Choice>,
                                             cases: [Choice], caseLabel: @escaping (Choice) -> String) -> some View {
        HStack {
            Text(label).font(.system(size: 13))
            Spacer()
            Picker(label, selection: selection) {
                ForEach(cases, id: \.self) { Text(caseLabel($0)).tag($0) }
            }
            .pickerStyle(.segmented)
            .labelsHidden()
            .fixedSize()
            .frame(width: 220, alignment: .trailing)
        }
    }

    private var screenPickerRow: some View {
        HStack {
            Text("Screen").font(.system(size: 13))
            Spacer()
            Picker("Screen", selection: displayBinding) {
                ForEach(displayTarget.displays) { display in
                    Text(display.name).tag(Optional(display.id))
                }
            }
            .labelsHidden()
            .pickerStyle(.menu)
            .fixedSize()
            .frame(width: 220, alignment: .trailing)
        }
    }

    private func toggleRow(_ label: String, isOn: Binding<Bool>) -> some View {
        HStack {
            Text(label).font(.system(size: 13))
            Spacer()
            Toggle(label, isOn: isOn)
                .labelsHidden()
                .toggleStyle(.switch)
                .controlSize(.small)
        }
    }

    private func caption(_ text: String) -> some View {
        Text(text)
            .font(.caption)
            .foregroundStyle(.secondary)
            .fixedSize(horizontal: false, vertical: true)
    }

    // MARK: Presets

    /// nil when the switches match no preset — the segmented control then
    /// shows nothing selected and the caption says "Custom".
    private var presetBinding: Binding<AlertPreset?> {
        Binding(
            get: { AlertPreset.matching(session.prefs.settings) },
            set: { preset in
                guard let preset else { return }
                // Deferred like `themeBinding` to avoid "Publishing changes
                // from within view updates" when the segmented control flips.
                DispatchQueue.main.async {
                    session.updateSettings { preset.apply(to: &$0) }
                }
            }
        )
    }

    private var presetCaption: String {
        let what = AlertPreset.matching(session.prefs.settings)?.summary ?? "Custom: your own mix of events."
        return "\(what) Each alert drops from the notch."
    }

    // MARK: Bindings

    /// Turning it on plays a sample burst — the one settings change that shows
    /// itself; `previewConfetti()` reports it as `celebration_preview`.
    private var confettiBinding: Binding<Bool> {
        Binding(
            get: { session.prefs.settings.goalCenter ?? true },
            set: { on in
                session.updateSettings { $0.goalCenter = on }
                if on { OverlayManager.shared.previewConfetti() }
            }
        )
    }

    /// One size for both overlays: the capsule and the notch drops. Reads
    /// the capsule's (they only differ if set apart by an older build).
    private var overlaySizeBinding: Binding<CapsuleSize> {
        Binding(
            get: { session.prefs.settings.capsuleSize ?? .medium },
            set: { choice in
                // Deferred like `themeBinding` to avoid "Publishing changes from
                // within view updates" when the segmented control flips.
                DispatchQueue.main.async {
                    session.updateSettings {
                        $0.capsuleSize = choice
                        $0.notchDropSize = choice
                    }
                }
            }
        )
    }

    private var alertDurationBinding: Binding<OverlayDuration> {
        Binding(
            get: { session.prefs.settings.alertDuration ?? .medium },
            set: { choice in
                // Deferred like `themeBinding`.
                DispatchQueue.main.async {
                    session.updateSettings { $0.alertDuration = choice }
                }
            }
        )
    }

    private var confettiDurationBinding: Binding<OverlayDuration> {
        Binding(
            get: { session.prefs.settings.confettiDuration ?? .medium },
            set: { choice in
                // Deferred like `themeBinding`.
                DispatchQueue.main.async {
                    session.updateSettings { $0.confettiDuration = choice }
                }
            }
        )
    }

    private var themeBinding: Binding<ThemeChoice> {
        Binding(
            get: { activeTheme },
            set: { choice in
                activeTheme = choice
                // Defer the @Published mutation to avoid "Publishing changes
                // from within view updates" — the @State update above is safe
                // to do synchronously and drives the immediate visual change.
                DispatchQueue.main.async {
                    session.updateSettings { $0.theme = choice }
                }
            }
        )
    }

    private var tint: GlassTint { session.prefs.settings.glassTint ?? .matchDay }

    private var glassBinding: Binding<Bool> {
        Binding(
            get: { session.prefs.settings.glass ?? true },
            set: { on in session.updateSettings { $0.glass = on } }
        )
    }

    private var glassTintBinding: Binding<GlassTint> {
        Binding(
            get: { tint },
            set: { choice in session.updateSettings { $0.glassTint = choice } }
        )
    }

    private var displayBinding: Binding<CGDirectDisplayID?> {
        Binding(
            get: { displayTarget.selectedDisplayID },
            set: { displayID in
                guard let displayID, displayID != displayTarget.selectedDisplayID else { return }
                // The COUNT, never the display id — that identifies a machine
                // and means nothing off it.
                AppAnalytics.overlayDisplayChanged(displayCount: displayTarget.displays.count)
                displayTarget.select(displayID)
            }
        )
    }
}

/// Every event type in one sport, each with its own switch. Starts on a sport
/// you follow.
private struct EventSwitches: View {
    @EnvironmentObject var session: AppSession
    @State private var chosen: String?

    private var sports: [Sport] {
        let followed = session.followedSports
        let ids = Set(followed.map(\.id))
        return followed + session.catalog.sports.filter { !ids.contains($0.id) }
    }
    private var sport: Sport? { chosen.flatMap(session.catalog.sport) ?? sports.first }

    var body: some View {
        if let sport {
            HStack {
                Text("Sport").font(.system(size: 13))
                Spacer()
                Picker("Sport", selection: Binding(get: { sport.id }, set: { chosen = $0 })) {
                    ForEach(sports) { Label($0.name, systemImage: Symbol.safe($0.icon)).tag($0.id) }
                }
                .labelsHidden()
                .pickerStyle(.menu)
                .fixedSize()
            }
            ForEach(sport.events, id: \.type) { event in
                HStack(spacing: 8) {
                    Image(systemName: Symbol.safe(event.icon))
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundStyle(Color(eventColor: event.color))
                        // Symbols vary in width: a fixed column keeps the
                        // names aligned.
                        .frame(width: 18)
                    Text(event.label).font(.system(size: 12, weight: .medium)).lineLimit(1)
                    Spacer()
                    Toggle(event.label, isOn: Binding(
                        get: { session.prefs.settings.alerts(on: event, in: sport.id) },
                        set: { on in session.updateSettings { $0.setAlerts(on, for: event, in: sport.id) } }
                    ))
                    .labelsHidden()
                    .toggleStyle(.switch)
                    .controlSize(.small)
                }
            }
        }
    }
}

/// Grouped card, on the same surface as the match rows.
private struct SettingsCard<Content: View>: View {
    let title: String?
    @ViewBuilder let content: Content

    init(_ title: String?, @ViewBuilder content: () -> Content) {
        self.title = title
        self.content = content()
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            if let title {
                Text(title)
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(.secondary)
            }
            content
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(14)
        .cardSurface()
    }
}

extension SettingsPage {
    /// Five quick taps on the title start the demo (or replay it) and jump to
    /// the matches, where it plays. Taps more than 3s apart start over.
    private func countTitleTap() {
        let now = Date()
        titleTaps = titleTaps.filter { now.timeIntervalSince($0) < 3 } + [now]
        guard titleTaps.count >= DemoMode.tapsToActivate else { return }
        titleTaps = []
        DemoMode.shared.activate()
        PopoverRouter.shared.dayOffset = 0
        PopoverRouter.shared.go(.home)
    }
}

/// Hand controls for the scripted demo (DemoScript), shown
/// while DemoMode is on.
private struct DemoControls: View {
    @ObservedObject private var engine = DemoEngine.shared

    var body: some View {
        HStack {
            Text(engine.isPlaying
                ? "Playing — beat \(engine.firedCount)/\(DemoScript.beats.count)"
                : "Idle")
                .font(.system(size: 12))
            Spacer()
            Circle()
                .fill(engine.isPlaying ? .green : .secondary)
                .frame(width: 8, height: 8)
        }
        HStack(spacing: 8) {
            Button("Restart") {
                AppAnalytics.demoRestart()
                DemoEngine.shared.restart()
            }
            .buttonStyle(.cardButton)
            Button(engine.isPlaying ? "Stop" : "Play") {
                AppAnalytics.demoPlayStop(action: engine.isPlaying ? "stop" : "play")
                engine.isPlaying ? DemoEngine.shared.stop() : DemoEngine.shared.start()
            }
            .buttonStyle(.cardButton)
            #if !DEV_BACKEND
            Button("Exit demo") {
                DemoMode.shared.exit()
            }
            .buttonStyle(.cardButton)
            #endif
        }
        #if DEV_BACKEND
        Text("Scripted in Dev/DemoScript.swift — the same events fire at the same seconds every run.")
            .font(.caption)
            .foregroundStyle(.secondary)
            .fixedSize(horizontal: false, vertical: true)
        #else
        Text("Made-up matches, so you can see live scores, alerts and celebrations when none of your teams is playing. Exit, or quit the app, to go back to real scores and your own teams.")
            .font(.caption)
            .foregroundStyle(.secondary)
            .fixedSize(horizontal: false, vertical: true)
        #endif
    }
}

#if DEV_BACKEND || STAGING
/// Replays what a user sees when they open the app, without reinstalling or
/// quitting. Not in App Store builds.
private struct LaunchTestControls: View {
    var body: some View {
        HStack(spacing: 8) {
            Button("Welcome screen") {
                MenuPopoverController.shared.close()
                OnboardingWindowController.shared.show()
            }
            .buttonStyle(.cardButton)
            Button("App opened again") {
                MenuPopoverController.shared.close()
                OnboardingWindowController.shared.showWelcomeBack()
            }
            .buttonStyle(.cardButton)
        }
        Text("Welcome screen is the first-run setup. App opened again is what a set-up user sees on opening the app from Finder or Spotlight: a window pointing at the menu bar.")
            .font(.caption)
            .foregroundStyle(.secondary)
            .fixedSize(horizontal: false, vertical: true)
    }
}
#endif
