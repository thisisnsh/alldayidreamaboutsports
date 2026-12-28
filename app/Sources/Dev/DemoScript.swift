import Foundation

// ╔══════════════════════════════════════════════════════════════════════╗
// ║  DEMO SCRIPT — a made-up day of sport, the same every run. Edit the   ║
// ║  beats below, ⌘R, and the SAME events fire at the SAME seconds.       ║
// ║  No build plays it by itself. Tap the version in Settings five times  ║
// ║  (DemoMode). DemoEngine sends each beat through the same code real    ║
// ║  scores take, so what you see is what a real match looks like.        ║
// ║                                                                       ║
// ║  All 13 sports, all INVENTED. When the demo starts:                   ║
// ║    Yesterday  Bayern v Leverkusen · Yankees v Dodgers · a UFC fight   ║
// ║    Today      Liverpool v Man United, Ireland v England (finished)    ║
// ║               Man City v Arsenal, Real Madrid v Barcelona, India v    ║
// ║               Australia, Lakers v Celtics, Chiefs v Bills, Sinner v   ║
// ║               Alcaraz, a Grand Prix and a golf tournament (live)      ║
// ║               Bruins v Maple Leafs (starts ~30s into the show)        ║
// ║               Storm v Broncos (later today)                           ║
// ║    Tomorrow   Chelsea v Tottenham · Collingwood v Carlton             ║
// ║  Then ~4 minutes of goals, wickets, touchdowns and results.           ║
// ╚══════════════════════════════════════════════════════════════════════╝

/// When a demo match starts, relative to when the demo does, so live ones
/// started a plausible while ago and scheduled ones are still ahead.
enum DemoStart {
    /// Today, this many minutes from now, kept inside today.
    case today(minutes: Int)
    /// Days from today at a fixed hour.
    case day(Int, hour: Int)

    func date(from now: Date) -> Date {
        let calendar = Calendar.current
        let today = calendar.startOfDay(for: now)
        switch self {
        case let .today(minutes):
            // Whole quarter hours, like a real schedule.
            let quarter: TimeInterval = 15 * 60
            let anchor = (now.timeIntervalSinceReferenceDate / quarter).rounded(.down) * quarter
            let date = Date(timeIntervalSinceReferenceDate: anchor + Double(minutes) * 60)
            return min(max(date, today), today.addingTimeInterval(24 * 60 * 60 - quarter))
        case let .day(offset, hour):
            let day = calendar.date(byAdding: .day, value: offset, to: today) ?? today
            return calendar.date(bySettingHour: hour, minute: 0, second: 0, of: day) ?? day
        }
    }
}

struct DemoSide {
    /// A real id from the catalog, which is where the badge comes from.
    var team: Int?
    let name: String
    let short: String
    init(_ team: Int?, _ name: String, _ short: String) { self.team = team; self.name = name; self.short = short }
}

struct DemoMatch {
    /// Below anything a real match can have.
    let id: Int
    let sport: String
    let league: String
    var title: String?
    var stage: String?
    let start: DemoStart
    var sides: [DemoSide] = []
    /// Set for a race or a tournament: following the whole competition.
    var competition: Int?
}

/// What happened at one beat, as the timeline and the pill tell it.
struct DemoMoment {
    let type: String
    let title: String
    var detail: String?
    var side: Int?
    /// Carries the match clock, like a goal does and a full-time doesn't.
    var timed = false
}

/// One step of the show: the match as it now stands, plus what happened.
/// Anything left out stays as it was.
struct DemoBeat {
    /// Seconds after the demo starts. 0 = how the board looks when it opens;
    /// those never alert.
    let at: Double
    let match: Int
    var status: Match.Status = .live
    var clock: String?
    var scores: [String?]?
    var details: [String?]?
    var note: String?
    /// The top of a race or tournament: code, name, score.
    var leaders: [(String, String, String?)]?
    var winner: Int?
    var moment: DemoMoment?
    /// Takes back this side's last score.
    var strikes: Int?
    /// The scorecard and the overs so far.
    var cricket: CricketCard?
}

@MainActor
enum DemoScript {
    /// One thing to follow per match below, by catalog id.
    static let followed = [
        1_872_712_903, 1_876_023_871, 2_708_483_378, 4_960_283_440, 10_697_438_305, 3_627_355_630, 518_994_649_801,
        520_519_722_173, 14_720_764_301, 1_968_577_008, 15_985_382_420, 1_886_602_131, 13_818_041_468, 519_844_362_006,
        16_315_843_471, 1_882_861_004, 17_573_800_595,
    ]

    private enum ID {
        static let bayern = 9_900_001, yankees = 9_900_002, fight = 9_900_003
        static let liverpool = 9_900_004, ireland = 9_900_005
        static let city = 9_900_006, madrid = 9_900_007, india = 9_900_008, lakers = 9_900_009, chiefs = 9_900_010
        static let sinner = 9_900_011, race = 9_900_012, golf = 9_900_013
        static let bruins = 9_900_014, storm = 9_900_015
        static let chelsea = 9_900_016, collingwood = 9_900_017
    }

    static let matches: [DemoMatch] = [
        DemoMatch(id: ID.bayern, sport: "football", league: "Bundesliga", start: .day(-1, hour: 18),
                  sides: [DemoSide(1_886_602_131, "Bayern Munich", "MUN"), DemoSide(1_770_367_649, "Leverkusen", "B04")]),
        DemoMatch(id: ID.yankees, sport: "baseball", league: "MLB", start: .day(-1, hour: 19),
                  sides: [DemoSide(13_818_041_468, "Yankees", "NYY"), DemoSide(13_347_870_846, "Dodgers", "LAD")]),
        DemoMatch(id: ID.fight, sport: "mma", league: "UFC", title: "UFC Fight Night", stage: "Main event", start: .day(-1, hour: 22),
                  sides: [DemoSide(nil, "Marco Reyes", "REY"), DemoSide(nil, "Dan Holt", "HOL")], competition: 519_844_362_006),

        DemoMatch(id: ID.liverpool, sport: "football", league: "Premier League", start: .today(minutes: -180),
                  sides: [DemoSide(1_968_577_008, "Liverpool", "LIV"), DemoSide(1_933_550_451, "Man United", "MAN")]),
        DemoMatch(id: ID.ireland, sport: "rugby-union", league: "Six Nations", start: .today(minutes: -150),
                  sides: [DemoSide(15_985_382_420, "Ireland", "IRE"), DemoSide(15_435_099_044, "England", "ENG")]),

        DemoMatch(id: ID.city, sport: "football", league: "Premier League", start: .today(minutes: -60),
                  sides: [DemoSide(1_872_712_903, "Man City", "MNC"), DemoSide(1_330_854_256, "Arsenal", "ARS")]),
        DemoMatch(id: ID.india, sport: "cricket", league: "International", stage: "3rd ODI", start: .today(minutes: -400),
                  sides: [DemoSide(2_439_551_144, "Australia", "AUS"), DemoSide(2_708_483_378, "India", "IND")]),
        DemoMatch(id: ID.lakers, sport: "basketball", league: "NBA", start: .today(minutes: -120),
                  sides: [DemoSide(4_960_283_440, "Lakers", "LAL"), DemoSide(4_536_787_031, "Celtics", "BOS")]),
        DemoMatch(id: ID.chiefs, sport: "american-football", league: "NFL", start: .today(minutes: -75),
                  sides: [DemoSide(10_697_438_305, "Chiefs", "KC"), DemoSide(10_774_143_881, "Bills", "BUF")]),
        DemoMatch(id: ID.sinner, sport: "tennis", league: "Australian Open", stage: "Men's Singles · Semifinal", start: .today(minutes: -105),
                  sides: [DemoSide(3_627_355_630, "J. Sinner", "SIN"), DemoSide(3_306_723_347, "C. Alcaraz", "ALC")]),
        DemoMatch(id: ID.madrid, sport: "football", league: "La Liga", start: .today(minutes: -30),
                  sides: [DemoSide(1_876_023_871, "Real Madrid", "RMA"), DemoSide(1_342_668_350, "Barcelona", "BAR")]),
        DemoMatch(id: ID.race, sport: "racing", league: "Formula 1", title: "British Grand Prix", stage: "Race", start: .today(minutes: -45),
                  competition: 518_994_649_801),
        DemoMatch(id: ID.golf, sport: "golf", league: "PGA Tour", title: "The Players Championship", stage: "Round 4", start: .today(minutes: -300),
                  competition: 520_519_722_173),
        DemoMatch(id: ID.bruins, sport: "hockey", league: "NHL", start: .today(minutes: 15),
                  sides: [DemoSide(14_720_764_301, "Bruins", "BOS"), DemoSide(14_138_356_386, "Maple Leafs", "TOR")]),
        DemoMatch(id: ID.storm, sport: "rugby-league", league: "NRL", start: .today(minutes: 150),
                  sides: [DemoSide(16_315_843_471, "Storm", "MEL"), DemoSide(16_895_283_987, "Broncos", "BRI")]),

        DemoMatch(id: ID.chelsea, sport: "football", league: "Premier League", start: .day(1, hour: 17),
                  sides: [DemoSide(1_882_861_004, "Chelsea", "CHE"), DemoSide(1_775_033_353, "Tottenham", "TOT")]),
        DemoMatch(id: ID.collingwood, sport: "australian-football", league: "AFL", start: .day(1, hour: 19),
                  sides: [DemoSide(17_573_800_595, "Collingwood", "COLL"), DemoSide(17_671_659_431, "Carlton", "CARL")]),
    ]

    // MARK: Beats

    private static func scored(_ type: String, _ title: String, _ who: String, _ side: Int) -> DemoMoment {
        DemoMoment(type: type, title: title, detail: who, side: side, timed: true)
    }

    private static func goal(_ who: String, _ side: Int) -> DemoMoment { scored("goal", "Goal", who, side) }

    // Beats play in `at` order wherever they sit here, so each match's story
    // stays together. Matches without any never start.
    static let beats: [DemoBeat] = [
        // ── Yesterday
        DemoBeat(at: 0, match: ID.bayern, clock: "8′", scores: ["1", "0"], moment: goal("Harry Kane", 0)),
        DemoBeat(at: 0, match: ID.bayern, clock: "29′", scores: ["1", "1"], moment: goal("Patrik Schick", 1)),
        DemoBeat(at: 0, match: ID.bayern, clock: "61′", scores: ["2", "1"], moment: goal("Michael Olise", 0)),
        DemoBeat(at: 0, match: ID.bayern, clock: "79′", scores: ["3", "1"], moment: goal("Jamal Musiala", 0)),
        DemoBeat(at: 0, match: ID.bayern, status: .finished, clock: "FT", winner: 0),
        DemoBeat(at: 0, match: ID.yankees, clock: "3rd", scores: ["2", "0"], moment: scored("homerun", "Home run", "Aaron Judge", 0)),
        DemoBeat(at: 0, match: ID.yankees, clock: "6th", scores: ["2", "3"], moment: scored("homerun", "Home run", "Freddie Freeman", 1)),
        DemoBeat(at: 0, match: ID.yankees, clock: "8th", scores: ["5", "3"], moment: scored("homerun", "Home run", "Jazz Chisholm Jr.", 0)),
        DemoBeat(at: 0, match: ID.yankees, status: .finished, clock: "Final", winner: 0),
        DemoBeat(at: 0, match: ID.fight, status: .finished, clock: "Final", scores: ["W", "L"], note: "Decision · Round 3", winner: 0),

        // ── Earlier today
        DemoBeat(at: 0, match: ID.liverpool, clock: "14′", scores: ["1", "0"], moment: goal("Mohamed Salah", 0)),
        DemoBeat(at: 0, match: ID.liverpool, clock: "39′", moment: scored("yellow", "Yellow card", "Casemiro", 1)),
        DemoBeat(at: 0, match: ID.liverpool, clock: "53′", scores: ["1", "1"], moment: scored("goal", "Penalty goal", "Bruno Fernandes", 1)),
        DemoBeat(at: 0, match: ID.liverpool, clock: "81′", scores: ["2", "1"], moment: goal("Florian Wirtz", 0)),
        DemoBeat(at: 0, match: ID.liverpool, status: .finished, clock: "FT", winner: 0),
        DemoBeat(at: 0, match: ID.ireland, clock: "17′", scores: ["7", "0"], moment: scored("try", "Try", "James Lowe", 0)),
        DemoBeat(at: 0, match: ID.ireland, clock: "33′", scores: ["7", "7"], moment: scored("try", "Try", "Tommy Freeman", 1)),
        DemoBeat(at: 0, match: ID.ireland, clock: "58′", scores: ["14", "10"], moment: scored("try", "Try", "Caelan Doris", 0)),
        DemoBeat(at: 0, match: ID.ireland, status: .finished, clock: "FT", scores: ["24", "17"], winner: 0),

        // ── Man City v Arsenal: opens 0–1, second half
        DemoBeat(at: 0, match: ID.city, clock: "12′", scores: ["0", "1"], moment: goal("Bukayo Saka", 1)),
        DemoBeat(at: 0, match: ID.city, clock: "29′", moment: scored("yellow", "Yellow card", "Rodri", 0)),
        DemoBeat(at: 0, match: ID.city, clock: "56′"),
        DemoBeat(at: 5, match: ID.city, clock: "58′", scores: ["1", "1"], moment: goal("Erling Haaland", 0)),
        DemoBeat(at: 62, match: ID.city, clock: "67′", moment: scored("sub", "Substitution", "Phil Foden on, Omar Marmoush off", 0)),
        DemoBeat(at: 78, match: ID.city, clock: "71′", moment: scored("var", "VAR: penalty confirmed", "Erling Haaland", 0)),
        DemoBeat(at: 86, match: ID.city, clock: "73′", scores: ["2", "1"], moment: scored("goal", "Penalty goal", "Erling Haaland", 0)),
        DemoBeat(at: 118, match: ID.city, clock: "78′", scores: ["2", "2"], moment: goal("Martin Ødegaard", 1)),
        DemoBeat(at: 127, match: ID.city, clock: "79′", scores: ["2", "1"],
                 moment: DemoMoment(type: "undone", title: "Goal disallowed", side: 1, timed: true), strikes: 1),
        DemoBeat(at: 150, match: ID.city, clock: "86′", moment: scored("red", "Red card", "Gabriel Magalhães", 1)),
        DemoBeat(at: 188, match: ID.city, status: .finished, clock: "FT", winner: 0,
                 moment: DemoMoment(type: "end", title: "Full-time", detail: "Man City win", side: 0)),

        // ── Australia v India: a chase
        DemoBeat(at: 0, match: ID.india, clock: "Live", scores: ["287", nil], moment: DemoMoment(type: "innings", title: "End of innings", detail: "India need 288", side: 0)),
        DemoBeat(at: 0, match: ID.india, scores: ["287", "198/3"], moment: DemoMoment(type: "wicket", title: "Wicket", detail: "Shubman Gill 47 (59), c †Carey b Cummins", side: 1)),
        DemoBeat(at: 0, match: ID.india, scores: ["287", "241/4"], details: [nil, "42.1/50 ov, target 288"], note: "India need 47 runs from 47 balls",
                 cricket: DemoCricket.at42),
        DemoBeat(at: 12, match: ID.india, scores: ["287", "246/5"], details: [nil, "43.0/50 ov, target 288"], note: "India need 42 runs from 42 balls",
                 moment: DemoMoment(type: "wicket", title: "Wicket", detail: "Hardik Pandya 4 (8), c Cummins b Starc", side: 1), cricket: DemoCricket.at43),
        DemoBeat(at: 70, match: ID.india, scores: ["287", "262/5"], details: [nil, "45.0/50 ov, target 288"], note: "India need 26 runs from 30 balls",
                 moment: DemoMoment(type: "hundred", title: "Hundred", detail: "Virat Kohli 100", side: 1), cricket: DemoCricket.at45),
        DemoBeat(at: 172, match: ID.india, status: .finished, clock: "Result", scores: ["287", "289/5"], details: [nil, "48.3/50 ov, target 288"],
                 note: "India won by 5 wickets (with 9 balls remaining)", winner: 1,
                 moment: DemoMoment(type: "end", title: "Result", detail: "India won by 5 wickets", side: 1), cricket: DemoCricket.over),

        // ── Lakers v Celtics: into the fourth quarter
        DemoBeat(at: 0, match: ID.lakers, clock: "HT", scores: ["54", "58"], moment: DemoMoment(type: "half", title: "Half-time")),
        DemoBeat(at: 0, match: ID.lakers, clock: "Q3 0:41", scores: ["81", "84"]),
        DemoBeat(at: 20, match: ID.lakers, clock: "Q4 12:00", scores: ["83", "84"], moment: DemoMoment(type: "period", title: "End of Q3")),
        DemoBeat(at: 54, match: ID.lakers, clock: "Q4 6:30", scores: ["95", "97"]),
        DemoBeat(at: 94, match: ID.lakers, clock: "Q4 1:52", scores: ["104", "105"], moment: DemoMoment(type: "clutch", title: "Close finish", detail: "1:52 left", timed: true)),
        DemoBeat(at: 134, match: ID.lakers, status: .finished, clock: "Final", scores: ["110", "107"], winner: 0,
                 moment: DemoMoment(type: "end", title: "Final score", detail: "Lakers win", side: 0)),

        // ── Chiefs v Bills
        DemoBeat(at: 0, match: ID.chiefs, clock: "Q1 6:18", scores: ["0", "7"], moment: scored("touchdown", "Touchdown", "Josh Allen 4 yd run", 1)),
        DemoBeat(at: 0, match: ID.chiefs, clock: "Q2 9:05", scores: ["3", "7"], moment: scored("fieldgoal", "Field goal", "Harrison Butker 41 yd", 0)),
        DemoBeat(at: 28, match: ID.chiefs, clock: "Q2 3:27", scores: ["10", "7"], moment: scored("touchdown", "Touchdown", "Travis Kelce 12 yd pass", 0)),
        DemoBeat(at: 102, match: ID.chiefs, status: .break, clock: "HT", moment: DemoMoment(type: "half", title: "Half-time")),
        DemoBeat(at: 158, match: ID.chiefs, clock: "Q3 11:40", scores: ["10", "14"], moment: scored("touchdown", "Touchdown", "James Cook 31 yd run", 1)),
        DemoBeat(at: 212, match: ID.chiefs, clock: "Q3 5:02", scores: ["17", "14"], moment: scored("touchdown", "Touchdown", "Xavier Worthy 38 yd pass", 0)),

        // ── Sinner v Alcaraz
        DemoBeat(at: 0, match: ID.sinner, clock: "Set 2", scores: ["1", "0"], details: ["6  3", "4  2"], moment: DemoMoment(type: "set", title: "Set 1", detail: "6–4", side: 0)),
        DemoBeat(at: 0, match: ID.sinner, clock: "Set 3", scores: ["1", "1"], details: ["6  4  5", "4  6  5"], moment: DemoMoment(type: "set", title: "Set 2", detail: "6–4", side: 1)),
        DemoBeat(at: 38, match: ID.sinner, clock: "Set 3", details: ["6  4  6", "4  6  6"], moment: DemoMoment(type: "tiebreak", title: "Tiebreak", detail: "Set 3")),
        DemoBeat(at: 110, match: ID.sinner, clock: "Set 4", scores: ["2", "1"], details: ["6  4  7  0", "4  6  6  0"], moment: DemoMoment(type: "set", title: "Set 3", detail: "7–6", side: 0)),
        DemoBeat(at: 198, match: ID.sinner, status: .finished, clock: "Final", scores: ["3", "1"], details: ["6  4  7  6", "4  6  6  3"], winner: 0,
                 moment: DemoMoment(type: "end", title: "Match result", detail: "J. Sinner wins · 6–4 4–6 7–6 6–3", side: 0)),

        // ── Real Madrid v Barcelona: opens 1–0, first half
        DemoBeat(at: 0, match: ID.madrid, clock: "18′", scores: ["1", "0"], moment: goal("Vinícius Júnior", 0)),
        DemoBeat(at: 0, match: ID.madrid, clock: "31′", moment: scored("yellow", "Yellow card", "Gavi", 1)),
        DemoBeat(at: 46, match: ID.madrid, clock: "38′", scores: ["1", "1"], moment: goal("Lamine Yamal", 1)),
        DemoBeat(at: 142, match: ID.madrid, status: .break, clock: "HT", moment: DemoMoment(type: "half", title: "Half-time")),
        DemoBeat(at: 180, match: ID.madrid, clock: "52′", scores: ["2", "1"], moment: goal("Kylian Mbappé", 0)),
        DemoBeat(at: 228, match: ID.madrid, clock: "60′", scores: ["2", "2"], moment: goal("Robert Lewandowski", 1)),

        // ── The race and the golf
        DemoBeat(at: 0, match: ID.race, clock: "Lap 41", leaders: [
            ("NOR", "L. Norris", nil), ("VER", "M. Verstappen", nil), ("LEC", "C. Leclerc", nil), ("PIA", "O. Piastri", nil),
            ("HAM", "L. Hamilton", nil), ("RUS", "G. Russell", nil),
        ]),
        DemoBeat(at: 80, match: ID.race, clock: "Lap 47", leaders: [
            ("VER", "M. Verstappen", nil), ("NOR", "L. Norris", nil), ("LEC", "C. Leclerc", nil), ("PIA", "O. Piastri", nil),
            ("HAM", "L. Hamilton", nil), ("RUS", "G. Russell", nil),
        ], moment: DemoMoment(type: "lead", title: "New leader", detail: "M. Verstappen", timed: true)),
        DemoBeat(at: 166, match: ID.race, status: .finished, clock: "Final",
                 moment: DemoMoment(type: "end", title: "Race result", detail: "1 M. Verstappen · 2 L. Norris · 3 C. Leclerc")),
        DemoBeat(at: 0, match: ID.golf, clock: "Round 4", leaders: [
            ("SCH", "S. Scheffler", "-14"), ("MCI", "R. McIlroy", "-13"), ("SCH", "X. Schauffele", "-11"), ("MOR", "C. Morikawa", "-10"),
            ("FLE", "T. Fleetwood", "-9"), ("ABE", "L. Åberg", "-9"),
        ]),
        DemoBeat(at: 206, match: ID.golf, clock: "Round 4", leaders: [
            ("MCI", "R. McIlroy", "-15"), ("SCH", "S. Scheffler", "-14"), ("SCH", "X. Schauffele", "-12"), ("MOR", "C. Morikawa", "-10"),
            ("FLE", "T. Fleetwood", "-9"), ("ABE", "L. Åberg", "-9"),
        ], moment: DemoMoment(type: "lead", title: "New leader", detail: "R. McIlroy")),

        // ── Bruins v Maple Leafs starts during the show and is still going
        // when it ends, so there's always something live afterwards.
        DemoBeat(at: 33, match: ID.bruins, clock: "P1 0:00", scores: ["0", "0"], moment: DemoMoment(type: "start", title: "Face-off")),
        DemoBeat(at: 126, match: ID.bruins, clock: "P1 8:14", scores: ["1", "0"], moment: goal("David Pastrnak", 0)),
        DemoBeat(at: 220, match: ID.bruins, clock: "P1 16:39", scores: ["1", "1"], moment: goal("Auston Matthews", 1)),
    ]
}
