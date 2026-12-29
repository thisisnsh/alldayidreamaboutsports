import SwiftUI

// The lists both apps choose from, teams and events alike: cards of rows, one
// level leading to the next.

/// A font that follows the iPhone's text size setting. The Mac has none, so
/// there it's just the size.
private struct ScaledFont: ViewModifier {
    @ScaledMetric private var size: CGFloat
    private let weight: Font.Weight

    init(_ size: CGFloat, _ weight: Font.Weight) {
        _size = ScaledMetric(wrappedValue: size, relativeTo: .body)
        self.weight = weight
    }

    func body(content: Content) -> some View { content.font(.system(size: size, weight: weight)) }
}

extension View {
    func scaledFont(_ size: CGFloat, _ weight: Font.Weight = .regular) -> some View {
        modifier(ScaledFont(size, weight))
    }
}

/// Fingers need bigger targets than a pointer.
var touchSized: Bool {
    #if os(iOS)
    true
    #else
    false
    #endif
}

/// The badge or symbol at the start of a row.
let rowBadge: CGFloat = touchSized ? 34 : 26

/// Levels side by side: opening one pushes the last out to the left. They never
/// overlap, because pages are see-through and both would show at once. The ones
/// left behind stay as they were: their scroll position and whatever was typed.
struct LevelStack<Place: Hashable, Level: View>: View {
    let path: [Place]
    /// The place (nil for the first level) and whether it's the one showing.
    @ViewBuilder let level: (Place?, Bool) -> Level

    var body: some View {
        ZStack {
            layer(nil, depth: 0)
            ForEach(Array(path.enumerated()), id: \.element) { index, place in
                layer(place, depth: index + 1)
                    .transition(.move(edge: .trailing))
            }
        }
        .clipped()
    }

    private func layer(_ place: Place?, depth: Int) -> some View {
        let isShowing = depth == path.count
        return level(place, isShowing)
            .modifier(PushedOut(amount: isShowing ? 0 : 1))
            .disabled(!isShowing)
            .accessibilityHidden(!isShowing)
    }
}

/// Moves a level left by its own width, and hides it once it's all the way out.
/// Going back several levels at once slides the ones between across the screen.
private struct PushedOut: ViewModifier, Animatable {
    var amount: CGFloat
    var animatableData: CGFloat {
        get { amount }
        set { amount = newValue }
    }

    func body(content: Content) -> some View {
        content.modifier(Shift(amount: amount)).opacity(amount < 1 ? 1 : 0)
    }

    private struct Shift: GeometryEffect {
        let amount: CGFloat

        func effectValue(size: CGSize) -> ProjectionTransform {
            ProjectionTransform(CGAffineTransform(translationX: -size.width * amount, y: 0))
        }
    }
}

extension View {
    /// Content fades out as it slides up under the row above.
    func fadesUnderHeading() -> some View {
        mask(
            VStack(spacing: 0) {
                LinearGradient(colors: [.clear, .black], startPoint: .top, endPoint: .bottom)
                    .frame(height: 12)
                // And runs on under the tab bar.
                Rectangle().ignoresSafeArea(edges: .bottom)
            }
        )
    }
}

struct CardHeader: View {
    let title: String

    init(_ title: String) { self.title = title }

    var body: some View {
        Text(title)
            .scaledFont(touchSized ? 15 : 12, .semibold)
            .foregroundStyle(.secondary)
            .padding(.horizontal, 14)
            .padding(.bottom, 7)
            .accessibilityAddTraits(.isHeader)
    }
}

/// One card, drawn a row at a time: a league can have hundreds of teams. Goes
/// in a `LazyVStack` without spacing.
struct CardRows<Item, ID: Hashable, Row: View>: View {
    let items: [Item]
    let id: KeyPath<Item, ID>
    /// Sets this card's rows apart from the next one's. A lazy stack drops a
    /// row whose id it has already seen, even in another card.
    let scope: String
    @ViewBuilder let row: (Item) -> Row

    private struct Key: Hashable { let scope: String, id: ID }

    init(_ items: [Item], id: KeyPath<Item, ID>, scope: String = "", @ViewBuilder row: @escaping (Item) -> Row) {
        self.items = items
        self.id = id
        self.scope = scope
        self.row = row
    }

    var body: some View {
        let rows = items.enumerated().map { (key: Key(scope: scope, id: $1[keyPath: id]), index: $0, item: $1) }
        ForEach(rows, id: \.key) { _, index, item in
            row(item).modifier(CardSlice(isFirst: index == 0, isLast: index == items.count - 1))
        }
    }
}

extension CardRows where Item: Identifiable, ID == Item.ID {
    init(_ items: [Item], scope: String = "", @ViewBuilder row: @escaping (Item) -> Row) { self.init(items, id: \.id, scope: scope, row: row) }
}

/// A row's share of the card it's in.
private struct CardSlice: ViewModifier {
    let isFirst: Bool
    let isLast: Bool
    @Environment(\.colorScheme) private var scheme

    func body(content: Content) -> some View {
        let radius: CGFloat = touchSized ? 24 : 16
        let shape = UnevenRoundedRectangle(
            topLeadingRadius: isFirst ? radius : 0, bottomLeadingRadius: isLast ? radius : 0,
            bottomTrailingRadius: isLast ? radius : 0, topTrailingRadius: isFirst ? radius : 0, style: .continuous
        )
        content
            .background(shape.fill(Color.card(scheme)))
            .overlay(alignment: .bottom) {
                // Starts under the name, not the badge.
                if !isLast { Divider().opacity(0.6).padding(.leading, rowBadge + 26).padding(.trailing, 14) }
            }
            .clipShape(shape)
    }
}

/// A sport or a league: opens what's in it.
struct PlaceRow<Icon: View>: View {
    let title: String
    let detail: String?
    @ViewBuilder let icon: Icon
    let action: () -> Void
    @State private var hovering = false

    var body: some View {
        Button(action: action) {
            HStack(spacing: 12) {
                icon.frame(width: rowBadge, height: rowBadge).accessibilityHidden(true)
                Text(title).scaledFont(touchSized ? 17 : 13, .medium).lineLimit(2)
                Spacer(minLength: 8)
                if let detail {
                    Text(detail).scaledFont(touchSized ? 14 : 11).foregroundStyle(.secondary).lineLimit(1)
                }
                Image(systemName: "chevron.right").scaledFont(touchSized ? 12 : 10, .semibold).foregroundStyle(.tertiary)
                    .accessibilityHidden(true)
            }
            .multilineTextAlignment(.leading)
            .padding(.horizontal, 14)
            .padding(.vertical, touchSized ? 8 : 5)
            .frame(minHeight: touchSized ? 54 : 40)
            .background(Color.primary.opacity(hovering ? 0.05 : 0))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .onHover { hovering = $0 }
    }
}
