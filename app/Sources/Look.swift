import SwiftUI

// How surfaces are drawn. Plain is pure black or white. Glass is translucent,
// with a wash of color in the pieces that are opened up. One setting covers
// the app, the notch alerts, the floating scores and the Lock Screen.

/// The user's choice of surfaces, passed down through the environment.
struct Look: Equatable {
    var glass = false
    var tint = GlassTint.matchDay

    /// Glass is the system's Liquid Glass or nothing: older systems aren't
    /// offered it.
    static var isGlassAvailable: Bool {
        if #available(macOS 26, iOS 26, *) { return true }
        return false
    }
}

extension PrefSettings {
    var look: Look { Look(glass: Look.isGlassAvailable && (glass ?? true), tint: glassTint ?? .matchDay) }
}

private struct LookKey: EnvironmentKey { static let defaultValue = Look() }

extension EnvironmentValues {
    var look: Look {
        get { self[LookKey.self] }
        set { self[LookKey.self] = newValue }
    }
}

extension View {
    /// The user's light or dark choice and their surfaces.
    func appTheme(_ settings: PrefSettings) -> some View {
        preferredColorScheme((settings.theme ?? .system).colorScheme)
            .environment(\.look, settings.look)
    }
}

// MARK: - Color

/// The two ends of a gradient.
struct Wash: Equatable {
    let leading: Color
    let trailing: Color

    static let midnight = Wash(leading: Color(red: 0.18, green: 0.42, blue: 1), trailing: Color(red: 0.48, green: 0.36, blue: 1))
}

/// Whose colors a surface takes when the theme follows the match: the badges
/// on either side.
struct WashSource: Equatable {
    var leading: String?
    var trailing: String?
}

extension WashSource {
    /// Both sides.
    init?(_ match: Match?) {
        guard let match, match.layout == .versus else { return nil }
        self.init(leading: match.sides[0].logo, trailing: match.sides[1].logo)
    }

    /// The side a moment belongs to, or both when it's nobody's.
    init?(_ match: Match, side: Int?) {
        guard let logo = match.side(side)?.logo else {
            self.init(match)
            return
        }
        self.init(leading: logo, trailing: logo)
    }
}

extension GlassTint {
    /// nil where the colors come from the match, or there are none.
    var wash: Wash? {
        switch self {
        case .matchDay, .clear: nil
        case .midnight: .midnight
        case .floodlight: Wash(leading: Color(red: 1, green: 0.8, blue: 0.22), trailing: Color(red: 1, green: 0.6, blue: 0.16))
        case .sunset: Wash(leading: Color(red: 1, green: 0.45, blue: 0.32), trailing: Color(red: 0.86, green: 0.3, blue: 0.72))
        case .pitch: Wash(leading: Color(red: 0.22, green: 0.78, blue: 0.42), trailing: Color(red: 0.08, green: 0.62, blue: 0.62))
        }
    }
}

extension Look {
    /// nil when nothing should be colored. Without badges to go by (a race, or
    /// no match at all) the match theme falls back to the app's own blue.
    @MainActor func wash(_ source: WashSource?) -> Wash? {
        guard glass, tint != .clear else { return nil }
        if let wash = tint.wash { return wash }
        let store = TeamLogoStore.shared
        let leading = store.tint(for: source?.leading), trailing = store.tint(for: source?.trailing)
        guard leading != nil || trailing != nil else { return .midnight }
        return Wash(leading: leading ?? .gray, trailing: trailing ?? .gray)
    }
}

extension Color {
    /// On air.
    static let live = Color(red: 1, green: 0.42, blue: 0.29)
}

// MARK: - Surfaces

/// The gradient itself: one color from each side, clear in the middle where
/// the score is.
struct WashFill: View {
    let source: WashSource?
    var strength = 0.34
    @Environment(\.look) private var look
    /// Badges load late, and their colors with them.
    @ObservedObject private var store = TeamLogoStore.shared

    var body: some View {
        if let wash = look.wash(source) {
            LinearGradient(stops: [
                .init(color: wash.leading.opacity(strength), location: 0),
                .init(color: wash.leading.opacity(0), location: 0.5),
                .init(color: wash.trailing.opacity(0), location: 0.5),
                .init(color: wash.trailing.opacity(strength), location: 1),
            ], startPoint: UnitPoint(x: 0, y: 0.35), endPoint: UnitPoint(x: 1, y: 0.65))
        }
    }
}

/// Behind a whole page.
struct AppBackdrop: View {
    var source: WashSource?
    /// The window brings its own material (the Mac popover), so only color it.
    var overMaterial = false
    @Environment(\.look) private var look
    @Environment(\.colorScheme) private var scheme
    @ObservedObject private var store = TeamLogoStore.shared

    var body: some View {
        if look.glass {
            ZStack {
                if overMaterial {
                    // Enough to read on whatever is behind the window.
                    (scheme == .dark ? Color.black.opacity(0.28) : Color.white.opacity(0.4))
                } else {
                    scheme == .dark ? Color(red: 0.027, green: 0.039, blue: 0.078) : Color(red: 0.918, green: 0.941, blue: 0.98)
                }
                if let wash = look.wash(source) {
                    let strength = scheme == .dark ? 0.36 : 0.42
                    glow(wash.leading, strength, at: UnitPoint(x: 0.08, y: 0.1))
                    glow(wash.trailing, strength, at: UnitPoint(x: 0.95, y: 0.12))
                }
            }
            .ignoresSafeArea()
            .accessibilityHidden(true)
        } else {
            AppBackground()
        }
    }

    private func glow(_ color: Color, _ strength: Double, at center: UnitPoint) -> some View {
        RadialGradient(colors: [color.opacity(strength), color.opacity(0)], center: center, startRadius: 0, endRadius: 340)
    }
}

extension View {
    /// A card or a group of rows on a page. `tinted` ones carry the match's
    /// colors: the opened-up card, never the rows.
    func cardSurface(radius: CGFloat = 16, tinted: Bool = false, source: WashSource? = nil) -> some View {
        modifier(CardSurface(radius: radius, tinted: tinted, source: source))
    }

    /// Something floating over other apps.
    func floatingSurface(radius: CGFloat, tinted: Bool, source: WashSource?) -> some View {
        modifier(FloatingSurface(radius: radius, tinted: tinted, source: source))
    }
}

/// Drawn, not `glassEffect`: these sit in scrolling lists on a page that's
/// already glass, and glass on glass turns to mud.
private struct CardSurface: ViewModifier {
    let radius: CGFloat
    let tinted: Bool
    let source: WashSource?
    @Environment(\.look) private var look
    @Environment(\.colorScheme) private var scheme

    func body(content: Content) -> some View {
        let shape = RoundedRectangle(cornerRadius: radius, style: .continuous)
        content.background {
            if look.glass {
                ZStack {
                    shape.fill(Color.white.opacity(scheme == .dark ? 0.08 : 0.55))
                    if tinted { WashFill(source: source, strength: scheme == .dark ? 0.26 : 0.3).clipShape(shape) }
                    // Light catches the top edge.
                    shape.strokeBorder(LinearGradient(
                        colors: scheme == .dark ? [.white.opacity(0.26), .white.opacity(0.07)] : [.white, .white.opacity(0.5)],
                        startPoint: .top, endPoint: .bottom
                    ), lineWidth: 0.75)
                }
            } else {
                shape.fill(Color.primary.opacity(0.06))
            }
        }
    }
}

private struct FloatingSurface: ViewModifier {
    let radius: CGFloat
    let tinted: Bool
    let source: WashSource?
    @Environment(\.look) private var look
    @Environment(\.colorScheme) private var scheme

    func body(content: Content) -> some View {
        let shape = RoundedRectangle(cornerRadius: radius, style: .continuous)
        if look.glass, #available(macOS 26, iOS 26, *) {
            content
                .background {
                    ZStack {
                        // Clear glass over a busy window can't be read.
                        (scheme == .dark ? Color.black.opacity(0.34) : Color.white.opacity(0.42))
                        if tinted { WashFill(source: source, strength: scheme == .dark ? 0.36 : 0.34) }
                    }
                    .clipShape(shape)
                }
                .glassEffect(.regular, in: shape)
        } else {
            content
                .background(shape.fill(scheme == .dark ? Color.black : Color.white).shadow(color: .black.opacity(0.35), radius: 6, y: 3))
                // A hairline edge so it holds its shape on a wallpaper of the
                // same color.
                .overlay(shape.strokeBorder(Color.primary.opacity(0.12), lineWidth: 0.5))
        }
    }
}

// MARK: - Choosing a color

/// One dot per color theme, for both Settings pages.
struct GlassTintPicker: View {
    @Binding var selection: GlassTint
    var dot: CGFloat = 24

    var body: some View {
        HStack(spacing: 0) {
            ForEach(GlassTint.allCases, id: \.self) { tint in
                let selected = tint == selection
                Button { selection = tint } label: {
                    swatch(tint)
                        .frame(width: dot, height: dot)
                        .overlay(Circle().strokeBorder(Color.primary.opacity(0.18), lineWidth: 0.5))
                        .padding(3)
                        .overlay(Circle().strokeBorder(Color.primary.opacity(selected ? 0.9 : 0), lineWidth: 1.5))
                        .frame(maxWidth: .infinity, minHeight: dot + 8)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .help(tint.label)
                .accessibilityLabel(tint.label)
                .accessibilityAddTraits(selected ? .isSelected : [])
            }
        }
    }

    @ViewBuilder private func swatch(_ tint: GlassTint) -> some View {
        switch tint {
        case .matchDay:
            // Two teams, half each.
            Circle().fill(LinearGradient(stops: [
                .init(color: Color(red: 0.42, green: 0.67, blue: 0.87), location: 0.42),
                .init(color: Color(red: 0.92, green: 0.22, blue: 0.28), location: 0.58),
            ], startPoint: .leading, endPoint: .trailing))
        case .clear:
            Circle().fill(Color.primary.opacity(0.08))
        default:
            let wash = tint.wash ?? .midnight
            Circle().fill(LinearGradient(colors: [wash.leading, wash.trailing], startPoint: .topLeading, endPoint: .bottomTrailing))
        }
    }
}
