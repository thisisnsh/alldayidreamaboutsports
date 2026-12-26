#if os(macOS)
import AppKit
#endif
import SwiftUI

extension View {
    func respectReducedMotion() -> some View { modifier(ReducedMotion()) }
}

private struct ReducedMotion: ViewModifier {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func body(content: Content) -> some View {
        content.transaction { transaction in
            if reduceMotion {
                transaction.animation = nil
                transaction.disablesAnimations = true
            }
        }
    }
}

extension ThemeChoice {
    var colorScheme: ColorScheme? {
        switch self {
        case .system: nil
        case .light: .light
        case .dark: .dark
        }
    }

    #if os(macOS)
    /// AppKit owns the appearance of window chrome and popovers. Setting the
    /// application appearance also makes clearing an explicit Light/Dark choice
    /// back to System take effect on windows that are already open.
    var appKitAppearance: NSAppearance? {
        switch self {
        case .system: nil
        case .light: NSAppearance(named: .aqua)
        case .dark: NSAppearance(named: .darkAqua)
        }
    }
    #endif
}

// MARK: Buttons — every clickable thing reacts to hover.

/// Row/list buttons: soft highlight + tiny lift on hover, press squish.
struct HoverHighlightButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        HighlightBody(configuration: configuration)
    }

    private struct HighlightBody: View {
        let configuration: Configuration
        @Environment(\.accessibilityReduceMotion) private var reduceMotion
        @State private var hovering = false

        var body: some View {
            configuration.label
                .padding(.horizontal, 8)
                .padding(.vertical, 5)
                .background(
                    RoundedRectangle(cornerRadius: 8)
                        .fill(Color.primary.opacity(hovering ? 0.08 : 0))
                )
                .scaleEffect(reduceMotion ? 1 : (configuration.isPressed ? 0.97 : (hovering ? 1.02 : 1.0)))
                .animation(.easeOut(duration: 0.12), value: hovering)
                .animation(.easeOut(duration: 0.08), value: configuration.isPressed)
                .onHover { hovering = $0 }
        }
    }
}

extension ButtonStyle where Self == HoverHighlightButtonStyle {
    static var hoverHighlight: HoverHighlightButtonStyle { .init() }
}

/// Primary call-to-action: a pill in the theme's accent, grows slightly on hover.
struct PrimaryPillButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        PillBody(configuration: configuration)
    }

    private struct PillBody: View {
        let configuration: Configuration
        @Environment(\.look) private var look
        @Environment(\.accessibilityReduceMotion) private var reduceMotion
        @State private var hovering = false

        var body: some View {
            configuration.label
                .fontWeight(.semibold)
                .foregroundStyle(look.theme.onButtonFill)
                .padding(.horizontal, 22)
                .padding(.vertical, 10)
                .background(Capsule().fill(look.theme.buttonFill.opacity(configuration.isPressed ? 0.75 : 1)))
                .scaleEffect(reduceMotion ? 1 : (configuration.isPressed ? 0.97 : (hovering ? 1.04 : 1.0)))
                .animation(.easeOut(duration: 0.12), value: hovering)
                .animation(.easeOut(duration: 0.08), value: configuration.isPressed)
                .onHover { hovering = $0 }
        }
    }
}

extension ButtonStyle where Self == PrimaryPillButtonStyle {
    static var primaryPill: PrimaryPillButtonStyle { .init() }
}

/// Buttons sitting on cards: the theme's accent, always visible, brighter on
/// hover.
struct CardButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        CardBody(configuration: configuration)
    }

    private struct CardBody: View {
        let configuration: Configuration
        @Environment(\.look) private var look
        @Environment(\.accessibilityReduceMotion) private var reduceMotion
        @State private var hovering = false

        var body: some View {
            configuration.label
                .font(.system(size: 12, weight: .medium))
                .foregroundStyle(look.theme.buttonFill)
                .padding(.horizontal, 12)
                .padding(.vertical, 6)
                .background(
                    RoundedRectangle(cornerRadius: 8)
                        .fill(look.theme.buttonFill.opacity(hovering ? 0.26 : 0.15))
                )
                .scaleEffect(reduceMotion ? 1 : (configuration.isPressed ? 0.97 : 1.0))
                .animation(.easeOut(duration: 0.12), value: hovering)
                .animation(.easeOut(duration: 0.08), value: configuration.isPressed)
                .onHover { hovering = $0 }
        }
    }
}

extension ButtonStyle where Self == CardButtonStyle {
    static var cardButton: CardButtonStyle { .init() }
}

#if os(macOS)
/// A small switch in the theme's accent. AppKit's own takes its color from
/// System Settings, and goes grey whenever the window isn't in front.
struct AccentSwitchStyle: ToggleStyle {
    func makeBody(configuration: Configuration) -> some View { Switch(configuration: configuration) }

    private struct Switch: View {
        let configuration: Configuration
        @Environment(\.look) private var look
        @Environment(\.isEnabled) private var isEnabled

        var body: some View {
            let isOn = configuration.isOn
            // No label: the rows it sits in write their own.
            Capsule()
                .fill(isOn ? look.theme.accent : Color.primary.opacity(0.18))
                .frame(width: 36, height: 20)
                .overlay(alignment: isOn ? .trailing : .leading) {
                    Capsule().fill(.white).shadow(color: .black.opacity(0.2), radius: 1, y: 0.5)
                        .frame(width: 20, height: 16).padding(2)
                }
                .contentShape(Capsule())
                .onTapGesture { configuration.isOn.toggle() }
            .opacity(isEnabled ? 1 : 0.4)
            .animation(.easeOut(duration: 0.15), value: isOn)
            // Still a switch to VoiceOver and the keyboard.
            .accessibilityRepresentation { Toggle(isOn: configuration.$isOn) { configuration.label }.toggleStyle(.switch) }
        }
    }
}

extension ToggleStyle where Self == AccentSwitchStyle {
    static var accentSwitch: AccentSwitchStyle { .init() }
}
#endif

/// Bare hover lift for things that already have their own chrome.
struct HoverLift: ViewModifier {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var hovering = false

    func body(content: Content) -> some View {
        content
            .scaleEffect(!reduceMotion && hovering ? 1.03 : 1)
            .animation(.easeOut(duration: 0.12), value: hovering)
            .onHover { hovering = $0 }
    }
}

extension View {
    func hoverLift() -> some View { modifier(HoverLift()) }
}
