import Foundation

// The pages behind the scores, as files that may hold anything. Arguments:
// published tables, teams and matches to try as well.
@main
struct PageTests {
    static func read<T: Decodable>(_ type: T.Type, _ json: String) throws -> T { try JSONDecoder().decode(type, from: Data(json.utf8)) }

    static func refuses<T: Decodable>(_ type: T.Type, _ json: String) -> Bool { (try? read(type, json)) == nil }

    static func tables() throws {
        let page = try read(TablePage.self, """
        {"version":2,"id":5,"sport":"football","name":"League","season":"2026-27","updatedAt":1,
         "tables":[{"name":null,"strong":9,"columns":[{"label":"P","name":"Played"},{"label":"D","name":"Drawn"},{"label":"GD","name":"Goal difference"},{"label":"Pts","name":"Points"}],
           "rows":[{"rank":1,"name":"Arsenal","short":"ARS","logo":null,"team":7,"values":["17","5","+14","38"],"note":1},
                   {"rank":2,"name":"Short row","short":"X","logo":null,"team":8,"values":["17"]},
                   {"rank":"third","name":"Bad","short":"B","logo":null,"team":9,"values":["1","1","1","1"]},
                   {"rank":4,"name":"Leeds","short":"LEE","logo":null,"team":null,"values":["17","5","-3","20"],"note":70}]}],
         "notes":[{"text":7},{"text":"Champions League","kind":"shiny"}],"leaders":[{"name":"Goals","rows":[]}]}
        """)
        let table = page.tables[0]
        // A row with figures missing would sit under the wrong headings.
        precondition(table.rows.map(\.name) == ["Arsenal", "Leeds"] && table.strong == 3 && page.leaders.isEmpty)
        // Rows point into the notes, so a bad note keeps its place.
        precondition(page.notes.count == 2 && page.notes[1].text == "Champions League" && page.notes[1].kind == .mid)
        precondition(page.place(of: 7)?.rank == 1 && page.place(of: 8) == nil)

        // Every column where there's room; the least needed go first, and the points never.
        precondition(table.columns(fitting: 40) == [0, 1, 2, 3])
        precondition(table.columns(fitting: 14) == [0, 2, 3])
        precondition(table.columns(fitting: 1) == [3])
        precondition(refuses(TablePage.self, #"{"version":3,"id":5,"sport":"football","name":"L","tables":[]}"#))
    }

    static func teams() throws {
        func match(_ id: Int, _ day: Int, _ status: String, _ extra: String = "") -> String {
            #"{"id":\#(id),"league":null,"startsAt":"2026-12-\#(day)T15:00:00.000Z","timeConfirmed":true,"status":"\#(status)","home":true,"opponent":{"team":null,"name":"Chelsea","short":"CHE","logo":null}\#(extra)}"#
        }
        let page = try read(TeamPage.self, """
        {"version":2,"id":7,"sport":"football","leagueId":5,"name":"Arsenal","logo":null,"season":"2026-27","record":"11-5-1","updatedAt":1,
         "matches":[\(match(3, 30, "scheduled")),\(match(1, 10, "finished", #","score":["2","1"],"result":"W","page":true"#)),\(match(2, 20, "finished", #","score":["2"],"result":"X""#)),
                    \(match(1, 11, "finished")),\(match(4, 21, "scheduled")),\(match(5, 22, "exploded")),\(match(6, 23, "off"))],
         "squad":[{"name":"Goalkeepers","players":[{"name":"David Raya","number":"1","position":"Goalkeeper","age":31,"country":"Spain"},{"number":"2"}]},{"name":"Defenders","players":[]}],
         "injuries":[{"name":"A","position":null,"status":"Out","what":"Knee","back":"2027-01-10"},{"name":"B","position":null,"status":"Out","what":null,"back":"soon"}]}
        """)
        let now = MatchDate.parse("2026-12-28T12:00:00Z")!
        precondition(page.fixtures(at: now).map(\.id) == [3], "a match whose result never came is not a fixture")
        precondition(page.results.map(\.id) == [6, 2, 1])
        precondition(page.results[1].score == nil && page.results[1].result == nil && page.results[2].page && page.results[2].result == .win)
        precondition(page.squad.count == 1 && page.squad[0].players.count == 1)
        precondition(page.injuries[0].back != nil && page.injuries[1].back == nil)
    }

    static func matches() throws {
        func lineup(_ side: Int, rows: String) -> String {
            #"{"side":\#(side),"formation":"2-1","rows":\#(rows),"starters":[{"name":"A","short":"A","number":"1","position":null},{"name":"B","short":"B","number":null,"position":null,"goals":2,"captain":true},{"name":"C","short":"C","number":"9","position":null,"off":"67′"}],"bench":[]}"#
        }
        let page = try read(MatchPage.self, """
        {"version":2,"id":1,"updatedAt":1,"venue":" ","lineups":[\(lineup(0, rows: "[[0],[1,2]]")),\(lineup(1, rows: "[[0],[1,1]]"))],
         "stats":[{"name":"Possession","values":["72%","28%"],"numbers":[72,28]},{"name":"Cards","values":["0","0"],"numbers":[0,0]},{"name":"Bad","values":["1"]}],
         "players":[{"side":0,"name":null,"columns":[{"label":"PTS","name":"Points"}],"rows":[{"name":"A","values":["30"]},{"name":"B","values":[]}]},{"side":4,"columns":[],"rows":[]}],
         "form":[],"meetings":[{"startsAt":"2026-03-01T15:00:00.000Z","score":["1","3"],"home":1,"league":null}],"match":{"id":0}}
        """)
        precondition(page.venue == nil && page.match == nil && page.meetings.count == 1)
        precondition(page.lineups[0].rows != nil && page.lineups[0].starters[1].goals == 2 && page.lineups[0].starters[2].off == "67′")
        precondition(page.lineups[1].rows == nil, "somebody twice is a list, not a picture")
        precondition(page.stats.count == 2 && page.stats[0].share == 0.72 && page.stats[1].share == nil)
        precondition(page.players.count == 1 && page.players[0].rows.count == 1)
    }

    static func words() {
        precondition([1, 2, 3, 4, 11, 12, 13, 21, 22, 101, 111].map(ordinal) == ["1st", "2nd", "3rd", "4th", "11th", "12th", "13th", "21st", "22nd", "101st", "111th"])
    }

    /// Two followed teams that meet, a cup, and everything too near or too far.
    static func upcoming() throws {
        func team(_ id: Int, _ name: String, _ matches: String) throws -> TeamPage {
            try read(TeamPage.self, #"{"version":2,"id":\#(id),"sport":"football","leagueId":5,"name":"\#(name)","logo":null,"matches":[\#(matches)]}"#)
        }
        func fixture(_ id: Int, _ at: String, home: Bool, against: Int, _ name: String, league: String = "League", status: String = "scheduled", extra: String = "") -> String {
            #"{"id":\#(id),"league":"\#(league)","startsAt":"\#(at)","timeConfirmed":true,"status":"\#(status)","home":\#(home),"opponent":{"team":\#(against),"name":"\#(name)","short":"\#(name.prefix(3).uppercased())","logo":null}\#(extra)}"#
        }
        var utc = Calendar(identifier: .gregorian)
        utc.timeZone = TimeZone(identifier: "UTC")!
        let catalog = CatalogIndex(try read(Catalog.self, """
        {"version":2,"sports":[{"id":"football","name":"Football","icon":"x","follow":"teams","poll":10,"multiDay":false,"events":[],
          "leagues":[{"id":5,"name":"League","teams":[{"id":7,"name":"Arsenal","code":"ARS"},{"id":8,"name":"Chelsea","code":"CHE"}]}]}]}
        """))
        let now = MatchDate.parse("2026-12-28T12:00:00Z")!
        let arsenal = try team(7, "Arsenal", [
            fixture(1, "2026-12-28T20:00:00Z", home: true, against: 9, "Leeds"), fixture(2, "2026-12-29T00:00:00Z", home: false, against: 8, "Chelsea"),
            fixture(3, "2027-01-27T23:59:00Z", home: true, against: 9, "Leeds", league: "Cup"), fixture(4, "2027-01-28T00:00:00Z", home: true, against: 9, "Leeds"),
            fixture(5, "2027-01-02T15:00:00Z", home: true, against: 9, "Leeds", status: "off"), fixture(6, "2027-01-03T15:00:00Z", home: true, against: 9, "Leeds"),
        ].joined(separator: ","))
        let chelsea = try team(8, "Chelsea", fixture(2, "2026-12-29T00:00:00Z", home: true, against: 7, "Arsenal"))
        var found = Upcoming.matches(known: [], pages: [arsenal, chelsea], catalog: catalog, now: now, calendar: utc)
        precondition(found.map(\.id) == [2, 6, 3], "tomorrow to the thirtieth day, each match once")
        precondition(found[0].sides.map(\.short) == ["CHE", "ARS"] && found[0].leagueId == 5 && found[0].scoreline == "vs", "home first")
        precondition(found[2].league == "Cup" && found[2].leagueId == 0, "a cup doesn't borrow the league's table")

        // Monday 28 December: two weeks back, then thirty days from today.
        utc.firstWeekday = 2
        let months = Upcoming.months(now: now, calendar: utc)
        precondition(months.map(\.days.count) == [18, 27] && months.map(\.blanks) == [0, 4])
        precondition(MatchDay(found[0].startsAt, now: now, calendar: utc) == .tomorrow && MatchDay(months[0].days[13], now: now, calendar: utc) == .yesterday)
        let last = MatchDay(found[2].startsAt, now: now, calendar: utc)
        precondition(last == .date(months[1].days[26]) && last.offset(now: now, calendar: utc) == 30)

        // The day files know better: this one was called off, that one moved up.
        func known(_ id: Int, _ at: String, _ status: String) throws -> Match {
            try read(Match.self, #"{"id":\#(id),"sport":"football","leagueId":5,"league":"League","startsAt":"\#(at)","status":"\#(status)","layout":"versus","sides":[{"name":"A","short":"A"},{"name":"B","short":"B"}]}"#)
        }
        found = Upcoming.matches(known: [try known(2, "2026-12-29T00:00:00Z", "off"), try known(6, "2026-12-29T18:00:00Z", "scheduled"), try known(9, "2026-12-28T18:00:00Z", "scheduled")],
                                 pages: [arsenal, chelsea], catalog: catalog, now: now, calendar: utc)
        precondition(found.map(\.id) == [6, 3])

        // Results: two weeks of them, the home side first, and only with a score.
        let results = try team(7, "Arsenal", [
            fixture(20, "2026-12-13T23:59:00Z", home: true, against: 9, "Leeds", status: "finished", extra: #","score":["1","0"],"result":"W""#),
            fixture(21, "2026-12-14T00:00:00Z", home: false, against: 8, "Chelsea", status: "finished", extra: #","score":["2","1"],"result":"W","note":"Pens""#),
            fixture(22, "2026-12-20T15:00:00Z", home: true, against: 9, "Leeds", status: "finished"),
            fixture(23, "2026-12-26T15:00:00Z", home: true, against: 9, "Leeds", status: "finished", extra: #","score":["0","3"],"result":"L""#),
            fixture(24, "2026-12-22T15:00:00Z", home: true, against: 9, "Leeds"),
        ].joined(separator: ","))
        found = Upcoming.matches(known: [try known(23, "2026-12-26T15:00:00Z", "live"), try known(25, "2026-12-26T12:00:00Z", "finished")],
                                 pages: [results], catalog: catalog, now: now, calendar: utc)
        precondition(found.map(\.id) == [21, 23], "half a day of the day files isn't a day")
        precondition(found[0].scoreline == "1 – 2" && found[0].sides.map(\.won) == [false, true] && found[0].statusText == "Final · Pens")
        precondition(found[1].status == .finished && found[1].scoreline == "0 – 3", "a result beats a copy that never saw the end")
    }

    static func excerpts() throws {
        func table(_ name: String, _ teams: ClosedRange<Int>) -> String {
            let rows = teams.enumerated().map { #"{"rank":\#($0 + 1),"name":"T\#($1)","short":"T","team":\#($1),"values":["1"]}"# }.joined(separator: ",")
            return #"{"name":"\#(name)","strong":0,"columns":[{"label":"Pts"}],"rows":[\#(rows)]}"#
        }
        let page = try read(TablePage.self, """
        {"version":2,"id":5,"sport":"football","name":"L","tables":[\(table("Poll", 1 ... 10)),\(table("East", 1 ... 20)),\(table("West", 21 ... 26))],
         "leaders":[{"name":"Goals","rows":[{"rank":1,"name":"A","team":"Arsenal","value":"9"},{"rank":2,"name":"B","team":"Leeds","value":"8"},{"rank":3,"name":"C","value":"7"}]},
                    {"name":"Assists","rows":[{"rank":1,"name":"B","team":"Leeds","value":"8"}]}]}
        """)
        func ranks(_ followed: Set<Int>, eventsOnly: Bool = false) -> [[Int]] { page.excerpt(around: followed, eventsOnly: eventsOnly).map { $0.rows.map(\.rank) } }
        precondition(ranks([1, 5]) == [[1, 2, 4, 5, 6]], "the first table they're in, and only the rows around them")
        precondition(ranks([20, 22]) == [[19, 20], [1, 2, 3, 4, 5, 6]], "a short table stays whole")
        precondition(ranks([99]).isEmpty && ranks([], eventsOnly: true) == [[1, 2, 3, 4, 5], [1, 2, 3, 4, 5]])
        precondition(page.places(of: [5, 1, 99], eventsOnly: false) == [.init(name: "T1", rank: 1), .init(name: "T5", rank: 5)])
        precondition(page.places(of: [], eventsOnly: true) == [.init(name: "T1", rank: 1)])
        precondition(page.leaders(from: ["Arsenal Women"]).map(\.name) == ["Goals"] && page.leaders(from: ["Leeds"]).count == 2 && page.leaders(from: []).isEmpty)
    }

    static func published(_ paths: [String]) throws {
        for path in paths {
            let data = try Data(contentsOf: URL(fileURLWithPath: path)), raw = try JSONSerialization.jsonObject(with: data) as! [String: Any]
            func count(_ key: String) -> Int { (raw[key] as? [Any])?.count ?? 0 }
            if path.contains("/tables/") {
                let page = try JSONDecoder().decode(TablePage.self, from: data)
                let rows = (raw["tables"] as! [[String: Any]]).map { ($0["rows"] as! [Any]).count }
                precondition(page.tables.map(\.rows.count) == rows && page.leaders.count == count("leaders"), path)
            } else if path.contains("/teams/") {
                let page = try JSONDecoder().decode(TeamPage.self, from: data)
                precondition(page.matches.count == count("matches") && page.squad.count == count("squad") && page.injuries.count == count("injuries"), path)
            } else {
                let page = try JSONDecoder().decode(MatchPage.self, from: data)
                precondition(page.lineups.count == count("lineups") && page.stats.count == count("stats") && page.players.count == count("players")
                    && page.form.count == count("form") && page.meetings.count == count("meetings"), path)
                precondition(page.lineups.map { $0.rows != nil } == (raw["lineups"] as! [[String: Any]]).map { $0["rows"] is [Any] }, path)
            }
        }
        if !paths.isEmpty { print("Read \(paths.count) published pages in full") }
    }

    static func main() throws {
        try tables()
        try teams()
        try matches()
        try upcoming()
        try excerpts()
        words()
        try published(Array(CommandLine.arguments.dropFirst()))
        print("Page checks passed: tables, teams, matches, what's next and what fits")
    }
}
