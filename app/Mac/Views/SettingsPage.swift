import SwiftUI

/// The popover's Settings page. The iPhone's (`iOS/Views/SettingsScreen.swift`)
/// has the same groups in the same order; change both together. Every change
/// shows on screen right away: the overlays it tunes are beside the popover.
struct SettingsPage: View {
    @EnvironmentObject var session: AppSession
    @State private var launchAtLogin = LaunchAtLogin.isEnabled
    /// The per-event switches sit behind the presets, folded.
    @State private var choosingEvents = false
    @ObservedObject private var displayTarget = OverlayDisplayTarget.shared
    @ObservedObject private var demo = DemoMode.shared
    static let screen = "settings"

    private var settings: PrefSettings { session.prefs.settings }

    var body: some View {
        VStack(spacing: 0) {
            PageHeader(title: "Settings")
            ScrollView {
                VStack(spacing: 18) {
                    if demo.isActive { demoGroup }
                    appearance
                    alerts
                    general
                    help
                    #if DEV_BACKEND || STAGING
                    testing
                    #endif
                    VersionLabel {
                        PopoverRouter.shared.dayOffset = 0
                        PopoverRouter.shared.go(.home)
                    }
                }
                .padding(.horizontal, 12)
                .padding(.top, 12)
                .padding(.bottom, 8)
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
        .onAppear { launchAtLogin = LaunchAtLogin.isEnabled }
    }

    // MARK: Appearance

    private var appearance: some View {
        SettingsGroup("Appearance") {
            ThemePicker(selection: setting(\.look.theme) { $0.colorTheme = $1 })
                .padding(.horizontal, 11)
                .padding(.vertical, 12)
            RowDivider()
            SettingsRow("Mode") {
                PillPicker(options: ThemeChoice.allCases, selection: setting(\.theme, .system) { $0.theme = $1 }) { $0.label }
            }
            RowDivider()
            SwitchRow("Team colors", detail: "Live matches glow in the colors of both badges.",
                      isOn: setting(\.look.teamColors) { $0.teamColors = $1 })
            RowDivider()
            // One size for both: the pinned scores and the notch alerts.
            SettingsRow("Size", detail: "Alerts and pins") {
                PillPicker(options: CapsuleSize.allCases, selection: setting(\.capsuleSize, .medium) {
                    $0.capsuleSize = $1
                    $0.notchDropSize = $1
                }) { $0.label }
            }
        }
    }

    // MARK: Alerts

    private var alerts: some View {
        SettingsGroup("Alerts") {
            VStack(alignment: .leading, spacing: 8) {
                PillPicker(options: AlertPreset.allCases.map(Optional.some), selection: presetBinding, label: { $0?.label ?? "" }, stretches: true)
                Text(AlertPreset.matching(settings)?.summary ?? "Your own mix of events.")
                    .font(.system(size: 11))
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.horizontal, 3)
            }
            .padding(.horizontal, 11)
            .padding(.vertical, 11)
            RowDivider()
            LinkRow("Choose events", symbol: nil, chevron: choosingEvents ? .degrees(90) : .zero) {
                withAnimation(.easeOut(duration: 0.15)) { choosingEvents.toggle() }
            }
            .accessibilityValue(choosingEvents ? "Open" : "Closed")
            if choosingEvents { EventSwitches() }
            RowDivider()
            SettingsRow("Stay on screen") {
                PillPicker(options: OverlayDuration.allCases, selection: setting(\.alertDuration, .medium) { $0.alertDuration = $1 }) { $0.label }
            }
            RowDivider()
            SwitchRow("Confetti", detail: "When a team you follow scores or wins.", isOn: confettiBinding)
            if settings.goalCenter ?? true {
                RowDivider()
                SettingsRow("Confetti length") {
                    PillPicker(options: OverlayDuration.allCases, selection: setting(\.confettiDuration, .medium) { $0.confettiDuration = $1 }) { $0.label }
                }
            }
        }
    }

    // MARK: General

    private var general: some View {
        SettingsGroup("General") {
            SwitchRow("Open at login", isOn: Binding(
                get: { launchAtLogin },
                set: { on in
                    launchAtLogin = on
                    LaunchAtLogin.set(enabled: on)
                    session.updateSettings { $0.launchAtLogin = on }
                }
            ))
            if displayTarget.displays.count > 1 {
                RowDivider()
                SettingsRow("Screen", detail: "For alerts, confetti and pinned scores.") {
                    Picker("Screen", selection: displayBinding) {
                        ForEach(displayTarget.displays) { Text($0.name).tag(Optional($0.id)) }
                    }
                    .labelsHidden()
                    .pickerStyle(.menu)
                    .frame(maxWidth: 150, alignment: .trailing)
                }
            }
        }
    }

    // MARK: Help

    private var help: some View {
        SettingsGroup("Help") {
            LinkRow("Report a bug", symbol: "ladybug") { Feedback.reportBug() }
            RowDivider()
            LinkRow("Request a feature", symbol: "lightbulb") { Feedback.requestFeature() }
            RowDivider()
            LinkRow("Privacy policy", symbol: "hand.raised") {
                NSWorkspace.shared.open(URL(string: "https://alldayidreamaboutsports.com/privacy/")!)
            }
            RowDivider()
            LinkRow("Quit", symbol: "power", chevron: nil) { PopoverRouter.shared.askToQuit() }
        }
    }

    // MARK: Demo and testing

    /// Only there while the demo is on; see `DemoMode` for how it starts.
    private var demoGroup: some View {
        SettingsGroup("Demo") {
            LinkRow("Start again", symbol: "arrow.counterclockwise", chevron: nil) {
                AppAnalytics.demoRestart()
                DemoEngine.shared.restart()
                PopoverRouter.shared.dayOffset = 0
                PopoverRouter.shared.go(.home)
            }
            RowDivider()
            LinkRow("Back to real scores", symbol: "xmark", chevron: nil) { DemoMode.shared.exit() }
        }
    }

    #if DEV_BACKEND || STAGING
    /// What a user sees when they open the app, without reinstalling or
    /// quitting. Not in App Store builds.
    private var testing: some View {
        SettingsGroup("Testing") {
            LinkRow("Show the welcome screens", symbol: nil) {
                MenuPopoverController.shared.close()
                OnboardingWindowController.shared.show()
            }
            RowDivider()
            LinkRow("Open the app again", symbol: nil) {
                MenuPopoverController.shared.close()
                OnboardingWindowController.shared.showWelcomeBack()
            }
        }
    }
    #endif

    // MARK: Bindings

    private func setting<Value>(_ value: KeyPath<PrefSettings, Value>,
                                set: @escaping (inout PrefSettings, Value) -> Void) -> Binding<Value> {
        Binding(get: { settings[keyPath: value] }, set: { new in session.updateSettings { set(&$0, new) } })
    }

    private func setting<Value>(_ value: KeyPath<PrefSettings, Value?>, _ fallback: Value,
                                set: @escaping (inout PrefSettings, Value) -> Void) -> Binding<Value> {
        Binding(get: { settings[keyPath: value] ?? fallback }, set: { new in session.updateSettings { set(&$0, new) } })
    }

    /// nil when events have been switched by hand: no preset is selected.
    private var presetBinding: Binding<AlertPreset?> {
        Binding(
            get: { AlertPreset.matching(settings) },
            set: { preset in
                guard let preset else { return }
                session.updateSettings { preset.apply(to: &$0) }
            }
        )
    }

    /// Turning it on plays a sample burst — the one settings change that shows
    /// itself; `previewConfetti()` reports it as `celebration_preview`.
    private var confettiBinding: Binding<Bool> {
        Binding(
            get: { settings.goalCenter ?? true },
            set: { on in
                session.updateSettings { $0.goalCenter = on }
                if on { OverlayManager.shared.previewConfetti() }
            }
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
            SettingsRow("Sport") {
                Picker("Sport", selection: Binding(get: { sport.id }, set: { chosen = $0 })) {
                    ForEach(sports) { Label($0.name, systemImage: Symbol.safe($0.icon)).tag($0.id) }
                }
                .labelsHidden()
                .pickerStyle(.menu)
                .fixedSize()
            }
            ForEach(sport.events, id: \.type) { event in
                SwitchRow(event.label, symbol: Symbol.safe(event.icon), symbolColor: Color(eventColor: event.color), isOn: Binding(
                    get: { session.prefs.settings.alerts(on: event, in: sport.id) },
                    set: { on in session.updateSettings { $0.setAlerts(on, for: event, in: sport.id) } }
                ))
            }
            .padding(.bottom, 2)
        }
    }
}

// MARK: - Pieces

/// A heading and its rows, on the same surface as the match rows.
private struct SettingsGroup<Content: View>: View {
    let title: String
    @ViewBuilder let content: Content

    init(_ title: String, @ViewBuilder content: () -> Content) {
        self.title = title
        self.content = content()
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(title)
                .font(.system(size: 12, weight: .semibold))
                .foregroundStyle(.secondary)
                .padding(.horizontal, 14)
                .accessibilityAddTraits(.isHeader)
            VStack(spacing: 0) { content }
                .frame(maxWidth: .infinity)
                .cardSurface()
        }
    }
}

private struct RowDivider: View {
    var body: some View { Divider().opacity(0.6).padding(.horizontal, 14) }
}

/// A label on the left and one control on the right.
private struct SettingsRow<Control: View>: View {
    let label: String
    let detail: String?
    let symbol: String?
    let symbolColor: Color
    @ViewBuilder let control: Control

    init(_ label: String, detail: String? = nil, symbol: String? = nil, symbolColor: Color = .secondary,
         @ViewBuilder control: () -> Control) {
        self.label = label
        self.detail = detail
        self.symbol = symbol
        self.symbolColor = symbolColor
        self.control = control()
    }

    var body: some View {
        HStack(spacing: 9) {
            if let symbol {
                Image(systemName: symbol)
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(symbolColor)
                    // Symbols vary in width: a fixed column keeps the names aligned.
                    .frame(width: 18)
                    .accessibilityHidden(true)
            }
            VStack(alignment: .leading, spacing: 2) {
                Text(label).font(.system(size: 13)).lineLimit(1)
                if let detail {
                    Text(detail).font(.system(size: 11)).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
                }
            }
            Spacer(minLength: 8)
            control
        }
        .padding(.horizontal, 14)
        .padding(.vertical, detail == nil ? 5 : 8)
        .frame(minHeight: symbol == nil ? 40 : 32)
    }
}

private struct SwitchRow: View {
    let label: String
    var detail: String?
    var symbol: String?
    var symbolColor = Color.secondary
    @Binding var isOn: Bool

    init(_ label: String, detail: String? = nil, symbol: String? = nil, symbolColor: Color = .secondary, isOn: Binding<Bool>) {
        self.label = label
        self.detail = detail
        self.symbol = symbol
        self.symbolColor = symbolColor
        _isOn = isOn
    }

    var body: some View {
        SettingsRow(label, detail: detail, symbol: symbol, symbolColor: symbolColor) {
            Toggle(label, isOn: $isOn)
                .labelsHidden()
                .toggleStyle(.switch)
                .controlSize(.small)
        }
    }
}

/// A whole row to click.
private struct LinkRow: View {
    let label: String
    let symbol: String?
    /// Which way the chevron points. nil = none.
    let chevron: Angle?
    let action: () -> Void
    @State private var hovering = false

    init(_ label: String, symbol: String?, chevron: Angle? = .zero, action: @escaping () -> Void) {
        self.label = label
        self.symbol = symbol
        self.chevron = chevron
        self.action = action
    }

    var body: some View {
        Button(action: action) {
            SettingsRow(label, symbol: symbol) {
                if let chevron {
                    Image(systemName: "chevron.right")
                        .font(.system(size: 10, weight: .semibold))
                        .foregroundStyle(.tertiary)
                        .rotationEffect(chevron)
                }
            }
            .frame(minHeight: 38)
            .background(RoundedRectangle(cornerRadius: 12).fill(Color.primary.opacity(hovering ? 0.06 : 0)).padding(3))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .onHover { hovering = $0 }
    }
}
