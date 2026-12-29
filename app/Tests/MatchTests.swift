import Foundation

// The models, the alert rules and the demo script, without the app around
// them. Arguments: the bundled catalog, then any published files to try.
@main
@MainActor
struct MatchTests {
    static let goal = event("goal", level: 1, celebrate: true)
    static let football = Sport(
        id: "football", name: "Football", icon: "soccerball", follow: "teams", poll: 15, multiDay: false,
        events: [goal, event("yellow", level: 3), event("start", level: 2), event("end", level: 1, celebrate: true), event("undone", level: 1)],
        leagues: []
    )

    static func event(_ type: String, level: Int, celebrate: Bool = false) -> EventType {
        EventType(type: type, label: type, icon: "star", color: "green", level: level, celebrate: celebrate, history: true)
    }

    static func moment(_ id: String, _ type: String = "goal", side: Int? = 0, seenAt: Int, struck: Bool = false) -> Moment {
        Moment(id: id, type: type, title: "Goal", detail: nil, side: side, at: "12′", score: "1–0", seenAt: seenAt, struck: struck)
    }

    static func match(_ moments: [Moment] = [], light: [Int] = []) -> Match {
        func side(_ name: String, _ id: Int) -> Match.Side {
            Match.Side(name: name, short: name, logo: nil, score: "0", detail: nil, won: false, position: nil, follow: [id])
        }
        return Match(id: 7, sport: "football", leagueId: 39, league: "League", title: nil, stage: nil,
                     startsAt: Date(timeIntervalSince1970: 1_000), timeConfirmed: true, status: .live, statusText: "12′", note: nil,
                     layout: .versus, sides: [side("A", 1), side("B", 2)], follow: [], followLight: light, moments: moments)
    }

    // MARK: Decoding

    static let wire = """
    {"id":1,"sport":"football","leagueId":39,"league":"League","title":null,"stage":null,"startsAt":"2026-10-04T12:00:00.000Z",
     "timeConfirmed":true,"status":"live","statusText":"12′","note":null,"layout":"versus",
     "sides":[{"name":"A","short":"A","logo":null,"score":"1","detail":null,"won":false,"position":null,"follow":[1]},
              {"name":"B","short":"B","logo":null,"score":"0","detail":null,"won":false,"position":null,"follow":[2]}],
     "follow":[],"followLight":[],"moments":[{"id":"g1","type":"goal","title":"Goal","detail":null,"side":0,"at":"9′","score":"1–0","seenAt":5}]}
    """

    static func decode(_ change: (inout [String: Any]) -> Void) throws -> MatchFile {
        var object = try JSONSerialization.jsonObject(with: Data(wire.utf8)) as! [String: Any]
        change(&object)
        let good = try JSONSerialization.jsonObject(with: Data(wire.utf8)) as! [String: Any]
        var other = good
        other["id"] = 2
        let file: [String: Any] = ["version": 2, "updatedAt": 5, "matches": [object, other]]
        return try JSONDecoder().decode(MatchFile.self, from: JSONSerialization.data(withJSONObject: file))
    }

    static func decoding() throws {
        let file = try decode { _ in }
        precondition(file.matches.count == 2 && file.rejected == 0 && file.matches[0].moments.count == 1)
        // What the app saves is what it can read back.
        let again = try JSONDecoder().decode(Match.self, from: JSONEncoder().encode(file.matches[0]))
        precondition(again.startsAt == file.matches[0].startsAt && again.moments[0].id == "g1")

        // One bad match is left out; the rest of the file still counts.
        for (field, value) in [("id", -1), ("startsAt", "soon"), ("status", "exploded"), ("layout", "cube"), ("sides", [])] as [(String, Any)] {
            let file = try decode { $0[field] = value }
            precondition(file.matches.map(\.id) == [2] && file.rejected == 1, field)
        }
        let repeated = try decode { $0["id"] = 2 }
        precondition(repeated.matches.count == 1)

        // Nothing in it can be big enough to break the layout.
        let long = String(repeating: "x", count: 5_000)
        let clipped = try decode {
            $0["league"] = long; $0["note"] = long; $0["statusText"] = long; $0["title"] = long
            $0["follow"] = Array(1 ... 500)
            $0["moments"] = (0 ..< 900).map { ["id": "\($0 / 2)", "type": "goal", "title": long, "detail": long, "side": 9] as [String: Any] }
        }.matches[0]
        precondition(clipped.league.count <= 81 && clipped.note!.count <= 241 && clipped.statusText!.count <= 25 && clipped.follow.count == 16)
        precondition(clipped.moments.count <= Match.maxMoments && Set(clipped.moments.map(\.id)).count == clipped.moments.count)
        precondition(clipped.side(clipped.moments[0].side) == nil, "a side that isn't there")

        do {
            _ = try JSONDecoder().decode(MatchFile.self, from: Data(#"{"version":3,"updatedAt":5,"matches":[]}"#.utf8))
            preconditionFailure("unknown version accepted")
        } catch DecodingError.dataCorrupted {}
    }

    // MARK: Cricket

    static let over: [String: Any] = ["id": "2.1", "side": 1, "innings": 2, "number": 1, "bowler": "Rae", "runs": 5, "score": "5/1", "balls": ["4", "W", "1wd"], "outs": ["x"]]

    static func cricket() throws {
        func card(_ value: Any) throws -> CricketCard? { try decode { $0["cricket"] = value }.matches.first { $0.id == 1 }!.cricket }
        // It's extra: a bad one leaves the match and its score alone.
        for nothing in [NSNull(), "nonsense", ["innings": [], "now": NSNull(), "overs": []], ["innings": 5, "overs": []]] as [Any] {
            let read = try card(nothing)
            precondition(read == nil, "\(nothing)")
        }
        let long = String(repeating: "x", count: 5_000)
        var big = over
        big["balls"] = Array(repeating: long, count: 500); big["outs"] = Array(repeating: long, count: 500); big["bowler"] = long
        let read = try card(["innings": [], "overs": [over, over, big.merging(["id": "2.2"]) { $1 }]] as [String: Any])!
        precondition(read.overs.map(\.id) == ["2.1", "2.2"], "an over listed twice")
        precondition(read.overs[1].balls.count == 24 && read.overs[1].balls[0].count <= 5 && read.overs[1].outs.count == 6 && read.overs[1].bowler!.count <= 60)

        let saved = try JSONDecoder().decode(CricketCard.self, from: JSONEncoder().encode(DemoCricket.at43))
        precondition(saved == DemoCricket.at43, "what the app saves is what it can read back")

        // The demo's figures add up.
        func balls(_ overs: String) -> Int { let p = overs.split(separator: ".").map { Int($0)! }; return p[0] * 6 + (p.count > 1 ? p[1] : 0) }
        for card in DemoCricket.all {
            for innings in card.innings {
                let score = innings.score.split(separator: "/").map { Int($0)! }, out = innings.batting.filter { $0.out != nil }.count
                precondition(innings.batting.reduce(innings.extras!) { $0 + $1.runs } == score[0], "\(innings.score): runs")
                precondition(innings.batting.reduce(0) { $0 + $1.balls } == balls(innings.overs!), "\(innings.score): balls faced")
                precondition(innings.bowling.reduce(0) { $0 + balls($1.overs) } == balls(innings.overs!), "\(innings.score): balls bowled")
                precondition(out == (score.count > 1 ? score[1] : 10) && innings.falls.count == out, "\(innings.score): wickets")
            }
            for (a, b) in zip(card.overs, card.overs.dropFirst()) {
                precondition(Int(a.score.split(separator: "/")[0])! + b.runs == Int(b.score.split(separator: "/")[0])!, "over \(b.number)")
            }
            precondition(card.overs.last!.score == card.innings.last!.score)
        }
        // Only the over being bowled has balls to come.
        precondition(DemoCricket.at42.overs.map(DemoCricket.at42.ballsLeft).suffix(2) == [0, 5])
        for card in [DemoCricket.at43, DemoCricket.at45, DemoCricket.over] { precondition(card.overs.allSatisfy { card.ballsLeft(in: $0) == 0 }) }
        precondition(DemoCricket.at45.now!.batters[0].strikeRate == "90.1" && DemoCricket.over.innings[1].bowling[3].economy == "6.53")
    }

    // MARK: Alerts

    static func tracking() {
        let now = Date(timeIntervalSince1970: 10_000)
        var tracker = MomentTracker()
        // What had happened before the first look isn't news.
        precondition(tracker.news(in: match([moment("a", seenAt: 9_999)]), now: now).isEmpty)
        let two = match([moment("a", seenAt: 9_999), moment("b", seenAt: 9_999)])
        precondition(tracker.news(in: two, now: now).map(\.id) == ["b"])
        precondition(tracker.news(in: two, now: now).isEmpty, "told twice")
        // A moment that drops out of the file and comes back is still known.
        _ = tracker.news(in: match(), now: now)
        precondition(tracker.news(in: two, now: now).isEmpty, "told again")
        // Old, taken back, or unknown when: history.
        precondition(tracker.news(in: match([moment("c", seenAt: 9_000), moment("d", seenAt: 9_999, struck: true), moment("e", seenAt: 0)]), now: now).isEmpty)
        precondition(tracker.news(in: match((0 ..< 50).map { moment("n\($0)", seenAt: 9_999) }), now: now).count == MomentTracker.maxAtOnce)
        tracker.forget(except: [])
        precondition(tracker.news(in: two, now: now).isEmpty, "a forgotten match starts silent")
    }

    static func alerting() {
        let scored = moment("a", seenAt: 1)
        func alert(_ moment: Moment, _ followed: Set<Int>, light: [Int] = []) -> MatchAlert? {
            MatchAlert(match: match([moment], light: light), moment: moment, sport: football, followed: followed)
        }
        precondition(alert(scored, [1])?.celebrates == true)
        precondition(alert(scored, [2])?.celebrates == false, "confetti for the other side")
        precondition(alert(scored, [3]) == nil)
        precondition(alert(moment("x", "unheard-of", seenAt: 1), [1]) == nil)
        // Following a tournament brings results, not every set.
        precondition(alert(scored, [9], light: [9]) == nil)
        precondition(alert(moment("x", "end", seenAt: 1), [9], light: [9])?.key == "football.end")

        var settings = PrefSettings()
        func on(_ type: String) -> Bool { settings.alerts(on: football.event(type)!, in: "football") }
        precondition(["goal", "yellow", "start", "end"].allSatisfy(on), "everything starts on")
        settings.setAlerts(false, for: football.event("yellow")!, in: "football")
        precondition(!on("yellow") && on("goal"), "one event is switched off, and only that one")
        precondition(settings.alerts(on: football.event("yellow")!, in: "rugby-union"), "in that sport only")
        settings.setAlerts(true, for: football.event("yellow")!, in: "football")
        precondition(on("yellow") && settings.alertChoices == nil, "nothing is kept once it's all on again")
    }

    // MARK: Files

    static func demo(_ index: CatalogIndex) {
        let matches = Dictionary(uniqueKeysWithValues: DemoScript.matches.map { ($0.id, $0) })
        for id in DemoScript.followed { precondition(index.team(id) != nil, "demo follows \(id), not in the catalog") }
        for match in DemoScript.matches {
            precondition(match.id < 1_000_000_000, "demo id could be a real match")
            precondition(index.sport(match.sport) != nil && [0, 2].contains(match.sides.count))
            let ids = match.sides.compactMap(\.team) + [match.competition].compactMap { $0 }
            for id in ids { precondition(index.sportId(ofTeam: id) == match.sport, "\(match.id): \(id) isn't in \(match.sport)") }
            precondition(!Set(ids).isDisjoint(with: DemoScript.followed), "\(match.id): nobody follows it")
        }
        precondition(Set(DemoScript.matches.map(\.sport)) == Set(index.sports.map(\.id)), "a sport is missing from the demo")
        for beat in DemoScript.beats {
            let match = matches[beat.match]!
            if let moment = beat.moment {
                precondition(index.sport(match.sport)!.event(moment.type) != nil, "\(match.sport) has no \(moment.type)")
            }
            precondition((beat.scores?.count ?? 2) == 2 && (beat.details?.count ?? 2) == 2)
        }
    }

    static func main() throws {
        try decoding()
        try cricket()
        tracking()
        alerting()
        let paths = CommandLine.arguments.dropFirst()
        let catalog = try JSONDecoder().decode(Catalog.self, from: Data(contentsOf: URL(fileURLWithPath: paths.first!))).validated()
        demo(CatalogIndex(catalog))
        var count = 0
        for path in paths.dropFirst() {
            let file = try JSONDecoder().decode(MatchFile.self, from: Data(contentsOf: URL(fileURLWithPath: path)))
            precondition(file.rejected == 0, "\(path): \(file.rejected) rejected")
            for match in file.matches {
                count += 1
                for moment in match.moments {
                    precondition(catalog.sports.first { $0.id == match.sport }?.event(moment.type) != nil, "\(match.sport) \(moment.type)")
                }
            }
        }
        if count > 0 { print("\(count) published matches read") }
        print("Match checks passed: decoding, cricket, alerts, the bundled catalog and the demo")
    }
}
