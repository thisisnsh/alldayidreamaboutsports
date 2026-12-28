import Foundation

// The pages behind the scores: a competition's table, a team, and one match in
// depth. Each is a file of its own, read only when someone opens it. Like the
// scores, every value is bounded here, and a part that makes no sense is left
// out rather than costing the page.

/// Something to open on top of a list.
enum PageLink: Hashable {
    case match(Int)
    case team(Int)
    case league(Int)
}

// MARK: - Reading leniently

/// One row of a list. A bad one is dropped and the rest still count.
private struct Lenient<Value: Decodable>: Decodable {
    let value: Value?
    init(from decoder: Decoder) throws { value = try? Value(from: decoder) }
}

private extension KeyedDecodingContainer {
    /// Whatever can be read of a list; none at all when it isn't there.
    func rows<T: Decodable>(_ type: T.Type, _ key: Key, max: Int) -> [T] {
        ((try? decodeIfPresent([Lenient<T>].self, forKey: key)) ?? nil)?.prefix(max).compactMap(\.value) ?? []
    }

    func text(_ key: Key, max: Int) throws -> String { try decode(String.self, forKey: key).clipped(to: max) }

    func optionalText(_ key: Key, max: Int) -> String? {
        ((try? decodeIfPresent(String.self, forKey: key)) ?? nil)?.trimmedNonEmpty?.clipped(to: max)
    }

    func number(_ key: Key) -> Int? { (try? decodeIfPresent(Int.self, forKey: key)) ?? nil }
    func flag(_ key: Key) -> Bool { ((try? decodeIfPresent(Bool.self, forKey: key)) ?? nil) ?? false }

    func date(_ key: Key) throws -> Date {
        guard let date = MatchDate.parse(try decode(String.self, forKey: key)) else {
            throw DecodingError.dataCorruptedError(forKey: key, in: self, debugDescription: "bad date")
        }
        return date
    }

    /// "2" and "1": always exactly two.
    func pair(_ key: Key) throws -> [String] {
        let values = try decode([String].self, forKey: key).map { $0.clipped(to: 32) }
        guard values.count == 2 else {
            throw DecodingError.dataCorruptedError(forKey: key, in: self, debugDescription: "not a pair")
        }
        return values
    }

    func checkVersion(_ key: Key) throws {
        guard try decode(Int.self, forKey: key) == Catalog.version else {
            throw DecodingError.dataCorruptedError(forKey: key, in: self, debugDescription: "unsupported version")
        }
    }
}

/// A column of figures: "GD", said as "Goal difference".
struct StatColumn: Decodable, Hashable {
    let label: String
    let name: String

    init(_ label: String, _ name: String) { self.label = label; self.name = name }

    private enum CodingKeys: String, CodingKey { case label, name }
    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        label = try c.text(.label, max: 10)
        name = c.optionalText(.name, max: 60) ?? label
    }
}

// MARK: - Tables

/// `v2/tables/{number}.json`
struct TablePage: Decodable {
    struct Row: Decodable {
        let rank: Int
        /// Where it was in the last ranking.
        let was: Int?
        let name: String
        let short: String
        let logo: String?
        let team: Int?
        let values: [String]
        /// Index into the page's notes.
        let note: Int?
    }

    struct Standing: Decodable {
        /// "Eastern Conference", "Group A". nil when it's the only one.
        let name: String?
        let columns: [StatColumn]
        /// The column that decides it.
        let strong: Int
        let rows: [Row]
    }

    struct Note: Decodable {
        enum Kind: String, Decodable { case best, good, mid, bad }
        let text: String
        let kind: Kind
    }

    struct Leaders: Decodable {
        struct Row: Decodable {
            let rank: Int
            let name: String
            let team: String?
            let logo: String?
            let value: String
        }
        let name: String
        let rows: [Row]
    }

    let id: Int
    let sport: String
    let name: String
    let season: String?
    let tables: [Standing]
    let notes: [Note]
    let leaders: [Leaders]

    /// Where a team stands, in the first table it's in.
    func place(of team: Int) -> (rank: Int, table: Standing)? {
        for table in tables {
            if let row = table.rows.first(where: { $0.team == team }) { return (row.rank, table) }
        }
        return nil
    }
}

extension TablePage {
    private enum CodingKeys: String, CodingKey { case version, id, sport, name, season, tables, notes, leaders }
    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        try c.checkVersion(.version)
        id = try c.decode(Int.self, forKey: .id)
        sport = try c.decode(String.self, forKey: .sport)
        name = try c.text(.name, max: 80)
        season = c.optionalText(.season, max: 16)
        tables = c.rows(Standing.self, .tables, max: 40).filter { !$0.rows.isEmpty }
        // Rows point into this list, so a bad one keeps its place.
        notes = ((try? c.decodeIfPresent([Lenient<Note>].self, forKey: .notes)) ?? nil)?.prefix(40).map { $0.value ?? Note(text: "", kind: .mid) } ?? []
        leaders = c.rows(Leaders.self, .leaders, max: 6).filter { !$0.rows.isEmpty }
    }
}

extension TablePage.Row {
    private enum CodingKeys: String, CodingKey { case rank, was, name, short, logo, team, values, note }
    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        rank = try c.decode(Int.self, forKey: .rank)
        was = c.number(.was)
        name = try c.text(.name, max: 60)
        short = c.optionalText(.short, max: 10) ?? name.clipped(to: 4)
        logo = c.optionalText(.logo, max: 300)
        team = c.number(.team)
        values = try c.decode([String].self, forKey: .values).map { $0.clipped(to: 12) }
        note = c.number(.note)
    }
}

extension TablePage.Standing {
    private enum CodingKeys: String, CodingKey { case name, columns, strong, rows }
    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        name = c.optionalText(.name, max: 80)
        let columns = try c.decode([StatColumn].self, forKey: .columns)
        guard columns.count <= 12 else {
            throw DecodingError.dataCorruptedError(forKey: .columns, in: c, debugDescription: "too many columns")
        }
        self.columns = columns
        strong = min(max(c.number(.strong) ?? 0, 0), max(columns.count - 1, 0))
        // A row with a figure missing would put the rest under the wrong heading.
        rows = c.rows(TablePage.Row.self, .rows, max: 400).filter { $0.values.count == columns.count }
    }
}

extension TablePage.Note {
    private enum CodingKeys: String, CodingKey { case text, kind }
    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        text = try c.text(.text, max: 100)
        kind = (try? c.decode(Kind.self, forKey: .kind)) ?? .mid
    }
}

extension TablePage.Leaders {
    private enum CodingKeys: String, CodingKey { case name, rows }
    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        name = try c.text(.name, max: 40)
        rows = c.rows(Row.self, .rows, max: 50)
    }
}

// MARK: - Teams

/// `v2/teams/{number}.json`
struct TeamPage: Decodable {
    struct Opponent: Decodable {
        let team: Int?
        let name: String
        let short: String
        let logo: String?
    }

    struct Fixture: Decodable, Identifiable {
        enum Status: String, Decodable { case scheduled, live, finished, off }
        enum Result: String, Decodable { case win = "W", draw = "D", loss = "L" }

        let id: Int
        let league: String?
        let startsAt: Date
        let timeConfirmed: Bool
        let status: Status
        let home: Bool
        let opponent: Opponent
        /// This team's first, wherever it was played.
        let score: [String]?
        let result: Result?
        /// "OT", "Pens".
        let note: String?
        /// There's a match page to open.
        let page: Bool
    }

    struct Player: Decodable {
        let name: String
        let number: String?
        let position: String?
        let age: Int?
        let country: String?
    }

    struct SquadGroup: Decodable {
        let name: String
        let players: [Player]
    }

    struct Injury: Decodable {
        let name: String
        let position: String?
        let status: String
        let what: String?
        /// When they're expected back.
        let back: Date?
    }

    let id: Int
    let sport: String
    let leagueId: Int
    let name: String
    let logo: String?
    let season: String?
    let record: String?
    let matches: [Fixture]
    let squad: [SquadGroup]
    let injuries: [Injury]

    /// Still to come, soonest first. Anything that should be over by now has
    /// had its result missed, and says nothing.
    func fixtures(at now: Date) -> [Fixture] {
        matches.filter { $0.status == .live || ($0.status == .scheduled && $0.startsAt > now.addingTimeInterval(-6 * 3600)) }
    }

    /// Played, latest first.
    var results: [Fixture] { matches.filter { $0.status == .finished || $0.status == .off }.reversed() }
}

extension TeamPage {
    private enum CodingKeys: String, CodingKey { case version, id, sport, leagueId, name, logo, season, record, matches, squad, injuries }
    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        try c.checkVersion(.version)
        id = try c.decode(Int.self, forKey: .id)
        sport = try c.decode(String.self, forKey: .sport)
        leagueId = try c.decode(Int.self, forKey: .leagueId)
        name = try c.text(.name, max: 80)
        logo = c.optionalText(.logo, max: 300)
        season = c.optionalText(.season, max: 16)
        record = c.optionalText(.record, max: 24)
        var seen: Set<Int> = []
        matches = c.rows(Fixture.self, .matches, max: 400).filter { seen.insert($0.id).inserted }.sorted { $0.startsAt < $1.startsAt }
        squad = c.rows(SquadGroup.self, .squad, max: 20).filter { !$0.players.isEmpty }
        injuries = c.rows(Injury.self, .injuries, max: 60)
    }
}

extension TeamPage.Fixture {
    private enum CodingKeys: String, CodingKey { case id, league, startsAt, timeConfirmed, status, home, opponent, score, result, note, page }
    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decode(Int.self, forKey: .id)
        league = c.optionalText(.league, max: 80)
        startsAt = try c.date(.startsAt)
        timeConfirmed = ((try? c.decodeIfPresent(Bool.self, forKey: .timeConfirmed)) ?? nil) ?? true
        status = try c.decode(Status.self, forKey: .status)
        home = c.flag(.home)
        opponent = try c.decode(TeamPage.Opponent.self, forKey: .opponent)
        score = try? c.pair(.score)
        result = try? c.decode(Result.self, forKey: .result)
        note = c.optionalText(.note, max: 20)
        page = c.flag(.page)
    }
}

extension TeamPage.Opponent {
    private enum CodingKeys: String, CodingKey { case team, name, short, logo }
    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        team = c.number(.team)
        name = try c.text(.name, max: 80)
        short = c.optionalText(.short, max: 16) ?? name.clipped(to: 4)
        logo = c.optionalText(.logo, max: 300)
    }
}

extension TeamPage.SquadGroup {
    private enum CodingKeys: String, CodingKey { case name, players }
    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        name = try c.text(.name, max: 40)
        players = c.rows(TeamPage.Player.self, .players, max: 120)
    }
}

extension TeamPage.Player {
    private enum CodingKeys: String, CodingKey { case name, number, position, age, country }
    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        name = try c.text(.name, max: 60)
        number = c.optionalText(.number, max: 4)
        position = c.optionalText(.position, max: 40)
        age = c.number(.age).flatMap { (10 ... 70).contains($0) ? $0 : nil }
        country = c.optionalText(.country, max: 60)
    }
}

extension TeamPage.Injury {
    private enum CodingKeys: String, CodingKey { case name, position, status, what, back }
    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        name = try c.text(.name, max: 60)
        position = c.optionalText(.position, max: 20)
        status = try c.text(.status, max: 30)
        what = c.optionalText(.what, max: 60)
        back = c.optionalText(.back, max: 10).flatMap(MatchDate.date(ofDay:))
    }
}

// MARK: - Matches

/// `v2/matches/{number}.json`: what a match is made of, next to its score.
struct MatchPage: Decodable {
    struct Player: Decodable {
        let name: String
        let short: String
        let number: String?
        let position: String?
        var captain = false
        var goals = 0
        var yellow = false
        var red = false
        /// When they came on or went off: "67′".
        var on: String?
        var off: String?
    }

    struct Lineup: Decodable {
        let side: Int
        let formation: String?
        /// Indexes into `starters`, row by row from the goalkeeper. nil where
        /// nobody knows who stands where.
        let rows: [[Int]]?
        let starters: [Player]
        let bench: [Player]
    }

    struct Stat: Decodable {
        let name: String
        let values: [String]
        let numbers: [Double]?

        /// The first side's share of the two, for drawing them.
        var share: Double? {
            guard let numbers, numbers[0] >= 0, numbers[1] >= 0, numbers[0] + numbers[1] > 0 else { return nil }
            return numbers[0] / (numbers[0] + numbers[1])
        }
    }

    struct PlayerTable: Decodable {
        struct Row: Decodable {
            let name: String
            let values: [String]
            let bench: Bool
        }
        let side: Int
        let name: String?
        let columns: [StatColumn]
        let rows: [Row]
    }

    struct Form: Decodable {
        struct Played: Decodable {
            let startsAt: Date
            let result: TeamPage.Fixture.Result
            let score: [String]
            let home: Bool
            let opponent: TeamPage.Opponent
        }
        let side: Int
        let matches: [Played]
    }

    struct Meeting: Decodable {
        let startsAt: Date
        /// In the order of this match's sides.
        let score: [String]
        let home: Int
        let league: String?
    }

    let venue: String?
    let lineups: [Lineup]
    let stats: [Stat]
    let players: [PlayerTable]
    let form: [Form]
    let meetings: [Meeting]
    /// The match itself once it's over, for when the day's file is long gone.
    let match: Match?
}

extension MatchPage {
    private enum CodingKeys: String, CodingKey { case version, venue, lineups, stats, players, form, meetings, match }
    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        try c.checkVersion(.version)
        venue = c.optionalText(.venue, max: 100)
        lineups = c.rows(Lineup.self, .lineups, max: 2)
        stats = c.rows(Stat.self, .stats, max: 40)
        players = c.rows(PlayerTable.self, .players, max: 30).filter { !$0.rows.isEmpty }
        form = c.rows(Form.self, .form, max: 2).filter { !$0.matches.isEmpty }
        meetings = c.rows(Meeting.self, .meetings, max: 20)
        match = (try? c.decodeIfPresent(Match.self, forKey: .match)) ?? nil
    }
}

private func sideIndex<K>(_ c: KeyedDecodingContainer<K>, _ key: K) throws -> Int {
    let side = try c.decode(Int.self, forKey: key)
    guard side == 0 || side == 1 else {
        throw DecodingError.dataCorruptedError(forKey: key, in: c, debugDescription: "bad side")
    }
    return side
}

extension MatchPage.Player {
    private enum CodingKeys: String, CodingKey { case name, short, number, position, captain, goals, yellow, red, on, off }
    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        name = try c.text(.name, max: 60)
        short = c.optionalText(.short, max: 40) ?? name
        number = c.optionalText(.number, max: 4)
        position = c.optionalText(.position, max: 40)
        captain = c.flag(.captain)
        goals = min(max(c.number(.goals) ?? 0, 0), 20)
        yellow = c.flag(.yellow)
        red = c.flag(.red)
        on = c.optionalText(.on, max: 10)
        off = c.optionalText(.off, max: 10)
    }
}

extension MatchPage.Lineup {
    private enum CodingKeys: String, CodingKey { case side, formation, rows, starters, bench }
    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        side = try sideIndex(c, .side)
        formation = c.optionalText(.formation, max: 12)
        let players = c.rows(MatchPage.Player.self, .starters, max: 30)
        guard !players.isEmpty else {
            throw DecodingError.dataCorruptedError(forKey: .starters, in: c, debugDescription: "nobody starts")
        }
        starters = players
        bench = c.rows(MatchPage.Player.self, .bench, max: 40)
        // Everyone once, or it's a list and not a picture.
        let rows = (try? c.decodeIfPresent([[Int]].self, forKey: .rows)) ?? nil
        self.rows = rows.flatMap { $0.flatMap { $0 }.sorted() == Array(players.indices) ? $0 : nil }
    }
}

extension MatchPage.Stat {
    private enum CodingKeys: String, CodingKey { case name, values, numbers }
    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        name = try c.text(.name, max: 40)
        values = try c.pair(.values)
        numbers = ((try? c.decodeIfPresent([Double].self, forKey: .numbers)) ?? nil).flatMap { $0.count == 2 ? $0 : nil }
    }
}

extension MatchPage.PlayerTable {
    private enum CodingKeys: String, CodingKey { case side, name, columns, rows }
    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        side = try sideIndex(c, .side)
        name = c.optionalText(.name, max: 40)
        let columns = c.rows(StatColumn.self, .columns, max: 30)
        self.columns = columns
        rows = c.rows(Row.self, .rows, max: 80).filter { $0.values.count == columns.count }
    }
}

extension MatchPage.PlayerTable.Row {
    private enum CodingKeys: String, CodingKey { case name, values, bench }
    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        name = try c.text(.name, max: 60)
        values = try c.decode([String].self, forKey: .values).map { $0.clipped(to: 12) }
        bench = c.flag(.bench)
    }
}

extension MatchPage.Form {
    private enum CodingKeys: String, CodingKey { case side, matches }
    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        side = try sideIndex(c, .side)
        matches = c.rows(Played.self, .matches, max: 10)
    }
}

extension MatchPage.Form.Played {
    private enum CodingKeys: String, CodingKey { case startsAt, result, score, home, opponent }
    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        startsAt = try c.date(.startsAt)
        result = try c.decode(TeamPage.Fixture.Result.self, forKey: .result)
        score = try c.pair(.score)
        home = c.flag(.home)
        opponent = try c.decode(TeamPage.Opponent.self, forKey: .opponent)
    }
}

extension MatchPage.Meeting {
    private enum CodingKeys: String, CodingKey { case startsAt, score, home, league }
    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        startsAt = try c.date(.startsAt)
        score = try c.pair(.score)
        home = try sideIndex(c, .home)
        league = c.optionalText(.league, max: 80)
    }
}

// MARK: - Saying it

/// "1st", "2nd", "11th".
func ordinal(_ number: Int) -> String {
    let suffix: String = switch (number % 100, number % 10) {
    case (11 ... 13, _): "th"
    case (_, 1): "st"
    case (_, 2): "nd"
    case (_, 3): "rd"
    default: "th"
    }
    return "\(number)\(suffix)"
}

extension Match {
    /// "2nd v 5th", before the start and where both have a place.
    var ranksLine: String? {
        guard layout == .versus, status == .scheduled, let first = sides[0].rank, let second = sides[1].rank else { return nil }
        return "\(ordinal(first)) v \(ordinal(second))"
    }
}

extension TablePage.Standing {
    /// The first to go where there isn't room for every column.
    private static let leastNeeded = ["L10", "Strk", "BP", "NR", "OTW", "OTL", "T", "D", "PF", "PA", "L", "W", "%", "GB", "GD", "PD", "NRR", "P", "GP"]

    /// How many characters wide a column is.
    func width(of column: Int) -> Int {
        rows.reduce(columns[column].label.count) { max($0, $1.values[column].count) }
    }

    /// Which columns fit in this many characters, in their own order. The one
    /// that decides the table always does.
    func columns(fitting characters: Double) -> [Int] {
        var shown = Array(columns.indices)
        func width() -> Double { shown.reduce(0) { $0 + Double(self.width(of: $1)) + 1.6 } }
        for label in Self.leastNeeded where width() > characters {
            shown.removeAll { columns[$0].label == label && $0 != strong }
        }
        while width() > characters, let last = shown.last(where: { $0 != strong }) { shown.removeAll { $0 == last } }
        return shown
    }
}
