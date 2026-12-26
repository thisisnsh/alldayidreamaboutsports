import SwiftUI

// How the app is drawn. A color theme is either glass or one solid color, and
// brings its own accent for buttons and switches. Team colors are a separate
// choice: with them on, a live match takes the colors of its two badges, each
// from its own side. Both cover the app, the pinned scores and the Lock Screen.

/// The user's choices, passed down through the environment.
struct Look: Equatable {
    var theme = ColorTheme.plain
    var teamColors = true

    var glass: Bool { theme == .glass }

    /// Glass is the system's Liquid Glass or nothing: older systems aren't
    /// offered it.
    static var isGlassAvailable: Bool {
        if #available(macOS 26, iOS 26, *) { return true }
        return false
    }

    static var themes: [ColorTheme] { ColorTheme.allCases.filter { $0 != .glass || isGlassAvailable } }
}

extension PrefSettings {
    var look: Look {
        let theme = colorTheme ?? .glass
        return Look(theme: theme == .glass && !Look.isGlassAvailable ? .plain : theme, teamColors: teamColors ?? true)
    }
}

private struct LookKey: EnvironmentKey { static let defaultValue = Look() }

extension EnvironmentValues {
    var look: Look {
        get { self[LookKey.self] }
        set { self[LookKey.self] = newValue }
    }
}

extension View {
    /// The user's light or dark choice, their theme and its accent.
    func appTheme(_ settings: PrefSettings) -> some View {
        preferredColorScheme((settings.theme ?? .system).colorScheme)
            .tint(settings.look.theme.accent)
            .environment(\.look, settings.look)
    }
}

// MARK: - Theme colors

extension Color {
    /// On air.
    static let live = Color(red: 1, green: 0.42, blue: 0.29)

    /// "RRGGBB" in light mode and in dark.
    init(light: UInt32, dark: UInt32) {
        #if os(macOS)
        self.init(nsColor: NSColor(name: nil) { appearance in
            NSColor(rgb: appearance.bestMatch(from: [.aqua, .darkAqua]) == .darkAqua ? dark : light)
        })
        #else
        self.init(uiColor: UIColor { UIColor(rgb: $0.userInterfaceStyle == .dark ? dark : light) })
        #endif
    }
}

#if os(macOS)
private typealias SystemColor = NSColor
#else
private typealias SystemColor = UIColor
#endif

private extension SystemColor {
    convenience init(rgb: UInt32) {
        self.init(red: CGFloat(rgb >> 16 & 0xFF) / 255, green: CGFloat(rgb >> 8 & 0xFF) / 255, blue: CGFloat(rgb & 0xFF) / 255, alpha: 1)
    }
}

extension ColorTheme {
    /// Behind everything. Glass uses it where there's no window to see through.
    var page: Color {
        switch self {
        case .glass: Color(light: 0xEAF0FA, dark: 0x0A0F1A)
        case .plain: Color(light: 0xFFFFFF, dark: 0x000000)
        case .midnight: Color(light: 0xECEDFF, dark: 0x0D0F2B)
        case .sunset: Color(light: 0xFFEEE8, dark: 0x260F18)
        case .pitch: Color(light: 0xE6F5EA, dark: 0x08200F)
        case .floodlight: Color(light: 0xFFF5DA, dark: 0x241B06)
        }
    }

    /// Switches, buttons and whatever is selected.
    var accent: Color {
        switch self {
        case .glass: Color(light: 0x0086C9, dark: 0x4CC2FF)
        // The system's own.
        case .plain:
            #if os(macOS)
            Color(nsColor: .controlAccentColor)
            #else
            Color(uiColor: .systemBlue)
            #endif
        case .midnight: Color(light: 0x5B4BE8, dark: 0x8C7DFF)
        case .sunset: Color(light: 0xE0483E, dark: 0xFF7A5C)
        case .pitch: Color(light: 0x12873F, dark: 0x3DD16E)
        case .floodlight: Color(light: 0xB87400, dark: 0xFFC53A)
        }
    }

    /// The fill of a big button. Plain keeps to black and white.
    var buttonFill: Color { self == .plain ? .primary : accent }
    /// Text on top of `buttonFill`.
    var onButtonFill: Color { Color(light: 0xFFFFFF, dark: 0x0B0B0B) }
}

extension Look {
    /// A card or a group of rows on the page.
    func card(_ scheme: ColorScheme) -> Color {
        switch (theme, scheme) {
        case (.plain, _): .primary.opacity(0.06)
        case (_, .dark): .white.opacity(0.08)
        default: .white.opacity(0.7)
        }
    }
}

// MARK: - Team colors

/// Each side's colors, outermost first. A side whose badge has no color, or
/// hasn't loaded, has none.
struct Wash: Equatable {
    let leading: [Color]
    let trailing: [Color]
}

/// Whose colors a surface takes: the badges on either side.
struct WashSource: Equatable {
    var leading: String?
    var trailing: String?
}

extension WashSource {
    init?(_ match: Match?) {
        guard let match, match.layout == .versus else { return nil }
        self.init(leading: match.sides[0].logo, trailing: match.sides[1].logo)
    }
}

extension Look {
    /// nil when nothing should be colored.
    @MainActor func wash(_ source: WashSource?) -> Wash? {
        guard teamColors, let source else { return nil }
        let store = TeamLogoStore.shared
        let wash = Wash(leading: store.colors(for: source.leading), trailing: store.colors(for: source.trailing))
        return wash.leading.isEmpty && wash.trailing.isEmpty ? nil : wash
    }
}

// MARK: - Surfaces

/// The gradient itself: each side's colors run in from its own edge, and are
/// gone by the middle, where the score is.
struct WashFill: View {
    let source: WashSource?
    @Environment(\.look) private var look
    @Environment(\.colorScheme) private var scheme
    /// Badges load late, and their colors with them.
    @ObservedObject private var store = TeamLogoStore.shared

    var body: some View {
        if let wash = look.wash(source) {
            ZStack {
                side(wash.leading, from: UnitPoint(x: 0, y: 0.35), to: UnitPoint(x: 0.5, y: 0.5))
                side(wash.trailing, from: UnitPoint(x: 1, y: 0.65), to: UnitPoint(x: 0.5, y: 0.5))
            }
        }
    }

    @ViewBuilder private func side(_ colors: [Color], from start: UnitPoint, to end: UnitPoint) -> some View {
        if let outer = colors.first, let inner = colors.last {
            let strength = scheme == .dark ? 0.52 : 0.42
            LinearGradient(stops: [
                .init(color: outer.opacity(strength), location: 0),
                .init(color: inner.opacity(strength * 0.42), location: 0.5),
                .init(color: inner.opacity(0), location: 1),
            ], startPoint: start, endPoint: end)
        }
    }
}

/// Behind a whole page.
struct AppBackdrop: View {
    var source: WashSource?
    /// The window brings its own material (the Mac popover), so only darken it.
    var overMaterial = false
    @Environment(\.look) private var look
    @Environment(\.colorScheme) private var scheme
    @ObservedObject private var store = TeamLogoStore.shared

    var body: some View {
        ZStack {
            // Whatever is behind the window must not get in the way of reading.
            if look.glass, overMaterial {
                scheme == .dark ? Color.black.opacity(0.62) : Color.white.opacity(0.7)
            } else {
                look.theme.page
            }
            if let wash = look.wash(source) {
                glow(wash.leading, at: UnitPoint(x: 0, y: 0.08))
                glow(wash.trailing, at: UnitPoint(x: 1, y: 0.08))
            }
        }
        .ignoresSafeArea()
        .accessibilityHidden(true)
    }

    @ViewBuilder private func glow(_ colors: [Color], at center: UnitPoint) -> some View {
        if let outer = colors.first, let inner = colors.last {
            let strength = scheme == .dark ? 0.28 : 0.26
            RadialGradient(colors: [outer.opacity(strength), inner.opacity(strength * 0.45), inner.opacity(0)],
                           center: center, startRadius: 0, endRadius: 300)
        }
    }
}

extension View {
    /// A card or a group of rows on a page. `tinted` ones carry the match's
    /// colors: the opened-up card, never the rows.
    func cardSurface(radius: CGFloat = 16, tinted: Bool = false, source: WashSource? = nil) -> some View {
        modifier(CardSurface(radius: radius, tinted: tinted, source: source))
    }

    /// Something floating over other apps.
    func floatingSurface(radius: CGFloat, tinted: Bool = false, source: WashSource? = nil) -> some View {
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
            ZStack {
                shape.fill(look.card(scheme))
                if tinted { WashFill(source: source).clipShape(shape) }
                if look.glass {
                    // Light catches the top edge.
                    shape.strokeBorder(LinearGradient(
                        colors: scheme == .dark ? [.white.opacity(0.26), .white.opacity(0.07)] : [.white, .white.opacity(0.5)],
                        startPoint: .top, endPoint: .bottom
                    ), lineWidth: 0.75)
                }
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
                        (scheme == .dark ? Color.black.opacity(0.58) : Color.white.opacity(0.62))
                        if tinted { WashFill(source: source) }
                    }
                    .clipShape(shape)
                }
                .glassEffect(.regular, in: shape)
        } else {
            content
                .background {
                    ZStack {
                        shape.fill(look.theme.page).shadow(color: .black.opacity(0.35), radius: 6, y: 3)
                        if tinted { WashFill(source: source).clipShape(shape) }
                    }
                }
                // A hairline edge so it holds its shape on a wallpaper of the
                // same color.
                .overlay(shape.strokeBorder(Color.primary.opacity(0.12), lineWidth: 0.5))
        }
    }
}

// MARK: - Choosing a theme

/// A small picture of the app in each theme, for both Settings pages.
struct ThemePicker: View {
    @Binding var selection: ColorTheme
    /// How tall each picture is.
    var height: CGFloat = 46
    var fontSize: CGFloat = 11
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 10), count: 3), spacing: 10) {
            ForEach(Look.themes, id: \.self) { theme in
                let selected = theme == selection
                Button { selection = theme } label: {
                    VStack(spacing: 5) {
                        picture(theme)
                            .frame(height: height)
                            .overlay(RoundedRectangle(cornerRadius: 10, style: .continuous)
                                .strokeBorder(Color.primary.opacity(0.14), lineWidth: 0.5))
                            .padding(3)
                            .overlay(RoundedRectangle(cornerRadius: 13, style: .continuous)
                                .strokeBorder(selected ? theme.accent : .clear, lineWidth: 2))
                        Text(theme.label)
                            .font(.system(size: fontSize, weight: selected ? .semibold : .regular))
                            .foregroundStyle(selected ? .primary : .secondary)
                            .lineLimit(1)
                            .minimumScaleFactor(0.8)
                    }
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel(theme.label)
                .accessibilityAddTraits(selected ? .isSelected : [])
            }
        }
    }

    /// A page with one card on it: a line of text and a switch.
    private func picture(_ theme: ColorTheme) -> some View {
        ZStack {
            if theme == .glass {
                // Something behind it, to see through to.
                LinearGradient(colors: scheme == .dark ? [Color(light: 0, dark: 0x2B5F8A), Color(light: 0, dark: 0x1B2438)]
                    : [Color(light: 0xA9D8F5, dark: 0), Color(light: 0xEDF3FB, dark: 0)], startPoint: .topLeading, endPoint: .bottomTrailing)
            } else {
                theme.page
            }
            HStack(spacing: 0) {
                VStack(alignment: .leading, spacing: 4) {
                    Capsule().fill(Color.primary.opacity(0.6)).frame(width: 24, height: 4)
                    Capsule().fill(Color.primary.opacity(0.25)).frame(width: 16, height: 4)
                }
                Spacer(minLength: 4)
                Capsule().fill(theme.accent)
                    .frame(width: 20, height: 12)
                    .overlay(alignment: .trailing) { Circle().fill(.white).padding(2) }
            }
            .padding(.horizontal, 9)
            .frame(maxHeight: .infinity)
            .background(RoundedRectangle(cornerRadius: 7, style: .continuous).fill(Look(theme: theme).card(scheme)))
            .padding(6)
        }
        .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
        .accessibilityHidden(true)
    }
}
