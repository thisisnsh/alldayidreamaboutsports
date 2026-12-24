import Foundation

/// Keeps scores up to date, whether or not the menu is open. One loop reads
/// two kinds of file, only for sports the user follows something in:
///
/// - the day files, about every 15 minutes: what's on yesterday, today and
///   tomorrow
/// - the live file, every few seconds, but only while a followed match is on
///   or about to start
///
/// Everything read goes to `AppSession.apply`, which works out what's new.
@MainActor
final class LiveStore {
    static let shared = LiveStore()

    private static let scheduleInterval: TimeInterval = 15 * 60
    private static let retryInterval: TimeInterval = 60
    private static let catalogInterval: TimeInterval = 6 * 60 * 60
    /// How early a match counts as about to start.
    private static let lead: TimeInterval = 5 * 60
    /// How late a match can start before the live file stops being worth
    /// asking. The day files still pick it up after that.
    private static let maxDelay: TimeInterval = 4 * 60 * 60
    /// With nothing changing for this long (a Test match overnight, a rain
    /// delay), once a minute is plenty.
    private static let quietAfter: TimeInterval = 30 * 60
    private static let quietInterval: TimeInterval = 60
    /// How far ahead of a match to stop macOS napping the app. A napping
    /// loop's sleep can stretch to minutes, and the first goal with it.
    private static let appNapLead: TimeInterval = 30 * 60
    private static let maxRequestsAtOnce = 6

    private var loopTask: Task<Void, Never>?
    private var passInFlight: Task<Void, Never>?
    /// Bumped whenever the matches are dropped, so an answer to a request made
    /// before that is dropped too.
    private var generation = 0

    private var scheduleReadAt: [String: Date] = [:]
    private var scheduleTriedAt: [String: Date] = [:]
    private var nextLiveRead: [String: Date] = [:]
    private var lastChange: [String: Date] = [:]
    private var catalogTriedAt: Date?
    /// App Nap opt-out, held only while a followed match is on or near.
    private var liveActivity: NSObjectProtocol?

    private var session: AppSession { AppSession.shared }

    // MARK: Running

    /// Idempotent. Never while the demo is on: DemoEngine is then the only
    /// thing that moves scores.
    func start() {
        guard loopTask == nil, !DemoMode.isActive else { return }
        AppLog.info(.fixtures, "live_loop_start")
        loopTask = Task { @MainActor in
            while !Task.isCancelled {
                await self.pass()
                try? await Task.sleep(for: .seconds(self.anythingOn(within: Self.lead) ? 2 : 15))
            }
        }
    }

    func stop() {
        loopTask?.cancel()
        loopTask = nil
        updateAppNapActivity(active: false)
        AppLog.info(.fixtures, "live_loop_stop")
    }

    /// Forget what has been read, because the matches themselves are gone.
    func reset() {
        generation += 1
        scheduleReadAt = [:]
        scheduleTriedAt = [:]
        nextLiveRead = [:]
        lastChange = [:]
        ScoresETagStore.shared.clear()
    }

    /// Read again now: the menu opened, the Mac woke up, or a new team was
    /// followed. Files read moments ago are left alone.
    func refresh() async {
        guard !DemoMode.isActive else { return }
        let now = Date()
        for (path, date) in scheduleReadAt where now.timeIntervalSince(date) > 60 { scheduleReadAt[path] = nil }
        scheduleTriedAt = [:]
        // Opening the menu also activates the app: one read covers both.
        nextLiveRead = nextLiveRead.filter { sport, _ in
            session.freshness[sport]?.readAt.map { now.timeIntervalSince($0) < 3 } ?? false
        }
        // Joining a pass already under way would miss what just changed.
        await passInFlight?.value
        await pass()
    }

    /// One pass at a time. The loop, waking up and the menu can all ask, and
    /// two passes interleaving would read everything twice.
    private func pass() async {
        if let passInFlight { return await passInFlight.value }
        let task = Task { @MainActor in await self.runPass() }
        passInFlight = task
        await task.value
        passInFlight = nil
    }

    private func runPass() async {
        session.reprojectIfDayChanged()
        await readCatalogIfDue()
        await readScheduleIfDue()
        await readLiveIfDue()
        updateAppNapActivity(active: anythingOn(within: Self.appNapLead))
    }

    /// False if the matches were dropped while waiting for an answer. Their
    /// ETags go too: "not modified" would now mean "nothing here".
    private func isCurrent(_ started: Int) -> Bool {
        if started == generation { return true }
        ScoresETagStore.shared.clear()
        return false
    }

    // MARK: Catalog

    private func readCatalogIfDue() async {
        let wait = session.catalogState == .ready ? Self.catalogInterval : Self.retryInterval
        if let catalogTriedAt, Date().timeIntervalSince(catalogTriedAt) < wait { return }
        catalogTriedAt = Date()
        await session.refreshCatalog()
    }

    // MARK: Schedule

    private struct Read {
        let sport: String
        /// nil for the live file.
        let day: String?
        var result: Result<MatchFile, Error>
    }

    private func readScheduleIfDue() async {
        let now = Date()
        let sports = session.followedSports.map(\.id)
        let days = MatchDate.daysAround(ServerClock.now)
        var wanted: [(sport: String, day: String)] = []
        for sport in sports {
            for day in days {
                let path = ScoresPath.day(day, sport: sport)
                if let read = scheduleReadAt[path], now.timeIntervalSince(read) < Self.scheduleInterval { continue }
                if let tried = scheduleTriedAt[path], now.timeIntervalSince(tried) < Self.retryInterval { continue }
                scheduleTriedAt[path] = now
                wanted.append((sport, day))
            }
        }
        if !wanted.isEmpty {
            let started = generation
            let reads = await readAll(wanted.map { want in { await Self.readDay(want.day, sport: want.sport) } })
            guard isCurrent(started) else { return }
            for read in reads {
                guard let day = read.day else { continue }
                let path = ScoresPath.day(day, sport: read.sport)
                switch read.result {
                case let .success(file):
                    scheduleReadAt[path] = Date()
                    session.apply(file, sport: read.sport, day: day)
                case .failure(ScoresError.notModified), .failure(ScoresError.notFound):
                    // Not published = nothing on that day.
                    scheduleReadAt[path] = Date()
                case let .failure(error):
                    AppAnalytics.pollFailed(stage: "schedule", sport: read.sport, error: error)
                }
            }
            session.publish()
            AppLog.info(.fixtures, "schedule_read files=\(reads.count)")
        }
        let loaded = sports.allSatisfy { sport in days.allSatisfy { scheduleReadAt[ScoresPath.day($0, sport: sport)] != nil } }
        session.scheduleLoaded(loaded)
    }

    // MARK: Live

    private func readLiveIfDue() async {
        let now = Date()
        let due = session.followedSports.filter { sport in
            isOn(sport.id, within: Self.lead, at: now) && now >= nextLiveRead[sport.id] ?? .distantPast
        }
        guard !due.isEmpty else { return }
        for sport in due {
            let quiet = now.timeIntervalSince(lastChange[sport.id] ?? now) > Self.quietAfter
            // Spread out, so that not every app asks in the same second.
            nextLiveRead[sport.id] = now.addingTimeInterval((quiet ? max(Self.quietInterval, sport.pollSeconds) : sport.pollSeconds)
                * Double.random(in: 0.85 ... 1.15))
            if lastChange[sport.id] == nil { lastChange[sport.id] = now }
        }
        let started = generation
        let reads = await readAll(due.map { sport in { await Self.readLive(sport.id) } })
        guard isCurrent(started) else { return }
        for read in reads {
            switch read.result {
            case let .success(file):
                if session.apply(file, sport: read.sport, day: nil) { lastChange[read.sport] = Date() }
                session.noteLiveRead(read.sport, updatedAt: file.updatedAt)
            case .failure(ScoresError.notModified):
                session.noteLiveRead(read.sport, updatedAt: nil)
            case let .failure(error):
                session.noteLiveFailure(read.sport)
                AppAnalytics.pollFailed(stage: "live", sport: read.sport, error: error)
            }
        }
        session.publish()
    }

    private func anythingOn(within lead: TimeInterval) -> Bool {
        let now = Date()
        return session.followedSports.contains { isOn($0.id, within: lead, at: now) }
    }

    /// Goes by the start time as well as the status, so a day file that still
    /// says "scheduled" can't make the app miss a match.
    private func isOn(_ sport: String, within lead: TimeInterval, at now: Date) -> Bool {
        session.followedMatches(in: sport).contains { match in
            if session.isOn(match, at: now) { return true }
            return match.status == .scheduled && match.timeConfirmed
                && match.startsAt.timeIntervalSince(now) <= lead && now.timeIntervalSince(match.startsAt) <= Self.maxDelay
        }
    }

    // MARK: Reading

    private static func readDay(_ day: String, sport: String) async -> Read {
        do { return Read(sport: sport, day: day, result: .success(try await ScoresClient.day(day, sport: sport))) }
        catch { return Read(sport: sport, day: day, result: .failure(error)) }
    }

    private static func readLive(_ sport: String) async -> Read {
        do { return Read(sport: sport, day: nil, result: .success(try await ScoresClient.live(sport: sport))) }
        catch { return Read(sport: sport, day: nil, result: .failure(error)) }
    }

    /// A few at a time, answers in the order asked.
    private func readAll(_ requests: [@MainActor () async -> Read]) async -> [Read] {
        var results: [Read?] = Array(repeating: nil, count: requests.count)
        await withTaskGroup(of: (Int, Read).self) { group in
            var next = 0
            func add() {
                guard next < requests.count else { return }
                let index = next, request = requests[index]
                next += 1
                group.addTask { @MainActor in (index, await request()) }
            }
            for _ in 0 ..< Self.maxRequestsAtOnce { add() }
            for await (index, read) in group {
                results[index] = read
                add()
            }
        }
        return results.compactMap { $0 }
    }

    // MARK: App Nap

    /// The app lives in the menu bar and would otherwise nap while idle,
    /// freezing live scores until the menu is clicked. This still lets the Mac
    /// itself sleep; AppDelegate catches up when it wakes.
    private func updateAppNapActivity(active: Bool) {
        #if os(macOS)
        if active, liveActivity == nil {
            liveActivity = ProcessInfo.processInfo.beginActivity(
                options: .userInitiatedAllowingIdleSystemSleep, reason: "Following a live match"
            )
            AppLog.info(.fixtures, "app_nap_activity_begin")
        } else if !active, let token = liveActivity {
            ProcessInfo.processInfo.endActivity(token)
            liveActivity = nil
            AppLog.info(.fixtures, "app_nap_activity_end")
        }
        #endif
    }
}
