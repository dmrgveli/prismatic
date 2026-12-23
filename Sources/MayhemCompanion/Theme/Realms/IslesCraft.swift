import SwiftUI

/// The table of a photographer on the Shadow Isles: black velvet, prints on albumen paper held by black corners, glass plates,
/// gummed labels with a red border, and a red pencil for what matters.
struct IslesCraft: SkinCraft {
    static let black = Color(hex: 0x070708)
    static let sepia = Color(hex: 0x2C1A12)
    static let paper = Color(hex: 0xEFE4CC)
    static let red = Color(hex: 0x8F2418)
    static let pencil = Color(hex: 0xA6301F)
    /// The light in the lantern.
    static let soul = Color(hex: 0x4FE3B4)
    static let soulPale = Color(hex: 0xDDFFF1)

    func scheme(_ s: PlateSpec, current: ColorScheme) -> ColorScheme {
        switch s.kind {
        case .panel: return .light
        case .field: return s.onGround ? .dark : current
        case .selected, .well: return .dark
        }
    }

    func bleed(_ s: PlateSpec) -> CGFloat { s.onGround ? 18 : 4 }
    func clipInset(_ s: PlateSpec) -> CGFloat { s.kind == .panel ? 1 : 0.5 }
    private func isLarge(_ r: CGRect) -> Bool { r.width > 200 && r.height > 84 }

    /// Old paper: warm, stained in a few places, darker where it was held.
    static func sheet(_ c: GraphicsContext, _ path: Path, _ r: CGRect, seed: Int) {
        c.fill(path, AppTheme.panel)
        c.texture(.paper, in: path, bounds: r, opacity: 0.55, seed: seed, mode: .multiply)
        var layer = c, random = SkinRandom(seed)
        layer.clip(to: path)
        for i in 0..<2 {
            // Water got to it from the edge.
            let p = i == 0 ? r.at(random.unit(), random.unit() < 0.5 ? 0 : 1) : r.at(random.unit() < 0.5 ? 0 : 1, random.unit()), k = random.range(34, 96), spot = SkinPath.ragged(p, k, seed: seed + i, rough: k * 0.09, points: 22)
            layer.fill(spot, Color(hex: 0x9C6B34, alpha: 0.07)); layer.stroke(spot, Color(hex: 0x7A4A1E, alpha: 0.13), 1.4, join: .round)
        }
        c.rim(path, Color(hex: 0x6E4A24, alpha: 0.42), width: 13, blur: 6)
    }

    /// The black corners a print is held by in an album.
    static func corners(_ c: GraphicsContext, _ r: CGRect, _ k: CGFloat) {
        for (p, dx, dy) in [(r.at(0, 0), CGFloat(1), CGFloat(1)), (r.at(1, 0), -1, 1), (r.at(1, 1), -1, -1), (r.at(0, 1), 1, -1)] {
            let q = p + CGPoint(x: -dx * 3, y: -dy * 3), mount = SkinPath.polyline([q, q + CGPoint(x: dx * k, y: 0), q + CGPoint(x: 0, y: dy * k)], closed: true)
            c.shadow(mount, .black.opacity(0.5), blur: 1.5, y: 1)
            c.fill(mount, Color(hex: 0x1A1817))
            c.stroke(SkinPath.line(q + CGPoint(x: dx * k, y: 0), q + CGPoint(x: 0, y: dy * k)), .white.opacity(0.16), 0.9)
        }
    }

    /// The label from a box of plates: clipped corners and two red lines.
    static func label(_ c: GraphicsContext, _ r: CGRect, seed: Int) {
        let k = min(14, r.height * 0.24), path = SkinPath.cut(r, k)
        c.shadow(path, .black.opacity(0.7), blur: 6, y: 5)
        sheet(c, path, r, seed: seed)
        c.stroke(SkinPath.cut(r.insetBy(dx: 5, dy: 5), k * 0.86), pencil.opacity(0.88), 2)
        c.stroke(SkinPath.cut(r.insetBy(dx: 8.6, dy: 8.6), k * 0.74), pencil.opacity(0.75), 0.8)
    }

    /// A pencil that goes around something, once and a little more.
    static func ring(_ c: GraphicsContext, _ r: CGRect, seed: Int = 3, color: Color = pencil, width: CGFloat = 1.7) {
        var random = SkinRandom(seed)
        let points = (0...15).map { i -> CGPoint in
            let a = CGFloat(i) * 27 - 118, k = 1 + CGFloat(i) * 0.005 + random.range(-0.02, 0.02), t = a * .pi / 180
            return CGPoint(x: r.midX + cos(t) * r.width / 2 * k, y: r.midY + sin(t) * r.height / 2 * k)
        }
        c.stroke(SkinPath.smooth(points), color.opacity(0.88), width, cap: .round, join: .round)
    }

    /// Glass with a coat of silver that has begun to turn.
    static func glass(_ c: GraphicsContext, _ path: Path, _ r: CGRect, seed: Int, isStrong: Bool) {
        c.fill(path, Color(hex: 0x101214, alpha: 0.90))
        var layer = c
        layer.clip(to: path)
        let tints: [UInt32] = [0x2E5A7A, 0x3E7A5A, 0x7A6A34, 0x4A3A7A]
        for (i, corner) in [r.at(0, 0), r.at(1, 0), r.at(1, 1), r.at(0, 1)].enumerated() {
            layer.fill(Path(r), with: .radialGradient(Gradient(colors: [Color(hex: tints[(i + seed) % 4], alpha: isStrong ? 0.34 : 0.20), .clear]), center: corner, startRadius: 0, endRadius: min(150, max(r.width, r.height) * 0.45)))
        }
        layer.fill(SkinPath.polyline([r.at(0.10, 0), r.at(0.26, 0), r.at(0.10, 1), r.at(-0.06, 1)], closed: true), .white.opacity(0.035))
        c.stroke(path, Color(hex: 0x9DB5AC, alpha: 0.42), 1.1)
    }

    /// Scratched out, the way a lost game is on the contact sheet.
    static func scratches(_ c: GraphicsContext, _ r: CGRect, seed: Int, color: Color = Color(hex: 0xF6ECD6)) {
        var random = SkinRandom(seed)
        let w = max(0.8, r.width * 0.026)
        for k in 0..<3 {
            let a = [CGFloat(38), -34, 74][k] + random.range(-10, 10), n = 11, reach = min(r.width, r.height) * 0.40
            var points: [CGPoint] = []
            for i in 0...n { let t = CGFloat(i) / CGFloat(n) * 2 - 1; points.append(CGPoint(x: t * reach, y: (i % 2 == 0 ? -1 : 1) * reach * sqrt(max(0.06, 1 - t * t)) * random.range(0.72, 1.05))) }
            var turned = c
            turned.translateBy(x: r.midX, y: r.midY)
            turned.rotate(by: .degrees(Double(a)))
            turned.stroke(SkinPath.polyline(points), color.opacity(Double(random.range(0.72, 0.95))), w * random.range(0.8, 1.3), join: .round)
        }
    }

    /// A small light with a tail, as it leaves the lantern.
    static func wisp(_ c: GraphicsContext, _ p: CGPoint, _ k: CGFloat, color: Color = soul) {
        c.fill(SkinPath.circle(p, k * 3), with: .radialGradient(Gradient(colors: [color.opacity(0.55), color.opacity(0)]), center: p, startRadius: 0, endRadius: k * 3))
        var tail = Path()
        tail.move(to: p + CGPoint(x: -k, y: 0))
        tail.addQuadCurve(to: p + CGPoint(x: k * 0.5, y: -k * 3.4), control: p + CGPoint(x: -k * 1.1, y: -k * 1.9))
        tail.addQuadCurve(to: p + CGPoint(x: k, y: 0), control: p + CGPoint(x: k * 0.9, y: -k * 1.7))
        tail.addArc(center: p, radius: k, startAngle: .degrees(0), endAngle: .degrees(180), clockwise: false)
        tail.closeSubpath()
        c.fill(tail, with: .linearGradient(Gradient(colors: [color.opacity(0), color]), startPoint: p + CGPoint(x: 0, y: -k * 3.4), endPoint: p))
        c.fill(SkinPath.circle(p + CGPoint(x: 0, y: k * 0.1), k * 0.62), soulPale)
    }

    func plate(_ c: GraphicsContext, _ r: CGRect, _ s: PlateSpec) {
        let large = isLarge(r)
        switch s.kind {
        case .panel:
            let path = SkinPath.torn(r, seed: s.seed, rough: 0.6, step: 13)
            if s.onGround { c.shadow(path, .black.opacity(0.75), blur: 8, x: 1, y: 6) }
            Self.sheet(c, path, r, seed: s.seed)
            if let wash = s.wash { c.fill(path, wash) }
            edge(c, path, r, s)
            if s.onGround, large { Self.corners(c, r, 17) }
        case .field:
            if s.onGround {
                Self.glass(c, Path(roundedRect: r, cornerRadius: 2), r, seed: s.seed, isStrong: large)
                if let wash = s.wash { c.fill(Path(roundedRect: r, cornerRadius: 2), wash) }
                edge(c, Path(roundedRect: r, cornerRadius: 2), r, s)
            } else {
                let path = SkinPath.torn(r.insetBy(dx: 0.5, dy: 0.5), seed: s.seed, rough: 0.3, step: 12), light = c.environment.colorScheme == .light
                c.fill(path, light ? AppTheme.surface.opacity(0.75) : .white.opacity(0.06))
                if let wash = s.wash { c.fill(path, wash) }
                c.stroke(path, light ? Color(hex: 0x8A6A40, alpha: 0.45) : .white.opacity(0.14), 0.8)
                edge(c, path, r, s)
            }
        case .selected:
            let path = SkinPath.cut(r.insetBy(dx: 0.5, dy: 0.5), min(5, r.height * 0.16))
            c.fill(path, AppTheme.accentFill)
            c.texture(.paper, in: path, bounds: r, opacity: 0.35, seed: s.seed, mode: .multiply)
            if r.height > 20 { c.stroke(SkinPath.cut(r.insetBy(dx: 3, dy: 3), min(4, r.height * 0.13)), Self.paper.opacity(0.65), 0.8) }
        case .well:
            let path = Path(roundedRect: r, cornerRadius: 2)
            c.fill(path, Self.black.opacity(0.92))
            Self.glass(c, path, r, seed: s.seed, isStrong: false)
            edge(c, path, r, s)
        }
    }

    private func edge(_ c: GraphicsContext, _ path: Path, _ r: CGRect, _ s: PlateSpec) {
        guard let color = s.edge else { return }
        c.stroke(path, s.isLit ? (c.environment.colorScheme == .light ? Self.pencil : Self.soul) : AppTheme.fill(color), isLarge(r) ? 2.8 : 2)
    }

    var ruleThickness: (thin: CGFloat, strong: CGFloat) { (1.2, 4) }

    func rule(_ c: GraphicsContext, _ r: CGRect, isStrong: Bool, isVertical: Bool, color: Color?, seed: Int) {
        let a = isVertical ? r.at(0.5, 0) : r.at(0, 0.5), b = isVertical ? r.at(0.5, 1) : r.at(1, 0.5), light = c.environment.colorScheme == .light
        guard isStrong else { c.stroke(SkinPath.line(a, b), color ?? (light ? Color(hex: 0x6E4A24, alpha: 0.42) : .white.opacity(0.17)), 0.9); return }
        // Red pencil, twice over the same line.
        c.stroke(SkinPath.freehand(a, b, seed: seed, wobble: 0.9), (color ?? Self.pencil).opacity(0.9), 1.7, cap: .round)
        c.stroke(SkinPath.freehand(a + CGPoint(x: isVertical ? 1.4 : 3, y: isVertical ? 3 : 1.4), b, seed: seed + 5, wobble: 0.9), (color ?? Self.pencil).opacity(0.5), 1.1, cap: .round)
    }

    func meter(_ c: GraphicsContext, _ r: CGRect, _ parts: [MeterPart], segments: Int, centerTick: Bool, seed: Int) {
        // A strip of test exposures: one field after the other, each printed a little longer.
        let light = c.environment.colorScheme == .light, n = max(5, min(20, Int(r.width / max(9, r.height * 1.5)))), gap: CGFloat = 1.4, w = (r.width - gap * CGFloat(n - 1)) / CGFloat(n)
        var ends: [(CGFloat, Color)] = [], sum: CGFloat = 0
        for part in parts { sum += min(1, part.share); ends.append((sum, AppTheme.fill(part.color))) }
        for i in 0..<n {
            let box = CGRect(x: r.minX + CGFloat(i) * (w + gap), y: r.minY, width: w, height: r.height), t = CGFloat(i) / CGFloat(n)
            c.fill(Path(box), light ? Color(hex: 0x8A6A40, alpha: 0.22) : .white.opacity(0.12))
            var from = t
            for (end, color) in ends where end > from {
                let a = max(0, (from - t) * CGFloat(n)), b = min(1, (end - t) * CGFloat(n))
                c.fill(Path(CGRect(x: box.minX + w * a, y: box.minY, width: w * (b - a), height: box.height)), color)
                from = end
                if end >= t + 1 / CGFloat(n) { break }
            }
            c.fill(Path(CGRect(x: box.minX, y: box.minY, width: box.width, height: box.height)), .black.opacity(0.17 * (1 - Double(i) / Double(n))))
        }
        if centerTick { c.stroke(SkinPath.line(r.at(0.5, -0.4), r.at(0.5, 1.4)), Self.pencil, 2) }
    }

    func buttonScheme(_ s: ButtonSpec, current: ColorScheme) -> ColorScheme { s.isPrimary ? .dark : (s.onGround ? .light : current) }
    func buttonInk(_ s: ButtonSpec) -> Color { s.color.map { AppTheme.ink(on: $0) } ?? Color(hex: 0xFBF3E0) }

    func button(_ c: GraphicsContext, _ r: CGRect, _ s: ButtonSpec) {
        let k = min(6, r.height * 0.22), path = SkinPath.cut(r, k), light = c.environment.colorScheme == .light
        if s.isPrimary {
            c.shadow(path, .black.opacity(0.5), blur: 2.5, y: s.isPressed ? 0.6 : 2)
            c.fill(path, s.color ?? AppTheme.accentFill)
            c.texture(.paper, in: path, bounds: r, opacity: 0.30, seed: s.seed, mode: .multiply)
            if s.isHovered { c.fill(path, .white.opacity(0.13)) }
            c.stroke(SkinPath.cut(r.insetBy(dx: 3, dy: 3), k * 0.8), Color(hex: 0xFBF3E0, alpha: 0.75), 0.9)
        } else {
            if s.onGround { c.shadow(path, .black.opacity(0.5), blur: 2.5, y: 2); Self.sheet(c, path, r, seed: s.seed) } else { c.fill(path, light ? Self.paper.opacity(s.isHovered ? 0.95 : 0.45) : .white.opacity(s.isHovered ? 0.16 : 0.06)) }
            if s.isHovered { c.fill(path, Self.pencil.opacity(0.07)) }
            if s.isPressed { c.fill(path, .black.opacity(0.10)) }
            c.stroke(path, light ? Self.sepia.opacity(0.8) : AppTheme.inkPrimary.opacity(0.7), 1)
            c.stroke(SkinPath.cut(r.insetBy(dx: 2.8, dy: 2.8), k * 0.8), light ? Self.pencil.opacity(s.isHovered ? 0.95 : 0.6) : Self.soul.opacity(0.5), 0.8)
        }
    }

    func toggle(_ c: GraphicsContext, _ r: CGRect, _ on: CGFloat, seed: Int) {
        // A lamp behind a slide.
        let box = r.insetBy(dx: 0, dy: r.height * 0.13), track = Path(roundedRect: box, cornerRadius: 3)
        c.fill(track, Color(hex: 0x1A1614))
        c.drawLayer { layer in layer.opacity = on; layer.fill(track, with: .linearGradient(Gradient(colors: [Color(hex: 0x0B3A2C), Self.soul]), startPoint: box.at(0, 0.5), endPoint: box.at(1, 0.5))) }
        c.stroke(track, Color(hex: 0x8A6A40), 1.2)
        let w = r.height * 0.86, p = CGPoint(x: r.minX + w / 2 + (r.width - w) * on, y: r.midY), slide = Path(roundedRect: CGRect(x: p.x - w / 2, y: r.minY, width: w, height: r.height), cornerRadius: 2)
        c.fill(slide, Self.paper)
        c.fill(Path(CGRect(center: p, radius: w * 0.29)), on > 0.5 ? Self.soulPale : Color(hex: 0x3A2C22))
        if on > 0.5 { Self.wisp(c, p + CGPoint(x: 0, y: w * 0.10), w * 0.12) }
        c.stroke(slide, Self.sepia, 1.1)
    }

    func tagScheme(filled: Bool, current: ColorScheme) -> ColorScheme { current }

    func tag(_ c: GraphicsContext, _ r: CGRect, _ color: Color, filled: Bool, seed: Int) {
        let path = SkinPath.cut(r.insetBy(dx: 0.4, dy: 0.4), min(4, r.height * 0.2)), fill = AppTheme.fill(color)
        if filled { c.fill(path, fill); c.texture(.paper, in: path, bounds: r, opacity: 0.25, seed: seed, mode: .multiply) } else { c.fill(path, fill.opacity(0.13)); c.stroke(path, fill, 1) }
    }

    func pictureShape(_ r: CGRect) -> Path { Path(r) }

    func pictureFrame(_ c: GraphicsContext, _ r: CGRect, _ edge: Color?, isLit: Bool, seed: Int) {
        // The white border of a print, cut with the wavy knife.
        let w: CGFloat = min(r.width, r.height) > 90 ? 6 : 2.6, tint = isLit ? Self.pencil : edge.map { AppTheme.fill($0) }
        c.stroke(Path(r.insetBy(dx: w / 2, dy: w / 2)), Color(hex: 0xF3E8D0), w)
        c.stroke(Path(r.insetBy(dx: w, dy: w)), Self.sepia.opacity(0.6), 0.8)
        if let tint { c.stroke(Path(r.insetBy(dx: 1, dy: 1)), tint, max(1.8, w * 0.42)) } else { c.stroke(Path(r), .black.opacity(0.4), 0.7) }
    }

    // MARK: Ground

    func ground(_ c: GraphicsContext, _ size: CGSize, _ mode: AppGameMode) {
        let r = CGRect(origin: .zero, size: size)
        // Black velvet. A little light from the window lies on it, in the colour of the map.
        c.fill(Path(r), AppTheme.canvas)
        c.texture(.cloth, in: Path(r), bounds: r, opacity: 0.16, tint: 0x3A3A40)
        let light = [Color(hex: 0x3FA58A), Color(hex: 0x3F6AA5), Color(hex: 0xA5603F)][mode.index], far = max(size.width, size.height)
        c.fill(Path(r), with: .radialGradient(Gradient(colors: [light.opacity(0.16), .clear]), center: r.at(0.16, 0.02), startRadius: 0, endRadius: far * 0.62))
        c.fill(Path(r), with: .radialGradient(Gradient(colors: [.clear, .black.opacity(0.62)]), center: r.at(0.45, 0.4), startRadius: far * 0.28, endRadius: far * 0.78))
        var random = SkinRandom(41)
        for _ in 0..<70 { c.fill(SkinPath.circle(r.at(random.unit(), random.unit()), random.range(0.4, 1.1)), .white.opacity(Double(random.range(0.04, 0.16)))) }
    }

    func emblem(_ c: GraphicsContext, _ r: CGRect, _ mode: AppGameMode) {
        // An empty plate, and the lantern in front of it.
        let k = min(r.width, r.height), glass = CGRect(x: r.midX - k * 0.46, y: r.minY, width: k * 0.92, height: k * 0.94)
        Self.glass(c, Path(roundedRect: glass, cornerRadius: 3), glass, seed: 2, isStrong: true)
        let lamp = CGRect(center: r.at(0.5, 0.50), radius: k * 0.46)
        c.fill(SkinPath.circle(lamp.center, k * 0.5), with: .radialGradient(Gradient(colors: [Self.soul.opacity(0.55), Self.soul.opacity(0)]), center: lamp.center, startRadius: 0, endRadius: k * 0.5))
        c.draw(RealmAssets.image("isles/lantern.heic"), in: lamp)
    }
}
