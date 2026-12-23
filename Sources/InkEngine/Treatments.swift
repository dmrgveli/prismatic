import CoreGraphics
import Foundation

/// The ways the app redraws a piece of splash art.
public enum InkTreatment: String, Sendable, CaseIterable {
    /// Leaded glass: flat luminous panes, painted detail, dark lead between them.
    case glass
    /// A few flat print inks with a black key drawing on top.
    case litho
    /// Black line engraving on transparent ground.
    case engraving
    /// High-contrast photocopy with coarse dots, on transparent ground.
    case xerox
    /// The painting itself, cleaned up for large sizes.
    case paint
    /// A brown print from a glass plate.
    case albumen
    /// Cold and blue, for somebody who has to stay outside.
    case frost
    /// Black ink on ivory.
    case sumi

    /// Ink-only treatments keep the sheet underneath visible.
    public var isTransparent: Bool { self == .engraving || self == .xerox }
}

public struct InkRequest: Sendable {
    public var treatment: InkTreatment
    /// Region of the source picture, in its own pixels, top-left origin.
    public var crop: CGRect
    /// Width of the result in pixels.
    public var width: Int
    /// Icons need finer detail than windows and posters.
    public var isIcon: Bool

    public init(_ treatment: InkTreatment, crop: CGRect, width: Int, isIcon: Bool = false) {
        self.treatment = treatment
        self.crop = crop
        self.width = width
        self.isIcon = isIcon
    }
}

public enum InkEngine {
    /// Bump when a treatment changes, so old files on disk are not reused.
    public static let version = 7

    /// Slow (tens of milliseconds for an icon, up to about a second for a tall window). Call it off the main thread.
    public static func render(_ request: InkRequest, from image: CGImage) -> CGImage? {
        guard let source = Raster(image, crop: request.crop, width: request.width) else { return nil }
        switch request.treatment {
        case .glass: return glass(source, icon: request.isIcon)
        case .litho: return litho(source, icon: request.isIcon)
        case .engraving: return engraving(source, icon: request.isIcon)
        case .xerox: return xerox(source, icon: request.isIcon)
        case .paint: return paint(source)
        case .albumen: return albumen(source, icon: request.isIcon)
        case .frost: return frost(source, icon: request.isIcon)
        case .sumi: return sumi(source, icon: request.isIcon)
        }
    }
}

// MARK: - Paint

func paint(_ m0: Raster) -> CGImage? {
    let w = m0.width, h = m0.height
    let k = kuwahara(m0.blurred(0.8), 4)
    var m = m0
    let mix: Float = 0.65
    for i in 0..<m.count {
        m.r[i] = k.r[i] * mix + m0.r[i] * (1 - mix)
        m.g[i] = k.g[i] * mix + m0.g[i] * (1 - mix)
        m.b[i] = k.b[i] * mix + m0.b[i] * (1 - mix)
    }
    let L = m.luma, B = blur(L, w, h, 2.2), art = m
    return compose(w, h, alpha: false) { i, _, _ in
        let crisp = max(-0.12, min(0.12, L[i] - B[i])) * 0.9, l = L[i]
        func f(_ c: Float) -> Float { max(0, (l + (c - l) * 1.1 + crisp - 0.5) * 1.06 + 0.5) }
        return (f(art.r[i]), f(art.g[i]), f(art.b[i]), 1)
    }
}

// MARK: - Engraving

func engraving(_ m: Raster, icon: Bool) -> CGImage? {
    let w = m.width, h = m.height, W = Float(w)
    let period: Float = icon ? max(3.2, W / 46) : max(4.4, W / 122), swing: Float = icon ? 14 : 26
    let base = normalize(blur(m.luma, w, h, icon ? 0.7 : 1), w, h, W * (icon ? 0.16 : 0.09), 0.72)
    // Dark paintings need more light before they can be cut into lines.
    let lift = max(0.06, min(0.26, 0.60 - mean(base))), gamma: Float = 0.76
    let soft = blur(base, w, h, 5)
    let e = edges(base, w, h, sigma: icon ? 1.1 : 1.5, strength: 16, eps: 0.42, phi: 9)
    let sine = sinf(0.10), cosine = cosf(0.10), sine2 = sinf(0.72), cosine2 = cosf(0.72)
    return compose(w, h, alpha: true) { i, xi, yi in
        let x = Float(xi), y = Float(yi)
        let wander = (fbm(x / 90, y / 90, 3, 3) - 0.5) * 9
        let t = powf(max(0, min(1, base[i] + lift)), gamma)
        let u = (x * sine + y * cosine + soft[i] * swing + wander) / period
        let phase = abs(u - u.rounded(.down) - 0.5) * 2
        let cover = powf(1 - t, 0.9) * 1.12 - 0.07
        var k = 1 - min(1, max(0, (phase - cover) * period * 0.42 + 0.5))
        if t < 0.42 {
            let u2 = (x * cosine2 - y * sine2 + soft[i] * swing * 0.6) / (period * 1.05)
            let q = abs(u2 - u2.rounded(.down) - 0.5) * 2
            k = max(k, 1 - min(1, max(0, (q - (0.42 - t) * 2) * period * 0.42 + 0.5)))
        }
        if t > 0.93 { k = 0 }
        k = max(k, 1 - e[i])
        k *= 0.86 + 0.14 * min(1, fbm(x / 3, y / 3, 9, 2) * 2.2)
        return (0.102, 0.071, 0.047, k)
    }
}

// MARK: - Xerox

func xerox(_ m: Raster, icon: Bool) -> CGImage? {
    let w = m.width, h = m.height, W = Float(w)
    let period: Float = icon ? max(3.4, W / 48) : max(4.6, W / 130)
    let L = normalize(blur(m.luma, w, h, icon ? 0.6 : 0.9), w, h, W * 0.12, 0.7)
    let light = mean(L)
    let lift = max(0.08, min(0.24, 0.62 - light)), gamma = max(0.62, min(0.92, 0.5 + light * 0.75))
    let e = edges(L, w, h, sigma: icon ? 1.0 : 1.5, strength: 15, eps: 0.42, phi: 9)
    return compose(w, h, alpha: true) { i, xi, yi in
        let x = Float(xi), y = Float(yi)
        let t0 = powf(max(0, min(1, L[i])), gamma)
        let t = max(0, min(1, (t0 - 0.5) * 1.5 + 0.5 + lift))
        let u = (x + y) * 0.7071 / period, v = (x - y) * 0.7071 / period
        let screen = 0.5 + 0.25 * (cosf(2 * .pi * u) + cosf(2 * .pi * v))
        var k = max(0, min(1, (screen - t) * period * 0.55 + 0.5))
        if t > 0.80 { k = 0 }
        if t < 0.24 { k = 1 }
        k = max(k, 1 - e[i])
        let speck = hash2(xi, yi, 12)
        if k > 0.5 {
            if speck > 0.985 { k = 0.25 }
            if fbm(x / 34, y / 5, 41, 3) > 0.70 { k *= 0.72 }
        } else if speck > 0.9988 {
            k = 0.8
        }
        return (0.078, 0.063, 0.086, k)
    }
}

// MARK: - Lithograph

/// The ink shelf. Cream and the key are always on press; the picture picks up to six more.
private let inkShelf: [UInt32] = [
    0xE8B184, 0xE8A92C, 0xD8492A, 0xC4714A, 0xA3303A, 0x8E2140, 0xE8636F, 0x6E3A2A, 0xB9793F, 0xA9B86A, 0x5D7356, 0x3F5D3A,
    0x2E8577, 0x6FCDB0, 0x8FC6C0, 0x3D8F95, 0x2C6A78, 0x1C3F55, 0x6C9DC6, 0x2B2F52, 0x3A2A4A, 0x9CC7C4
]

func litho(_ m0: Raster, icon: Bool) -> CGImage? {
    let w = m0.width, h = m0.height, W = Float(w), n = w * h
    let m = kuwahara(m0.blurred(icon ? 0.6 : 1.2), icon ? 5 : max(6, w / 78))
    let tone = normalize(m.luma, w, h, W * 0.16, 0.75)
    let colours = labPlanes(m)
    let saturation: Float = 1.5, toneWeight: Float = 0.85
    // What the press has to match: the painting's hue, with its light levels spread over the whole range.
    var target = colours
    for i in 0..<n { target[i] = SIMD3(20 + pow(tone[i], 0.8) * 82, colours[i].y * saturation, colours[i].z * saturation) }
    let wanted = target

    @Sendable func cost(_ a: SIMD3<Float>, _ b: SIMD3<Float>) -> Float {
        let d = a - b
        return d.x * d.x * toneWeight + d.y * d.y + d.z * d.z
    }
    let cream: UInt32 = 0xF1E4C3, key: UInt32 = 0x20202C
    var chosen = [cream, key]
    let sample = stride(from: 0, to: n, by: max(1, n / 3000)).map { wanted[$0] }
    var best = sample.map { s in chosen.map { let c = hexRGB($0); return cost(s, lab(c.x, c.y, c.z)) }.min()! }
    for _ in 0..<(icon ? 4 : 6) {
        var pick: (ink: UInt32, gain: Float)?
        for ink in inkShelf where !chosen.contains(ink) {
            let c = hexRGB(ink), l = lab(c.x, c.y, c.z)
            var gain: Float = 0
            for (i, s) in sample.enumerated() { gain += max(0, best[i] - cost(s, l)) }
            if gain > (pick?.gain ?? 0) { pick = (ink, gain) }
        }
        guard let pick, pick.gain / Float(sample.count) > 14 else { break }
        chosen.append(pick.ink)
        let c = hexRGB(pick.ink), l = lab(c.x, c.y, c.z)
        for (i, s) in sample.enumerated() { best[i] = min(best[i], cost(s, l)) }
    }
    let inks = chosen.map(hexRGB), inkLabs = inks.map { lab($0.x, $0.y, $0.z) }
    var index = [UInt8](repeating: 0, count: n)
    index.withUnsafeMutableBufferPointer { p in
        nonisolated(unsafe) let P = p
        rows(h) { y in
            for x in 0..<w {
                let i = y * w + x
                var s = wanted[i]
                s.x += (fbm(Float(x) / 5, Float(y) / 5, 11, 2) - 0.37) * 16
                var bestInk = 0
                var bestCost = Float.greatestFiniteMagnitude
                for (k, l) in inkLabs.enumerated() {
                    let c = cost(s, l)
                    if c < bestCost { bestCost = c; bestInk = k }
                }
                P[i] = UInt8(bestInk)
            }
        }
    }
    // Rounding each separation gives the soft, cut-stone shapes of a real print.
    let plates = inks.indices.map { k -> [Float] in blur(index.map { $0 == UInt8(k) ? 1 : 0 }, w, h, icon ? 0.9 : 1.6) }
    let drawing = normalize(blur(m0.luma, w, h, icon ? 0.5 : 0.8), w, h, W * 0.12, 0.7)
    let e = edges(drawing, w, h, sigma: icon ? 1.2 : 1.7, strength: 18, eps: 0.36, phi: 14)
    let shift = icon ? 1 : 2, black = hexRGB(0x17110F)
    return compose(w, h, alpha: false) { i, x, y in
        let j = min(h - 1, max(0, y - shift)) * w + min(w - 1, max(0, x + shift))
        var ink = 0
        var most: Float = -1
        for k in inks.indices where plates[k][j] > most { most = plates[k][j]; ink = k }
        let grain = 1 + (fbm(Float(x) / 2.2, Float(y) / 2.2, 21, 2) - 0.37) * (icon ? 0.05 : 0.10)
        let k = (1 - e[i]) * (0.9 + 0.2 * fbm(Float(x) / 2, Float(y) / 2, 31, 2))
        let c = inks[ink] * grain * (1 - k) + black * k
        return (c.x, c.y, c.z, 1)
    }
}

// MARK: - Stained glass

func glass(_ m0: Raster, icon: Bool) -> CGImage? {
    let w = m0.width, h = m0.height, n = w * h, W = Float(w)
    let m = kuwahara(m0.blurred(icon ? 0.8 : 1.5), icon ? 4 : max(5, w / 70))
    let colours = labPlanes(m), luma0 = m0.luma

    // Panes follow the detail: small ones on a face, large ones in the sky.
    let calm = blur(luma0, w, h, icon ? 1 : 2)
    var gradient = [Float](repeating: 0, count: n)
    for y in 1..<(h - 1) {
        for x in 1..<(w - 1) {
            let i = y * w + x, dx = calm[i + 1] - calm[i - 1], dy = calm[i + w] - calm[i - w]
            gradient[i] = (dx * dx + dy * dy).squareRoot()
        }
    }
    let density = blur(gradient, w, h, W * 0.035), peak = max(density.max() ?? 1, 1e-4)
    let large: Float = icon ? W * 0.146 : W * 0.105, fine: Float = icon ? W * 0.06 : W * 0.029
    var rng = SeededRNG(state: UInt64(7 * 7919 + 17))
    var seeds: [SIMD3<Float>] = []
    let cell = max(3, Int(fine)), gw = w / cell + 2, gh = h / cell + 2
    var grid = [[Int32]](repeating: [], count: gw * gh)
    let reach = Int(large) / cell + 1
    for _ in 0..<(icon ? 9_000 : 42_000) {
        let x = rng.next() * Float(w - 1), y = rng.next() * Float(h - 1)
        let d = min(1, powf(density[Int(y) * w + Int(x)] / peak, 0.7) * 1.25)
        let radius = large + (fine - large) * d
        let cx = Int(x) / cell, cy = Int(y) / cell
        var free = true
        search: for yy in max(0, cy - reach)...min(gh - 1, cy + reach) {
            for xx in max(0, cx - reach)...min(gw - 1, cx + reach) {
                for s in grid[yy * gw + xx] {
                    let q = seeds[Int(s)], dx = q.x - x, dy = q.y - y, limit = min(radius, q.z)
                    if dx * dx + dy * dy < limit * limit { free = false; break search }
                }
            }
        }
        if free {
            grid[cy * gw + cx].append(Int32(seeds.count))
            seeds.append(SIMD3(x, y, radius))
        }
    }
    struct Pane { var x, y, radius: Float; var colour: SIMD3<Float> }
    var panes = seeds.map { Pane(x: $0.x, y: $0.y, radius: $0.z, colour: colours[Int($0.y) * w + Int($0.x)]) }
    var label = [Int32](repeating: 0, count: n)
    let compact: Float = icon ? 9 : 11, band = 48
    for _ in 0..<(icon ? 5 : 6) {
        let current = panes
        label.withUnsafeMutableBufferPointer { lp in
            nonisolated(unsafe) let LB = lp
            rows((h + band - 1) / band) { b in
                let top = b * band, bottom = min(h, top + band) - 1
                var distance = [Float](repeating: .greatestFiniteMagnitude, count: (bottom - top + 1) * w)
                for (k, p) in current.enumerated() {
                    let R = Int(p.radius * 1.7)
                    let y0 = max(top, Int(p.y) - R), y1 = min(bottom, Int(p.y) + R)
                    if y0 > y1 { continue }
                    let x0 = max(0, Int(p.x) - R), x1 = min(w - 1, Int(p.x) + R)
                    if x0 > x1 { continue }
                    let spatial = compact * compact / (p.radius * p.radius)
                    for y in y0...y1 {
                        let dy = Float(y) - p.y
                        for x in x0...x1 {
                            let i = y * w + x, dx = Float(x) - p.x, dc = colours[i] - p.colour
                            let d = (dx * dx + dy * dy) * spatial + dc.x * dc.x + dc.y * dc.y + dc.z * dc.z
                            let j = (y - top) * w + x
                            if d < distance[j] { distance[j] = d; LB[i] = Int32(k) }
                        }
                    }
                }
            }
        }
        var sums = [(SIMD2<Float>, SIMD3<Float>, Float)](repeating: (.zero, .zero, 0), count: panes.count)
        for y in 0..<h {
            for x in 0..<w {
                let i = y * w + x, k = Int(label[i])
                sums[k].0 += SIMD2(Float(x), Float(y))
                sums[k].1 += colours[i]
                sums[k].2 += 1
            }
        }
        for k in panes.indices where sums[k].2 > 0 {
            panes[k].x = sums[k].0.x / sums[k].2
            panes[k].y = sums[k].0.y / sums[k].2
            panes[k].colour = sums[k].1 / sums[k].2
        }
    }
    for _ in 0..<(icon ? 3 : 5) { label = majority(label, w, h, icon ? 2 : max(2, w / 230)) }

    let lead: Float = icon ? W * 0.0087 : max(1.5, W * 0.0050)
    var border = [Float](repeating: 0, count: n)
    for y in 0..<h {
        for x in 0..<w {
            let i = y * w + x
            if (x + 1 < w && label[i] != label[i + 1]) || (y + 1 < h && label[i] != label[i + w]) { border[i] = 1 }
        }
    }
    let line = blur(border, w, h, lead * 0.55), shade = blur(border, w, h, lead * 3.2)
    let e = edges(normalize(blur(luma0, w, h, 0.7), w, h, W * 0.1, 0.7), w, h, sigma: icon ? 1 : 1.4, strength: 15, eps: 0.30, phi: 8)

    let levels = panes.map(\.colour.x).sorted()
    let low = levels[levels.count / 20], high = levels[levels.count * 19 / 20]
    let floorL: Float = icon ? 26 : 30, ceilL: Float = icon ? 96 : 92
    let glassColour = panes.enumerated().map { k, p -> SIMD3<Float> in
        let t = max(0, min(1, (p.colour.x - low) / max(8, high - low)))
        let L = floorL + powf(t, 0.8) * (ceilL - floorL) + (hash2(k, 3, 5) - 0.5) * 9
        let chroma = (p.colour.y * p.colour.y + p.colour.z * p.colour.z).squareRoot()
        let boost = 1.55 * min(1.6, 1 + 10 / (chroma + 8))
        return rgb(SIMD3(L, p.colour.y * boost + (hash2(k, 1, 5) - 0.5) * 9, p.colour.z * boost + (hash2(k, 2, 5) - 0.5) * 9))
    }
    let own: Float = icon ? 0.95 : 0.52, painted: Float = icon ? 0.55 : 0.78
    let labels = label, finalPanes = panes, came = hexRGB(0x0C0C0F)
    return compose(w, h, alpha: false) { i, x, y in
        let k = Int(labels[i]), angle = hash2(k, 9, 1) * 6.28
        let fx = Float(x), fy = Float(y), c = cosf(angle), s = sinf(angle)
        let u = fx * c + fy * s, v = -fx * s + fy * c
        let streak = 0.80 + 0.40 * fbm(u / 46, v / 9, k % 97, 3) + 0.10 * (hash2(x, y, 2) - 0.5)
        let halo = 1 - 0.46 * min(1, shade[i] * 3)
        let detail = 1 + (colours[i].x - finalPanes[k].colour.x) / 100 * own * 3
        let q = streak * halo * detail * (1 - (1 - e[i]) * painted)
        let cover = min(1, max(0, line[i] * lead * 1.55 - 0.12)), glint = max(0, line[i] * lead * 1.55 - 0.95) * 0.10
        let out = glassColour[k] * q * (1 - cover) + (came + glint) * cover
        return (out.x, out.y, out.z, 1)
    }
}

/// Smooths pane outlines: every pixel joins the pane that owns most of its surroundings.
private func majority(_ source: [Int32], _ w: Int, _ h: Int, _ radius: Int) -> [Int32] {
    var offsets: [(Int, Int)] = []
    for dy in -radius...radius { for dx in -radius...radius where dx * dx + dy * dy <= radius * radius + 1 { offsets.append((dx, dy)) } }
    let around = offsets
    var out = source
    out.withUnsafeMutableBufferPointer { o in
        nonisolated(unsafe) let O = o
        source.withUnsafeBufferPointer { s in
            nonisolated(unsafe) let S = s
            rows(h) { y in
                var names = [Int32](repeating: 0, count: 40), counts = [Int](repeating: 0, count: 40)
                for x in 0..<w {
                    let here = S[y * w + x]
                    let l = max(0, x - radius), r = min(w - 1, x + radius), t = max(0, y - radius), b = min(h - 1, y + radius)
                    if S[y * w + l] == here && S[y * w + r] == here && S[t * w + x] == here && S[b * w + x] == here { continue }
                    var used = 0
                    for (dx, dy) in around {
                        let v = S[min(h - 1, max(0, y + dy)) * w + min(w - 1, max(0, x + dx))]
                        var k = 0
                        while k < used && names[k] != v { k += 1 }
                        if k == used { names[k] = v; counts[k] = 0; used += 1 }
                        counts[k] += 1
                    }
                    var best = 0
                    for k in 1..<max(1, used) where counts[k] > counts[best] || (counts[k] == counts[best] && names[k] > names[best]) { best = k }
                    O[y * w + x] = names[best]
                }
            }
        }
    }
    return out
}
