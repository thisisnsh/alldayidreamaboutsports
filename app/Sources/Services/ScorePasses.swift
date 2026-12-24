import Foundation
import StoreKit

/// Gets, keeps and renews the pass.
@MainActor
final class ScorePasses {
    static let shared = ScorePasses()
    private static let key = "scorePass"
    private var schedule: PassSchedule
    private var renewal: Task<Void, Never>?

    private init() {
        let saved = AppDefaults.shared.data(forKey: Self.key)
            .flatMap { try? JSONDecoder().decode(ScorePass.self, from: $0) }
        schedule = PassSchedule(current: saved?.isValid == true ? saved : nil)
    }

    /// The pass to send now, if there is one. Fetches the next in the background when due.
    func current() -> String? {
        let now = ServerClock.now.timeIntervalSince1970
        if schedule.shouldRenew(at: now) { renew(at: now) }
        return schedule.usable(at: now)
    }

    /// The server turned a request away. A different pass to try once more with, or nil.
    func replacement(for used: String?) async -> String? {
        let now = ServerClock.now.timeIntervalSince1970
        if renewal == nil {
            if let other = schedule.usable(at: now), other != used { return other }
            guard schedule.shouldReplace(at: now) else { return nil }
            renew(at: now)
        }
        await renewal?.value
        let next = schedule.usable(at: ServerClock.now.timeIntervalSince1970)
        return next == used ? nil : next
    }

    private func renew(at now: Double) {
        #if DEBUG
        // Apple has no receipt for a build run from Xcode, and asking can show a sign-in window.
        return
        #else
        guard renewal == nil, let base = AppEnvironment.passBase else { return }
        schedule.began(at: now)
        renewal = Task {
            defer { renewal = nil }
            do {
                let next = try await Self.fetch(from: base)
                schedule.ended(with: next)
                if let data = try? JSONEncoder().encode(next) { AppDefaults.shared.set(data, forKey: Self.key) }
                AppLog.info(.cdn, "pass_renewed")
            } catch {
                schedule.ended(with: nil)
                AppLog.info(.cdn, "pass_unavailable") // Never log the receipt or device id.
            }
        }
        #endif
    }

    private static func fetch(from base: URL) async throws -> ScorePass {
        guard let device = AppStore.deviceVerificationID else { throw URLError(.userAuthenticationRequired) }
        // `shared`, never `refresh()`: that one asks people to sign in.
        let receipt = try await AppTransaction.shared.jwsRepresentation
        var request = URLRequest(url: base.appending(path: "v1/pass"))
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.httpBody = try JSONEncoder().encode(["receipt": receipt, "device": device.uuidString])
        let (data, response) = try await RemoteData.load(request, maxBytes: 4096, hosts: [base.host!.lowercased()])
        guard (response as? HTTPURLResponse)?.statusCode == 200 else { throw URLError(.badServerResponse) }
        let next = try JSONDecoder().decode(ScorePass.self, from: data)
        guard next.isValid else { throw URLError(.cannotParseResponse) }
        return next
    }
}
