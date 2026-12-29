import Foundation

/// Tables, teams and match pages, read when someone opens something that shows
/// them and again while they're looking. Nothing here is saved, and nothing is
/// read ahead: what a person never opens costs nothing.
@MainActor
final class PageStore: ObservableObject {
    static let shared = PageStore()

    enum Page<Value> {
        case loading
        case ready(Value)
        /// There is no such page (yet).
        case missing
        /// Couldn't be read. Trying again may help.
        case failed

        var value: Value? { if case .ready(let value) = self { value } else { nil } }
    }

    @Published private var tables: [Int: Page<TablePage>] = [:]
    @Published private var teams: [Int: Page<TeamPage>] = [:]
    @Published private var matches: [Int: Page<MatchPage>] = [:]

    func table(_ id: Int) -> Page<TablePage> { DemoMode.isActive ? demo(DemoPages.table(id)) : tables[id] ?? .loading }
    func team(_ id: Int) -> Page<TeamPage> { DemoMode.isActive ? demo(DemoPages.team(id)) : teams[id] ?? .loading }
    func match(_ id: Int) -> Page<MatchPage> { DemoMode.isActive ? demo(DemoPages.match(id)) : matches[id] ?? .loading }

    /// When each file was last asked for: two parts of one screen can want the
    /// same table.
    private var asked: [String: Date] = [:]

    private func demo<Value>(_ value: Value?) -> Page<Value> { value.map { .ready($0) } ?? .missing }

    // MARK: Reading

    /// Read now, then every `seconds` until the view that asked is gone.
    func keepTable(_ id: Int, every seconds: Double = 300) async {
        await keep(\.tables, id, path: ScoresPath.table(id), every: seconds) { try await ScoresClient.table(id) }
    }

    func keepTeam(_ id: Int, every seconds: Double = 600) async {
        await keep(\.teams, id, path: ScoresPath.team(id), every: seconds) { try await ScoresClient.team(id) }
    }

    func keepMatch(_ id: Int, every seconds: Double) async {
        await keep(\.matches, id, path: ScoresPath.match(id), every: seconds) { try await ScoresClient.match(id) }
    }

    /// Several teams at once, for what's coming up. A season hardly moves, so
    /// one read in the last half hour is fine.
    func keepTeams(_ ids: [Int]) async {
        while !Task.isCancelled {
            await readTeams(ids, olderThan: 1800)
            try? await Task.sleep(for: .seconds(1800))
        }
    }

    func readTeams(_ ids: [Int], olderThan seconds: Double) async {
        guard !DemoMode.isActive else { return }
        let now = Date()
        var due = ids.filter { id in
            guard case .ready = teams[id], let at = asked[ScoresPath.team(id)] else { return true }
            return now.timeIntervalSince(at) >= seconds
        }.makeIterator()
        await withTaskGroup(of: Void.self) { group in
            func add() {
                guard !Task.isCancelled, let id = due.next() else { return }
                group.addTask { @MainActor in await self.read(\.teams, id, path: ScoresPath.team(id)) { try await ScoresClient.team(id) } }
            }
            for _ in 0 ..< 6 { add() }
            for await _ in group { add() }
        }
    }

    func retryTable(_ id: Int) {
        tables[id] = nil
        // One read, not a loop: the page showing it still has its own.
        Task {
            do { tables[id] = .ready(try await ScoresClient.table(id)) } catch { tables[id] = error as? ScoresError == .notFound ? .missing : .failed }
        }
    }

    private func keep<Value>(_ pages: ReferenceWritableKeyPath<PageStore, [Int: Page<Value>]>, _ id: Int, path: String,
                             every seconds: Double, read: () async throws -> Value) async {
        guard !DemoMode.isActive else { return }
        while !Task.isCancelled {
            if let at = asked[path], Date().timeIntervalSince(at) < 15 {
                try? await Task.sleep(for: .seconds(15))
                continue
            }
            await self.read(pages, id, path: path, from: read)
            try? await Task.sleep(for: .seconds(seconds))
        }
    }

    private func read<Value>(_ pages: ReferenceWritableKeyPath<PageStore, [Int: Page<Value>]>, _ id: Int, path: String,
                             from load: () async throws -> Value) async {
        asked[path] = Date()
        // "The same as before" only helps while there is a before.
        if self[keyPath: pages][id]?.value == nil { ScoresETagStore.shared.remove(for: path) }
        do {
            let value = try await load()
            self[keyPath: pages][id] = .ready(value)
        } catch ScoresError.notModified {
        } catch ScoresError.notFound {
            self[keyPath: pages][id] = .missing
        } catch {
            guard !Task.isCancelled else {
                asked[path] = nil
                return
            }
            // What's on screen beats an error.
            if self[keyPath: pages][id]?.value == nil {
                self[keyPath: pages][id] = .failed
                asked[path] = nil
            }
        }
    }
}

extension AppSession {
    /// The table a competition's teams are in, by the number its file has.
    func tableId(ofLeague id: Int) -> Int? {
        DemoMode.isActive ? DemoPages.tableId(ofLeague: id) : catalog.tableId(ofLeague: id)
    }

    func hasPage(team id: Int) -> Bool { DemoMode.isActive ? DemoPages.hasPage(team: id) : catalog.hasPage(team: id) }

    /// Who to open for a side: itself, or nobody.
    func pageTeam(of side: Match.Side) -> Int? { side.follow.first(where: hasPage(team:)) }

    /// A match being shown anywhere, or the copy its page keeps once it's over.
    func match(_ id: Int, page: MatchPage? = nil) -> Match? {
        matches.first { $0.id == id } ?? neighborMatches.values.lazy.flatMap { $0 }.first { $0.id == id } ?? page?.match
            ?? upcomingMatches.first { $0.id == id }
    }

    /// The leagues with something followed in them that have a table, in the
    /// order they were followed: a new one doesn't push the favorite down.
    var followedTables: [League] {
        var seen: Set<Int> = []
        return prefs.followedIds.compactMap(catalog.leagueId(ofTeam:))
            .filter { seen.insert($0).inserted && tableId(ofLeague: $0) != nil }.compactMap(catalog.league)
    }
}
