#if os(macOS)
import AppKit
typealias TeamImage = NSImage
#else
import UIKit
typealias TeamImage = UIImage
#endif
import ImageIO
import SwiftUI

/// Loads remote images as `NSImage`s — team and league crests — memoized in
/// memory and shared app-wide (the picker/menu via `CachedTeamLogo`, and the
/// Canvas-drawn celebration surfaces). Bumps `version` when a load finishes, success or failure, so
/// observers repaint and a rendered fallback gets one retry. Network/disk
/// caching is handled by `URLCache.shared` (configured in AppDelegate), so this
/// never re-downloads an image already fetched elsewhere in the app.
@MainActor
final class TeamLogoStore: ObservableObject {
    static let shared = TeamLogoStore()

    /// Bumped whenever a new image finishes loading — observe to trigger redraws.
    @Published private(set) var version = 0

    private let images: NSCache<NSString, TeamImage> = {
        let cache = NSCache<NSString, TeamImage>()
        // College basketball alone has 365 teams in one grid.
        cache.countLimit = 600
        cache.totalCostLimit = 48 * 1024 * 1024
        return cache
    }()

    private func cache(_ image: TeamImage, for url: String) {
        let cost = Int(image.size.width) * Int(image.size.height) * 4
        images.setObject(image, forKey: url as NSString, cost: cost)
        tints[url] = nil
    }

    /// Worked out once per badge; `.some(nil)` is a badge with no color in it.
    private var tints: [String: BadgeTint.RGB?] = [:]

    /// The badge's own color, or nil while it loads or if it has none.
    func tint(for url: String?) -> Color? {
        guard let url, !url.isEmpty else { return nil }
        if tints[url] == nil, let image = image(for: url) {
            #if os(macOS)
            let bitmap = image.cgImage(forProposedRect: nil, context: nil, hints: nil)
            #else
            let bitmap = image.cgImage
            #endif
            tints[url] = .some(bitmap.flatMap(BadgeTint.color))
        }
        guard case let .some(.some(rgb)) = tints[url] else { return nil }
        return Color(red: rgb.red, green: rgb.green, blue: rgb.blue)
    }
    private var loading: Set<String> = []
    private var warmTask: Task<Void, Never>?
    /// Consecutive failed loads per URL, cleared the moment one succeeds.
    private var failures: [String: Int] = [:]
    /// When a URL that failed twice may be asked for again.
    private var coolingUntil: [String: Date] = [:]

    /// The cached image for a URL, or nil while it loads (kicking off a fetch).
    /// A URL that has just failed twice is in its cooldown and returns nil
    /// without touching the network until the window is up.
    func image(for url: String) -> TeamImage? {
        if let img = images.object(forKey: url as NSString) { return img }
        if let until = coolingUntil[url], until > Date() { return nil }
        guard !url.isEmpty, let parsed = URL(string: url), !loading.contains(url) else { return nil }
        loading.insert(url)
        Task {
            let img = await Self.load(parsed)
            loading.remove(url)
            if let img {
                failures[url] = nil
                coolingUntil[url] = nil
                cache(img, for: url)
            } else {
                // A rendered fallback is the signal to refresh, so bumping
                // `version` below is what sends the retry: observers redraw and
                // the redraw calls back in here. The cooldown on the second
                // failure is what stops that pair from looping forever.
                let count = (failures[url] ?? 0) + 1
                if count >= 2 {
                    failures[url] = nil
                    coolingUntil[url] = Date().addingTimeInterval(Self.failureCooldown)
                } else {
                    failures[url] = count
                }
            }
            version &+= 1
        }
        return nil
    }

    /// Re-request every logo whose last load failed, ignoring any cooldown —
    /// called when the menu opens, so a crest that blanked out (e.g. two
    /// failures while the network was down after wake) comes back the next
    /// time the user looks, instead of staying a placeholder for hours.
    func retryFailed() {
        let urls = Set(failures.keys).union(coolingUntil.keys)
        guard !urls.isEmpty else { return }
        failures = [:]
        coolingUntil = [:]
        for url in urls { _ = image(for: url) }
    }

    /// Warm a set of logos ahead of a celebration so they're ready to draw.
    func preload(_ urls: [String]) {
        for url in urls { _ = image(for: url) }
    }

    /// Fetch+cache a set of logos (used when the picker shows a sport). If the last refresh
    /// was over 24h ago, re-fetch them all too, swapping each in place once
    /// decoded so nothing flashes to a placeholder.
    ///
    /// Staggered: a batch goes on the wire, then a short pause, rather than
    /// hundreds of requests at once. Warming something else cancels the
    /// previous sweep instead of stacking a second one on top of it.
    func warm(_ urls: [String]) {
        let last = AppDefaults.shared.object(forKey: "logoRefreshedAt") as? Date ?? .distantPast
        let stale = Date().timeIntervalSince(last) > 24 * 3600
        if stale { AppDefaults.shared.set(Date(), forKey: "logoRefreshedAt") }
        let targets = urls.filter { !$0.isEmpty }
        warmTask?.cancel()
        warmTask = Task { [weak self] in
            for (index, url) in targets.enumerated() {
                if Task.isCancelled { return }
                guard let self else { return }
                if self.images.object(forKey: url as NSString) == nil {
                    _ = self.image(for: url) // kicks off its own fetch; doesn't block
                } else if stale, let parsed = URL(string: url) {
                    Task {
                        if let img = await Self.load(parsed) {
                            self.cache(img, for: url)
                            self.version &+= 1
                        }
                    }
                }
                if index % Self.warmBatchSize == Self.warmBatchSize - 1 {
                    try? await Task.sleep(for: Self.warmBatchPause)
                }
            }
        }
    }

    private static let warmBatchSize = 12
    private static let warmBatchPause = Duration.milliseconds(120)
    /// How long a URL that failed twice in a row is left alone. `TimeInterval`
    /// rather than `Duration` because it is compared against `Date()`.
    private static let failureCooldown: TimeInterval = 6 * 3600

    /// Badges sit next to the score files. Staging shows production's.
    private static let hosts: Set<String> = [AppEnvironment.scoresBase.host!.lowercased(), "scores.alldayidreamaboutsports.com"]

    private static func load(_ url: URL) async -> TeamImage? {
        guard let (data, response) = try? await RemoteData.load(
            URLRequest(url: url), maxBytes: 1024 * 1024, hosts: hosts
        ), (response as? HTTPURLResponse)?.statusCode == 200,
           let source = CGImageSourceCreateWithData(data as CFData, [kCGImageSourceShouldCache: false] as CFDictionary),
           CGImageSourceGetCount(source) == 1,
           let properties = CGImageSourceCopyPropertiesAtIndex(source, 0, nil) as? [CFString: Any],
           let width = properties[kCGImagePropertyPixelWidth] as? Int,
           let height = properties[kCGImagePropertyPixelHeight] as? Int,
           width > 0, height > 0, width <= 2048, height <= 2048,
           let image = CGImageSourceCreateImageAtIndex(source, 0, nil) else { return nil }
        #if os(macOS)
        return NSImage(cgImage: image, size: NSSize(width: width, height: height))
        #else
        return UIImage(cgImage: image)
        #endif
    }
}
