import Foundation

/// Everything the app can follow: every sport with its leagues and teams, and
/// every kind of moment each sport can alert on (`v2/catalog.json`). The app
/// has no sport built in, so a new sport or event type needs no app update.
struct Catalog: Codable {
    static let version = 2

    let version: Int
    let sports: [Sport]
    /// Which table file each competition's table is in, by its number. A cup
    /// can have one without being in the lists above.
    var tables: [String: Int]?
    /// Leagues whose teams have a page of their own.
    var teamPages: [Int]?

    enum ValidationError: Error { case unsupportedVersion, duplicate, excessiveRows, empty }

    /// The file comes from the network: refuse anything that could make the
    /// picker unusable, keep everything else.
    func validated() throws -> Catalog {
        guard version == Self.version else { throw ValidationError.unsupportedVersion }
        guard !sports.isEmpty else { throw ValidationError.empty }
        guard sports.count <= 50, sports.allSatisfy({ $0.leagues.count <= 100 && $0.events.count <= 50 }) else {
            throw ValidationError.excessiveRows
        }
        let leagues = sports.flatMap(\.leagues)
        guard leagues.allSatisfy({ $0.teams.count <= 1000 }),
              leagues.reduce(0, { $0 + $1.teams.count }) <= 10000 else { throw ValidationError.excessiveRows }
        guard Set(sports.map(\.id)).count == sports.count,
              Set(leagues.map(\.id)).count == leagues.count,
              leagues.allSatisfy({ Set($0.teams.map(\.id)).count == $0.teams.count }) else {
            throw ValidationError.duplicate
        }
        return self
    }
}

struct Sport: Codable, Identifiable, Equatable {
    let id: String
    let name: String
    /// An SF Symbol. Show it through `Symbol.safe`: this macOS may not have it.
    let icon: String
    /// What people pick here: "teams", "players" or "events". Wording only.
    let follow: String
    /// Seconds between reads while a followed match is on.
    let poll: Int
    /// Matches can run over several days.
    let multiDay: Bool
    let events: [EventType]
    let leagues: [League]

    var pollSeconds: TimeInterval { TimeInterval(min(max(poll, 5), 300)) }

    func event(_ type: String) -> EventType? { events.first { $0.type == type } }

    /// The whole competition is what you follow (Formula 1, UFC), so its
    /// leagues have nothing to list under them.
    var isEventsOnly: Bool { follow == "events" && leagues.allSatisfy { $0.teams.count <= 1 } }
}

/// One kind of moment: "Goal", "Wicket", "End of quarter".
struct EventType: Codable, Hashable {
    let type: String
    let label: String
    let icon: String
    /// A color name; see `Color(eventColor:)`.
    let color: String
    /// 1 for scores and results, which go first when Mac alerts queue up. Not a
    /// choice anywhere: every event alerts unless it's switched off.
    let level: Int
    /// Confetti when it goes a followed side's way.
    let celebrate: Bool
    /// Listed in a match's timeline, not only alerted.
    let history: Bool
}

struct League: Codable, Identifiable, Equatable {
    let id: Int
    let name: String
    let country: String?
    let logo: String?
    let teams: [Team]
}

/// Anything that can be followed: a club, a country, a player, a tournament or
/// a whole competition. `id` is unique across every sport.
struct Team: Codable, Identifiable, Hashable {
    let id: Int
    let name: String
    /// Three or four letters for tight spaces.
    let code: String?
    let logo: String?
}

/// The catalog with the lookups the app needs, built once per load.
struct CatalogIndex {
    struct Entry {
        let team: Team
        let sport: String
        let league: Int
        let searchText: String
    }

    let sports: [Sport]
    private let sportById: [String: Sport]
    private let leagueById: [Int: (league: League, sport: String)]
    private let entries: [Int: Entry]
    private let tables: [Int: Int]
    private let teamPages: Set<Int>

    init(_ catalog: Catalog? = nil) {
        sports = catalog?.sports ?? []
        sportById = Dictionary(sports.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
        leagueById = Dictionary(sports.flatMap { sport in sport.leagues.map { ($0.id, ($0, sport.id)) } }, uniquingKeysWith: { first, _ in first })
        var entries: [Int: Entry] = [:]
        for sport in sports {
            for league in sport.leagues {
                for team in league.teams where entries[team.id] == nil {
                    entries[team.id] = Entry(team: team, sport: sport.id, league: league.id, searchText: Self.fold("\(team.name) \(team.code ?? "")"))
                }
            }
        }
        self.entries = entries
        tables = Dictionary((catalog?.tables ?? [:]).compactMap { key, table in Int(key).map { ($0, table) } }, uniquingKeysWith: { first, _ in first })
        teamPages = Set(catalog?.teamPages ?? [])
    }

    var isEmpty: Bool { sports.isEmpty }
    var teamCount: Int { entries.count }

    func sport(_ id: String) -> Sport? { sportById[id] }
    func league(_ id: Int) -> League? { leagueById[id]?.league }
    func sport(ofLeague id: Int) -> Sport? { leagueById[id].flatMap { sport($0.sport) } }
    func team(_ id: Int) -> Team? { entries[id]?.team }
    func sportId(ofTeam id: Int) -> String? { entries[id]?.sport }
    func leagueId(ofTeam id: Int) -> Int? { entries[id]?.league }

    /// The table a competition's teams are in, if there is one.
    func tableId(ofLeague id: Int) -> Int? { tables[id] }
    func hasPage(team id: Int) -> Bool { leagueId(ofTeam: id).map(teamPages.contains) ?? false }

    /// Every word typed has to appear: "man u" finds Manchester United, and
    /// "atletico" finds Atlético.
    func matches(_ team: Team, query: [Substring]) -> Bool {
        guard let text = entries[team.id]?.searchText else { return false }
        return query.allSatisfy { text.contains($0) }
    }

    static func fold(_ text: String) -> String {
        text.folding(options: [.caseInsensitive, .diacriticInsensitive], locale: Locale(identifier: "en_US"))
    }

    static func words(_ query: String) -> [Substring] {
        fold(query).split(whereSeparator: \.isWhitespace)
    }

    /// A mix of badges from every sport, for the welcome screens.
    func showcaseLogos(perSport: Int = 6) -> [String] {
        sports.flatMap { sport in
            sport.leagues.prefix(3).flatMap { $0.teams.compactMap(\.logo).prefix(perSport) }.prefix(perSport)
        }
    }
}
