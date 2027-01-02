import SwiftUI

// What the pages behind the scores are made of, shared by the iPhone app and
// the Mac's popover: they differ in size, not in what they show.

// MARK: - Getting there

/// Opens a page on top of whatever is showing.
struct OpenPage {
    let action: (PageLink) -> Void
    func callAsFunction(_ link: PageLink) { action(link) }
}

private struct OpenPageKey: EnvironmentKey { static let defaultValue: OpenPage? = nil }

extension EnvironmentValues {
    /// nil where there is nowhere to go: while choosing teams for the first time.
    var openPage: OpenPage? {
        get { self[OpenPageKey.self] }
        set { self[OpenPageKey.self] = newValue }
    }
}

// MARK: - Layout

enum PageSize {
    static let text: CGFloat = touchSized ? 15 : 12
    static let radius: CGFloat = touchSized ? 24 : 16
    static let gap: CGFloat = touchSized ? 18 : 12
    static let inset: CGFloat = touchSized ? 16 : 12
    static let padding: CGFloat = touchSized ? 16 : 12
}

/// A page's content, a card at a time. Lists can be long, so it's lazy.
struct PageScroll<Content: View>: View {
    var spacing: CGFloat = 0
    @ViewBuilder let content: Content

    var body: some View {
        ScrollView {
            LazyVStack(alignment: .leading, spacing: spacing) { content }
                .padding(.horizontal, PageSize.inset)
                .padding(.top, touchSized ? 8 : 6)
                .padding(.bottom, 24)
                .frame(maxWidth: 680).frame(maxWidth: .infinity)
        }
    }
}

extension View {
    func pageCard() -> some View {
        frame(maxWidth: .infinity, alignment: .leading)
            .padding(PageSize.padding)
            .cardSurface(radius: PageSize.radius)
    }
}

/// Switches between the parts of a page. One part needs no switch.
struct SectionPicker<Option: Hashable>: View {
    let options: [Option]
    @Binding var selection: Option
    let label: (Option) -> String

    var body: some View {
        if options.count > 1 {
            #if os(iOS)
            Picker("Show", selection: $selection) {
                ForEach(options, id: \.self) { Text(label($0)).tag($0) }
            }
            .pickerStyle(.segmented)
            #else
            PillPicker(options: options, selection: $selection, label: label, stretches: true)
            #endif
        }
    }
}

/// Loading, nothing there, or couldn't be read.
struct PageMessage: View {
    enum Kind { case loading, empty(String), failed(() -> Void) }
    let kind: Kind

    var body: some View {
        VStack(spacing: 10) {
            switch kind {
            case .loading:
                ProgressView().controlSize(touchSized ? .regular : .small)
            case .empty(let text):
                Text(text)
            case .failed(let retry):
                Text("Couldn't load this")
                Button("Try again", action: retry).buttonStyle(.cardButton)
            }
        }
        .scaledFont(PageSize.text)
        .foregroundStyle(.secondary)
        .multilineTextAlignment(.center)
        .frame(maxWidth: .infinity)
        .padding(.vertical, touchSized ? 48 : 36)
    }
}

// MARK: - Tables

private extension TablePage.Note.Kind {
    var color: Color {
        switch self {
        case .best: .green
        case .good: .blue
        case .mid: .orange
        case .bad: .red
        }
    }
}

/// One table as a card, its rows drawn as they come into view. Goes in a
/// `PageScroll`.
struct StandingsTable: View {
    let table: TablePage.Standing
    let notes: [TablePage.Note]
    /// Tells its rows from any other table's on the page.
    let scope: String
    let sport: Sport?
    /// The rows to pick out: this page's team, a match's sides, whoever is followed.
    let marked: Set<Int>
    /// How wide the card is.
    let width: CGFloat
    @EnvironmentObject private var session: AppSession
    @Environment(\.openPage) private var openPage
    @ScaledMetric(relativeTo: .body) private var text = PageSize.text

    private enum Line: Identifiable {
        case heading
        case row(Int, TablePage.Row)
        var id: Int { if case .row(let index, _) = self { index } else { -1 } }
    }

    private var badge: CGFloat { touchSized ? 24 : 18 }
    private var digit: CGFloat { text * 0.62 }

    var body: some View {
        let rankWidth = digit * CGFloat(max(2, table.rows.reduce(0) { max($0, "\($1.rank)".count) }))
        // What's left for figures once a name has room for about ten letters.
        let left = width - PageSize.padding * 2 - rankWidth - badge - 22 - text * 5.6
        let columns = table.columns(fitting: Double(left / digit))
        if let name = table.name { CardHeader(name) }
        CardRows([Line.heading] + table.rows.enumerated().map { Line.row($0, $1) }, scope: "table \(scope)") { line in
            switch line {
            case .heading: heading(columns, rankWidth: rankWidth)
            case .row(_, let row): self.row(row, columns, rankWidth: rankWidth)
            }
        }
        legend
    }

    private func heading(_ columns: [Int], rankWidth: CGFloat) -> some View {
        HStack(spacing: 0) {
            Spacer(minLength: 0)
            ForEach(columns, id: \.self) { column in
                Text(table.columns[column].label)
                    .frame(width: columnWidth(column), alignment: .trailing)
                    .accessibilityLabel(table.columns[column].name)
            }
        }
        .lineLimit(1)
        .font(.system(size: text - 2, weight: .medium, design: .rounded))
        .foregroundStyle(.secondary)
        .padding(.horizontal, PageSize.padding)
        .padding(.top, touchSized ? 10 : 7)
        .padding(.bottom, touchSized ? 6 : 4)
    }

    private func columnWidth(_ column: Int) -> CGFloat { digit * (CGFloat(table.width(of: column)) + 1.6) }

    @ViewBuilder private func row(_ row: TablePage.Row, _ columns: [Int], rankWidth: CGFloat) -> some View {
        let isMarked = row.team.map(marked.contains) ?? false
        let line = HStack(spacing: 0) {
            Text("\(row.rank)").foregroundStyle(.secondary).lineLimit(1).minimumScaleFactor(0.7)
                .frame(width: rankWidth, alignment: .trailing)
            CachedTeamLogo(url: row.logo, size: badge, fallbackSymbol: SideLogo.fallback(sport), neutralBacking: row.logo != nil)
                .padding(.leading, 10).padding(.trailing, 8)
            HStack(spacing: 5) {
                Text(row.name).fontWeight(isMarked ? .bold : .medium).lineLimit(2).minimumScaleFactor(0.8)
                if let was = row.was, was != row.rank { moved(from: was, to: row.rank) }
            }
            Spacer(minLength: 4)
            ForEach(columns, id: \.self) { column in
                Text(row.values[column])
                    .fontWeight(column == table.strong ? .bold : .regular)
                    .foregroundStyle(column == table.strong ? .primary : .secondary)
                    .lineLimit(1).minimumScaleFactor(0.7)
                    .frame(width: columnWidth(column), alignment: .trailing)
                    .accessibilityLabel("\(table.columns[column].name) \(row.values[column])")
            }
        }
        .font(.system(size: text, design: .rounded))
        .monospacedDigit()
        .padding(.horizontal, PageSize.padding)
        .padding(.vertical, touchSized ? 8 : 5)
        .frame(minHeight: touchSized ? 46 : 32)
        .background(Color.appAccent.opacity(isMarked ? 0.14 : 0))
        .overlay(alignment: .leading) {
            if let note = note(of: row) {
                Capsule().fill(note.kind.color).frame(width: 3).padding(.vertical, touchSized ? 10 : 7).padding(.leading, 5)
                    .accessibilityLabel(note.text)
            }
        }
        .contentShape(Rectangle())
        .accessibilityElement(children: .combine)

        if let openPage, let team = row.team, session.hasPage(team: team) {
            Button { openPage(.team(team)) } label: { line }.buttonStyle(RowButtonStyle())
        } else {
            line
        }
    }

    private func note(of row: TablePage.Row) -> TablePage.Note? {
        row.note.flatMap { notes.indices.contains($0) && !notes[$0].text.isEmpty ? notes[$0] : nil }
    }

    private func moved(from was: Int, to rank: Int) -> some View {
        HStack(spacing: 1) {
            Image(systemName: rank < was ? "arrow.up" : "arrow.down").font(.system(size: text - 6, weight: .bold))
            Text("\(abs(was - rank))").font(.system(size: text - 3, design: .rounded))
        }
        .foregroundStyle(rank < was ? .green : .red)
        .fixedSize()
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(rank < was ? "up \(was - rank)" : "down \(rank - was)")
    }

    /// What the colored edges mean, for the ones in this table.
    @ViewBuilder private var legend: some View {
        let used = Set(table.rows.compactMap(\.note))
        let shown = notes.enumerated().filter { used.contains($0.offset) && !$0.element.text.isEmpty }
        VStack(alignment: .leading, spacing: 5) {
            ForEach(shown, id: \.offset) { _, note in
                HStack(spacing: 7) {
                    Capsule().fill(note.kind.color).frame(width: 3, height: text)
                    Text(note.text).fixedSize(horizontal: false, vertical: true)
                }
            }
        }
        .font(.system(size: text - 2))
        .foregroundStyle(.secondary)
        .padding(.horizontal, 14)
        .padding(.top, shown.isEmpty ? 0 : 10)
        .padding(.bottom, touchSized ? 22 : 16)
    }
}

/// A row that opens something: it answers to the pointer, or to a finger.
struct RowButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View { Row(configuration: configuration) }

    private struct Row: View {
        let configuration: Configuration
        @State private var hovering = false

        var body: some View {
            configuration.label
                .background(Color.primary.opacity(configuration.isPressed ? 0.09 : hovering ? 0.05 : 0))
                .onHover { hovering = $0 }
        }
    }
}

/// Top scorers, or whoever leads whatever is counted.
struct LeadersList: View {
    let leaders: TablePage.Leaders
    var scope = ""

    var body: some View {
        CardHeader(leaders.name)
        CardRows(Array(leaders.rows.enumerated()), id: \.offset, scope: "\(scope) \(leaders.name)") { _, row in
            HStack(spacing: 10) {
                Text("\(row.rank)").foregroundStyle(.secondary).monospacedDigit().frame(minWidth: touchSized ? 22 : 18, alignment: .trailing)
                CachedTeamLogo(url: row.logo, size: touchSized ? 26 : 20, neutralBacking: row.logo != nil)
                VStack(alignment: .leading, spacing: 1) {
                    Text(row.name).fontWeight(.medium)
                    if let team = row.team { Text(team).scaledFont(PageSize.text - 2).foregroundStyle(.secondary) }
                }
                .lineLimit(1)
                Spacer(minLength: 8)
                Text(row.value).fontWeight(.bold).monospacedDigit()
            }
            .scaledFont(PageSize.text)
            .padding(.horizontal, PageSize.padding)
            .padding(.vertical, touchSized ? 8 : 5)
            .accessibilityElement(children: .combine)
        }
        Color.clear.frame(height: touchSized ? 22 : 16)
    }
}

// MARK: - A match's sides

/// "Man City" over "4-2-3-1", or whichever side is being shown.
private struct SideHeading: View {
    let side: Match.Side
    let sport: String
    var detail: String?
    @ScaledMetric(relativeTo: .body) private var text = PageSize.text

    var body: some View {
        HStack(spacing: 7) {
            SideLogo(side: side, sport: sport, size: text + 5)
            Text(side.name).font(.system(size: text, weight: .semibold)).lineLimit(1)
            if let detail { Text(detail).font(.system(size: text - 1, design: .rounded)).monospacedDigit().foregroundStyle(.secondary) }
        }
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isHeader)
    }
}

// MARK: - Line-ups

/// Both teams on one pitch where everyone's place is known, and lists where
/// it isn't. The bench is always a list.
struct LineupsView: View {
    let match: Match
    let lineups: [MatchPage.Lineup]
    @Environment(\.dynamicTypeSize) private var textSize
    @ScaledMetric(relativeTo: .body) private var text = PageSize.text

    var body: some View {
        let onPitch = lineups.allSatisfy { $0.rows != nil } && !textSize.isAccessibilitySize
        if onPitch {
            VStack(spacing: 0) {
                ForEach(lineups, id: \.side) { lineup in
                    PitchHalf(lineup: lineup, side: match.sides[lineup.side], sport: match.sport, isTop: lineup.side == 0)
                    if lineup.side == 0, lineups.count > 1 { Divider() }
                }
            }
            .cardSurface(radius: PageSize.radius)
        } else {
            columns(heading: true) { $0.starters }
        }
        if lineups.contains(where: { !$0.bench.isEmpty }) {
            CardHeader("Bench").padding(.top, PageSize.gap)
            columns(heading: !onPitch) { $0.bench }
        }
    }

    private func columns(heading: Bool, _ players: @escaping (MatchPage.Lineup) -> [MatchPage.Player]) -> some View {
        let layout = textSize.isAccessibilitySize ? AnyLayout(VStackLayout(alignment: .leading, spacing: 18)) : AnyLayout(HStackLayout(alignment: .top, spacing: 12))
        return layout {
            ForEach(lineups, id: \.side) { lineup in
                VStack(alignment: .leading, spacing: touchSized ? 9 : 6) {
                    if heading { SideHeading(side: match.sides[lineup.side], sport: match.sport, detail: lineup.formation).padding(.bottom, 2) }
                    ForEach(Array(players(lineup).enumerated()), id: \.offset) { _, player in PlayerLine(player: player) }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
        .pageCard()
    }
}

private struct PlayerLine: View {
    let player: MatchPage.Player
    @ScaledMetric(relativeTo: .body) private var text = PageSize.text

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 6) {
            if let number = player.number {
                Text(number).foregroundStyle(.secondary).monospacedDigit().lineLimit(1).frame(width: text * 1.5, alignment: .trailing)
            }
            VStack(alignment: .leading, spacing: 1) {
                HStack(spacing: 4) {
                    Text(player.short).fontWeight(.medium).lineLimit(1).minimumScaleFactor(0.8)
                    if player.captain { CaptainMark(size: text) }
                    PlayerMarks(player: player, size: text)
                }
                if let detail { Text(detail).font(.system(size: text - 3)).foregroundStyle(.secondary).lineLimit(1) }
            }
        }
        .font(.system(size: text - 1))
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(player.spoken)
    }

    private var detail: String? {
        if let on = player.on { return "On \(on)" }
        if let off = player.off { return "Off \(off)" }
        return player.position
    }
}

private struct CaptainMark: View {
    let size: CGFloat
    var body: some View { Text("C").font(.system(size: size - 4, weight: .heavy)).foregroundStyle(.secondary) }
}

/// Goals and cards, next to a name.
private struct PlayerMarks: View {
    let player: MatchPage.Player
    let size: CGFloat

    var body: some View {
        HStack(spacing: 3) {
            if player.goals > 0 {
                HStack(spacing: 1) {
                    Image(systemName: "soccerball").font(.system(size: size - 4))
                    if player.goals > 1 { Text("\(player.goals)").font(.system(size: size - 3, weight: .bold, design: .rounded)) }
                }
            }
            if player.yellow || player.red {
                RoundedRectangle(cornerRadius: 1.5).fill(player.red ? .red : .yellow).frame(width: size * 0.45, height: size * 0.62)
            }
        }
    }
}

private extension MatchPage.Player {
    /// "Torrielli" for "E. Torrielli": all that fits under a shirt.
    var surname: String {
        let parts = short.split(separator: " ", maxSplits: 1)
        return parts.count == 2 && parts[0].hasSuffix(".") ? String(parts[1]) : short
    }

    var spoken: String {
        [number, name, captain ? "captain" : nil, position, goals > 0 ? (goals == 1 ? "1 goal" : "\(goals) goals") : nil,
         red ? "red card" : yellow ? "yellow card" : nil, on.map { "on \($0)" }, off.map { "off \($0)" }].compactMap { $0 }.joined(separator: ", ")
    }
}

/// One team's half, seen from above. The first side plays down the screen, so
/// its left is on the right.
private struct PitchHalf: View {
    let lineup: MatchPage.Lineup
    let side: Match.Side
    let sport: String
    let isTop: Bool
    @ScaledMetric(relativeTo: .body) private var text = PageSize.text

    var body: some View {
        let rows = (lineup.rows ?? []).map { isTop ? Array($0.reversed()) : $0 }
        VStack(spacing: touchSized ? 14 : 10) {
            if isTop { heading }
            ForEach(Array((isTop ? rows : rows.reversed()).enumerated()), id: \.offset) { _, row in
                HStack(alignment: .top, spacing: 2) {
                    ForEach(row, id: \.self) { index in shirt(lineup.starters[index]).frame(maxWidth: .infinity) }
                }
                // Two at the back stand in the middle, not on the wings.
                .padding(.horizontal, row.count == 2 ? text * 4 : row.count == 3 ? text * 1.4 : 0)
            }
            if !isTop { heading }
        }
        .padding(.vertical, PageSize.padding)
        .padding(.horizontal, 6)
    }

    private var heading: some View {
        SideHeading(side: side, sport: sport, detail: lineup.formation)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, PageSize.padding - 6)
    }

    private func shirt(_ player: MatchPage.Player) -> some View {
        VStack(spacing: 3) {
            Text(player.number ?? "").font(.system(size: text, weight: .bold, design: .rounded)).monospacedDigit()
                .frame(width: text * 2.2, height: text * 2.2)
                .background(Circle().fill(Color.primary.opacity(0.1)))
                .overlay(alignment: .topTrailing) { PlayerMarks(player: player, size: text).offset(x: text * 0.7, y: -1) }
                .overlay(alignment: .bottomTrailing) {
                    if player.off != nil {
                        Image(systemName: "arrow.down.circle.fill").font(.system(size: text - 2)).foregroundStyle(.white, .red).offset(x: 4, y: 1)
                    }
                }
            HStack(spacing: 2) {
                Text(player.surname).font(.system(size: text - 3, weight: .medium)).lineLimit(1).minimumScaleFactor(0.7)
                if player.captain { CaptainMark(size: text) }
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(player.spoken)
    }
}

// MARK: - Stats

/// Each figure with both sides' share of it.
struct StatBars: View {
    let match: Match
    let stats: [MatchPage.Stat]
    @ScaledMetric(relativeTo: .body) private var text = PageSize.text

    var body: some View {
        VStack(spacing: touchSized ? 16 : 11) {
            HStack {
                SideHeading(side: match.sides[0], sport: match.sport)
                Spacer(minLength: 8)
                SideHeading(side: match.sides[1], sport: match.sport)
            }
            ForEach(Array(stats.enumerated()), id: \.offset) { _, stat in line(stat) }
        }
        .pageCard()
    }

    private func line(_ stat: MatchPage.Stat) -> some View {
        let share = stat.share
        return VStack(spacing: 5) {
            HStack {
                Text(stat.values[0]).fontWeight(share.map { $0 >= 0.5 } ?? true ? .bold : .regular)
                Spacer(minLength: 6)
                Text(stat.name).font(.system(size: text - 1)).foregroundStyle(.secondary)
                Spacer(minLength: 6)
                Text(stat.values[1]).fontWeight(share.map { $0 <= 0.5 } ?? true ? .bold : .regular)
            }
            .font(.system(size: text, design: .rounded))
            .monospacedDigit()
            .lineLimit(1)
            if let share {
                GeometryReader { space in
                    HStack(spacing: 3) {
                        Capsule().fill(bar(leads: share >= 0.5)).frame(width: max(3, (space.size.width - 3) * share))
                        Capsule().fill(bar(leads: share <= 0.5))
                    }
                }
                .frame(height: touchSized ? 5 : 4)
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(stat.name): \(match.sides[0].name) \(stat.values[0]), \(match.sides[1].name) \(stat.values[1])")
    }

    private func bar(leads: Bool) -> Color { leads ? Color.appAccent : .primary.opacity(0.18) }
}

/// Everyone who played, one team at a time.
struct PlayerStats: View {
    let match: Match
    let tables: [MatchPage.PlayerTable]
    @State private var side = 0
    @ScaledMetric(relativeTo: .body) private var text = PageSize.text

    var body: some View {
        let sides = Array(Set(tables.map(\.side))).sorted()
        let shown = sides.contains(side) ? side : sides.first ?? 0
        SectionPicker(options: sides, selection: Binding { shown } set: { side = $0 }) { match.sides[$0].name }
            .padding(.bottom, PageSize.gap)
        ForEach(Array(tables.filter { $0.side == shown }.enumerated()), id: \.offset) { _, table in
            if let name = table.name { CardHeader(name) }
            card(table).padding(.bottom, PageSize.gap)
        }
    }

    private func card(_ table: MatchPage.PlayerTable) -> some View {
        let widths = table.columns.indices.map { column in
            text * 0.6 * (CGFloat(table.rows.reduce(table.columns[column].label.count) { max($0, $1.values[column].count) }) + 1.3)
        }
        return VStack(alignment: .leading, spacing: touchSized ? 10 : 7) {
            line("", table.columns.map(\.label), widths).font(.system(size: text - 2, weight: .medium, design: .rounded)).foregroundStyle(.secondary)
                .accessibilityHidden(true)
            ForEach(Array(table.rows.enumerated()), id: \.offset) { index, row in
                if row.bench, index > 0, !table.rows[index - 1].bench { Divider() }
                line(row.name, row.values, widths).font(.system(size: text - 1, design: .rounded))
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel("\(row.name): " + zip(table.columns, row.values).map { "\($0.name) \($1)" }.joined(separator: ", "))
            }
        }
        .monospacedDigit()
        .pageCard()
    }

    private func line(_ name: String, _ values: [String], _ widths: [CGFloat]) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 0) {
            Text(name).fontWeight(.medium).lineLimit(1).minimumScaleFactor(0.75)
            Spacer(minLength: 4)
            ForEach(values.indices, id: \.self) { index in
                Text(values[index]).lineLimit(1).minimumScaleFactor(0.7).frame(width: widths[index], alignment: .trailing)
            }
        }
    }
}

// MARK: - Before the match

private extension TeamPage.Fixture.Result {
    var color: Color {
        switch self {
        case .win: .green
        case .draw: .gray
        case .loss: .red
        }
    }

    var word: String {
        switch self {
        case .win: "won"
        case .draw: "drew"
        case .loss: "lost"
        }
    }
}

/// "W" on its color, the way results are read at a glance.
struct ResultMark: View {
    let result: TeamPage.Fixture.Result
    @ScaledMetric(relativeTo: .body) private var text = PageSize.text

    var body: some View {
        Text(result.rawValue).font(.system(size: text - 3, weight: .heavy, design: .rounded))
            .frame(width: text * 1.5, height: text * 1.5)
            .background(RoundedRectangle(cornerRadius: text * 0.4, style: .continuous).fill(result.color.opacity(0.24)))
            .accessibilityLabel(result.word)
    }
}

private extension String {
    var formLines: String { count > 7 ? scoreOnTwoLines.replacingOccurrences(of: " & ", with: " &\n") : self }
}

/// Each side's last five, latest first.
struct FormView: View {
    let match: Match
    let form: [MatchPage.Form]
    @ScaledMetric(relativeTo: .body) private var text = PageSize.text

    var body: some View {
        VStack(alignment: .leading, spacing: touchSized ? 18 : 13) {
            ForEach(form, id: \.side) { form in
                VStack(alignment: .leading, spacing: 9) {
                    SideHeading(side: match.sides[form.side], sport: match.sport)
                    HStack(alignment: .top, spacing: 4) {
                        ForEach(Array(form.matches.prefix(5).enumerated()), id: \.offset) { _, played in
                            VStack(spacing: 3) {
                                ResultMark(result: played.result)
                                // Five to a row: a long score goes an innings to a line.
                                Text(played.score.joined(separator: "–").formLines)
                                    .font(.system(size: text - 2, weight: .semibold, design: .rounded)).monospacedDigit()
                                    .multilineTextAlignment(.center).lineLimit(4).minimumScaleFactor(0.3)
                                Text(played.opponent.short).font(.system(size: text - 3)).foregroundStyle(.secondary)
                            }
                            .lineLimit(1).minimumScaleFactor(0.7)
                            .frame(maxWidth: .infinity)
                            .accessibilityElement(children: .ignore)
                            .accessibilityLabel("\(played.result.word) \(played.score.joined(separator: " to ")) against \(played.opponent.name)")
                        }
                    }
                }
            }
        }
        .pageCard()
    }
}

/// The last times these two played.
struct MeetingsView: View {
    let match: Match
    let meetings: [MatchPage.Meeting]

    var body: some View {
        CardRows(Array(meetings.enumerated()), id: \.offset, scope: "meetings") { _, meeting in
            HStack(spacing: 8) {
                VStack(alignment: .leading, spacing: 1) {
                    Text(meeting.startsAt.formatted(date: .abbreviated, time: .omitted))
                    if let league = meeting.league { Text(league).scaledFont(PageSize.text - 3).foregroundStyle(.secondary) }
                }
                .lineLimit(1)
                Spacer(minLength: 6)
                if meeting.score.contains(where: { $0.contains("&") }) {
                    // Too long for one line: a side to each.
                    VStack(alignment: .leading, spacing: 4) {
                        ForEach(0 ..< 2, id: \.self) { index in
                            HStack(spacing: 8) {
                                SideLogo(side: match.sides[index], sport: match.sport, size: PageSize.text + 5)
                                Text(meeting.score[index]).fontWeight(.bold).monospacedDigit().fixedSize()
                            }
                        }
                    }
                } else {
                    SideLogo(side: match.sides[0], sport: match.sport, size: PageSize.text + 5)
                    Text("\(meeting.score[0]) – \(meeting.score[1])").fontWeight(.bold).monospacedDigit().fixedSize()
                    SideLogo(side: match.sides[1], sport: match.sport, size: PageSize.text + 5)
                }
            }
            .scaledFont(PageSize.text - 1)
            .padding(.horizontal, PageSize.padding)
            .padding(.vertical, touchSized ? 9 : 6)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("\(meeting.startsAt.formatted(date: .long, time: .omitted)): \(match.sides[0].name) \(meeting.score[0]), \(match.sides[1].name) \(meeting.score[1])")
        }
    }
}

// MARK: - Timeline

/// Everything that happened, one row each, newest first.
struct MatchEvents: View {
    let events: [TimelineRow]
    let sport: String

    var body: some View {
        CardRows(events) { EventRow(event: $0, sport: sport) }
    }
}

/// A score too long for the end of a row, under the row's text instead: on one
/// line, or a side to a line.
struct LongScore: View {
    let score: String

    var body: some View {
        ViewThatFits(in: .horizontal) {
            Text(score).fixedSize()
            Text(score.scoreOnTwoLines).fixedSize()
            Text(score.scoreOnTwoLines).minimumScaleFactor(0.3)
        }
        .lineLimit(2)
        .scaledFont(PageSize.text, .bold)
        .monospacedDigit()
    }
}

private struct EventRow: View {
    let event: TimelineRow
    let sport: String
    private var score: String? { event.struck ? nil : event.score }

    var body: some View {
        HStack(spacing: touchSized ? 12 : 8) {
            if !event.at.isEmpty {
                Text(event.at).scaledFont(PageSize.text - 2, .semibold).monospacedDigit().foregroundStyle(.secondary)
                    .lineLimit(1).minimumScaleFactor(0.7)
                    .frame(width: touchSized ? 44 : 38, alignment: .leading)
            }
            Image(systemName: event.icon).scaledFont(touchSized ? 17 : 12, .semibold)
                .foregroundStyle(event.struck ? Color.secondary : event.color)
                .frame(width: touchSized ? 24 : 16)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 2) {
                Text(event.label).scaledFont(PageSize.text, .semibold).strikethrough(event.struck)
                    .foregroundStyle(event.struck ? .secondary : .primary)
                if let detail = event.detail {
                    Text(detail).scaledFont(PageSize.text - 1.5).foregroundStyle(.secondary).strikethrough(event.struck)
                        .fixedSize(horizontal: false, vertical: true)
                }
                if let score, score.isLongScore { LongScore(score: score) }
            }
            Spacer(minLength: 4)
            if let score, !score.isLongScore {
                Text(score).scaledFont(PageSize.text, .bold).monospacedDigit().fixedSize()
            }
            if let side = event.side { SideLogo(side: side, sport: sport, size: touchSized ? 22 : 16) }
        }
        .padding(.horizontal, PageSize.padding)
        .padding(.vertical, touchSized ? 10 : 6)
        .frame(minHeight: touchSized ? 54 : 36)
        .accessibilityElement(children: .combine)
    }
}
