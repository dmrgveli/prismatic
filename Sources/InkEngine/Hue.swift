import CoreGraphics
import Foundation

public extension InkEngine {
    /// The colour one remembers of a picture: the strongest hue that covers a fair part of it. Skin and hair count less than cloth, magic and armour.
    /// Nil for pictures without colour.
    static func signature(of image: CGImage) -> UInt32? {
        guard let m = Raster(image, crop: CGRect(x: Double(image.width) * 0.08, y: Double(image.height) * 0.08, width: Double(image.width) * 0.84, height: Double(image.height) * 0.84), width: 72) else { return nil }
        let bins = 24
        var weight = [Float](repeating: 0, count: bins), a = weight, b = weight
        for i in 0..<m.count {
            let c = lab(m.r[i], m.g[i], m.b[i]), chroma = (c.y * c.y + c.z * c.z).squareRoot()
            guard chroma > 14, c.x > 16, c.x < 94 else { continue }
            let hue = atan2f(c.z, c.y), degrees = (hue * 180 / .pi + 360).truncatingRemainder(dividingBy: 360)
            // From salmon to sand: faces, wood, leather.
            let isSkin = degrees > 38 && degrees < 82 && chroma < 52
            let w = powf(chroma / 60, 1.7) * (isSkin ? 0.22 : 1), bin = min(bins - 1, Int(degrees / 360 * Float(bins)))
            weight[bin] += w
            a[bin] += cosf(hue) * w
            b[bin] += sinf(hue) * w
        }
        // Neighbours belong together, a hue rarely keeps to one bin.
        let sums = (0..<bins).map { weight[$0] + 0.6 * (weight[($0 + 1) % bins] + weight[($0 + bins - 1) % bins]) }
        guard let best = sums.indices.max(by: { sums[$0] < sums[$1] }), sums[best] > Float(m.count) * 0.012 else { return nil }
        let around = [best, (best + 1) % bins, (best + bins - 1) % bins]
        let x = around.reduce(Float(0)) { $0 + a[$1] }, y = around.reduce(Float(0)) { $0 + b[$1] }, hue = atan2f(y, x)
        return hex(hue: hue, chroma: 56, light: 60)
    }

    /// The same hue at another lightness, as vivid as the screen allows up to `chroma`.
    static func hex(hue: Float, chroma: Float, light: Float) -> UInt32 {
        var chroma = chroma
        while chroma > 0 {
            let c = rgb(SIMD3(light, cosf(hue) * chroma, sinf(hue) * chroma))
            // Too much of one light, or less than none of another: the colour would come out as a different one.
            if c.x <= 1.004, c.y <= 1.004, c.z <= 1.004 {
                let packed = pack(c), off = InkEngine.hue(of: packed) - hue
                if abs(atan2f(sinf(off), cosf(off))) < 0.05 { return packed }
            }
            chroma -= 3
        }
        return pack(rgb(SIMD3(light, 0, 0)))
    }

    static func hue(of hex: UInt32) -> Float { let c = hexRGB(hex), l = lab(c.x, c.y, c.z); return atan2f(l.z, l.y) }

    /// How well one colour can be read on another, from 1 to 21.
    static func contrast(_ one: UInt32, _ two: UInt32) -> Double {
        func light(_ hex: UInt32) -> Double {
            let c = hexRGB(hex)
            func f(_ v: Float) -> Double { let v = Double(v); return v > 0.03928 ? pow((v + 0.055) / 1.055, 2.4) : v / 12.92 }
            return 0.2126 * f(c.x) + 0.7152 * f(c.y) + 0.0722 * f(c.z)
        }
        let a = light(one), b = light(two)
        return (max(a, b) + 0.05) / (min(a, b) + 0.05)
    }

    private static func pack(_ c: SIMD3<Float>) -> UInt32 {
        func byte(_ v: Float) -> UInt32 { UInt32(max(0, min(255, (v * 255).rounded()))) }
        return byte(c.x) << 16 | byte(c.y) << 8 | byte(c.z)
    }
}
