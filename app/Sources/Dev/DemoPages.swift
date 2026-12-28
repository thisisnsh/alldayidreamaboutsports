import Foundation

/// The demo's tables, team pages and match pages: real teams, made-up figures,
/// the same every time. Everything is worked out from the catalog and the
/// demo's own matches, so there's little here to keep up to date.
@MainActor
enum DemoPages {
    private static var catalog: CatalogIndex { AppSession.shared.catalog }
    private static var cache: [Int: TablePage] = [:]

    /// Leagues with a table in the demo, by catalog id.
    private static let leagues: Set<Int> = [
        501_264_555_270, 501_567_167_641, 501_596_134_336, 504_549_776_061, 510_598_640_006, 513_540_764_797, 514_208_766_906,
        516_187_718_899, 517_017_053_861, 503_459_649_874,
    ]
    /// The demo's own teams come out on top.
    private static let strongest = DemoScript.matches.flatMap { $0.sides.compactMap(\.team) }

    static func tableId(ofLeague id: Int) -> Int? { leagues.contains(id) ? id : nil }
    static func hasPage(team id: Int) -> Bool {
        catalog.leagueId(ofTeam: id).map { leagues.contains($0) } == true && catalog.sportId(ofTeam: id) != "tennis"
    }

    // MARK: Tables

    static func table(_ id: Int) -> TablePage? {
        if let made = cache[id] { return made }
        guard leagues.contains(id), let league = catalog.league(id), let sport = catalog.sport(ofLeague: id), league.teams.count > 1 else { return nil }
        let teams = league.teams.sorted { (order($0.id), $0.name) < (order($1.id), $1.name) }.prefix(50)
        let columns: [StatColumn], strong: Int
        switch sport.id {
        case "tennis": (columns, strong) = ([StatColumn("Pts", "Points")], 0)
        case "basketball", "baseball", "american-football":
            (columns, strong) = ([StatColumn("W", "Won"), StatColumn("L", "Lost"), StatColumn("Pct", "Winning percentage"), StatColumn("Strk", "Streak")], 2)
        default:
            (columns, strong) = ([StatColumn("P", "Played"), StatColumn("W", "Won"), StatColumn("D", "Drawn"), StatColumn("L", "Lost"),
                                  StatColumn("GD", "Difference"), StatColumn("Pts", "Points")], 5)
        }
        let played = sport.id == "american-football" ? 15 : sport.id == "baseball" ? 120 : sport.id == "basketball" ? 40 : 18
        let football = sport.id == "football"
        let rows = teams.enumerated().map { index, team -> TablePage.Row in
            let won = Int((Double(played) * (0.8 - 0.65 * Double(index) / Double(teams.count))).rounded())
            let drawn = min(played - won, (index + 1) % 3), lost = played - won
            let values: [String] = switch columns.count {
            case 1: [(11_000 - index * 190).formatted(.number.locale(Locale(identifier: "en_US")))]
            case 4: ["\(won)", "\(lost)", String(format: "%.3f", Double(won) / Double(played)).replacingOccurrences(of: "0.", with: "."), index % 2 == 0 ? "W\(index % 4 + 1)" : "L1"]
            default: ["\(played)", "\(won)", "\(drawn)", "\(lost - drawn)", signed((won - lost + drawn) * 2 + 1), "\(won * 3 + drawn)"]
            }
            let note: Int? = !football ? nil : index < 4 ? 0 : index == 4 ? 1 : index >= teams.count - 3 ? 2 : nil
            return TablePage.Row(rank: index + 1, was: nil, name: team.name, short: team.code ?? "", logo: team.logo, team: team.id, values: values, note: note)
        }
        let scorers = id == 501_264_555_270 ? [TablePage.Leaders(name: "Goals", rows: [
            ("Erling Haaland", 1_872_712_903, 19), ("Mohamed Salah", 1_968_577_008, 14), ("Bukayo Saka", 1_330_854_256, 11), ("Cole Palmer", 1_882_861_004, 10),
        ].enumerated().map { index, leader in
            TablePage.Leaders.Row(rank: index + 1, name: leader.0, team: catalog.team(leader.1)?.name, logo: catalog.team(leader.1)?.logo, value: "\(leader.2)")
        })] : []
        let page = TablePage(
            id: id, sport: sport.id, name: league.name, season: "Example season",
            tables: [TablePage.Standing(name: nil, columns: columns, strong: strong, rows: rows.sorted { football ? points($0) > points($1) : $0.rank < $1.rank }
                    .enumerated().map { index, row in
                        TablePage.Row(rank: index + 1, was: nil, name: row.name, short: row.short, logo: row.logo, team: row.team, values: row.values, note: rows[index].note)
                    })],
            notes: football ? [.init(text: "Champions League", kind: .best), .init(text: "Europa League", kind: .good), .init(text: "Relegation", kind: .bad)] : [],
            leaders: scorers
        )
        cache[id] = page
        return page
    }

    private static func points(_ row: TablePage.Row) -> Int { row.values.last.flatMap { Int($0) } ?? 0 }
    private static func order(_ team: Int) -> Int { strongest.firstIndex(of: team) ?? strongest.count + team % 97 }
    private static func signed(_ number: Int) -> String { number > 0 ? "+\(number)" : number < 0 ? "−\(-number)" : "0" }

    // MARK: Teams

    static func team(_ id: Int) -> TeamPage? {
        guard hasPage(team: id), let team = catalog.team(id), let leagueId = catalog.leagueId(ofTeam: id), let league = catalog.league(leagueId),
              let sport = catalog.sportId(ofTeam: id) else { return nil }
        let own = AppSession.shared.demoMatches.filter { $0.layout == .versus && $0.sides.contains { $0.follow.contains(id) } }
        let opponents = league.teams.filter { other in other.id != id && !own.contains { $0.sides.contains { $0.follow.contains(other.id) } } }
        let start = Calendar.current.date(bySettingHour: 15, minute: 0, second: 0, of: Date()) ?? Date()
        let made = (-8 ... 10).filter { $0 != 0 }.compactMap { week -> TeamPage.Fixture? in
            guard !opponents.isEmpty else { return nil }
            let opponent = opponents[(id % 31 + (week + 8) * 3) % opponents.count], score = score(sport, seed: id % 89 + (week + 9) * 7)
            let played = week < 0
            return TeamPage.Fixture(
                id: id + week, league: nil, startsAt: start.addingTimeInterval(Double(week) * 7 * 86400), timeConfirmed: true, status: played ? .finished : .scheduled,
                home: week % 2 == 0, opponent: TeamPage.Opponent(team: opponent.id, name: opponent.name, short: opponent.code ?? "", logo: opponent.logo),
                score: played ? score.map(String.init) : nil, result: played ? score[0] > score[1] ? .win : score[0] < score[1] ? .loss : .draw : nil, note: nil, page: false
            )
        }
        let today = own.map { match -> TeamPage.Fixture in
            let ours = match.sides[0].follow.contains(id) ? 0 : 1, theirs = match.sides[1 - ours]
            return TeamPage.Fixture(
                id: match.id, league: nil, startsAt: match.startsAt, timeConfirmed: true,
                status: match.isActive ? .live : match.status == .finished ? .finished : .scheduled, home: ours == 0,
                opponent: TeamPage.Opponent(team: theirs.follow.first, name: theirs.name, short: theirs.short, logo: theirs.logo),
                score: match.status == .finished ? [match.sides[ours].score ?? "", theirs.score ?? ""] : nil,
                result: match.status == .finished ? match.sides[ours].won ? .win : theirs.won ? .loss : .draw : nil, note: nil, page: true
            )
        }
        let players = lineups.first { $0.team == id }.map { $0.starters + $0.bench } ?? []
        let groups = [("Goalkeepers", "G"), ("Defenders", "D"), ("Midfielders", "M"), ("Forwards", "F")].map { name, role in
            TeamPage.SquadGroup(name: name, players: players.filter { $0.role == role }.map {
                TeamPage.Player(name: $0.name, number: "\($0.number)", position: nil, age: nil, country: nil)
            })
        }.filter { !$0.players.isEmpty }
        return TeamPage(id: id, sport: sport, leagueId: leagueId, name: team.name, logo: team.logo, season: nil, record: nil,
                        matches: (made + today).sorted { $0.startsAt < $1.startsAt }, squad: groups, injuries: [])
    }

    private static func score(_ sport: String, seed: Int) -> [Int] {
        let a = seed % 5, b = (seed / 5) % 4
        return switch sport {
        case "basketball": [98 + a * 5, 97 + b * 6]
        case "american-football", "rugby-union", "rugby-league": [10 + a * 4, 13 + b * 3]
        case "australian-football": [71 + a * 9, 74 + b * 8]
        case "football": [a % 4, b % 3]
        default: [1 + a, 2 + b == 1 + a ? 1 + b : 2 + b]
        }
    }

    // MARK: Matches

    static func match(_ id: Int) -> MatchPage? {
        guard let match = AppSession.shared.demoMatches.first(where: { $0.id == id }), match.layout == .versus else { return nil }
        let started = match.status != .scheduled, teams = match.sides.map(\.follow.first)
        let form = teams.enumerated().compactMap { side, team -> MatchPage.Form? in
            guard let results = team.flatMap(self.team)?.results.filter({ !$0.page }), !results.isEmpty else { return nil }
            return MatchPage.Form(side: side, matches: results.prefix(5).compactMap { played in
                guard let score = played.score, let result = played.result else { return nil }
                return MatchPage.Form.Played(startsAt: played.startsAt, result: result, score: score, home: played.home, opponent: played.opponent)
            })
        }
        let meetings = form.count < 2 ? [] : (1 ... 4).map { index in
            MatchPage.Meeting(startsAt: match.startsAt.addingTimeInterval(Double(-index) * 133 * 86400), score: score(match.sport, seed: id + index * 7).map(String.init),
                              home: index % 2, league: match.league)
        }
        let known = teams.compactMap { team in lineups.first { $0.team == team } }
        return MatchPage(
            venue: nil,
            lineups: known.count == 2 ? known.enumerated().map { side, lineup in self.lineup(lineup, side: side, match: match) } : [],
            stats: started ? stats[match.sport] ?? [] : [], players: [], form: form, meetings: meetings, match: nil
        )
    }

    private static let stats: [String: [MatchPage.Stat]] = [
        "football": [stat("Possession", "58%", "42%", 58, 42), stat("Shots", "14", "9", 14, 9), stat("Shots on target", "6", "4", 6, 4),
                     stat("Pass accuracy", "89%", "84%", 89, 84), stat("Corners", "7", "3", 7, 3), stat("Fouls", "8", "11", 8, 11)],
        "basketball": [stat("Field goals", "48%", "46%", 48, 46), stat("3-pointers", "36%", "39%", 36, 39), stat("Rebounds", "41", "38", 41, 38),
                       stat("Assists", "24", "27", 24, 27), stat("Turnovers", "11", "9", 11, 9)],
        "american-football": [stat("Total yards", "287", "264", 287, 264), stat("Passing yards", "201", "173", 201, 173), stat("Rushing yards", "86", "91", 86, 91),
                              stat("First downs", "17", "15", 17, 15), stat("Turnovers", "1", "1", 1, 1)],
    ]

    private static func stat(_ name: String, _ a: String, _ b: String, _ x: Double, _ y: Double) -> MatchPage.Stat {
        MatchPage.Stat(name: name, values: [a, b], numbers: [x, y])
    }

    // MARK: Line-ups

    private struct Person {
        let number: Int, name: String, role: String
        init(_ number: Int, _ name: String, _ role: String) { self.number = number; self.name = name; self.role = role }
    }

    private struct Eleven { let team: Int, formation: String, rows: [[Int]], starters: [Person], bench: [Person], captain: Int }

    private static let lineups = [
        Eleven(team: 1_872_712_903, formation: "4-2-3-1", rows: [[0], [1, 2, 3, 4], [5, 6], [7, 8, 9], [10]], starters: [
            Person(25, "Gianluigi Donnarumma", "G"), Person(24, "Joško Gvardiol", "D"), Person(6, "Nathan Aké", "D"), Person(3, "Rúben Dias", "D"), Person(27, "Matheus Nunes", "D"),
            Person(16, "Rodri", "M"), Person(4, "Tijjani Reijnders", "M"), Person(11, "Jérémy Doku", "F"), Person(7, "Omar Marmoush", "F"), Person(20, "Bernardo Silva", "M"),
            Person(9, "Erling Haaland", "F"),
        ], bench: [Person(47, "Phil Foden", "M"), Person(82, "Rico Lewis", "D"), Person(10, "Rayan Cherki", "M"), Person(26, "Savinho", "F")], captain: 9),
        Eleven(team: 1_330_854_256, formation: "4-3-3", rows: [[0], [1, 2, 3, 4], [5, 6, 7], [8, 9, 10]], starters: [
            Person(1, "David Raya", "G"), Person(33, "Riccardo Calafiori", "D"), Person(6, "Gabriel Magalhães", "D"), Person(2, "William Saliba", "D"), Person(12, "Jurriën Timber", "D"),
            Person(41, "Declan Rice", "M"), Person(36, "Martín Zubimendi", "M"), Person(8, "Martin Ødegaard", "M"), Person(11, "Gabriel Martinelli", "F"),
            Person(14, "Viktor Gyökeres", "F"), Person(7, "Bukayo Saka", "F"),
        ], bench: [Person(10, "Eberechi Eze", "M"), Person(29, "Kai Havertz", "F"), Person(4, "Ben White", "D"), Person(23, "Mikel Merino", "M")], captain: 7),
    ]

    /// Goals and cards come from what has happened so far in the show.
    private static func lineup(_ eleven: Eleven, side: Int, match: Match) -> MatchPage.Lineup {
        func player(_ person: Person, captain: Bool = false) -> MatchPage.Player {
            let moments = match.moments.filter { $0.side == side && $0.detail == person.name && !$0.struck }
            let parts = person.name.split(separator: " ", maxSplits: 1)
            return MatchPage.Player(
                name: person.name, short: parts.count == 2 ? "\(parts[0].prefix(1)). \(parts[1])" : person.name, number: "\(person.number)", position: nil,
                captain: captain, goals: moments.filter { $0.type == "goal" }.count, yellow: moments.contains { $0.type == "yellow" }, red: moments.contains { $0.type == "red" }
            )
        }
        return MatchPage.Lineup(side: side, formation: eleven.formation, rows: eleven.rows,
                                starters: eleven.starters.enumerated().map { player($1, captain: $0 == eleven.captain) }, bench: eleven.bench.map { player($0) })
    }
}

extension AppSession {
    /// Every match of the demo, whichever day it's on.
    var demoMatches: [Match] { matches + neighborMatches.values.flatMap { $0 } }
}
