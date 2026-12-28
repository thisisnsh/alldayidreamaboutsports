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
        words()
        try published(Array(CommandLine.arguments.dropFirst()))
        print("Page checks passed: tables, teams, matches and what fits")
    }
}
