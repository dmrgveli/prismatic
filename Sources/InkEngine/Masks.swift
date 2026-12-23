import CoreGraphics
import Foundation

/// Wear patterns that repeat seamlessly. The app lays them over flat shapes so a stroke looks brushed, drawn or stamped.
public enum InkMask: String, Sendable, CaseIterable {
    /// Felt pen: tiny specks where the paper was dry.
    case marker
    /// A loaded brush: long gaps along the stroke.
    case paint
    /// A rubber stamp that was not pressed evenly.
    case stamp

    /// Share of the ink that stays.
    var coverage: Float {
        switch self {
        case .marker: return 0.93
        case .paint: return 0.80
        case .stamp: return 0.86
        }
    }
}

public extension InkEngine {
    static let maskSize = 512

    /// White with the pattern in the alpha channel, `maskSize` pixels square.
    static func mask(_ kind: InkMask) -> CGImage? {
        let n = maskSize
        var field = [Float](repeating: 0, count: n * n)
        field.withUnsafeMutableBufferPointer { f in
            nonisolated(unsafe) let F = f
            rows(n) { y in
                for x in 0..<n {
                    let u = Float(x) / Float(n), v = Float(y) / Float(n)
                    switch kind {
                    case .marker: F[y * n + x] = tiled(u, v, 150, 150, 21, 2)
                    case .paint: F[y * n + x] = tiled(u, v, 3, 84, 9, 3)
                    case .stamp: F[y * n + x] = tiled(u, v, 13, 17, 7, 4)
                    }
                }
            }
        }
        let sorted = field.sorted()
        let edge = sorted[Int(Float(sorted.count - 1) * kind.coverage)]
        let full = sorted[Int(Float(sorted.count - 1) * max(0, kind.coverage - 0.10))]
        let values = field
        return compose(n, n, alpha: true) { i, _, _ in
            (1, 1, 1, 1 - (values[i] - full) / max(0.0001, edge - full))
        }
    }

    /// The same material in another colour: keeps the light and dark of the texture, replaces its hue.
    static func retint(_ image: CGImage, to hex: UInt32) -> CGImage? {
        guard let source = Raster(image, crop: CGRect(x: 0, y: 0, width: image.width, height: image.height), width: image.width) else { return nil }
        let luma = source.luma
        let mean = max(0.01, luma.reduce(0, +) / Float(luma.count))
        let ink = hexRGB(hex)
        return compose(source.width, source.height, alpha: false) { i, _, _ in
            let k = luma[i] / mean
            return (ink.x * k, ink.y * k, ink.z * k, 1)
        }
    }

    /// An ink-only picture printed the other way round: its bare paper in `hex`, its ink left out. For pictures on something black.
    static func reversed(_ image: CGImage, in hex: UInt32) -> CGImage? {
        let w = image.width, h = image.height
        guard let context = CGContext(
            data: nil, width: w, height: h, bitsPerComponent: 8, bytesPerRow: 0,
            space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue
        ) else { return nil }
        let box = CGRect(x: 0, y: 0, width: w, height: h)
        context.setFillColor(CGColor(gray: 1, alpha: 1))
        context.fill(box)
        context.draw(image, in: box)
        guard let sheet = context.makeImage(), let source = Raster(sheet, crop: box, width: w) else { return nil }
        let paper = source.luma, ink = hexRGB(hex)
        return compose(w, h, alpha: true) { i, _, _ in (ink.x, ink.y, ink.z, paper[i]) }
    }

    /// Fractal value noise whose lattice wraps, so the right edge continues on the left.
    private static func tiled(_ u: Float, _ v: Float, _ fx: Int, _ fy: Int, _ seed: Int, _ octaves: Int) -> Float {
        var sum: Float = 0, amplitude: Float = 0.5, kx = fx, ky = fy, total: Float = 0
        for o in 0..<octaves {
            let x = u * Float(kx), y = v * Float(ky)
            let x0 = Int(x), y0 = Int(y)
            let tx = x - Float(x0), ty = y - Float(y0)
            let a = tx * tx * (3 - 2 * tx), b = ty * ty * (3 - 2 * ty)
            let xw = (x0 + 1) % kx, yw = (y0 + 1) % ky
            let p = hash2(x0 % kx, y0 % ky, seed + o * 7), q = hash2(xw, y0 % ky, seed + o * 7)
            let r = hash2(x0 % kx, yw, seed + o * 7), s = hash2(xw, yw, seed + o * 7)
            sum += amplitude * (p + (q - p) * a + (r - p) * b + (p - q - r + s) * a * b)
            total += amplitude
            amplitude *= 0.5
            kx *= 2
            ky *= 2
        }
        return sum / total
    }
}
