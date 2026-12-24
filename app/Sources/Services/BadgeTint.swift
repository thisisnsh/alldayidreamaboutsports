import CoreGraphics

/// The one color a badge is remembered by: Manchester City's sky blue, not the
/// average of everything in it. Nothing sends team colors, and a badge always
/// has them.
enum BadgeTint {
    struct RGB: Equatable {
        var red: Double
        var green: Double
        var blue: Double
    }

    private static let side = 24

    static func color(of image: CGImage) -> RGB? {
        var pixels = [UInt8](repeating: 0, count: side * side * 4)
        let drawn = pixels.withUnsafeMutableBytes { buffer -> Bool in
            guard let context = CGContext(
                data: buffer.baseAddress, width: side, height: side, bitsPerComponent: 8, bytesPerRow: side * 4,
                space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
            ) else { return false }
            context.interpolationQuality = .medium
            context.draw(image, in: CGRect(x: 0, y: 0, width: side, height: side))
            return true
        }
        return drawn ? pick(pixels) : nil
    }

    /// The strongest hue among RGBA pixels, or nil for a badge that's all
    /// black, white and grey.
    static func pick(_ pixels: [UInt8]) -> RGB? {
        struct Bin { var weight = 0.0, red = 0.0, green = 0.0, blue = 0.0 }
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
            // Gold is trim on most badges: crowns, stars, lettering. It only wins
            // where there's little else.
            let isGold = (15 ... 65).contains(hsv.hue)
            let weight = hsv.saturation * hsv.value * (isGold ? 0.2 : 1)
            let bin = Int((hsv.hue + 15) / 30) % 12
            bins[bin].weight += weight
            bins[bin].red += red * weight
            bins[bin].green += green * weight
            bins[bin].blue += blue * weight
        }
        guard let best = bins.max(by: { $0.weight < $1.weight }), opaque > 0, best.weight / opaque > 0.04 else { return nil }
        return lifted(RGB(red: best.red / best.weight, green: best.green / best.weight, blue: best.blue / best.weight))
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
