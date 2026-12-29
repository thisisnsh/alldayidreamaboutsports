import Foundation

/// What a cricket match has beyond its score: the scorecard, who is in the
/// middle, and the latest overs ball by ball. Small leagues have no balls, and
/// some matches have none of it.
struct CricketCard: Codable, Equatable {
    struct Batter: Codable, Equatable {
        let name: String
        let runs: Int
        let balls: Int
        let fours: Int
        let sixes: Int
        /// "c Rae b Jamieson". nil while not out.
        var out: String?
        /// Faces the next ball, where that's known.
        var strike: Bool?
    }

    struct Bowler: Codable, Equatable {
        let name: String
        let overs: String
        let maidens: Int
        let runs: Int
        let wickets: Int
    }

    struct Fall: Codable, Equatable {
        /// "60/2"
        let score: String
        let name: String
        let over: String
    }

    struct Innings: Codable, Equatable, Identifiable {
        /// Index into the match's sides.
        let side: Int
        /// 1 is the first innings of the match, whoever batted.
        let number: Int
        let score: String
        let overs: String?
        let extras: Int?
        let batting: [Batter]
        let bowling: [Bowler]
        let falls: [Fall]
        var id: Int { number }
    }

    /// The middle, while an innings is on.
    struct Now: Codable, Equatable {
        let batters: [Batter]
        let bowler: Bowler?
        /// The partnership: "120 (246)".
        let stand: String?
        let lastOut: String?
        let rate: String?
        /// Runs an over still needed in a chase.
        let needed: String?
    }

    struct Over: Codable, Equatable, Identifiable {
        let id: String
        let side: Int
        let innings: Int
        /// 1 is the first over.
        let number: Int
        let bowler: String?
        let runs: Int
        /// The innings total after it.
        let score: String
        /// "0", "4", "W", "wd", "2lb", in order.
        let balls: [String]
        /// Who was in at the end of it: "Mitchell 55 (179)".
        let batters: [String]
        /// Everyone who got out in it.
        let outs: [String]
    }

    /// In the order they were played.
    let innings: [Innings]
    let now: Now?
    /// Oldest first.
    let overs: [Over]

    var isEmpty: Bool { innings.isEmpty && overs.isEmpty }

    /// Balls still to come in an over that's being bowled, and 0 for any other.
    /// The innings says how far it is: "42.1" is one ball into the 43rd.
    func ballsLeft(in over: Over) -> Int {
        guard now != nil, over.id == overs.last?.id,
              let bowled = innings.first(where: { $0.number == over.innings })?.overs?.split(separator: "."), bowled.count == 2,
              let whole = Int(bowled[0]), let balls = Int(bowled[1]), whole + 1 == over.number, (1 ..< 6).contains(balls) else { return 0 }
        return 6 - balls
    }
}

// MARK: - Decoding

// Bounded like the rest of a match (`Match.swift`).

extension CricketCard.Batter {
    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        name = try c.decode(String.self, forKey: .name).clipped(to: 60)
        runs = try c.decode(Int.self, forKey: .runs)
        balls = try c.decode(Int.self, forKey: .balls)
        fours = try c.decodeIfPresent(Int.self, forKey: .fours) ?? 0
        sixes = try c.decodeIfPresent(Int.self, forKey: .sixes) ?? 0
        out = try c.decodeIfPresent(String.self, forKey: .out)?.trimmedNonEmpty?.clipped(to: 100)
        strike = try c.decodeIfPresent(Bool.self, forKey: .strike)
    }

    /// Runs per hundred balls: "60.0".
    var strikeRate: String { balls > 0 ? String(format: "%.1f", Double(runs) / Double(balls) * 100) : "–" }
}

extension CricketCard.Bowler {
    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        name = try c.decode(String.self, forKey: .name).clipped(to: 60)
        overs = try c.decode(String.self, forKey: .overs).clipped(to: 8)
        maidens = try c.decodeIfPresent(Int.self, forKey: .maidens) ?? 0
        runs = try c.decode(Int.self, forKey: .runs)
        wickets = try c.decode(Int.self, forKey: .wickets)
    }

    /// Runs an over: "4.60". "3.4" is three overs and four balls.
    var economy: String {
        let parts = overs.split(separator: ".").map { Int($0) ?? 0 }
        let bowled = Double((parts.first ?? 0) * 6 + (parts.count > 1 ? parts[1] : 0))
        return bowled > 0 ? String(format: "%.2f", Double(runs) / bowled * 6) : "–"
    }
}

extension CricketCard.Fall {
    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        score = try c.decode(String.self, forKey: .score).clipped(to: 12)
        name = try c.decode(String.self, forKey: .name).clipped(to: 60)
        over = try c.decode(String.self, forKey: .over).clipped(to: 8)
    }
}

extension CricketCard.Innings {
    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        side = try c.decode(Int.self, forKey: .side)
        number = try c.decode(Int.self, forKey: .number)
        score = try c.decode(String.self, forKey: .score).clipped(to: 12)
        overs = try c.decodeIfPresent(String.self, forKey: .overs)?.trimmedNonEmpty?.clipped(to: 8)
        extras = try c.decodeIfPresent(Int.self, forKey: .extras)
        batting = Array(try c.decode([CricketCard.Batter].self, forKey: .batting).prefix(16))
        bowling = Array(try c.decode([CricketCard.Bowler].self, forKey: .bowling).prefix(16))
        falls = Array(try c.decodeIfPresent([CricketCard.Fall].self, forKey: .falls)?.prefix(16) ?? [])
    }
}

extension CricketCard.Now {
    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        batters = Array(try c.decode([CricketCard.Batter].self, forKey: .batters).prefix(2))
        bowler = try c.decodeIfPresent(CricketCard.Bowler.self, forKey: .bowler)
        stand = try c.decodeIfPresent(String.self, forKey: .stand)?.trimmedNonEmpty?.clipped(to: 24)
        lastOut = try c.decodeIfPresent(String.self, forKey: .lastOut)?.trimmedNonEmpty?.clipped(to: 160)
        rate = try c.decodeIfPresent(String.self, forKey: .rate)?.trimmedNonEmpty?.clipped(to: 8)
        needed = try c.decodeIfPresent(String.self, forKey: .needed)?.trimmedNonEmpty?.clipped(to: 8)
    }
}

extension CricketCard.Over {
    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decode(String.self, forKey: .id).clipped(to: 24)
        side = try c.decode(Int.self, forKey: .side)
        innings = try c.decode(Int.self, forKey: .innings)
        number = try c.decode(Int.self, forKey: .number)
        bowler = try c.decodeIfPresent(String.self, forKey: .bowler)?.trimmedNonEmpty?.clipped(to: 60)
        runs = try c.decode(Int.self, forKey: .runs)
        score = try c.decode(String.self, forKey: .score).clipped(to: 12)
        balls = try c.decode([String].self, forKey: .balls).prefix(24).map { $0.clipped(to: 5) }
        batters = try c.decodeIfPresent([String].self, forKey: .batters)?.prefix(2).map { $0.clipped(to: 60) } ?? []
        outs = try c.decodeIfPresent([String].self, forKey: .outs)?.prefix(6).map { $0.clipped(to: 160) } ?? []
    }
}

extension CricketCard {
    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        // Lists key on these, so none may repeat.
        var numbers: Set<Int> = [], ids: Set<String> = []
        innings = try c.decode([Innings].self, forKey: .innings).prefix(8).filter { numbers.insert($0.number).inserted }
        now = try c.decodeIfPresent(Now.self, forKey: .now)
        overs = try c.decode([Over].self, forKey: .overs).suffix(120).filter { ids.insert($0.id).inserted }
    }
}

// MARK: - Reading it

extension Match {
    /// "New Zealand", or "New Zealand, 2nd innings" once they have batted twice.
    func inningsName(_ number: Int, side: Int) -> String {
        let name = self.side(side)?.name ?? "Innings \(number)"
        let earlier = cricket?.innings.filter { $0.side == side && $0.number < number }.count ?? 0
        return earlier > 0 ? "\(name), 2nd innings" : name
    }
}
