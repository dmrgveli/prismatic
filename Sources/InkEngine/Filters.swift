import Foundation

/// Edge-keeping smoothing: every pixel takes the calmest of eight neighbouring patches, which leaves brush-like facets.
func kuwahara(_ m: Raster, _ radius: Int) -> Raster {
    let w = m.width, h = m.height, sw = w + 1
    // Summed-area tables make the cost independent of the radius.
    var tables = [[Double]](repeating: [Double](repeating: 0, count: sw * (h + 1)), count: 5)
    let L = m.luma
    for t in 0..<5 {
        tables[t].withUnsafeMutableBufferPointer { T in
            for y in 0..<h {
                var run = 0.0
                for x in 0..<w {
                    let i = y * w + x
                    let v: Float
                    switch t {
                    case 0: v = m.r[i]
                    case 1: v = m.g[i]
                    case 2: v = m.b[i]
                    case 3: v = L[i]
                    default: v = L[i] * L[i]
                    }
                    run += Double(v)
                    T[(y + 1) * sw + x + 1] = T[y * sw + x + 1] + run
                }
            }
        }
    }
    let reach = Float(radius) * 0.55, q = max(1, Int(Float(radius) * 0.46))
    let offsets = (0..<8).map { s -> (Int, Int) in
        let a = Float(s) * .pi / 4
        return (Int((cosf(a) * reach).rounded()), Int((sinf(a) * reach).rounded()))
    }
    let T = tables
    var out = m
    out.r.withUnsafeMutableBufferPointer { or in out.g.withUnsafeMutableBufferPointer { og in out.b.withUnsafeMutableBufferPointer { ob in
        nonisolated(unsafe) let R = or, G = og, B = ob
        rows(h) { y in
            T[0].withUnsafeBufferPointer { t0 in T[1].withUnsafeBufferPointer { t1 in T[2].withUnsafeBufferPointer { t2 in
            T[3].withUnsafeBufferPointer { t3 in T[4].withUnsafeBufferPointer { t4 in
                for x in 0..<w {
                    var acc = SIMD4<Double>.zero
                    for (ox, oy) in offsets {
                        let x0 = max(0, min(w - 1, x + ox - q)), x1 = max(x0 + 1, min(w, x + ox + q + 1))
                        let y0 = max(0, min(h - 1, y + oy - q)), y1 = max(y0 + 1, min(h, y + oy + q + 1))
                        let a = y0 * sw + x0, b = y0 * sw + x1, c = y1 * sw + x0, d = y1 * sw + x1
                        let n = Double((x1 - x0) * (y1 - y0))
                        let l1 = (t3[d] - t3[b] - t3[c] + t3[a]) / n, l2 = (t4[d] - t4[b] - t4[c] + t4[a]) / n
                        let spread = 1e-5 + max(0, l2 - l1 * l1) * 40
                        let weight = 1 / (spread * spread * spread)
                        acc += SIMD4((t0[d] - t0[b] - t0[c] + t0[a]) / n, (t1[d] - t1[b] - t1[c] + t1[a]) / n, (t2[d] - t2[b] - t2[c] + t2[a]) / n, 1) * weight
                    }
                    let i = y * w + x
                    R[i] = Float(acc.x / acc.w)
                    G[i] = Float(acc.y / acc.w)
                    B[i] = Float(acc.z / acc.w)
                }
            } } } } }
        }
    } } }
    return out
}

/// Local contrast: divides by a wide blur, so a dark splash still reads after it loses its colours.
func normalize(_ L: [Float], _ w: Int, _ h: Int, _ sigma: Float, _ amount: Float) -> [Float] {
    let mean = blur(L, w, h, sigma)
    var square = [Float](repeating: 0, count: L.count)
    for i in 0..<L.count { let d = L[i] - mean[i]; square[i] = d * d }
    let variance = blur(square, w, h, sigma)
    var out = square
    for i in 0..<L.count {
        let n = 0.5 + (L[i] - mean[i]) / (variance[i].squareRoot() + 0.05) * 0.24
        out[i] = max(0, min(1, L[i] * (1 - amount) + n * amount))
    }
    return out
}

/// Drawn edges. 0 is ink, 1 is clear.
func edges(_ L: [Float], _ w: Int, _ h: Int, sigma: Float, strength p: Float, eps: Float, phi: Float) -> [Float] {
    let a = blur(L, w, h, sigma), b = blur(L, w, h, sigma * 1.6)
    var out = a
    for i in 0..<L.count {
        let d = (1 + p) * a[i] - p * b[i]
        out[i] = d >= eps ? 1 : 1 + tanhf(phi * (d - eps))
    }
    return out
}

func mean(_ a: [Float]) -> Float { a.isEmpty ? 0 : a.reduce(0, +) / Float(a.count) }
