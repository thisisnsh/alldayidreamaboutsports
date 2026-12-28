import SwiftUI

// How the app is drawn: glass, in light or dark, with one accent for buttons and
// switches. A live match's card takes one color from each team, on its own side.
// Never the page behind it. The same goes for the pinned scores and the Lock Screen.

extension View {
    /// The user's light or dark choice, and the app's accent.
    func appTheme(_ settings: PrefSettings) -> some View {
        preferredColorScheme((settings.theme ?? .system).colorScheme)
            .tint(Color.appAccent)
    }
}

// MARK: - Colors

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

extension Color {
    /// Behind everything, where there's no window to see through.
    static let page = Color(light: 0xEAF0FA, dark: 0x0A0F1A)
    /// Switches, buttons and whatever is selected.
    static let appAccent = Color(light: 0x0086C9, dark: 0x4CC2FF)
    /// Text on top of `appAccent`.
    static let onAccent = Color(light: 0xFFFFFF, dark: 0x0B0B0B)

    /// A card or a group of rows on the page.
    static func card(_ scheme: ColorScheme) -> Color {
        scheme == .dark ? .white.opacity(0.08) : .white.opacity(0.7)
    }
}

// MARK: - Team colors

/// Each side's color. A side whose badge has none, or hasn't loaded, has none.
struct Wash: Equatable {
    let leading: Color?
    let trailing: Color?
}

/// Whose colors a surface takes: the teams on either side.
struct WashSource: Equatable {
    struct Side: Equatable {
        let name: String
        let logo: String?
    }

    let leading: Side
    let trailing: Side
}

extension WashSource {
    init?(_ match: Match?) {
        guard let match, match.layout == .versus else { return nil }
        self.init(leading: Side(name: match.sides[0].name, logo: match.sides[0].logo),
                  trailing: Side(name: match.sides[1].name, logo: match.sides[1].logo))
    }
}

extension Wash {
    /// nil when neither badge has a color.
    @MainActor init?(_ source: WashSource) {
        func colors(_ side: WashSource.Side) -> [BadgeTint.RGB] {
            BadgeTint.known(team: side.name) ?? TeamLogoStore.shared.colors(for: side.logo)
        }
        let pair = BadgeTint.pair(colors(source.leading), colors(source.trailing))
        guard pair.left != nil || pair.right != nil else { return nil }
        self.init(leading: pair.left.map(Color.init), trailing: pair.right.map(Color.init))
    }
}

private extension Color {
    init(_ tint: BadgeTint.RGB) { self.init(red: tint.red, green: tint.green, blue: tint.blue) }
}

// MARK: - Surfaces

/// The gradient itself: each side's color runs in from its own edge, and is
/// gone by the middle, where the score is.
struct WashFill: View {
    let source: WashSource?
    @Environment(\.colorScheme) private var scheme
    /// Badges load late, and their colors with them.
    @ObservedObject private var store = TeamLogoStore.shared

    var body: some View {
        if let wash = source.flatMap({ Wash($0) }) {
            ZStack {
                side(wash.leading, from: UnitPoint(x: 0, y: 0.35), to: UnitPoint(x: 0.5, y: 0.5))
                side(wash.trailing, from: UnitPoint(x: 1, y: 0.65), to: UnitPoint(x: 0.5, y: 0.5))
            }
        }
    }

    @ViewBuilder private func side(_ color: Color?, from start: UnitPoint, to end: UnitPoint) -> some View {
        if let color {
            let strength = scheme == .dark ? 0.52 : 0.42
            LinearGradient(stops: [
                .init(color: color.opacity(strength), location: 0),
                .init(color: color.opacity(strength * 0.42), location: 0.5),
                .init(color: color.opacity(0), location: 1),
            ], startPoint: start, endPoint: end)
        }
    }
}

/// Behind a whole page. Team colors stay on the cards.
struct AppBackdrop: View {
    /// The window brings its own material (the Mac popover), so only darken it.
    var overMaterial = false
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        Group {
            // Whatever is behind the window must not get in the way of reading.
            if overMaterial {
                scheme == .dark ? Color.black.opacity(0.62) : Color.white.opacity(0.7)
            } else {
                Color.page
            }
        }
        .ignoresSafeArea()
        .accessibilityHidden(true)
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
    @Environment(\.colorScheme) private var scheme

    func body(content: Content) -> some View {
        let shape = RoundedRectangle(cornerRadius: radius, style: .continuous)
        content.background {
            ZStack {
                shape.fill(Color.card(scheme))
                if tinted { WashFill(source: source).clipShape(shape) }
                // Light catches the top edge.
                shape.strokeBorder(LinearGradient(
                    colors: scheme == .dark ? [.white.opacity(0.26), .white.opacity(0.07)] : [.white, .white.opacity(0.5)],
                    startPoint: .top, endPoint: .bottom
                ), lineWidth: 0.75)
            }
        }
    }
}

private struct FloatingSurface: ViewModifier {
    let radius: CGFloat
    let tinted: Bool
    let source: WashSource?
    @Environment(\.colorScheme) private var scheme

    func body(content: Content) -> some View {
        let shape = RoundedRectangle(cornerRadius: radius, style: .continuous)
        if #available(macOS 26, iOS 26, *) {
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
            // Older systems have no Liquid Glass, so it's solid there.
            content
                .background {
                    ZStack {
                        shape.fill(Color.page).shadow(color: .black.opacity(0.35), radius: 6, y: 3)
                        if tinted { WashFill(source: source).clipShape(shape) }
                    }
                }
                // A hairline edge so it holds its shape on a wallpaper of the
                // same color.
                .overlay(shape.strokeBorder(Color.primary.opacity(0.12), lineWidth: 0.5))
        }
    }
}
