import CoreGraphics

/// The colors a badge is remembered by: Bengaluru's red and gold, not the
/// average of everything in it. Nothing sends team colors, and a badge always
/// has them.
enum BadgeTint {
    struct RGB: Equatable {
        var red: Double
        var green: Double
        var blue: Double
    }

    /// Big enough that thin stripes and lettering keep their own color instead
    /// of mixing with what's around them.
    private static let side = 64

    static func colors(of image: CGImage) -> [RGB] {
        var pixels = [UInt8](repeating: 0, count: side * side * 4)
        let drawn = pixels.withUnsafeMutableBytes { buffer -> Bool in
            guard let context = CGContext(
                data: buffer.baseAddress, width: side, height: side, bitsPerComponent: 8, bytesPerRow: side * 4,
                space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
            ) else { return false }
            context.interpolationQuality = .low
            context.draw(image, in: CGRect(x: 0, y: 0, width: side, height: side))
            return true
        }
        return drawn ? pick(pixels) : []
    }

    /// The strongest hue among RGBA pixels, then the next clearly different one
    /// if there's enough of it. Empty for a badge that's all black, white and grey.
    static func pick(_ pixels: [UInt8]) -> [RGB] {
        struct Bin {
            /// How much of the badge it is, and how much that counts.
            var amount = 0.0, weight = 0.0
            /// The color itself leans on the purest pixels.
            var pure = 0.0, red = 0.0, green = 0.0, blue = 0.0
            var color: RGB { RGB(red: red / pure, green: green / pure, blue: blue / pure) }
        }
        // Twelve hues, turned half a step so the reds either side of 0° share one.
        var bins = [Bin](repeating: Bin(), count: 12)
        var opaque = 0.0
        for index in stride(from: 0, to: pixels.count - 3, by: 4) where pixels[index + 3] > 128 {
            let alpha = Double(pixels[index + 3])
            let red = min(1, Double(pixels[index]) / alpha)
            let green = min(1, Double(pixels[index + 1]) / alpha)
            let blue = min(1, Double(pixels[index + 2]) / alpha)
            opaque += 1
            let hsv = hsv(red, green, blue)
            guard hsv.saturation > 0.25, hsv.value > 0.18 else { continue }
            // Gold is trim on most badges: crowns, stars, lettering. It only comes
            // first where there's little else.
            let isGold = (15 ... 65).contains(hsv.hue)
            let amount = hsv.saturation * hsv.value, pure = amount * amount * amount
            let bin = Int((hsv.hue + 15) / 30) % 12
            bins[bin].amount += amount
            bins[bin].weight += amount * (isGold ? 0.2 : 1)
            bins[bin].pure += pure
            bins[bin].red += red * pure
            bins[bin].green += green * pure
            bins[bin].blue += blue * pure
        }
        guard let best = bins.max(by: { $0.weight < $1.weight }), opaque > 0, best.amount / opaque > 0.02 else { return [] }
        let first = best.color
        // Trim can be the second color, but not if there's another real one.
        let second = bins.filter { $0.amount / opaque > 0.02 && $0.amount > best.amount * 0.12 && distance($0.color, first) > similar }
            .max { $0.amount + $0.weight < $1.amount + $1.weight }?.color
        return [first, second].compactMap { $0 }.map(lifted)
    }

    /// One color a side. Two teams in much the same color would look like one, so
    /// then a side takes its badge's second color: the right one if it has one.
    static func pair(_ left: [RGB], _ right: [RGB]) -> (left: RGB?, right: RGB?) {
        guard let first = left.first, let other = right.first, distance(first, other) <= similar else {
            return (left.first, right.first)
        }
        if let second = right.dropFirst().first, distance(first, second) > similar { return (first, second) }
        if let second = left.dropFirst().first, distance(second, other) > similar { return (second, other) }
        return (first, other)
    }

    /// Teams known by a color their badge doesn't lead with. India plays in
    /// orange in every sport; the only color it has, so an opponent in orange
    /// is the one to change.
    static func known(team name: String) -> [RGB]? {
        isIndia(name) ? [RGB(red: 1, green: 0.54, blue: 0.12)] : nil
    }

    /// The national side and its women's, A and youth teams, by their names in
    /// the catalog. Not Indiana, Mumbai Indians or a club called India something.
    private static func isIndia(_ name: String) -> Bool {
        let words = name.lowercased().split(separator: " ")
        guard words.first == "india" else { return false }
        return words.dropFirst().allSatisfy { word in
            ["women", "men", "a"].contains(word) || word.hasPrefix("under-") || (word.hasPrefix("u") && word.contains(where: \.isNumber))
        }
    }

    /// Hues closer than this read as the same color.
    private static let similar = 28.0

    /// Degrees between two hues, the short way round.
    private static func distance(_ a: RGB, _ b: RGB) -> Double {
        let apart = abs(hsv(a.red, a.green, a.blue).hue - hsv(b.red, b.green, b.blue).hue)
        return min(apart, 360 - apart)
    }

    /// Navy and maroon vanish on dark glass: bring them up without changing hue.
    private static func lifted(_ color: RGB) -> RGB {
        let brightest = max(color.red, color.green, color.blue)
        guard brightest > 0, brightest < 0.7 else { return color }
        let scale = 0.7 / brightest
        return RGB(red: color.red * scale, green: color.green * scale, blue: color.blue * scale)
    }

    private static func hsv(_ red: Double, _ green: Double, _ blue: Double) -> (hue: Double, saturation: Double, value: Double) {
        let high = max(red, green, blue), spread = high - min(red, green, blue)
        guard high > 0, spread > 0 else { return (0, 0, high) }
        let sixth: Double = if high == red {
            (green - blue) / spread
        } else if high == green {
            2 + (blue - red) / spread
        } else {
            4 + (red - green) / spread
        }
        return ((sixth * 60 + 360).truncatingRemainder(dividingBy: 360), spread / high, high)
    }
}
