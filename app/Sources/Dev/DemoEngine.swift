import Foundation

/// Plays DemoScript: walks its beats in order, and hands each new state of a
/// match to `AppSession.apply` as if it had just been read. Alerts, confetti,
/// the menu and pinned scores then behave exactly as they do for a real match.
/// Settings can start it again or leave it (`DemoMode`). iPhone pauses it
/// whenever the app isn't in front, so a look at the Lock Screen doesn't start
/// it over.
@MainActor
final class DemoEngine: ObservableObject {
    static let shared = DemoEngine()

    @Published private(set) var isPlaying = false
    /// How many beats have fired in the current run (for Settings).
    @Published private(set) var firedCount = 0

    private var task: Task<Void, Never>?
    /// The demo's matches as they stand.
    private var states: [Int: Match] = [:]
    /// When the current run started, moved on by however long it was paused.
    private var started = Date()
    private var pausedAt: Date?

    /// Everything after the opening board, in order. Ties keep their order in
    /// the script.
    private static let beats: [DemoBeat] = DemoScript.beats.enumerated().filter { $0.element.at > 0 }
        .sorted { ($0.element.at, $0.offset) < ($1.element.at, $1.offset) }.map(\.element)
    private static let opening = DemoScript.beats.filter { $0.at == 0 }
    private var session: AppSession { AppSession.shared }

    /// Play from the top. No-op while already playing.
    func start() {
        guard !isPlaying, DemoMode.isActive else { return }
        pausedAt = nil
        openBoard()
        run()
    }

    /// Hold the show where it is.
    func pause() {
        guard isPlaying else { return }
        stop()
        pausedAt = Date()
    }

    /// Carry on after `pause()`. Plays from the top the first time, and leaves
    /// a show that was stopped, or is over, alone.
    func resume() {
        guard !isPlaying, DemoMode.isActive else { return }
        if let pausedAt {
            started += Date().timeIntervalSince(pausedAt)
            self.pausedAt = nil
            run()
        } else if states.isEmpty {
            start()
        }
    }

    private func run() {
        isPlaying = true
        task = Task { @MainActor in
            await play()
            // A cancelled run has already been cleaned up by `stop()`, and
            // `restart()` may have started the next one by now.
            guard !Task.isCancelled else { return }
            isPlaying = false
            task = nil
        }
    }

    /// Stop here and leave the scoreboard as it is.
    func stop() {
        task?.cancel()
        task = nil
        isPlaying = false
        pausedAt = nil
    }

    func restart() {
        stop()
        session.clearMatches()
        start()
    }

    private func openBoard() {
        started = Date()
        states = Dictionary(uniqueKeysWithValues: DemoScript.matches.map { ($0.id, opening($0, from: started)) })
        // The board as the demo opens, in one go.
        for beat in Self.opening { advance(beat) }
        session.scheduleLoaded(true)
        send(Array(states.values))
        firedCount = Self.opening.count
    }

    private func play() async {
        for beat in Self.beats.dropFirst(firedCount - Self.opening.count) {
            let wait = started.addingTimeInterval(beat.at).timeIntervalSinceNow
            if wait > 0 { try? await Task.sleep(for: .seconds(wait)) }
            // Never into a session that has left the demo.
            guard !Task.isCancelled, DemoMode.isActive else { return }
            advance(beat)
            if let match = states[beat.match] { send([match]) }
            firedCount += 1
        }
    }

    private func send(_ matches: [Match]) {
        for (sport, matches) in Dictionary(grouping: matches, by: \.sport) {
            session.apply(MatchFile(updatedAt: Int(Date().timeIntervalSince1970), matches: matches), sport: sport, day: nil)
        }
        session.publish()
    }

    // MARK: Building matches

    private func opening(_ demo: DemoMatch, from now: Date) -> Match {
        let league = demo.competition ?? demo.sides.lazy.compactMap(\.team).first.flatMap(session.catalog.leagueId(ofTeam:)) ?? 0
        let table = DemoPages.table(league)
        return Match(
            id: demo.id, sport: demo.sport, leagueId: league, league: demo.league, title: demo.title, stage: demo.stage,
            startsAt: demo.start.date(from: now), timeConfirmed: true, status: .scheduled, statusText: nil, note: nil,
            layout: demo.sides.isEmpty ? .field : .versus,
            sides: demo.sides.map { side in
                Match.Side(name: side.name, short: side.short, logo: side.team.flatMap(session.catalog.team)?.logo, score: nil, detail: nil,
                           won: false, position: nil, follow: side.team.map { [$0] } ?? [],
                           rank: side.team.flatMap { table?.place(of: $0)?.rank })
            },
            follow: demo.competition.map { [$0] } ?? [], followLight: [], moments: [], page: !demo.sides.isEmpty
        )
    }

    private func advance(_ beat: DemoBeat) {
        guard let old = states[beat.match] else { return }
        var sides = old.sides.enumerated().map { index, side in
            Match.Side(name: side.name, short: side.short, logo: side.logo,
                       score: beat.scores.map { $0[index] } ?? side.score,
                       detail: beat.details.map { $0[index] } ?? side.detail,
                       won: beat.winner == index, position: side.position, follow: side.follow, rank: side.rank)
        }
        if let leaders = beat.leaders {
            sides = leaders.enumerated().map { index, leader in
                Match.Side(name: leader.1, short: leader.0, logo: nil, score: leader.2, detail: nil, won: false, position: index + 1, follow: [])
            }
        }
        let clock = beat.clock ?? old.statusText
        var moments = old.moments
        if let side = beat.strikes, let index = moments.lastIndex(where: { $0.type == "goal" && $0.side == side }) {
            let taken = moments[index]
            moments[index] = Moment(id: taken.id, type: taken.type, title: taken.title, detail: taken.detail, side: taken.side,
                                    at: taken.at, score: taken.score, seenAt: taken.seenAt, struck: true)
        }
        if let moment = beat.moment {
            moments.append(Moment(
                id: "\(moment.type):\(moments.count)", type: moment.type, title: moment.title, detail: moment.detail, side: moment.side,
                at: moment.timed ? clock : nil, score: moment.type == "start" ? nil : score(sides, of: moment.side),
                // The opening board is old news; the rest is happening now.
                seenAt: beat.at == 0 ? 0 : Int(ServerClock.now.timeIntervalSince1970), struck: false
            ))
        }
        states[beat.match] = Match(
            id: old.id, sport: old.sport, leagueId: old.leagueId, league: old.league, title: old.title, stage: old.stage,
            startsAt: old.startsAt, timeConfirmed: true, status: beat.status, statusText: clock, note: beat.note ?? old.note,
            layout: old.layout, sides: sides, follow: old.follow, followLight: [], moments: moments,
            cricket: beat.cricket ?? old.cricket, page: old.page
        )
    }

    /// "2–1", or one side's own "246/5" where that's how a sport counts.
    private func score(_ sides: [Match.Side], of side: Int?) -> String? {
        guard sides.count == 2 else { return nil }
        if let a = sides[0].score.flatMap(Int.init), let b = sides[1].score.flatMap(Int.init) { return "\(a)–\(b)" }
        return side.flatMap { sides.indices.contains($0) ? sides[$0].score : nil }
    }
}
