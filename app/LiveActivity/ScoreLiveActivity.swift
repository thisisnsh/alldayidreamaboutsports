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
            VStack(spacing: 10) {
                HStack {
                    Label(context.attributes.competition, systemImage: context.attributes.icon).lineLimit(1)
                    Spacer()
                    Text(context.isStale ? "Updates paused or delayed" : context.state.clock)
                }
                .font(.caption).foregroundStyle(.secondary)
                HStack {
                    Text(context.attributes.home).frame(maxWidth: .infinity, alignment: .leading)
                    Text(context.state.score).font(.title2.bold()).monospacedDigit().lineLimit(1).layoutPriority(1)
                    if context.attributes.isVersus {
                        Text(context.attributes.away).frame(maxWidth: .infinity, alignment: .trailing)
                    }
                }
                .font(.headline).lineLimit(2).minimumScaleFactor(0.7)
                if let note = context.state.note {
                    Text(note).font(.caption).foregroundStyle(.secondary).lineLimit(1).minimumScaleFactor(0.8)
                }
                if context.isStale {
                    Text("Open the app to refresh scores").font(.caption2).foregroundStyle(.secondary)
                }
            }
            .padding()
            .activityBackgroundTint(.black)
            .activitySystemActionForegroundColor(.white)
            .foregroundStyle(.white)
            .widgetURL(URL(string: "alldaysports://match/\(context.attributes.matchId)"))
        } dynamicIsland: { context in
            DynamicIsland {
                DynamicIslandExpandedRegion(.leading) {
                    if context.attributes.isVersus {
                        Text(context.attributes.homeCode).font(.headline)
                    } else {
                        Image(systemName: context.attributes.icon)
                    }
                }
                DynamicIslandExpandedRegion(.trailing) {
                    Text(context.attributes.awayCode).font(.headline)
                }
                DynamicIslandExpandedRegion(.center) {
                    Text(context.state.score).font(.title2.bold()).monospacedDigit().lineLimit(1).minimumScaleFactor(0.6)
                }
                DynamicIslandExpandedRegion(.bottom) {
                    VStack(spacing: 2) {
                        if !context.attributes.isVersus { Text(context.attributes.home).font(.caption.bold()) }
                        Text(context.isStale ? "Open app to resume updates"
                            : [context.state.clock, context.state.note].compactMap { $0 }.joined(separator: " · "))
                            .font(.caption)
                    }
                    .lineLimit(1)
                }
            } compactLeading: {
                if context.attributes.isVersus {
                    Text(context.attributes.homeCode).font(.caption2)
                } else {
                    Image(systemName: context.attributes.icon)
                }
            } compactTrailing: {
                Text(context.state.score).monospacedDigit().font(.caption2).lineLimit(1).minimumScaleFactor(0.7)
            } minimal: {
                Image(systemName: context.attributes.icon)
            }
            .widgetURL(URL(string: "alldaysports://match/\(context.attributes.matchId)"))
        }
    }
}
