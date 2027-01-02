import ActivityKit
import SwiftUI
import WidgetKit

@main
struct ScoresWidgets: WidgetBundle {
    var body: some Widget { ScoreLiveActivity() }
}

struct ScoreLiveActivity: Widget {
    var body: some WidgetConfiguration {
        ActivityConfiguration(for: ScoreActivityAttributes.self) { context in
            LockScreenScore(attributes: context.attributes, state: context.state, isStale: context.isStale)
                // Lets the wallpaper through, dark enough to read on.
                .activityBackgroundTint(.black.opacity(0.5))
                .activitySystemActionForegroundColor(.white)
                .widgetURL(Self.url(context.attributes))
        } dynamicIsland: { context in
            let match = context.attributes
            return DynamicIsland {
                DynamicIslandExpandedRegion(.leading) {
                    if match.isVersus {
                        side(match, .home, code: match.homeCode)
                    } else {
                        Image(systemName: match.icon).font(.title2)
                    }
                }
                DynamicIslandExpandedRegion(.trailing) {
                    if match.isVersus { side(match, .away, code: match.awayCode) }
                }
                DynamicIslandExpandedRegion(.center) {
                    VStack(spacing: 2) {
                        if let scores = context.state.longScores {
                            SideRows(attributes: match, scores: scores, badge: nil).font(.system(.title3, design: .rounded))
                        } else {
                            Text(context.state.score)
                                .font(.system(.largeTitle, design: .rounded).weight(.bold).monospacedDigit())
                                .lineLimit(1).minimumScaleFactor(0.4)
                        }
                        if !context.isStale { ClockLabel(state: context.state).font(.subheadline.weight(.semibold)) }
                    }
                }
                DynamicIslandExpandedRegion(.bottom) {
                    VStack(spacing: 2) {
                        if !match.isVersus { Text(match.home).font(.subheadline.bold()) }
                        if let line = context.isStale ? "Updates delayed. Open the app to refresh." : context.state.note {
                            Text(line).font(.subheadline).foregroundStyle(.secondary)
                        }
                    }
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
                }
            } compactLeading: {
                if match.isVersus {
                    HStack(spacing: 4) {
                        ActivityBadge(matchId: match.matchId, side: .home, code: match.homeCode, size: 20)
                        ActivityBadge(matchId: match.matchId, side: .away, code: match.awayCode, size: 20)
                    }
                } else {
                    Image(systemName: match.icon)
                }
            } compactTrailing: {
                if let latest = context.state.latestInnings {
                    // In the order of the badges on the other side.
                    VStack(alignment: .trailing, spacing: -1) { ForEach(0 ..< 2, id: \.self) { Text(latest[$0]) } }
                        .font(.system(.caption, design: .rounded).weight(.bold).monospacedDigit())
                        .lineLimit(1).minimumScaleFactor(0.5)
                        .accessibilityElement(children: .ignore)
                        .accessibilityLabel(context.state.score)
                } else {
                    Text(context.state.score.replacingOccurrences(of: " – ", with: "–"))
                        .font(.system(.callout, design: .rounded).weight(.bold).monospacedDigit())
                        .lineLimit(1).minimumScaleFactor(0.6)
                }
            } minimal: {
                Image(systemName: match.icon)
            }
            .widgetURL(Self.url(match))
        }
    }

    private static func url(_ attributes: ScoreActivityAttributes) -> URL? {
        URL(string: "alldaysports://match/\(attributes.matchId)")
    }

    private func side(_ match: ScoreActivityAttributes, _ side: ActivityBadges.Side, code: String) -> some View {
        VStack(spacing: 4) {
            ActivityBadge(matchId: match.matchId, side: side, code: nil, size: 40)
            Text(code).font(.caption.weight(.semibold)).lineLimit(1)
        }
        // Clear of the island's round corners.
        .padding(.horizontal, 10)
        .padding(.top, 6)
    }
}

private struct LockScreenScore: View {
    let attributes: ScoreActivityAttributes
    let state: ScoreActivityAttributes.ContentState
    let isStale: Bool

    var body: some View {
        VStack(spacing: 10) {
            HStack {
                Label(attributes.competition, systemImage: attributes.icon).lineLimit(1).foregroundStyle(.white.opacity(0.75))
                Spacer()
                if !isStale { ClockLabel(state: state).fontWeight(.semibold) }
            }
            .font(.footnote)
            if attributes.isVersus, let scores = state.longScores {
                SideRows(attributes: attributes, scores: scores, badge: 24).font(.system(.title3, design: .rounded))
            } else if attributes.isVersus {
                HStack(spacing: 8) {
                    HStack(spacing: 9) {
                        ActivityBadge(matchId: attributes.matchId, side: .home, code: nil, size: 36)
                        Text(attributes.homeCode).accessibilityLabel(attributes.home)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    Text(state.score)
                        .font(.system(.title, design: .rounded).weight(.bold).monospacedDigit())
                        .lineLimit(1).minimumScaleFactor(0.5).layoutPriority(1)
                    HStack(spacing: 9) {
                        Text(attributes.awayCode).accessibilityLabel(attributes.away)
                        ActivityBadge(matchId: attributes.matchId, side: .away, code: nil, size: 36)
                    }
                    .frame(maxWidth: .infinity, alignment: .trailing)
                }
                .font(.title3.weight(.semibold)).lineLimit(1).minimumScaleFactor(0.6)
            } else {
                HStack {
                    Text(attributes.home).font(.headline).lineLimit(2)
                    Spacer()
                    Text(state.score).font(.system(.title2, design: .rounded).weight(.bold).monospacedDigit()).lineLimit(1)
                        .minimumScaleFactor(0.5).layoutPriority(1)
                }
            }
            if let line = isStale ? "Updates delayed. Open the app to refresh." : state.note {
                Text(line).font(.footnote).foregroundStyle(.white.opacity(0.75)).lineLimit(1).minimumScaleFactor(0.8)
            }
        }
        .padding()
        .foregroundStyle(.white)
        .background { wash }
    }

    @ViewBuilder private var wash: some View {
        let leading = (attributes.leadingTints ?? []).compactMap(Color.init(hex:))
        let trailing = (attributes.trailingTints ?? []).compactMap(Color.init(hex:))
        // The same shape as the app's `WashFill`.
        ZStack {
            if let outer = leading.first, let inner = leading.last {
                LinearGradient(colors: [outer.opacity(0.52), inner.opacity(0.22), inner.opacity(0)], startPoint: .leading, endPoint: .center)
            }
            if let outer = trailing.first, let inner = trailing.last {
                LinearGradient(colors: [outer.opacity(0.52), inner.opacity(0.22), inner.opacity(0)], startPoint: .trailing, endPoint: .center)
            }
        }
    }
}

extension ScoreActivityAttributes.ContentState {
    /// Each side's score, from "247 & 405/9 – 267". A side yet to bat has none.
    private var sides: [String]? {
        if score.hasSuffix(" v") { return [String(score.dropLast(2)), ""] }
        if score.hasPrefix("v ") { return ["", String(score.dropFirst(2))] }
        let sides = score.components(separatedBy: " – ")
        return sides.count == 2 ? sides : nil
    }

    /// Set when the score is too long for one line, and each side needs its own.
    var longScores: [String]? { score.count > 12 ? sides : nil }

    /// Beside the camera there's only room for the innings each side is in, or
    /// was in last: "405/9" above "267".
    var latestInnings: [String]? {
        guard score.count > 9 else { return nil }
        return sides?.map { $0.components(separatedBy: " & ").last ?? $0 }
    }
}

/// A line for each side: "SA  247 & 405/9".
private struct SideRows: View {
    let attributes: ScoreActivityAttributes
    let scores: [String]
    let badge: CGFloat?

    var body: some View {
        Grid(alignment: .leading, horizontalSpacing: 9, verticalSpacing: 3) {
            row(.home, attributes.homeCode, attributes.home, scores[0])
            row(.away, attributes.awayCode, attributes.away, scores[1])
        }
        .lineLimit(1)
        .frame(maxWidth: badge == nil ? nil : .infinity, alignment: .leading)
    }

    private func row(_ side: ActivityBadges.Side, _ code: String, _ name: String, _ score: String) -> some View {
        GridRow {
            if let badge { ActivityBadge(matchId: attributes.matchId, side: side, code: nil, size: badge) }
            Text(code).fontWeight(.semibold).fixedSize().accessibilityLabel(name)
            Text(score).fontWeight(.bold).monospacedDigit().minimumScaleFactor(0.5)
        }
    }
}

/// "73′" with a dot while it's on.
private struct ClockLabel: View {
    let state: ScoreActivityAttributes.ContentState

    var body: some View {
        HStack(spacing: 5) {
            if !state.finished {
                Circle().fill(Color(red: 1, green: 0.42, blue: 0.29)).frame(width: 6, height: 6).accessibilityHidden(true)
            }
            Text(state.clock).monospacedDigit().lineLimit(1)
        }
    }
}

/// A team's badge, or its code where there isn't one.
private struct ActivityBadge: View {
    let matchId: Int
    let side: ActivityBadges.Side
    let code: String?
    let size: CGFloat

    var body: some View {
        if let image = ActivityBadges.load(matchId, side) {
            Image(uiImage: image).resizable().scaledToFit().frame(width: size, height: size).accessibilityHidden(true)
        } else if let code {
            Text(code).font(.caption2.weight(.semibold)).lineLimit(1)
        }
    }
}

private extension Color {
    init?(hex: String) {
        guard hex.count == 6, let value = UInt32(hex, radix: 16) else { return nil }
        self.init(red: Double(value >> 16 & 0xFF) / 255, green: Double(value >> 8 & 0xFF) / 255, blue: Double(value & 0xFF) / 255)
    }
}
