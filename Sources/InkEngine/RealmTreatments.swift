import CoreGraphics
import Foundation

@inline(__always) private func clamp(_ v: Float) -> Float { max(0, min(1, v)) }
@inline(__always) private func smooth(_ a: Float, _ b: Float, _ v: Float) -> Float { let t = clamp((v - a) / (b - a)); return t * t * (3 - 2 * t) }
@inline(__always) private func mix(_ a: SIMD3<Float>, _ b: SIMD3<Float>, _ t: Float) -> SIMD3<Float> { a + (b - a) * t }

/// Colours along a line of stops, from dark to light.
private func ramp(_ stops: [(Float, SIMD3<Float>)], _ v: Float) -> SIMD3<Float> {
    guard let first = stops.first, let last = stops.last else { return .zero }
    if v <= first.0 { return first.1 }
    for i in 1..<stops.count where v <= stops[i].0 { return mix(stops[i - 1].1, stops[i].1, (v - stops[i - 1].0) / (stops[i].0 - stops[i - 1].0)) }
    return last.1
}

/// One colour from dark to light: a print in egg white and silver, somebody left out in the cold, or thinned ink.
/// `red` says how much the plate sees of red; old ones hardly saw any, so lips and flames come out dark.
private func toned(_ m: Raster, icon: Bool, red: Float, stops: [(Float, SIMD3<Float>)], grain: Float, vignette: Float, lift: Float) -> CGImage? {
    let w = m.width, h = m.height, count = w * h, side = Float(min(w, h))
    var plate = [Float](repeating: 0, count: count)
    for i in 0..<count { plate[i] = m.r[i] * red + m.g[i] * (1 - red) * 0.55 + m.b[i] * (1 - red) * 0.45 }
    let sharp = plate, soft = blur(sharp, w, h, icon ? 1.1 : 1.8), wide = blur(sharp, w, h, side * 0.22), light = mean(sharp)
    return compose(w, h, alpha: false) { i, xi, yi in
        let x = Float(xi), y = Float(yi)
        var v = sharp[i] + (sharp[i] - soft[i]) * 0.7
        // Every picture is printed until it has the same middle grey, and a little of its own contrast comes back.
        v = powf(clamp(v), 0.82) + (0.46 - light) * 0.62 + lift
        v = 0.5 + (v - 0.5) * 1.22 + (sharp[i] - wide[i]) * 0.24
        v += (fbm(x * 0.9, y * 0.9, 31, 2) - 0.5) * grain
        let dx = (x / Float(w) - 0.5) * 2, dy = (y / Float(h) - 0.5) * 2, d = dx * dx + dy * dy
        v -= smooth(0.8, 2.0, d) * vignette
        let c = ramp(stops, clamp(v))
        return (c.x, c.y, c.z, 1)
    }
}

/// A likeness on albumen paper, brown with age.
func albumen(_ m: Raster, icon: Bool) -> CGImage? {
    toned(m, icon: icon, red: 0.16, stops: [(0, hexRGB(0x1B0F0B)), (0.33, hexRGB(0x66412B)), (0.68, hexRGB(0xBE966B)), (1, hexRGB(0xF2DEB8))], grain: icon ? 0.05 : 0.08, vignette: icon ? 0.12 : 0.34, lift: 0.02)
}

/// Out in the snow at night.
func frost(_ m: Raster, icon: Bool) -> CGImage? {
    toned(m, icon: icon, red: 0.30, stops: [(0, hexRGB(0x0B1530)), (0.40, hexRGB(0x2F4A78)), (0.75, hexRGB(0x84A4CC)), (1, hexRGB(0xE4F0FF))], grain: 0.03, vignette: 0.10, lift: -0.05)
}

/// Black ink on ivory paper.
func sumi(_ m: Raster, icon: Bool) -> CGImage? {
    toned(m, icon: icon, red: 0.30, stops: [(0, hexRGB(0x17120E)), (0.42, hexRGB(0x5E544A)), (0.72, hexRGB(0xB3A794)), (1, hexRGB(0xF4EAD3))], grain: 0.05, vignette: 0.05, lift: 0.04)
}
