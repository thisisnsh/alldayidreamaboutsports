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
                // Plain is black. Glass lets the wallpaper through, dark enough
                // to read on.
                .activityBackgroundTint(context.attributes.glass == true ? .black.opacity(0.5) : .black)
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
                        Text(context.state.score)
                            .font(.system(.largeTitle, design: .rounded).weight(.bold).monospacedDigit())
                            .lineLimit(1).minimumScaleFactor(0.4)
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
                Text(context.state.score.replacingOccurrences(of: " – ", with: "–"))
                    .font(.system(.callout, design: .rounded).weight(.bold).monospacedDigit())
                    .lineLimit(1).minimumScaleFactor(0.6)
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
            if attributes.isVersus {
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
