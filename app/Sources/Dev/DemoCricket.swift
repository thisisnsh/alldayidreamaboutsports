import Foundation

/// The demo's Australia v India chase, ball by ball. The figures add up: change
/// an over and the batters, the bowlers and the totals have to follow, which
/// `Tests/MatchTests.swift` checks.
@MainActor
enum DemoCricket {
    /// The chase as each beat of `DemoScript` leaves it.
    static let at42 = chase(
        "241/4", "42.1", kohli: (93, 103, 8, 1), next: ("Hardik Pandya", 4, 6, 0, 0), strike: 0,
        starc: ("7.1", 33, 1), hazlewood: ("8", 1, 41), zampa: ("8", 47), bowling: "Mitchell Starc",
        stand: "9 (9)", rate: "5.72", needed: "6.00", overs: 4, last: 1
    )
    static let at43 = chase(
        "246/5", "43", kohli: (98, 106, 9, 1), next: ("Ravindra Jadeja", 0, 0, 0, 0), strike: nil,
        starc: ("8", 38, 2), hazlewood: ("8", 1, 41), zampa: ("8", 47), bowling: "Mitchell Starc",
        stand: "0 (0)", rate: "5.72", needed: "6.00", overs: 5
    )
    static let at45 = chase(
        "262/5", "45", kohli: (100, 111, 9, 1), next: ("Ravindra Jadeja", 14, 7, 3, 0), strike: 0,
        starc: ("8", 38, 2), hazlewood: ("9", 1, 47), zampa: ("9", 57), bowling: "Adam Zampa",
        stand: "16 (12)", rate: "5.82", needed: "5.20", overs: 7
    )
    static let over = chase(
        "289/5", "48.3", kohli: (121, 126, 12, 1), next: ("Ravindra Jadeja", 20, 13, 3, 0), strike: nil,
        starc: ("10", 55, 2), hazlewood: ("10", 1, 52), zampa: ("9.3", 62), bowling: nil,
        stand: nil, rate: nil, needed: nil, overs: 11
    )

    static let all = [at42, at43, at45, over]

    private static let australia = CricketCard.Innings(
        side: 0, number: 1, score: "287", overs: "49.4", extras: 10,
        batting: [
            bat("Travis Head", 62, 51, 8, 2, "c Gill b Siraj"), bat("Mitchell Marsh", 28, 33, 4, 1, "b Bumrah"),
            bat("Steven Smith", 74, 88, 7, 0, "c †Rahul b Jadeja"), bat("Marnus Labuschagne", 31, 40, 2, 0, "lbw b Kuldeep"),
            bat("Josh Inglis", 22, 21, 2, 1, "c Kohli b Kuldeep"), bat("Alex Carey", 29, 30, 3, 0, "run out (Jadeja)"),
            bat("Cooper Connolly", 14, 12, 1, 1, "b Bumrah"), bat("Pat Cummins", 9, 10, 1, 0, "c Iyer b Siraj"),
            bat("Mitchell Starc", 6, 7, 1, 0, "b Bumrah"), bat("Adam Zampa", 2, 4, 0, 0, nil),
            bat("Josh Hazlewood", 0, 2, 0, 0, "b Siraj"),
        ],
        bowling: [
            bowl("Jasprit Bumrah", "10", 1, 44, 3), bowl("Mohammed Siraj", "9.4", 0, 61, 3), bowl("Hardik Pandya", "10", 0, 71, 0),
            bowl("Ravindra Jadeja", "10", 0, 48, 1), bowl("Kuldeep Yadav", "10", 0, 57, 2),
        ],
        falls: [
            fall("71/1", "Mitchell Marsh", "11.2"), fall("104/2", "Travis Head", "17.5"), fall("178/3", "Marnus Labuschagne", "31.4"),
            fall("214/4", "Josh Inglis", "37.6"), fall("231/5", "Steven Smith", "41.1"), fall("258/6", "Cooper Connolly", "44.5"),
            fall("271/7", "Pat Cummins", "47.1"), fall("281/8", "Mitchell Starc", "48.4"), fall("285/9", "Alex Carey", "49.2"),
            fall("287/10", "Josh Hazlewood", "49.4"),
        ]
    )

    private static let outs = [
        bat("Rohit Sharma", 41, 36, 5, 2, "c Smith b Hazlewood"), bat("Shubman Gill", 47, 59, 5, 0, "c †Carey b Cummins"),
        bat("Shreyas Iyer", 19, 24, 2, 0, "lbw b Zampa"), bat("KL Rahul", 22, 25, 2, 0, "c †Carey b Starc"),
        bat("Hardik Pandya", 4, 8, 0, 0, "c Cummins b Starc"),
    ]
    private static let falls = [
        fall("74/1", "Rohit Sharma", "12.3"), fall("113/2", "Shreyas Iyer", "20.5"), fall("198/3", "Shubman Gill", "36.2"),
        fall("232/4", "KL Rahul", "40.4"), fall("246/5", "Hardik Pandya", "42.6"),
    ]
    /// Everything from the 39th over on.
    private static let overs = [
        over(39, "Cummins", "221/3", "1 4 0 1 1 0", ["Kohli 80 (94)", "Rahul 19 (21)"]),
        over(40, "Zampa", "229/3", "2 1 1 0 4 0", ["Kohli 87 (99)", "Rahul 20 (22)"]),
        over(41, "Starc", "233/4", "1 2 0 W 0 1", ["Pandya 1 (2)", "Kohli 88 (100)"], out: "KL Rahul 22 (25), c †Carey b Starc"),
        over(42, "Zampa", "240/4", "1 4 1 0 1 0", ["Kohli 93 (103)", "Pandya 3 (5)"]),
        over(43, "Starc", "246/5", "1 0 4 1 0 W", ["Kohli 98 (106)"], out: "Hardik Pandya 4 (8), c Cummins b Starc"),
        over(44, "Hazlewood", "252/5", "1 4 1 0 0 0", ["Kohli 99 (110)", "Jadeja 5 (2)"]),
        over(45, "Zampa", "262/5", "1 1 4 0 4 0", ["Jadeja 14 (7)", "Kohli 100 (111)"]),
        over(46, "Starc", "271/5", "1 1 0 4 1 2", ["Jadeja 17 (9)", "Kohli 106 (115)"]),
        over(47, "Hazlewood", "276/5", "0 1 1 2 0 1", ["Kohli 110 (120)", "Jadeja 18 (10)"]),
        over(48, "Starc", "284/5", "4 1 0 1 2 0", ["Kohli 117 (124)", "Jadeja 19 (12)"]),
        over(49, "Zampa", "289/5", "1 0 4", ["Kohli 121 (126)", "Jadeja 20 (13)"]),
    ]

    private typealias AtBat = (runs: Int, balls: Int, fours: Int, sixes: Int)

    private static func chase(
        _ score: String, _ bowled: String, kohli: AtBat, next: (String, Int, Int, Int, Int), strike: Int?,
        starc: (String, Int, Int), hazlewood: (String, Int, Int), zampa: (String, Int), bowling: String?,
        stand: String?, rate: String?, needed: String?, overs count: Int, last: Int? = nil
    ) -> CricketCard {
        let wickets = Int(score.split(separator: "/")[1])!
        let middle = [bat("Virat Kohli", kohli.runs, kohli.balls, kohli.fours, kohli.sixes, nil), bat(next.0, next.1, next.2, next.3, next.4, nil)]
        let bowlers = [
            bowl("Mitchell Starc", starc.0, 0, starc.1, starc.2), bowl("Josh Hazlewood", hazlewood.0, hazlewood.1, hazlewood.2, 1),
            bowl("Pat Cummins", "10", 0, 54, 1), bowl("Adam Zampa", zampa.0, 0, zampa.1, 1), bowl("Travis Head", "9", 0, 56, 0),
        ]
        let gone = Array(outs.prefix(wickets))
        var recent = Array(overs.prefix(count))
        // The over being bowled, as far as it has got.
        if let last {
            let next = overs[count]
            let balls = Array(next.balls.prefix(last))
            recent.append(CricketCard.Over(id: next.id, side: 1, innings: 2, number: next.number, bowler: next.bowler,
                                           runs: balls.reduce(0) { $0 + (Int($1) ?? 0) }, score: score, balls: balls,
                                           batters: middle.map { "\($0.name.split(separator: " ").last!) \($0.runs) (\($0.balls))" }, outs: []))
        }
        return CricketCard(
            innings: [australia, CricketCard.Innings(
                side: 1, number: 2, score: score, overs: bowled, extras: 15,
                batting: Array(gone.prefix(2)) + [middle[0]] + Array(gone.dropFirst(2)) + [middle[1]], bowling: bowlers, falls: Array(falls.prefix(wickets))
            )],
            now: bowling == nil ? nil : CricketCard.Now(
                batters: middle.enumerated().map { index, b in
                    CricketCard.Batter(name: b.name, runs: b.runs, balls: b.balls, fours: b.fours, sixes: b.sixes, out: nil, strike: index == strike)
                },
                bowler: bowlers.first { $0.name == bowling }, stand: stand,
                lastOut: gone.last.map { "\($0.name) \($0.runs) (\($0.balls)), \($0.out!)" }, rate: rate, needed: needed
            ),
            overs: recent
        )
    }

    private static func bat(_ name: String, _ runs: Int, _ balls: Int, _ fours: Int, _ sixes: Int, _ out: String?) -> CricketCard.Batter {
        CricketCard.Batter(name: name, runs: runs, balls: balls, fours: fours, sixes: sixes, out: out, strike: nil)
    }

    private static func bowl(_ name: String, _ overs: String, _ maidens: Int, _ runs: Int, _ wickets: Int) -> CricketCard.Bowler {
        CricketCard.Bowler(name: name, overs: overs, maidens: maidens, runs: runs, wickets: wickets)
    }

    private static func fall(_ score: String, _ name: String, _ over: String) -> CricketCard.Fall {
        CricketCard.Fall(score: score, name: name, over: over)
    }

    private static func over(_ number: Int, _ bowler: String, _ score: String, _ balls: String, _ batters: [String], out: String? = nil) -> CricketCard.Over {
        let balls = balls.split(separator: " ").map(String.init)
        return CricketCard.Over(id: "2.\(number)", side: 1, innings: 2, number: number, bowler: bowler, runs: balls.reduce(0) { $0 + (Int($1) ?? 0) },
                                score: score, balls: balls, batters: batters, outs: out.map { [$0] } ?? [])
    }
}
