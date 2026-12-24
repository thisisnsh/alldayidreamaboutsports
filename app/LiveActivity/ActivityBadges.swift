import Foundation
import UIKit

/// Badges for pinned scores. A Live Activity can't download anything, so the
/// app leaves a small copy where the extension can read it.
enum ActivityBadges {
    enum Side: String { case home, away }

    private static let group = "group.com.thisisnsh.alldaysports"
    /// Bigger than any badge the Lock Screen draws. The system refuses images
    /// much larger than the space they're shown in.
    private static let pixels: CGFloat = 132

    /// nil when the app group isn't set up, which only costs the badges.
    private static var folder: URL? {
        FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: group)?
            .appending(path: "badges", directoryHint: .isDirectory)
    }

    private static func file(_ matchId: Int, _ side: Side) -> URL? {
        folder?.appending(path: "\(matchId)-\(side.rawValue).png")
    }

    static func load(_ matchId: Int, _ side: Side) -> UIImage? {
        file(matchId, side).flatMap { UIImage(contentsOfFile: $0.path) }
    }

    static func save(_ image: UIImage?, for matchId: Int, _ side: Side) {
        guard let image, image.size.width > 0, image.size.height > 0, let folder, let file = file(matchId, side) else { return }
        let scale = min(1, pixels / max(image.size.width, image.size.height))
        let size = CGSize(width: image.size.width * scale, height: image.size.height * scale)
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        let data = UIGraphicsImageRenderer(size: size, format: format).pngData { _ in image.draw(in: CGRect(origin: .zero, size: size)) }
        try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        try? data.write(to: file, options: .atomic)
    }

    /// Drop the badges of matches that aren't pinned any more.
    static func removeAll(except matchIds: Set<Int>) {
        guard let folder, let files = try? FileManager.default.contentsOfDirectory(at: folder, includingPropertiesForKeys: nil) else { return }
        for file in files {
            let id = file.lastPathComponent.split(separator: "-").first.flatMap { Int($0) }
            if id.map(matchIds.contains) != true { try? FileManager.default.removeItem(at: file) }
        }
    }
}
