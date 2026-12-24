import Foundation

private final class ResponseStub: URLProtocol, @unchecked Sendable {
    static var payload = Data()
    static var advertisedLength: String?
    override class func canInit(with request: URLRequest) -> Bool { true }
    override class func canonicalRequest(for request: URLRequest) -> URLRequest { request }
    override func startLoading() {
        var headers: [String: String] = [:]
        if let length = Self.advertisedLength { headers["Content-Length"] = length }
        let response = HTTPURLResponse(url: request.url!, statusCode: 200, httpVersion: "HTTP/1.1", headerFields: headers)!
        client?.urlProtocol(self, didReceive: response, cacheStoragePolicy: .notAllowed)
        client?.urlProtocol(self, didLoad: Self.payload)
        client?.urlProtocolDidFinishLoading(self)
    }
    override func stopLoading() {}
}

@main
struct RemoteDataTests {
    static func main() async throws {
        let hosts: Set<String> = ["scores.example.com"]
        for raw in ["http://scores.example.com/a", "file:///etc/passwd", "https://127.0.0.1/a",
                    "https://scores.example.com.attacker.invalid/a", "https://user@scores.example.com/a",
                    "https://scores.example.com:8443/a"] {
            precondition(!RemoteData.permits(URL(string: raw), hosts: hosts), raw)
        }
        let request = URLRequest(url: URL(string: "https://scores.example.com/a")!)
        precondition(RemoteData.permits(request.url, hosts: hosts))
        let configuration = URLSessionConfiguration.ephemeral
        configuration.protocolClasses = [ResponseStub.self]
        let session = URLSession(configuration: configuration)
        defer { session.invalidateAndCancel() }

        ResponseStub.payload = Data(repeating: 65, count: 10)
        let (data, _) = try await RemoteData.load(request, maxBytes: 10, hosts: hosts, session: session)
        precondition(data == ResponseStub.payload)
        // Actual streaming limit must work without Content-Length.
        ResponseStub.payload = Data(repeating: 65, count: 11)
        do {
            _ = try await RemoteData.load(request, maxBytes: 10, hosts: hosts, session: session)
            preconditionFailure("oversized streaming body accepted")
        } catch RemoteData.Failure.tooLarge {}
        ResponseStub.payload = Data()
        ResponseStub.advertisedLength = "999999"
        do {
            _ = try await RemoteData.load(request, maxBytes: 10, hosts: hosts, session: session)
            preconditionFailure("oversized Content-Length accepted")
        } catch RemoteData.Failure.tooLarge {}

        let team = Team(id: 1, name: "Atlético", code: "ATM", logo: nil)
        func league(_ id: Int, _ teams: [Team]) -> League { League(id: id, name: "League", country: nil, logo: nil, teams: teams) }
        func catalog(_ leagues: [League], version: Int = 2) -> Catalog {
            Catalog(version: version, sports: [Sport(id: "football", name: "Football", icon: "soccerball", follow: "teams", poll: 1,
                                                     multiDay: false, events: [], leagues: leagues)])
        }
        func refuses(_ catalog: Catalog, _ expected: Catalog.ValidationError) {
            do {
                _ = try catalog.validated()
                preconditionFailure("bad catalog accepted: \(expected)")
            } catch { precondition(error as? Catalog.ValidationError == expected) }
        }
        _ = try catalog([league(39, [team])]).validated()
        // A club can be in two leagues, but not twice in one.
        _ = try catalog([league(39, [team]), league(40, [team])]).validated()
        refuses(catalog([league(39, [team]), league(39, [])]), .duplicate)
        refuses(catalog([league(39, [team, team])]), .duplicate)
        refuses(catalog((0 ..< 101).map { league($0, []) }), .excessiveRows)
        refuses(catalog([league(39, (0 ..< 1001).map { Team(id: $0, name: "T", code: nil, logo: nil) })]), .excessiveRows)
        refuses(catalog([], version: 3), .unsupportedVersion)
        refuses(Catalog(version: 2, sports: []), .empty)

        let index = CatalogIndex(catalog([league(39, [team])]))
        precondition(index.matches(team, query: CatalogIndex.words(" atletico ")))
        precondition(index.matches(team, query: CatalogIndex.words("ATM")))
        precondition(!index.matches(team, query: CatalogIndex.words("atletico madrid")))
        // A silly polling interval can't hammer the server.
        precondition(index.sport("football")?.pollSeconds == 5)
        print("Remote data checks passed: URL policy, byte limits, and catalog validation")
    }
}
