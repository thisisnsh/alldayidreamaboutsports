import Foundation

/// Reads the score files from the CDN. Cheap at any scale: requests hit an
/// edge cache, and an unchanged file comes back as a 304 with no body.
@MainActor
enum ScoresClient {
    /// Read off the main thread: a full catalog is a couple of thousand teams.
    private nonisolated static func decode<T: Decodable & Sendable>(_ type: T.Type, from data: Data) async throws -> T {
        try JSONDecoder().decode(type, from: data)
    }

    private static func load(_ request: URLRequest) async throws -> (Data, URLResponse) {
        try await RemoteData.load(request, maxBytes: 4 * 1024 * 1024, hosts: [AppEnvironment.scoresBase.host!.lowercased()])
    }

    private static func fetch<T: Decodable & Sendable>(_ path: String, as type: T.Type) async throws -> T {
        let url = AppEnvironment.scoresBase.appending(path: path)
        var req = URLRequest(url: url)
        req.cachePolicy = .reloadIgnoringLocalCacheData // CDN handles caching
        if let etag = ScoresETagStore.shared.etag(for: path) {
            req.setValue(etag, forHTTPHeaderField: "If-None-Match")
        }
        let pass = ScorePasses.shared.current()
        req.setValue(pass, forHTTPHeaderField: ScorePass.header)
        let started = ContinuousClock.now
        AppLog.debug(.cdn, "request_start host=\(url.host ?? "unknown") path=\(path)")
        do {
            var (data, response) = try await load(req)
            if (response as? HTTPURLResponse)?.statusCode == 403, let next = await ScorePasses.shared.replacement(for: pass) {
                req.setValue(next, forHTTPHeaderField: ScorePass.header)
                (data, response) = try await load(req)
            }
            let http = response as? HTTPURLResponse
            let status = http?.statusCode
            let duration = started.duration(to: .now).milliseconds
            ServerClock.note(http)
            if status == 304 {
                AppLog.debug(.cdn, "request_complete path=\(path) status=304 duration_ms=\(duration)")
                throw ScoresError.notModified
            }
            if status == 404 {
                AppLog.info(.cdn, "request_complete path=\(path) status=404 duration_ms=\(duration)")
                throw ScoresError.notFound
            }
            guard status == 200 else {
                throw URLError(.badServerResponse)
            }
            let decoded = try await decode(T.self, from: data)
            if let etag = http?.value(forHTTPHeaderField: "Etag") {
                ScoresETagStore.shared.set(etag, for: path)
            }
            AppLog.info(.cdn, "request_complete path=\(path) status=200 duration_ms=\(duration) bytes=\(data.count)")
            return decoded
        } catch {
            if error is ScoresError { throw error }
            AppLog.error(.cdn, "request_failed path=\(path) duration_ms=\(started.duration(to: .now).milliseconds)", error: error)
            throw error
        }
    }

    static func catalog() async throws -> Catalog {
        try await fetch(ScoresPath.catalog, as: Catalog.self)
    }

    /// One UTC day (`YYYY-MM-DD`) of one sport.
    static func day(_ day: String, sport: String) async throws -> MatchFile {
        try await fetch(ScoresPath.day(day, sport: sport), as: MatchFile.self)
    }

    /// What's on in one sport right now, just about to start, or just over.
    static func live(sport: String) async throws -> MatchFile {
        try await fetch(ScoresPath.live(sport: sport), as: MatchFile.self)
    }

    static func table(_ id: Int) async throws -> TablePage { try await fetch(ScoresPath.table(id), as: TablePage.self) }
    static func team(_ id: Int) async throws -> TeamPage { try await fetch(ScoresPath.team(id), as: TeamPage.self) }
    static func match(_ id: Int) async throws -> MatchPage { try await fetch(ScoresPath.match(id), as: MatchPage.self) }
}

enum ScoresPath {
    static let catalog = "v2/catalog.json"
    static func day(_ day: String, sport: String) -> String { "v2/days/\(day)/\(sport).json" }
    static func live(sport: String) -> String { "v2/live/\(sport).json" }
    static func table(_ id: Int) -> String { "v2/tables/\(id).json" }
    static func team(_ id: Int) -> String { "v2/teams/\(id).json" }
    static func match(_ id: Int) -> String { "v2/matches/\(id).json" }
}

enum ScoresError: Error {
    case notFound
    /// 304: the file is the same as the last one read.
    case notModified
}

/// In-memory per-path ETags for conditional GETs. Lives for the process: a
/// fresh launch reads everything again anyway.
@MainActor
final class ScoresETagStore {
    static let shared = ScoresETagStore()
    private var etags: [String: String] = [:]

    func etag(for path: String) -> String? { etags[path] }
    func set(_ etag: String, for path: String) { etags[path] = etag }
    func remove(for path: String) { etags[path] = nil }
    /// Make every next read a full one. Needed whenever the matches those
    /// ETags stand for are dropped.
    func clear() { etags.removeAll() }
}

/// The server's time, so a wrong clock on this device can't make current
/// scores look delayed or a new goal look old.
@MainActor
enum ServerClock {
    private(set) static var offset: TimeInterval = 0
    static var now: Date { Date().addingTimeInterval(offset) }

    private static let formatter: DateFormatter = {
        let f = DateFormatter()
        f.locale = Locale(identifier: "en_US_POSIX")
        f.timeZone = TimeZone(identifier: "GMT")
        f.dateFormat = "EEE, dd MMM yyyy HH:mm:ss zzz"
        return f
    }()

    static func note(_ response: HTTPURLResponse?) {
        guard let text = response?.value(forHTTPHeaderField: "Date"), let date = formatter.date(from: text) else { return }
        let measured = date.timeIntervalSinceNow
        // Seconds of difference are just the round trip.
        offset = abs(measured) > 20 ? measured : 0
    }
}
