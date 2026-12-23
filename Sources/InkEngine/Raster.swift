import CoreGraphics
import Foundation

/// A small planar float image. Everything in the engine works on these, so one treatment can feed the next.
public struct Raster: Sendable {
    public let width: Int
    public let height: Int
    public var r: [Float]
    public var g: [Float]
    public var b: [Float]

    public var count: Int { width * height }

    init(width: Int, height: Int) {
        self.width = width
        self.height = height
        r = [Float](repeating: 0, count: width * height)
        g = r
        b = r
    }

    /// Draws `crop` of the image (top-left origin, in image pixels) into a raster of the given width.
    public init?(_ image: CGImage, crop: CGRect, width: Int) {
        let bounds = CGRect(x: 0, y: 0, width: image.width, height: image.height)
        let region = crop.integral.intersection(bounds)
        guard width > 0, region.width >= 1, region.height >= 1, let cut = image.cropping(to: region) else { return nil }
        let height = max(1, Int((Double(width) * region.height / region.width).rounded()))
        var pixels = [UInt8](repeating: 0, count: width * height * 4)
        let drawn = pixels.withUnsafeMutableBytes { buffer -> Bool in
            guard let context = CGContext(
                data: buffer.baseAddress, width: width, height: height, bitsPerComponent: 8, bytesPerRow: width * 4,
                space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue
            ) else { return false }
            context.interpolationQuality = .high
            context.draw(cut, in: CGRect(x: 0, y: 0, width: width, height: height))
            return true
        }
        guard drawn else { return nil }
        self.init(width: width, height: height)
        for i in 0..<count {
            r[i] = Float(pixels[i * 4]) / 255
            g[i] = Float(pixels[i * 4 + 1]) / 255
            b[i] = Float(pixels[i * 4 + 2]) / 255
        }
    }

    var luma: [Float] {
        var out = [Float](repeating: 0, count: count)
        for i in 0..<count { out[i] = 0.299 * r[i] + 0.587 * g[i] + 0.114 * b[i] }
        return out
    }

    func blurred(_ sigma: Float) -> Raster {
        var out = self
        out.r = blur(r, width, height, sigma)
        out.g = blur(g, width, height, sigma)
        out.b = blur(b, width, height, sigma)
        return out
    }
}

/// Runs a pixel function over the whole image and packs the result. `alpha` keeps the ink-only treatments transparent.
func compose(_ width: Int, _ height: Int, alpha: Bool, _ pixel: @escaping @Sendable (Int, Int, Int) -> (Float, Float, Float, Float)) -> CGImage? {
    var bytes = [UInt8](repeating: 0, count: width * height * 4)
    bytes.withUnsafeMutableBufferPointer { buffer in
        nonisolated(unsafe) let out = buffer
        rows(height) { y in
            for x in 0..<width {
                let i = y * width + x
                let (r, g, b, a) = pixel(i, x, y)
                let A = alpha ? max(0, min(1, a)) : 1
                out[i * 4] = UInt8(max(0, min(1, r)) * A * 255 + 0.5)
                out[i * 4 + 1] = UInt8(max(0, min(1, g)) * A * 255 + 0.5)
                out[i * 4 + 2] = UInt8(max(0, min(1, b)) * A * 255 + 0.5)
                out[i * 4 + 3] = UInt8(A * 255 + 0.5)
            }
        }
    }
    let info = CGBitmapInfo(rawValue: (alpha ? CGImageAlphaInfo.premultipliedLast : .noneSkipLast).rawValue)
    guard let provider = CGDataProvider(data: Data(bytes) as CFData) else { return nil }
    return CGImage(
        width: width, height: height, bitsPerComponent: 8, bitsPerPixel: 32, bytesPerRow: width * 4,
        space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: info, provider: provider,
        decode: nil, shouldInterpolate: true, intent: .defaultIntent
    )
}

func rows(_ count: Int, _ body: @escaping @Sendable (Int) -> Void) {
    DispatchQueue.concurrentPerform(iterations: count, execute: body)
}

// MARK: - Blur

func blur(_ source: [Float], _ w: Int, _ h: Int, _ sigma: Float) -> [Float] {
    if sigma <= 0.05 { return source }
    // A wide blur has no detail to lose, so it runs on a smaller copy.
    if sigma > 9 {
        let factor = max(2, Int(sigma / 4))
        let sw = max(2, w / factor), sh = max(2, h / factor)
        let small = resample(source, w, h, sw, sh)
        let soft = blurDirect(small, sw, sh, sigma * Float(sw) / Float(w))
        return resampleLinear(soft, sw, sh, w, h)
    }
    return blurDirect(source, w, h, sigma)
}

private func blurDirect(_ source: [Float], _ w: Int, _ h: Int, _ sigma: Float) -> [Float] {
    let radius = max(1, Int((sigma * 2.6).rounded(.up)))
    var kernel = (0...(2 * radius)).map { exp(-Float(($0 - radius) * ($0 - radius)) / (2 * sigma * sigma)) }
    let sum = kernel.reduce(0, +)
    kernel = kernel.map { $0 / sum }
    let k = kernel
    var middle = [Float](repeating: 0, count: source.count)
    var result = middle
    middle.withUnsafeMutableBufferPointer { m in
        nonisolated(unsafe) let M = m
        source.withUnsafeBufferPointer { s in
            nonisolated(unsafe) let S = s
            rows(h) { y in
                let row = y * w
                for x in 0..<w {
                    var v: Float = 0
                    if x >= radius && x + radius < w {
                        for i in 0...(2 * radius) { v += S[row + x - radius + i] * k[i] }
                    } else {
                        for i in 0...(2 * radius) { v += S[row + min(w - 1, max(0, x - radius + i))] * k[i] }
                    }
                    M[row + x] = v
                }
            }
        }
    }
    result.withUnsafeMutableBufferPointer { o in
        nonisolated(unsafe) let O = o
        middle.withUnsafeBufferPointer { m in
            nonisolated(unsafe) let M = m
            rows(h) { y in
                let row = y * w
                for x in 0..<w { O[row + x] = 0 }
                for i in 0...(2 * radius) {
                    let from = min(h - 1, max(0, y - radius + i)) * w
                    let weight = k[i]
                    for x in 0..<w { O[row + x] += M[from + x] * weight }
                }
            }
        }
    }
    return result
}

/// Box average down to a smaller size.
func resample(_ s: [Float], _ w: Int, _ h: Int, _ nw: Int, _ nh: Int) -> [Float] {
    var out = [Float](repeating: 0, count: nw * nh)
    for y in 0..<nh {
        let y0 = y * h / nh, y1 = max(y0 + 1, (y + 1) * h / nh)
        for x in 0..<nw {
            let x0 = x * w / nw, x1 = max(x0 + 1, (x + 1) * w / nw)
            var v: Float = 0
            for yy in y0..<y1 { for xx in x0..<x1 { v += s[yy * w + xx] } }
            out[y * nw + x] = v / Float((y1 - y0) * (x1 - x0))
        }
    }
    return out
}

func resampleLinear(_ s: [Float], _ w: Int, _ h: Int, _ nw: Int, _ nh: Int) -> [Float] {
    var out = [Float](repeating: 0, count: nw * nh)
    out.withUnsafeMutableBufferPointer { o in
        nonisolated(unsafe) let O = o
        s.withUnsafeBufferPointer { p in
            nonisolated(unsafe) let P = p
            rows(nh) { y in
                let fy = max(0, (Float(y) + 0.5) * Float(h) / Float(nh) - 0.5), y0 = min(h - 1, Int(fy)), y1 = min(h - 1, y0 + 1), ty = fy - Float(y0)
                for x in 0..<nw {
                    let fx = max(0, (Float(x) + 0.5) * Float(w) / Float(nw) - 0.5), x0 = min(w - 1, Int(fx)), x1 = min(w - 1, x0 + 1), tx = fx - Float(x0)
                    let a = P[y0 * w + x0] * (1 - tx) + P[y0 * w + x1] * tx
                    let b = P[y1 * w + x0] * (1 - tx) + P[y1 * w + x1] * tx
                    O[y * nw + x] = a * (1 - ty) + b * ty
                }
            }
        }
    }
    return out
}

// MARK: - Noise

@inline(__always) func hash2(_ x: Int, _ y: Int, _ k: Int) -> Float {
    var h = UInt64(bitPattern: Int64(x &* 374761393 &+ y &* 668265263 &+ k &* 1274126177))
    h = (h ^ (h >> 13)) &* 1274126177
    h ^= h >> 16
    return Float(h % 65536) / 65536
}

@inline(__always) func valueNoise(_ x: Float, _ y: Float, _ k: Int) -> Float {
    let fxi = x.rounded(.down), fyi = y.rounded(.down)
    let xi = Int(fxi), yi = Int(fyi)
    let fx = x - fxi, fy = y - fyi
    let u = fx * fx * (3 - 2 * fx), v = fy * fy * (3 - 2 * fy)
    let a = hash2(xi, yi, k), b = hash2(xi + 1, yi, k), c = hash2(xi, yi + 1, k), d = hash2(xi + 1, yi + 1, k)
    return a + (b - a) * u + (c - a) * v + (a - b - c + d) * u * v
}

func fbm(_ x: Float, _ y: Float, _ k: Int, _ octaves: Int = 4) -> Float {
    var sum: Float = 0, amplitude: Float = 0.5, frequency: Float = 1
    for i in 0..<octaves {
        sum += amplitude * valueNoise(x * frequency, y * frequency, k + i * 7)
        amplitude *= 0.5
        frequency *= 2.03
    }
    return sum
}

struct SeededRNG {
    var state: UInt64
    mutating func next() -> Float {
        state ^= state << 13
        state ^= state >> 7
        state ^= state << 17
        return Float(state % 1_000_003) / 1_000_003
    }
}

// MARK: - Colour

func lab(_ r: Float, _ g: Float, _ b: Float) -> SIMD3<Float> {
    func linear(_ c: Float) -> Float { c > 0.04045 ? powf((c + 0.055) / 1.055, 2.4) : c / 12.92 }
    let R = linear(r), G = linear(g), B = linear(b)
    let x = (0.4124 * R + 0.3576 * G + 0.1805 * B) / 0.95047
    let y = 0.2126 * R + 0.7152 * G + 0.0722 * B
    let z = (0.0193 * R + 0.1192 * G + 0.9505 * B) / 1.08883
    func f(_ t: Float) -> Float { t > 0.008856 ? cbrtf(t) : 7.787 * t + 16 / 116 }
    let fx = f(x), fy = f(y), fz = f(z)
    return SIMD3(116 * fy - 16, 500 * (fx - fy), 200 * (fy - fz))
}

func rgb(_ c: SIMD3<Float>) -> SIMD3<Float> {
    let fy = (c.x + 16) / 116, fx = fy + c.y / 500, fz = fy - c.z / 200
    func g(_ t: Float) -> Float { t * t * t > 0.008856 ? t * t * t : (t - 16 / 116) / 7.787 }
    let x = g(fx) * 0.95047, y = g(fy), z = g(fz) * 1.08883
    func encode(_ c: Float) -> Float { let v = max(0, c); return v > 0.0031308 ? 1.055 * powf(v, 1 / 2.4) - 0.055 : 12.92 * v }
    return SIMD3(
        encode(3.2406 * x - 1.5372 * y - 0.4986 * z),
        encode(-0.9689 * x + 1.8758 * y + 0.0415 * z),
        encode(0.0557 * x - 0.2040 * y + 1.0570 * z)
    )
}

func hexRGB(_ v: UInt32) -> SIMD3<Float> {
    SIMD3(Float(v >> 16 & 255) / 255, Float(v >> 8 & 255) / 255, Float(v & 255) / 255)
}

func labPlanes(_ m: Raster) -> [SIMD3<Float>] {
    var out = [SIMD3<Float>](repeating: .zero, count: m.count)
    out.withUnsafeMutableBufferPointer { o in
        nonisolated(unsafe) let O = o
        rows(m.height) { y in
            for x in 0..<m.width { let i = y * m.width + x; O[i] = lab(m.r[i], m.g[i], m.b[i]) }
        }
    }
    return out
}
