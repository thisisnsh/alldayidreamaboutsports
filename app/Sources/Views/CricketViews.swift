import SwiftUI

// Cricket's own part of a match: who is in the middle, the overs ball by ball,
// and the scorecard. Shared by the menu, the pinned score and the iPhone app;
// each passes its own font size.

// MARK: - Ball by ball

/// The balls of one over: "1 4 W 0 wd 2". Runs off the bat that crossed the
/// rope and wickets are filled in, so an over reads at a glance.
struct BallStrip: View {
    let balls: [String]
    let fontSize: CGFloat
    /// Balls still to come, drawn as empty rings.
    var left = 0

    var body: some View {
        let size = (fontSize * 1.8).rounded()
        // A grid, because an over with many wides needs a second line.
        LazyVGrid(columns: [GridItem(.adaptive(minimum: size, maximum: size), spacing: 4)], alignment: .leading, spacing: 4) {
            ForEach(Array(balls.enumerated()), id: \.offset) { _, ball in
                let fill = Self.fill(ball)
                Text(ball)
                    .font(.system(size: fontSize - 1, weight: .semibold, design: .rounded))
                    .monospacedDigit()
                    .lineLimit(1)
                    .minimumScaleFactor(0.55)
                    .padding(.horizontal, 2)
                    .foregroundStyle(fill != nil ? Color.white : ball == "0" ? .secondary : .primary)
                    .frame(width: size, height: size)
                    .background(Circle().fill(fill ?? Color.primary.opacity(0.09)))
            }
            ForEach((0 ..< left).map { -1 - $0 }, id: \.self) { _ in
                Circle().strokeBorder(Color.primary.opacity(0.16), lineWidth: 1).frame(width: size, height: size)
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(balls.map(Self.spoken).joined(separator: ", "))
    }

    /// Dark enough for white text in light and dark.
    private static func fill(_ ball: String) -> Color? {
        if ball.hasSuffix("W") { return Color(red: 0.80, green: 0.16, blue: 0.18) }
        switch ball {
        case "4": return Color(red: 0.10, green: 0.42, blue: 0.80)
        case "6": return Color(red: 0.48, green: 0.26, blue: 0.76)
        default: return nil
        }
    }

    static func spoken(_ ball: String) -> String {
        let runs = ball.prefix { $0.isNumber }
        let kind: String? = switch ball.dropFirst(runs.count) {
        case "W": "wicket"
        case "wd": "wide"
        case "nb": "no ball"
        case "lb": "leg bye"
        case "b": "bye"
        default: nil
        }
        guard let kind else { return ball == "0" ? "no run" : ball }
        return runs.isEmpty ? kind : "\(runs) \(kind)"
    }
}

/// One over: number, bowler and balls, then anyone who got out. What it cost
/// stands on the right, large, over the innings total, so overs can be compared
/// straight down.
struct OverRow: View {
    let over: CricketCard.Over
    let fontSize: CGFloat
    var showsBatters = true
    /// Balls still to come, for the over being bowled.
    var left = 0
    @Environment(\.dynamicTypeSize) private var textSize

    var body: some View {
        // The largest text leaves no room beside the balls.
        let layout = textSize.isAccessibilitySize ? AnyLayout(VStackLayout(alignment: .leading, spacing: fontSize * 0.3))
            : AnyLayout(HStackLayout(alignment: .top, spacing: fontSize * 0.7))
        VStack(alignment: .leading, spacing: fontSize * 0.45) {
            layout {
                VStack(alignment: .leading, spacing: fontSize * 0.45) {
                    HStack(spacing: 6) {
                        Text("Over \(over.number)").fontWeight(.semibold).fixedSize()
                        if let bowler = over.bowler { Text(bowler).foregroundStyle(.secondary) }
                    }
                    .lineLimit(1)
                    BallStrip(balls: over.balls, fontSize: fontSize, left: left)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                cost
            }
            ForEach(Array(over.outs.enumerated()), id: \.offset) { _, out in
                OutLine(text: out, fontSize: fontSize)
            }
            if showsBatters, !over.batters.isEmpty {
                Text(over.batters.joined(separator: " · ")).foregroundStyle(.secondary).lineLimit(1)
            }
        }
        .font(.system(size: fontSize, design: .rounded))
        .monospacedDigit()
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(spoken)
    }

    private var cost: some View {
        VStack(alignment: textSize.isAccessibilitySize ? .leading : .trailing, spacing: fontSize * 0.1) {
            HStack(alignment: .firstTextBaseline, spacing: 3) {
                Text("\(over.runs)").font(.system(size: fontSize * 1.75, weight: .bold, design: .rounded))
                Text(over.runs == 1 ? "run" : "runs").font(.system(size: fontSize - 1, design: .rounded)).foregroundStyle(.secondary)
            }
            Text(over.score).fontWeight(.medium).foregroundStyle(.secondary)
        }
        .fixedSize()
    }

    private var spoken: String {
        ["Over \(over.number)", over.bowler, over.runs == 1 ? "1 run" : "\(over.runs) runs", "total \(over.score)",
         over.balls.map(BallStrip.spoken).joined(separator: ", ")].compactMap { $0 }.joined(separator: ", ")
            + over.outs.map { ". Out: \($0)" }.joined()
            + (showsBatters && !over.batters.isEmpty ? ". \(over.batters.joined(separator: ", "))" : "")
    }
}

/// "Out: Jake Weatherald 4 (17), c Rae b Jamieson"
private struct OutLine: View {
    let text: String
    let fontSize: CGFloat

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 5) {
            Text("Out").fontWeight(.bold).foregroundStyle(.red)
            Text(text).lineLimit(2).fixedSize(horizontal: false, vertical: true)
        }
        .font(.system(size: fontSize, design: .rounded))
    }
}

/// The latest overs, newest first, under the innings they belong to.
struct OverList: View {
    let match: Match
    let limit: Int
    let fontSize: CGFloat
    var spacing: CGFloat = 10
    var showsBatters = true

    var body: some View {
        let overs = Array((match.cricket?.overs ?? []).suffix(limit).reversed())
        let several = Set(overs.map(\.innings)).count > 1
        VStack(alignment: .leading, spacing: spacing) {
            ForEach(Array(overs.enumerated()), id: \.element.id) { index, over in
                if index > 0 { Divider().opacity(0.6) }
                if several, index == 0 || overs[index - 1].innings != over.innings {
                    Text(match.inningsName(over.innings, side: over.side))
                        .font(.system(size: fontSize, weight: .semibold)).foregroundStyle(.secondary)
                        .accessibilityAddTraits(.isHeader)
                }
                OverRow(over: over, fontSize: fontSize, showsBatters: showsBatters, left: match.cricket?.ballsLeft(in: over) ?? 0)
            }
        }
    }
}

// MARK: - Tables

/// Figures in columns, with the name taking what's left.
private struct FigureRow: View {
    struct Figure {
        let label: String, text: String, width: CGFloat, strong: Bool

        /// Without a value it's the column's heading.
        init(_ label: String, _ value: String?, width: CGFloat, strong: Bool = false) {
            self.label = label
            text = value ?? label
            self.width = width
            self.strong = strong
        }
    }
    let name: String
    var detail: String?
    var marked = false
    let figures: [Figure]
    let fontSize: CGFloat
    var isHeading = false
    @Environment(\.dynamicTypeSize) private var textSize

    var body: some View {
        if textSize.isAccessibilitySize { stacked } else { columns }
    }

    /// At the largest text the columns alone are wider than an iPhone, so each
    /// figure carries its own label and they wrap under the name.
    private var stacked: some View {
        VStack(alignment: .leading, spacing: 2) {
            HStack(spacing: 6) {
                Text(name).fontWeight(isHeading ? .regular : .semibold)
                if marked { Image(systemName: "figure.cricket").accessibilityLabel("On strike") }
            }
            if let detail { Text(detail).foregroundStyle(.secondary) }
            if !isHeading {
                // Each stays whole: only the gaps between them break.
                Text(figures.map { "\($0.label)\u{A0}\($0.text)" }.joined(separator: "  "))
            }
        }
        .font(.system(size: isHeading ? fontSize - 1 : fontSize, design: .rounded))
        .monospacedDigit()
        .foregroundStyle(isHeading ? .secondary : .primary)
        .fixedSize(horizontal: false, vertical: true)
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .combine)
    }

    private var columns: some View {
        HStack(alignment: .firstTextBaseline, spacing: 0) {
            VStack(alignment: .leading, spacing: 1) {
                HStack(spacing: 4) {
                    Text(name).fontWeight(isHeading ? .regular : .medium).lineLimit(2).fixedSize(horizontal: false, vertical: true)
                    if marked {
                        Image(systemName: "figure.cricket").font(.system(size: fontSize - 1, weight: .semibold))
                            .accessibilityLabel("On strike")
                    }
                }
                if let detail {
                    Text(detail).font(.system(size: fontSize - 1.5)).foregroundStyle(.secondary)
                        .lineLimit(2).fixedSize(horizontal: false, vertical: true)
                }
            }
            Spacer(minLength: 6)
            ForEach(Array(figures.enumerated()), id: \.offset) { _, figure in
                Text(figure.text).fontWeight(figure.strong && !isHeading ? .bold : .regular)
                    .lineLimit(1).minimumScaleFactor(0.7)
                    .frame(width: figure.width * fontSize, alignment: .trailing)
            }
        }
        .font(.system(size: isHeading ? fontSize - 1 : fontSize, design: .rounded))
        .monospacedDigit()
        .foregroundStyle(isHeading ? .secondary : .primary)
        // Short of height, the figures would shrink instead.
        .fixedSize(horizontal: false, vertical: true)
        .accessibilityElement(children: .combine)
    }

    static func batting(_ b: CricketCard.Batter?) -> [Figure] {
        [Figure("R", b.map { "\($0.runs)" }, width: 2.4, strong: true), Figure("B", b.map { "\($0.balls)" }, width: 2.4),
         Figure("4s", b.map { "\($0.fours)" }, width: 1.9), Figure("6s", b.map { "\($0.sixes)" }, width: 1.9),
         Figure("SR", b?.strikeRate, width: 3.3)]
    }

    static func bowling(_ b: CricketCard.Bowler?) -> [Figure] {
        [Figure("O", b?.overs, width: 2.7), Figure("M", b.map { "\($0.maidens)" }, width: 1.7),
         Figure("R", b.map { "\($0.runs)" }, width: 2.3), Figure("W", b.map { "\($0.wickets)" }, width: 1.9, strong: true),
         Figure("Econ", b?.economy, width: 3.3)]
    }
}

/// Who is batting, who is bowling, and how it's going.
struct CricketMiddle: View {
    let now: CricketCard.Now
    let fontSize: CGFloat
    var spacing: CGFloat = 5
    @Environment(\.dynamicTypeSize) private var textSize

    var body: some View {
        VStack(alignment: .leading, spacing: spacing) {
            if !now.batters.isEmpty {
                FigureRow(name: "Batting", figures: FigureRow.batting(nil), fontSize: fontSize, isHeading: true)
                ForEach(Array(now.batters.enumerated()), id: \.offset) { _, batter in
                    FigureRow(name: batter.name, marked: batter.strike == true, figures: FigureRow.batting(batter), fontSize: fontSize)
                }
            }
            if let bowler = now.bowler {
                FigureRow(name: "Bowling", figures: FigureRow.bowling(nil), fontSize: fontSize, isHeading: true)
                    .padding(.top, spacing / 2)
                FigureRow(name: bowler.name, figures: FigureRow.bowling(bowler), fontSize: fontSize)
            }
            let facts = [now.stand.map { "Partnership \($0)" }, now.rate.map { "Run rate \($0)" }, now.needed.map { "Required \($0)" }]
                .compactMap { $0 }
            if !facts.isEmpty {
                Text(facts.joined(separator: " · "))
                    .font(.system(size: fontSize - 1, design: .rounded)).monospacedDigit().foregroundStyle(.secondary)
                    .lineLimit(textSize.isAccessibilitySize ? nil : 2).fixedSize(horizontal: false, vertical: true)
                    .padding(.top, spacing / 2)
            }
            if let out = now.lastOut {
                Text("Last out \(out)")
                    .font(.system(size: fontSize - 1, design: .rounded)).monospacedDigit().foregroundStyle(.secondary)
                    .lineLimit(textSize.isAccessibilitySize ? nil : 2).fixedSize(horizontal: false, vertical: true)
            }
        }
    }
}

/// One innings at a time: batting, extras, bowling, and when each wicket fell.
struct Scorecard: View {
    let match: Match
    let fontSize: CGFloat
    var spacing: CGFloat = 6
    /// nil until chosen: the innings that's on, or the last one.
    @State private var chosen: Int?
    @Environment(\.dynamicTypeSize) private var textSize

    /// A line, or at the largest text one thing under another.
    private func lineLayout(spacing: CGFloat) -> AnyLayout {
        textSize.isAccessibilitySize ? AnyLayout(VStackLayout(alignment: .leading, spacing: 2)) : AnyLayout(HStackLayout(spacing: spacing))
    }

    var body: some View {
        let all = match.cricket?.innings ?? []
        if let innings = all.first(where: { $0.number == chosen }) ?? all.last {
            VStack(alignment: .leading, spacing: spacing) {
                if all.count > 1 {
                    Menu {
                        ForEach(all) { option in
                            Button("\(match.inningsName(option.number, side: option.side))  \(option.score)") { chosen = option.number }
                        }
                    } label: { heading(innings, opens: true) }
                        .menuStyle(.button)
                        .buttonStyle(.plain)
                        .accessibilityHint("Chooses an innings")
                } else {
                    heading(innings, opens: false)
                }
                if !innings.batting.isEmpty {
                    FigureRow(name: "Batting", figures: FigureRow.batting(nil), fontSize: fontSize, isHeading: true)
                    ForEach(Array(innings.batting.enumerated()), id: \.offset) { _, batter in
                        FigureRow(name: batter.name, detail: batter.out ?? "not out", figures: FigureRow.batting(batter), fontSize: fontSize)
                    }
                }
                if let extras = innings.extras { line("Extras", "\(extras)") }
                if !innings.bowling.isEmpty {
                    Divider().opacity(0.6)
                    FigureRow(name: "Bowling", figures: FigureRow.bowling(nil), fontSize: fontSize, isHeading: true)
                    ForEach(Array(innings.bowling.enumerated()), id: \.offset) { _, bowler in
                        FigureRow(name: bowler.name, figures: FigureRow.bowling(bowler), fontSize: fontSize)
                    }
                }
                if !innings.falls.isEmpty {
                    Divider().opacity(0.6)
                    HStack {
                        Text("Fall of wickets")
                        Spacer(minLength: 6)
                        Text("Over")
                    }
                    .font(.system(size: fontSize - 1, design: .rounded)).foregroundStyle(.secondary)
                    ForEach(Array(innings.falls.enumerated()), id: \.offset) { _, fall in
                        let layout = lineLayout(spacing: 6)
                        layout {
                            Text(fall.score).fontWeight(.semibold).frame(width: fontSize * 4, alignment: .leading)
                            Text(fall.name).lineLimit(1).minimumScaleFactor(textSize.isAccessibilitySize ? 0.6 : 1)
                            if !textSize.isAccessibilitySize { Spacer(minLength: 6) }
                            Text(fall.over).foregroundStyle(.secondary)
                        }
                        .font(.system(size: fontSize, design: .rounded)).monospacedDigit()
                        .accessibilityElement(children: .combine)
                    }
                }
            }
        }
    }

    private func heading(_ innings: CricketCard.Innings, opens: Bool) -> some View {
        let layout = lineLayout(spacing: 5)
        return layout {
            HStack(spacing: 5) {
                Text(match.inningsName(innings.number, side: innings.side)).lineLimit(1).minimumScaleFactor(textSize.isAccessibilitySize ? 0.6 : 1)
                if opens { Image(systemName: "chevron.up.chevron.down").font(.system(size: fontSize - 3)).foregroundStyle(.secondary) }
            }
            if !textSize.isAccessibilitySize { Spacer(minLength: 6) }
            HStack(spacing: 5) {
                Text(innings.score)
                if let overs = innings.overs { Text("(\(overs))").fontWeight(.regular).foregroundStyle(.secondary) }
            }
            .lineLimit(1)
            .minimumScaleFactor(0.5)
            // The innings' name gives way first.
            .layoutPriority(1)
        }
        .font(.system(size: fontSize + 1, weight: .semibold, design: .rounded))
        .monospacedDigit()
        .contentShape(Rectangle())
    }

    private func line(_ name: String, _ value: String) -> some View {
        HStack {
            Text(name)
            Spacer(minLength: 6)
            Text(value).fontWeight(.semibold)
        }
        .font(.system(size: fontSize, design: .rounded))
        .monospacedDigit()
        .accessibilityElement(children: .combine)
    }
}

// MARK: - Overs or scorecard

/// The whole story of a cricket match, one half at a time. Without balls
/// there's only the scorecard, and nothing to choose.
struct CricketStory: View {
    enum Part: String, CaseIterable { case overs = "Overs", scorecard = "Scorecard" }

    let match: Match
    let fontSize: CGFloat
    var spacing: CGFloat = 10
    /// nil until chosen: the overs while it's on, the scorecard after.
    @State private var chosen: Part?

    var body: some View {
        if let cricket = match.cricket {
            let both = !cricket.overs.isEmpty && !cricket.innings.isEmpty
            let part = both ? chosen ?? (match.isActive ? .overs : .scorecard) : cricket.overs.isEmpty ? .scorecard : .overs
            VStack(alignment: .leading, spacing: spacing) {
                if both {
                    Picker("Show", selection: Binding { part } set: { chosen = $0 }) {
                        ForEach(Part.allCases, id: \.self) { Text($0.rawValue).tag($0) }
                    }
                    .pickerStyle(.segmented)
                    .labelsHidden()
                }
                switch part {
                case .overs: OverList(match: match, limit: 60, fontSize: fontSize, spacing: spacing)
                case .scorecard: Scorecard(match: match, fontSize: fontSize, spacing: spacing * 0.7)
                }
            }
        }
    }
}
