import CoreGraphics
import Foundation

/// Where the champion's face is in a splash, in splash pixels.
public struct ArtFocus: Codable, Sendable, Equatable {
    public var x: Double
    public var y: Double
    /// Roughly the height of the head.
    public var size: Double
    /// How well the portrait matched, 0...1.
    public var confidence: Double

    public init(x: Double, y: Double, size: Double, confidence: Double) {
        self.x = x
        self.y = y
        self.size = size
        self.confidence = confidence
    }
}

public extension InkEngine {
    /// A champion's square portrait is almost always cut out of the splash itself. Finding that cut gives the face.
    static func findFocus(splash: CGImage, portrait: CGImage) -> ArtFocus? {
        // The portraits ship with a dark frame, so only the middle is compared.
        let inset = CGFloat(portrait.width) * 0.12
        let inner = CGRect(x: inset, y: inset, width: CGFloat(portrait.width) - inset * 2, height: CGFloat(portrait.height) - inset * 2)
        let full = CGRect(x: 0, y: 0, width: splash.width, height: splash.height)
        guard splash.width > 200, splash.height > 100 else { return nil }

        func scan(width: Int, sides: [Int], window: CGRect?) -> (x: Double, y: Double, side: Double, score: Double)? {
            guard let field = Raster(splash, crop: full, width: width) else { return nil }
            let F = zip3(field), w = field.width, h = field.height
            let results = Results(count: sides.count)
            rows(sides.count) { k in
                let side = sides[k]
                guard side < min(w, h), let t = Raster(portrait, crop: inner, width: side) else { return }
                let T = zip3(t), n = Float(side * t.height)
                var sum = SIMD3<Float>.zero
                for v in T { sum += v }
                let avg = sum / n
                var tt: Float = 0
                let centred = T.map { v -> SIMD3<Float> in let d = v - avg; tt += (d * d).sum(); return d }
                guard tt > 1e-3 else { return }
                let x0 = max(0, Int(window?.minX ?? 0)), x1 = min(w - side, Int(window?.maxX ?? CGFloat(w)))
                let y0 = max(0, Int(window?.minY ?? 0)), y1 = min(h - t.height, Int(window?.maxY ?? CGFloat(h)))
                guard x0 <= x1, y0 <= y1 else { return }
                var best = (score: Float(-1), x: 0, y: 0)
                for y in y0...y1 {
                    for x in x0...x1 {
                        var s = SIMD3<Float>.zero, ss = SIMD3<Float>.zero, cross: Float = 0
                        for yy in 0..<t.height {
                            let row = (y + yy) * w + x, from = yy * side
                            for xx in 0..<side {
                                let v = F[row + xx]
                                s += v
                                ss += v * v
                                cross += (v * centred[from + xx]).sum()
                            }
                        }
                        let ff = (ss - s * s / n).sum()
                        let score = cross / (ff * tt).squareRoot()
                        if ff > 1e-3, score > best.score { best = (score, x, y) }
                    }
                }
                results.set(k, (Double(best.x), Double(best.y), Double(side), Double(best.score)))
            }
            guard let best = results.values.compactMap({ $0 }).max(by: { $0.score < $1.score }) else { return nil }
            let scale = Double(splash.width) / Double(width)
            return (best.x * scale, best.y * scale, best.side * scale, best.score)
        }

        guard let coarse = scan(width: 128, sides: Array(7...34), window: nil) else { return nil }
        let step = 256.0 / Double(splash.width)
        let near = CGRect(x: coarse.x * step - 6, y: coarse.y * step - 6, width: 12, height: 12)
        let guess = Int((coarse.side * step).rounded())
        let fine = scan(width: 256, sides: Array(max(8, guess - 4)...(guess + 4)), window: near) ?? coarse
        let best = fine.score >= coarse.score - 0.1 ? fine : coarse
        guard best.score > 0.55 else { return nil }
        // The compared middle is 76% of the portrait; a head fills about three quarters of that.
        return ArtFocus(
            x: best.x + best.side / 2, y: best.y + best.side * 0.46,
            size: best.side * 0.86, confidence: min(1, best.score)
        )
    }

    private static func zip3(_ m: Raster) -> [SIMD3<Float>] {
        (0..<m.count).map { SIMD3(m.r[$0], m.g[$0], m.b[$0]) }
    }
}

private final class Results: @unchecked Sendable {
    private let lock = NSLock()
    private(set) var values: [(x: Double, y: Double, side: Double, score: Double)?]
    init(count: Int) { values = Array(repeating: nil, count: count) }
    func set(_ index: Int, _ value: (x: Double, y: Double, side: Double, score: Double)) {
        lock.lock()
        values[index] = value
        lock.unlock()
    }
}
