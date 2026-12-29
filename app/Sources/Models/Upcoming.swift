import Foundation

/// A day the matches list can show: one of the three with a button of its own,
/// or one picked in the calendar.
enum MatchDay: Hashable {
    case yesterday, today, tomorrow
    /// The start of a day further ahead. A date and not a distance, so that
    /// midnight doesn't move it.
    case date(Date)

    static let near: [MatchDay] = [.yesterday, .today, .tomorrow]

    init(_ date: Date, now: Date = Date(), calendar: Calendar = .current) {
        self = switch Self.distance(to: date, from: now, calendar) {
        case -1: .yesterday
        case 0: .today
        case 1: .tomorrow
        default: .date(calendar.startOfDay(for: date))
        }
    }

    /// Days from today.
    func offset(now: Date = Date(), calendar: Calendar = .current) -> Int {
        switch self {
        case .yesterday: -1
        case .today: 0
        case .tomorrow: 1
        case .date(let date): Self.distance(to: date, from: now, calendar)
        }
    }

    private static func distance(to date: Date, from now: Date, _ calendar: Calendar) -> Int {
        calendar.dateComponents([.day], from: calendar.startOfDay(for: now), to: calendar.startOfDay(for: date)).day ?? 0
    }

    var title: String {
        switch self {
        case .yesterday: "Yesterday"
        case .today: "Today"
        case .tomorrow: "Tomorrow"
        case .date(let date): date.formatted(.dateTime.weekday(.wide).day().month(.wide))
        }
    }

    /// The heading over what hasn't started. A picked day has nothing else to say which one it is.
    var laterTitle: String { if case .date = self { title } else { "Later" } }

    /// For when there's nothing to list.
    var emptyMessage: String {
        switch self {
        case .yesterday: "Nothing you follow was on yesterday"
        case .today: "Nothing you follow is on today"
        case .tomorrow: "Nothing you follow is on tomorrow"
        case .date: "Nothing you follow is on \(title)"
        }
    }
}

/// The next month of whatever is followed. The day files only reach the day
/// after tomorrow, so the rest comes from each team's own page.
enum Upcoming {
    static let days = 30

    struct Month: Identifiable {
        /// Its first day here.
        let id: Date
        let blanks: Int
        var days: [Date]
    }

    /// Soonest first, each match once: two followed teams can meet, and what
    /// the day files say about a match is newer than what a team's page does.
    static func matches(known: [Match], pages: [TeamPage], catalog: CatalogIndex, now: Date, calendar: Calendar = .current) -> [Match] {
        let today = calendar.startOfDay(for: now)
        guard let from = calendar.date(byAdding: .day, value: 1, to: today),
              let end = calendar.date(byAdding: .day, value: days + 1, to: today) else { return [] }
        var found = Dictionary(known.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
        for page in pages {
            for fixture in page.matches where fixture.status == .scheduled && fixture.startsAt >= from && fixture.startsAt < end && found[fixture.id] == nil {
                found[fixture.id] = Match(fixture, of: page, catalog: catalog)
            }
        }
        return found.values.filter { $0.status == .scheduled && $0.startsAt >= from && $0.startsAt < end }
            .sorted { ($0.startsAt, $0.id) < ($1.startsAt, $1.id) }
    }

    /// The days the calendar has, a month at a time: yesterday to the last one
    /// there are fixtures for.
    static func months(now: Date, calendar: Calendar = .current) -> [Month] {
        let today = calendar.startOfDay(for: now)
        return (-1 ... days).compactMap { calendar.date(byAdding: .day, value: $0, to: today) }.reduce(into: []) { months, day in
            if let last = months.last, calendar.isDate(last.id, equalTo: day, toGranularity: .month) {
                months[months.count - 1].days.append(day)
            } else {
                // Empty places before it, so that it stands under its weekday.
                let blanks = (calendar.component(.weekday, from: day) - calendar.firstWeekday + 7) % 7
                months.append(Month(id: day, blanks: blanks, days: [day]))
            }
        }
    }
}

extension Match {
    /// A fixture off a team's page, in the shape every list shows. The home
    /// side goes first, like in the scores.
    init(_ fixture: TeamPage.Fixture, of page: TeamPage, catalog: CatalogIndex) {
        let team = catalog.team(page.id)
        let us = Side(name: team?.name ?? page.name, short: team?.code ?? page.name.clipped(to: 4), logo: team?.logo ?? page.logo,
                      score: nil, detail: nil, won: false, position: nil, follow: [page.id])
        let them = Side(name: fixture.opponent.name, short: fixture.opponent.short, logo: fixture.opponent.logo,
                        score: nil, detail: nil, won: false, position: nil, follow: fixture.opponent.team.map { [$0] } ?? [])
        // Only the name says which competition it is. A cup isn't in the
        // catalog, and then there's no table to show either.
        let own = catalog.league(page.leagueId)
        let league = fixture.league.map { name in catalog.sport(page.sport)?.leagues.first { $0.name == name } } ?? own
        self.init(
            id: fixture.id, sport: page.sport, leagueId: league?.id ?? 0, league: fixture.league ?? own?.name ?? "", title: nil, stage: nil,
            startsAt: fixture.startsAt, timeConfirmed: fixture.timeConfirmed, status: .scheduled, statusText: nil, note: nil,
            layout: .versus, sides: fixture.home ? [us, them] : [them, us], follow: [], followLight: [], moments: [], page: fixture.page
        )
    }
}

// MARK: - The part of a table that's about you

extension TablePage {
    /// Longer than this and a table is cut down to the rows around you.
    private static let whole = 6
    private static let top = 5

    /// The tables someone's teams or players are in, cut down to the rows
    /// around them. Where nobody can be followed (a motorsport season), the top.
    func excerpt(around followed: Set<Int>, eventsOnly: Bool) -> [Standing] {
        if eventsOnly { return tables.prefix(2).map { $0.keeping(Array($0.rows.prefix(Self.top))) } }
        var shown: Set<Int> = []
        for team in followed {
            // The first one they're in: a poll before a conference.
            if let index = tables.firstIndex(where: { $0.rows.contains { $0.team == team } }) { shown.insert(index) }
        }
        return shown.sorted().map { index in
            let table = tables[index]
            guard table.rows.count > Self.whole else { return table }
            let own = table.rows.indices.filter { table.rows[$0].team.map(followed.contains) ?? false }
            let near = Set(own.flatMap { [$0 - 1, $0, $0 + 1] })
            return table.keeping(table.rows.indices.filter(near.contains).map { table.rows[$0] })
        }
    }

    struct Place: Equatable {
        let name: String
        let rank: Int
    }

    /// Where everyone followed stands, best first. In a motorsport season, who leads it.
    func places(of followed: Set<Int>, eventsOnly: Bool) -> [Place] {
        if eventsOnly { return tables.first?.rows.first.map { [Place(name: $0.name, rank: $0.rank)] } ?? [] }
        return followed.compactMap { team in
            tables.lazy.compactMap { $0.rows.first { $0.team == team } }.first.map { Place(name: $0.name, rank: $0.rank) }
        }.sorted { ($0.rank, $0.name) < ($1.rank, $1.name) }
    }

    /// The top scorers who play for these teams. A leader's team is only a
    /// name, and the women's leagues leave "Women" off it.
    func leaders(from teams: [String], atMost limit: Int = 5) -> [Leaders] {
        let names = Set(teams.flatMap { $0.hasSuffix(" Women") ? [$0, String($0.dropLast(6))] : [$0] })
        return leaders.map { list in
            Leaders(name: list.name, rows: Array(list.rows.filter { $0.team.map(names.contains) ?? false }.prefix(limit)))
        }.filter { !$0.rows.isEmpty }
    }
}

private extension TablePage.Standing {
    func keeping(_ rows: [TablePage.Row]) -> Self { .init(name: name, columns: columns, strong: strong, rows: rows) }
}
