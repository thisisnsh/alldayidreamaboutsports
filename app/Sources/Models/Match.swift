import Foundation

extension String {
    /// Trimmed, or nil if there's nothing left.
    var trimmedNonEmpty: String? {
        let trimmed = trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty ? nil : trimmed
    }

    func clipped(to limit: Int) -> String {
        count > limit ? prefix(max(1, limit - 1)).trimmingCharacters(in: .whitespaces) + "…" : self
    }
}

/// One match, race, fight or tournament, in the shape every sport shares.
struct Match: Codable, Identifiable, Equatable {
    enum Status: String, Codable {
        case scheduled, live, `break`, finished
        /// Postponed, cancelled or abandoned.
        case off
    }

    enum Layout: String, Codable {
        /// Two sides against each other.
        case versus
        /// Many against each other: a race, a golf tournament.
        case field
    }

    struct Side: Codable, Equatable {
        let name: String
        let short: String
        let logo: String?
        let score: String?
        /// Whatever explains the score: overs, sets, penalties.
        let detail: String?
        let won: Bool
        let position: Int?
        /// The followable ids on this side.
        let follow: [Int]
        /// Place in the table or world ranking, before the start.
        var rank: Int?
    }

    let id: Int
    let sport: String
    let leagueId: Int
    let league: String
    /// The event, where the sides alone don't say it: a Grand Prix, a fight card.
    let title: String?
    let stage: String?
    let startsAt: Date
    let timeConfirmed: Bool
    let status: Status
    /// "67′", "Q3 4:12", "HT", "Stumps". nil before the start.
    let statusText: String?
    /// A sentence on how it stands, where the score needs one.
    let note: String?
    let layout: Layout
    let sides: [Side]
    /// Followable, but on neither side: a whole competition.
    let follow: [Int]
    /// The same, but only worth an alert for the result.
    let followLight: [Int]
    let moments: [Moment]
    var cricket: CricketCard?
    /// Has a file of its own: line-ups, stats, past meetings.
    var page = false
}

/// Something that happened in a match: a goal, a wicket, the end of a quarter.
struct Moment: Codable, Identifiable, Equatable {
    /// Never changes and never comes back for something else in the same match.
    let id: String
    let type: String
    let title: String
    let detail: String?
    /// Index into the match's sides.
    let side: Int?
    /// When in the match: "67′", "Q3 4:12".
    let at: String?
    /// The match score just after.
    let score: String?
    /// Seconds since 1970 when it was first noticed. 0 = already old news then.
    let seenAt: Int
    /// Taken back since: a goal ruled out.
    let struck: Bool
}

// MARK: - Decoding

// Files come from the network, so every value is bounded here and nothing
// further in has to wonder. Long text is cut; a match that makes no sense
// throws, and `MatchFile` leaves it out.

extension Moment {
    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decode(String.self, forKey: .id)
        guard !id.isEmpty, id.count <= 160 else {
            throw DecodingError.dataCorruptedError(forKey: .id, in: c, debugDescription: "bad moment id")
        }
        type = try c.decode(String.self, forKey: .type).clipped(to: 40)
        title = try c.decode(String.self, forKey: .title).clipped(to: 80)
        detail = try c.decodeIfPresent(String.self, forKey: .detail)?.trimmedNonEmpty?.clipped(to: 240)
        side = try c.decodeIfPresent(Int.self, forKey: .side)
        at = try c.decodeIfPresent(String.self, forKey: .at)?.trimmedNonEmpty?.clipped(to: 24)
        score = try c.decodeIfPresent(String.self, forKey: .score)?.trimmedNonEmpty?.clipped(to: 40)
        seenAt = max(0, try c.decodeIfPresent(Int.self, forKey: .seenAt) ?? 0)
        struck = try c.decodeIfPresent(Bool.self, forKey: .struck) ?? false
    }
}

extension Match.Side {
    private enum CodingKeys: String, CodingKey {
        case name, short, logo, score, detail, won, position, follow, rank
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        name = try c.decode(String.self, forKey: .name).clipped(to: 80)
        short = try c.decode(String.self, forKey: .short).clipped(to: 16)
        logo = try c.decodeIfPresent(String.self, forKey: .logo)
        score = try c.decodeIfPresent(String.self, forKey: .score)?.trimmedNonEmpty?.clipped(to: 32)
        detail = try c.decodeIfPresent(String.self, forKey: .detail)?.trimmedNonEmpty?.clipped(to: 80)
        won = try c.decodeIfPresent(Bool.self, forKey: .won) ?? false
        position = try c.decodeIfPresent(Int.self, forKey: .position)
        follow = Array(try c.decodeIfPresent([Int].self, forKey: .follow)?.prefix(16) ?? [])
        rank = (try? c.decodeIfPresent(Int.self, forKey: .rank)).flatMap { $0 }.flatMap { $0 > 0 ? $0 : nil }
    }
}

extension Match {
    static let maxMoments = 400

    private enum CodingKeys: String, CodingKey {
        case id, sport, leagueId, league, title, stage, startsAt, timeConfirmed, status, statusText, note
        case layout, sides, follow, followLight, moments, cricket, page
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decode(Int.self, forKey: .id)
        sport = try c.decode(String.self, forKey: .sport)
        leagueId = try c.decode(Int.self, forKey: .leagueId)
        league = try c.decode(String.self, forKey: .league).clipped(to: 80)
        title = try c.decodeIfPresent(String.self, forKey: .title)?.trimmedNonEmpty?.clipped(to: 120)
        stage = try c.decodeIfPresent(String.self, forKey: .stage)?.trimmedNonEmpty?.clipped(to: 120)
        let start = try c.decode(String.self, forKey: .startsAt)
        guard let date = MatchDate.parse(start) else {
            throw DecodingError.dataCorruptedError(forKey: .startsAt, in: c, debugDescription: "bad date")
        }
        startsAt = date
        timeConfirmed = try c.decodeIfPresent(Bool.self, forKey: .timeConfirmed) ?? true
        status = try c.decode(Status.self, forKey: .status)
        statusText = try c.decodeIfPresent(String.self, forKey: .statusText)?.trimmedNonEmpty?.clipped(to: 24)
        note = try c.decodeIfPresent(String.self, forKey: .note)?.trimmedNonEmpty?.clipped(to: 240)
        layout = try c.decode(Layout.self, forKey: .layout)
        sides = try c.decode([Side].self, forKey: .sides)
        guard id > 0, layout == .versus ? sides.count == 2 : (1 ... 20).contains(sides.count) else {
            throw DecodingError.dataCorruptedError(forKey: .sides, in: c, debugDescription: "bad sides")
        }
        follow = Array(try c.decodeIfPresent([Int].self, forKey: .follow)?.prefix(16) ?? [])
        followLight = Array(try c.decodeIfPresent([Int].self, forKey: .followLight)?.prefix(16) ?? [])
        // Ids are what alerts and lists key on: a repeat would crash neither,
        // but it would show twice.
        var seen: Set<String> = []
        moments = try c.decodeIfPresent([Moment].self, forKey: .moments)?
            .suffix(Self.maxMoments).filter { seen.insert($0.id).inserted } ?? []
        // Extra to the score, so a bad one never costs the match.
        cricket = (try? c.decodeIfPresent(CricketCard.self, forKey: .cricket)).flatMap { $0.isEmpty ? nil : $0 }
        page = ((try? c.decodeIfPresent(Bool.self, forKey: .page)) ?? nil) ?? false
    }

    func encode(to encoder: Encoder) throws {
        var c = encoder.container(keyedBy: CodingKeys.self)
        try c.encode(id, forKey: .id)
        try c.encode(sport, forKey: .sport)
        try c.encode(leagueId, forKey: .leagueId)
        try c.encode(league, forKey: .league)
        try c.encodeIfPresent(title, forKey: .title)
        try c.encodeIfPresent(stage, forKey: .stage)
        try c.encode(MatchDate.format(startsAt), forKey: .startsAt)
        try c.encode(timeConfirmed, forKey: .timeConfirmed)
        try c.encode(status, forKey: .status)
        try c.encodeIfPresent(statusText, forKey: .statusText)
        try c.encodeIfPresent(note, forKey: .note)
        try c.encode(layout, forKey: .layout)
        try c.encode(sides, forKey: .sides)
        try c.encode(follow, forKey: .follow)
        try c.encode(followLight, forKey: .followLight)
        try c.encode(moments, forKey: .moments)
        try c.encodeIfPresent(cricket, forKey: .cricket)
        if page { try c.encode(page, forKey: .page) }
    }
}

/// `v2/days/{date}/{sport}.json` and `v2/live/{sport}.json`.
struct MatchFile: Decodable {
    static let maxMatches = 2000

    /// Seconds since 1970 when these scores were current.
    let updatedAt: Int
    let matches: [Match]
    /// How many were left out because they made no sense.
    let rejected: Int

    enum CodingKeys: String, CodingKey { case version, updatedAt, matches }
    private struct Lenient: Decodable {
        let match: Match?
        init(from decoder: Decoder) throws { match = try? Match(from: decoder) }
    }

    init(updatedAt: Int, matches: [Match]) {
        self.updatedAt = updatedAt
        self.matches = matches
        rejected = 0
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        guard try c.decode(Int.self, forKey: .version) == Catalog.version else {
            throw DecodingError.dataCorruptedError(forKey: .version, in: c, debugDescription: "unsupported version")
        }
        updatedAt = try c.decode(Int.self, forKey: .updatedAt)
        let rows = try c.decode([Lenient].self, forKey: .matches)
        guard rows.count <= Self.maxMatches else {
            throw DecodingError.dataCorruptedError(forKey: .matches, in: c, debugDescription: "too many matches")
        }
        var seen: Set<Int> = []
        matches = rows.compactMap(\.match).filter { seen.insert($0.id).inserted }
        rejected = rows.count - matches.count
    }
}

/// `2026-12-24T19:30:00.000Z`, with or without the fraction.
enum MatchDate {
    private static let fractional: ISO8601DateFormatter = {
        let f = ISO8601DateFormatter()
        f.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        return f
    }()
    private static let whole = ISO8601DateFormatter()
    /// `YYYY-MM-DD` in UTC, the way the day files are named.
    private static let dayFormatter: ISO8601DateFormatter = {
        let f = ISO8601DateFormatter()
        f.formatOptions = [.withFullDate]
        return f
    }()

    static func parse(_ text: String) -> Date? { fractional.date(from: text) ?? whole.date(from: text) }
    static func format(_ date: Date) -> String { fractional.string(from: date) }

    static func day(_ date: Date) -> String { dayFormatter.string(from: date) }
    static func date(ofDay day: String) -> Date? { dayFormatter.date(from: day) }

    /// The UTC days whose files cover yesterday, today and tomorrow wherever
    /// the user is: up to two either side.
    static func daysAround(_ now: Date) -> [String] {
        (-2 ... 2).map { day(now.addingTimeInterval(Double($0) * 86400)) }
    }
}

// MARK: - Reading a match

extension Match {
    /// Under way, including a half-time or an overnight break.
    var isActive: Bool { status == .live || status == .break }

    enum Interest { case none, result, full }

    /// How much of this match someone following `ids` wants to hear about.
    func interest(for ids: Set<Int>) -> Interest {
        if follow.contains(where: ids.contains) || sides.contains(where: { $0.follow.contains(where: ids.contains) }) { return .full }
        return followLight.contains(where: ids.contains) ? .result : .none
    }

    func isFollowed(side index: Int?, by ids: Set<Int>) -> Bool {
        guard let index, sides.indices.contains(index) else { return false }
        return sides[index].follow.contains(where: ids.contains)
    }

    func side(_ index: Int?) -> Side? {
        guard let index, sides.indices.contains(index) else { return nil }
        return sides[index]
    }

    /// "Manchester City vs Arsenal", or the event's name.
    var name: String {
        layout == .versus ? "\(sides[0].name) vs \(sides[1].name)" : title ?? league
    }

    /// "2 – 1", "250/6 – 133", or "vs" with nothing scored. A side yet to bat
    /// has no score, which leaves "250/6 v".
    var scoreline: String {
        guard layout == .versus else { return leaderText ?? "" }
        switch (sides[0].score, sides[1].score) {
        case let (a?, b?): return "\(a) – \(b)"
        case let (a?, nil): return "\(a) v"
        case let (nil, b?): return "v \(b)"
        default: return "vs"
        }
    }

    /// One line that explains the score where it needs explaining: how a chase
    /// stands, the sets so far, the top three.
    var scoreNote: String? {
        if let note { return note }
        if layout == .field {
            guard status != .scheduled else { return nil }
            return sides.prefix(3).enumerated().map { "\($1.position ?? $0 + 1) \($1.short)" }.joined(separator: "  ")
        }
        let details = sides.compactMap { side in side.detail.map { "\(side.short) \($0)" } }
        return details.isEmpty ? nil : details.joined(separator: " · ")
    }

    /// "VER", or "SCH −12".
    var leaderText: String? {
        guard layout == .field, let first = sides.first(where: { $0.position == 1 }) ?? sides.first else { return nil }
        guard status != .scheduled else { return nil }
        return [first.short, first.score].compactMap { $0 }.joined(separator: " ")
    }

    /// "MCI 2 – 1 ARS", from the moment's own score when it carries one for
    /// both sides, since the match may have moved on.
    func summary(at moment: Moment? = nil) -> String {
        guard layout == .versus else {
            return [title ?? league, stage].compactMap { $0 }.joined(separator: " · ")
        }
        let a = sides[0], b = sides[1]
        if let score = moment?.score, score.contains("–") {
            return "\(a.short) \(score.replacingOccurrences(of: "–", with: " – ")) \(b.short)"
        }
        // Two runs-and-wickets scores need their names beside them.
        if let x = a.score, let y = b.score, Int(x) == nil || Int(y) == nil {
            return "\(a.short) \(x) · \(b.short) \(y)"
        }
        return "\(a.short) \(scoreline) \(b.short)"
    }

    /// Whether side `index` is losing, for showing it quieter.
    func isBehind(_ index: Int) -> Bool {
        guard layout == .versus else { return false }
        if status == .finished, sides.contains(where: \.won) { return !sides[index].won }
        guard let mine = sides[index].score.flatMap(Int.init), let theirs = sides[1 - index].score.flatMap(Int.init) else { return false }
        return mine < theirs
    }

    /// Under the sides: competition, event and stage, without saying anything
    /// twice.
    var subtitle: String {
        var parts = [league]
        for part in [layout == .versus ? title : nil, stage].compactMap({ $0 }) where !parts.contains(part) { parts.append(part) }
        return parts.joined(separator: " · ")
    }
}
