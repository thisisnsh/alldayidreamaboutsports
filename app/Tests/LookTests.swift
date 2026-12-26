import CoreGraphics
import Foundation

// The colors read off badges, and settings saved by older versions.
@main
struct LookTests {
    static func pixels(_ parts: [(count: Int, rgba: [UInt8])]) -> [UInt8] {
        parts.flatMap { part in (0 ..< part.count).flatMap { _ in part.rgba } }
    }

    static func main() throws {
        // A sky blue badge with a lot of white and some gold.
        let city = BadgeTint.pick(pixels([(200, [255, 255, 255, 255]), (150, [108, 171, 221, 255]), (20, [212, 161, 42, 255]), (100, [0, 0, 0, 0])]))[0]
        precondition(city.blue > city.green && city.green > city.red, "the badge's main color wins")

        // Reds either side of 0° count together, and beat a smaller blue.
        let red = BadgeTint.pick(pixels([(60, [220, 10, 30, 255]), (60, [220, 30, 10, 255]), (80, [20, 40, 200, 255])]))
        precondition(red.count == 2 && red[0].red > red[0].blue, "reds aren't split into two hues")
        precondition(red[1].blue > red[1].red, "the blue comes second")

        // Gold trim doesn't outweigh the team's color, but a gold badge is gold.
        let trimmed = BadgeTint.pick(pixels([(160, [237, 187, 0, 255]), (90, [165, 0, 68, 255])]))
        precondition(trimmed.count == 2 && trimmed[0].red > trimmed[0].green * 2, "trim doesn't come first")
        precondition(trimmed[1].green > 0.5 && trimmed[1].blue < 0.2, "but it is the second color")
        let gold = BadgeTint.pick(pixels([(300, [253, 225, 0, 255]), (100, [0, 0, 0, 255])]))[0]
        precondition(gold.red > 0.9 && gold.green > 0.8 && gold.blue < 0.2, "gold teams stay gold")

        // Navy is brought up enough to see on dark glass, and stays blue.
        let navy = BadgeTint.pick(pixels([(300, [10, 20, 70, 255])]))[0]
        precondition(max(navy.red, navy.green, navy.blue) >= 0.69 && navy.blue > navy.red * 2, "dark colors are lifted")

        // Black and white has no color, and neither does an empty picture.
        precondition(BadgeTint.pick(pixels([(200, [0, 0, 0, 255]), (200, [255, 255, 255, 255])])).isEmpty, "no made-up color")
        // One color, and a speck of another, is one color.
        precondition(BadgeTint.pick(pixels([(300, [220, 10, 30, 255]), (4, [20, 40, 200, 255])])).count == 1, "specks don't count")
        precondition(BadgeTint.pick(pixels([(300, [0, 0, 0, 0])])).isEmpty, "nothing opaque")

        // A real picture through the whole path.
        let context = CGContext(data: nil, width: 96, height: 96, bitsPerComponent: 8, bytesPerRow: 0, space: CGColorSpaceCreateDeviceRGB(),
                                bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
        context.setFillColor(CGColor(red: 0.9, green: 0.1, blue: 0.1, alpha: 1))
        context.fillEllipse(in: CGRect(x: 8, y: 8, width: 80, height: 80))
        let drawn = BadgeTint.colors(of: context.makeImage()!)[0]
        precondition(drawn.red > 0.7 && drawn.green < 0.3, "a drawn badge keeps its color")

        // One color a side, and the same color on both sides uses a second one.
        let crimson = BadgeTint.RGB(red: 0.9, green: 0.1, blue: 0.1), scarlet = BadgeTint.RGB(red: 0.9, green: 0.2, blue: 0.1)
        let royal = BadgeTint.RGB(red: 0.1, green: 0.2, blue: 0.9)
        precondition(BadgeTint.pair([crimson, royal], [royal, crimson]) == (crimson, royal), "each side keeps its main color")
        precondition(BadgeTint.pair([crimson], [scarlet, royal]) == (crimson, royal), "the right side changes first")
        precondition(BadgeTint.pair([crimson, royal], [scarlet]) == (royal, scarlet), "or the left, if only it can")
        precondition(BadgeTint.pair([crimson], [scarlet]) == (crimson, scarlet), "nothing else to use")
        precondition(BadgeTint.pair([], [scarlet, royal]) == (nil, scarlet), "a badge with no color")

        // India is orange whoever it plays, and nobody else is.
        for name in ["India", "India Women", "India A", "India Under-19s", "India U19", "India Women U-19"] {
            precondition(BadgeTint.known(team: name)?.count == 1, "\(name) is orange")
        }
        for name in ["Indiana Pacers", "Mumbai Indians", "India Capitals", "Hyderabad (India)", "Indianapolis Colts", "West Indies"] {
            precondition(BadgeTint.known(team: name) == nil, "\(name) keeps its badge's color")
        }
        let india = BadgeTint.known(team: "India")!, dutch = [BadgeTint.RGB(red: 1, green: 0.5, blue: 0), royal]
        precondition(BadgeTint.pair(india, dutch) == (india[0], royal) && BadgeTint.pair(dutch, india) == (royal, india[0]), "the other side changes")

        // Settings from before themes existed keep everything they had.
        let old = try JSONDecoder().decode(PrefSettings.self, from: Data(#"{"theme":"dark","alertLevel":3,"capsuleSize":"large"}"#.utf8))
        precondition(old.theme == .dark && old.alertLevel == 3 && old.capsuleSize == .large && old.colorTheme == nil && old.teamColors == nil)
        var new = old
        new.colorTheme = .floodlight
        new.teamColors = false
        let saved = try JSONDecoder().decode(PrefSettings.self, from: JSONEncoder().encode(new))
        precondition(saved == new, "the new settings are saved")
        precondition(Set(ColorTheme.allCases.map(\.label)).count == ColorTheme.allCases.count)
        print("Look tests passed")
    }
}
