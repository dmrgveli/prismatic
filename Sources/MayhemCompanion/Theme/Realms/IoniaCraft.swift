import SwiftUI

/// A folding screen of gold leaf. Notes are poem cards of ivory paper pasted onto it, mineral pigments carry the meaning,
/// and whatever is decided gets a red seal.
struct IoniaCraft: SkinCraft {
    static let ink = Color(hex: 0x17110C)
    static let ivory = Color(hex: 0xFBECCB)
    static let paper = Color(hex: 0xF7EEDA)
    static let seal = Color(hex: 0xB0251A)
    static let gold = Color(hex: 0xD8A437)
    static let goldDeep = Color(hex: 0x87560F)
    static let indigo = Color(hex: 0x101D44)

    func scheme(_ s: PlateSpec, current: ColorScheme) -> ColorScheme {
        switch s.kind {
        case .panel, .field: return .light
        case .selected, .well: return .dark
        }
    }

    func bleed(_ s: PlateSpec) -> CGFloat { s.onGround ? 18 : 4 }
    func clipInset(_ s: PlateSpec) -> CGFloat { s.kind == .panel ? 1 : 0.5 }
    private func isLarge(_ r: CGRect) -> Bool { r.width > 200 && r.height > 84 }

    /// Torn gold leaf, scattered where the paper is empty.
    static func flecks(_ c: GraphicsContext, _ r: CGRect, seed: Int, count: Int) {
        var random = SkinRandom(seed)
        for i in 0..<count {
            let corner = i % 2 == 0 ? r.at(1, 0) : r.at(0, 1), far = pow(random.unit(), 1.7), sx: CGFloat = i % 2 == 0 ? -1 : 1
            let p = corner + CGPoint(x: sx * far * min(120, r.width * 0.24), y: -sx * random.unit() * min(30, r.height * 0.24) * (1 - far * 0.7)), k = random.range(0.7, 3.9) * (1 - far * 0.55)
            let turn = random.range(0, 90)
            c.fill(SkinPath.polyline((0..<4).map { .dial(p, k * random.range(0.6, 1.2), turn + CGFloat($0) * 90 + random.range(-22, 22)) }, closed: true), gold.opacity(Double(random.range(0.45, 0.95))))
        }
    }

    /// Water, combed into gold lines the way the river on the screen is.
    static func water(_ c: GraphicsContext, _ path: Path, _ r: CGRect, seed: Int, strength: Double = 0.5) {
        var layer = c, random = SkinRandom(seed)
        layer.clip(to: path)
        layer.fill(path, with: .linearGradient(Gradient(colors: [Color(hex: 0x17295A), indigo]), startPoint: r.origin, endPoint: r.at(0, 1)))
        let step: CGFloat = 11, a = random.range(0, 6), b = random.range(0, 6)
        var y = r.minY - 20
        while y < r.maxY + 20 {
            let line = SkinPath.smooth(stride(from: r.minX - 10, through: r.maxX + 30, by: 26).map { x in
                CGPoint(x: x, y: y + sin(x * 0.021 + a + y * 0.013) * 7 + sin(x * 0.047 + b - y * 0.02) * 3.4)
            })
            layer.stroke(line, gold.opacity(strength * Double(random.range(0.35, 1))), random.range(0.7, 1.7), cap: .round)
            y += step
        }
    }

    /// A picture as one colour, the way a seal prints it.
    static func stamp(_ c: GraphicsContext, _ path: String, _ r: CGRect, _ color: Color) {
        c.drawLayer { layer in
            layer.draw(RealmAssets.image(path), in: r)
            layer.blendMode = .sourceIn
            layer.fill(Path(r), color)
        }
    }

    /// One stroke of a loaded brush from left to right, or from the top down.
    static func stroke(_ c: GraphicsContext, _ r: CGRect, _ color: Color, seed: Int) {
        let lies = r.width >= r.height, a = lies ? r.at(0, 0.5) : r.at(0.5, 0), b = lies ? r.at(1, 0.5) : r.at(0.5, 1), w = lies ? r.height : r.width
        guard max(r.width, r.height) > 2 else { return }
        c.worn(.marker, in: r) { layer in
            layer.stroke(SkinPath.freehand(a, b, seed: seed, wobble: w * 0.06), color, w * 0.94, cap: .butt)
            layer.stroke(SkinPath.freehand(a + (lies ? CGPoint(x: w * 0.2, y: 0) : CGPoint(x: 0, y: w * 0.2)), b, seed: seed &+ 3, wobble: w * 0.08), color.opacity(0.7), w * 0.5, cap: .round)
        }
    }

    /// The flower of the Kinkou: five petals.
    static func flower(_ c: GraphicsContext, _ p: CGPoint, _ k: CGFloat, turn: CGFloat, color: Color = Color(hex: 0x6F78E8), open: CGFloat = 1) {
        guard k > 0.6 else { return }
        for i in 0..<5 {
            let a = turn + CGFloat(i) * 72, tip = CGPoint.dial(p, k, a), left = CGPoint.dial(p, k * 0.62, a - 34 * open), right = CGPoint.dial(p, k * 0.62, a + 34 * open)
            var petal = Path()
            petal.move(to: p)
            petal.addQuadCurve(to: tip, control: left)
            petal.addQuadCurve(to: p, control: right)
            c.fill(petal, with: .radialGradient(Gradient(colors: [.white.opacity(0.95), color, color]), center: p, startRadius: 0, endRadius: k))
            c.stroke(petal, ink.opacity(0.75), max(0.5, k * 0.07))
        }
        c.fill(SkinPath.circle(p, k * 0.15), Color(hex: 0xF7D35A))
    }

    func plate(_ c: GraphicsContext, _ r: CGRect, _ s: PlateSpec) {
        let large = isLarge(r)
        switch s.kind {
        case .panel:
            let path = SkinPath.torn(r, seed: s.seed, rough: 0.5, step: 12)
            if s.onGround { c.shadow(path, Color(hex: 0x3A2204, alpha: 0.55), blur: 7, y: 5) }
            c.fill(path, AppTheme.panel)
            c.texture(.paper, in: path, bounds: r, opacity: 0.42, seed: s.seed, mode: .multiply)
            if let wash = s.wash { c.fill(path, wash) }
            if large {
                var layer = c
                layer.clip(to: path)
                Self.flecks(layer, r, seed: s.seed, count: min(96, Int(r.width / 8)))
                c.stroke(Path(r.insetBy(dx: 5, dy: 5)), Self.goldDeep.opacity(0.75), 1.1)
            }
            c.stroke(path, Self.ink.opacity(0.55), 0.9)
            edge(c, path, r, s)
        case .field:
            let path = SkinPath.torn(r.insetBy(dx: 0.5, dy: 0.5), seed: s.seed, rough: 0.4, step: 12)
            c.fill(path, s.onGround ? Self.paper.opacity(0.72) : AppTheme.surface)
            if let wash = s.wash { c.fill(path, wash) }
            c.stroke(path, Self.ink.opacity(s.onGround ? 0.42 : 0.20), 0.9)
            edge(c, path, r, s)
        case .selected:
            let path = SkinPath.torn(r.insetBy(dx: 0.6, dy: 0.6), seed: s.seed, rough: 0.9, step: 6)
            c.fill(path, AppTheme.accentFill.opacity(0.94))
            c.worn(.stamp, in: r) { $0.fill(path, AppTheme.accentFill) }
        case .well:
            let path = SkinPath.torn(r, seed: s.seed, rough: 0.4, step: 12)
            Self.water(c, path, r, seed: s.seed, strength: large ? 0.30 : 0.18)
            c.fill(path, Self.indigo.opacity(large ? 0.35 : 0.5))
            c.stroke(path, Self.ink, 1.1)
            edge(c, path, r, s)
        }
    }

    private func edge(_ c: GraphicsContext, _ path: Path, _ r: CGRect, _ s: PlateSpec) {
        guard let color = s.edge else { return }
        c.stroke(path, s.isLit ? AppTheme.accentFill : AppTheme.fill(color), isLarge(r) ? 3 : 2)
    }

    var ruleThickness: (thin: CGFloat, strong: CGFloat) { (1.4, 5) }

    func rule(_ c: GraphicsContext, _ r: CGRect, isStrong: Bool, isVertical: Bool, color: Color?, seed: Int) {
        let a = isVertical ? r.at(0.5, 0) : r.at(0, 0.5), b = isVertical ? r.at(0.5, 1) : r.at(1, 0.5)
        guard isStrong else { c.stroke(SkinPath.freehand(a, b, seed: seed, wobble: 0.3), color ?? AppTheme.inkPrimary.opacity(0.26), 0.9); return }
        // The brush runs dry towards the end.
        c.worn(.paint, in: r.insetBy(dx: -4, dy: -6)) { $0.stroke(SkinPath.freehand(a, b, seed: seed, wobble: 1.1), color ?? AppTheme.inkPrimary, 4.4, cap: .round) }
        c.stroke(SkinPath.freehand(a, a + (b - a) * 0.62, seed: seed, wobble: 1.1), (color ?? AppTheme.inkPrimary).opacity(0.8), 2.4, cap: .round)
    }

    func meter(_ c: GraphicsContext, _ r: CGRect, _ parts: [MeterPart], segments: Int, centerTick: Bool, seed: Int) {
        let light = c.environment.colorScheme == .light, bed = r.insetBy(dx: 0, dy: r.height * 0.08)
        c.fill(SkinPath.torn(bed, seed: seed, rough: 0.4, step: 10), light ? Self.ink.opacity(0.13) : .white.opacity(0.16))
        var x = r.minX
        for (i, part) in parts.enumerated() where part.share > 0 {
            let w = r.width * min(1, part.share)
            Self.stroke(c, CGRect(x: x, y: r.minY, width: max(3, w - (i < parts.count - 1 ? 1.5 : 0)), height: r.height), AppTheme.fill(part.color), seed: seed + i)
            x += w
        }
        c.stroke(SkinPath.line(r.at(0, 1.06), r.at(1, 1.06)), (light ? Self.ink : Self.ivory).opacity(0.45), 0.9)
        if centerTick { c.stroke(SkinPath.line(r.at(0.5, -0.35), r.at(0.5, 1.35)), AppTheme.inkPrimary, 1.8) }
    }

    func buttonScheme(_ s: ButtonSpec, current: ColorScheme) -> ColorScheme { s.isPrimary ? .dark : (s.onGround ? .light : current) }
    func buttonInk(_ s: ButtonSpec) -> Color { s.color.map { AppTheme.ink(on: $0) } ?? Self.ivory }

    func button(_ c: GraphicsContext, _ r: CGRect, _ s: ButtonSpec) {
        if s.isPrimary {
            let path = SkinPath.torn(r, seed: s.seed, rough: 0.9, step: 6), tint = s.color ?? AppTheme.accentFill
            c.fill(path, tint.opacity(s.isPressed ? 1 : 0.95))
            c.worn(.stamp, in: r) { $0.fill(path, tint) }
            if s.isHovered { c.fill(path, .white.opacity(0.14)) }
            c.stroke(Path(r.insetBy(dx: 3, dy: 3)), Self.ivory.opacity(0.75), 0.9)
        } else {
            let path = SkinPath.freehandBox(r.insetBy(dx: 1, dy: 1), seed: s.seed, wobble: 0.6)
            c.fill(Path(r.insetBy(dx: 1, dy: 1)), s.onGround ? Self.paper.opacity(s.isHovered ? 0.95 : 0.66) : AppTheme.inkPrimary.opacity(s.isHovered ? 0.10 : 0.02))
            if s.isPressed { c.fill(Path(r.insetBy(dx: 1, dy: 1)), Self.ink.opacity(0.12)) }
            c.stroke(path, AppTheme.inkPrimary.opacity(0.88), 1.4, cap: .round)
        }
    }

    func toggle(_ c: GraphicsContext, _ r: CGRect, _ on: CGFloat, seed: Int) {
        // A gold coin floats across the river.
        let box = r.insetBy(dx: 0, dy: r.height * 0.13), track = Capsule().path(in: box)
        c.fill(track, Color(hex: 0xD9CDB2))
        c.drawLayer { layer in layer.opacity = on; Self.water(layer, track, box, seed: 5, strength: 0.75) }
        c.stroke(track, Self.ink, 1.3)
        let k = r.height * 0.44, p = CGPoint(x: r.minX + k + (r.width - k * 2) * on, y: r.midY), coin = SkinPath.circle(p, k)
        c.fill(coin, with: .linearGradient(Gradient(colors: [Color(hex: 0xF7DE96), Self.gold, Color(hex: 0xA36C16)]), startPoint: p + CGPoint(x: -k, y: -k), endPoint: p + CGPoint(x: k, y: k)))
        c.stroke(coin, Self.ink, 1.2)
        c.stroke(Path(CGRect(center: p, radius: k * 0.30)), Self.ink.opacity(0.85), 1.1)
    }

    func tagScheme(filled: Bool, current: ColorScheme) -> ColorScheme { filled ? .dark : current }

    func tag(_ c: GraphicsContext, _ r: CGRect, _ color: Color, filled: Bool, seed: Int) {
        let path = SkinPath.torn(r.insetBy(dx: 0.4, dy: 0.4), seed: seed, rough: 0.7, step: 6), fill = AppTheme.fill(color)
        if filled { c.fill(path, fill) } else { c.fill(path, fill.opacity(0.13)); c.stroke(path, fill, 1.1) }
    }

    func pictureShape(_ r: CGRect) -> Path { Path(r) }

    func pictureFrame(_ c: GraphicsContext, _ r: CGRect, _ edge: Color?, isLit: Bool, seed: Int) {
        let w: CGFloat = min(r.width, r.height) > 90 ? 4 : 2.2, tint = isLit ? AppTheme.accentFill : (edge.map { AppTheme.fill($0) } ?? Self.ivory)
        c.stroke(Path(r.insetBy(dx: w / 2, dy: w / 2)), tint, w)
        c.stroke(Path(r.insetBy(dx: w + 0.4, dy: w + 0.4)), Self.ink.opacity(0.7), 0.8)
        c.stroke(Path(r), Self.ink, 1.1)
    }

    /// Only for the moment before the screen is there.
    func ground(_ c: GraphicsContext, _ size: CGSize, _ mode: AppGameMode) { c.fill(Path(CGRect(origin: .zero, size: size)), AppTheme.canvas) }

    func emblem(_ c: GraphicsContext, _ r: CGRect, _ mode: AppGameMode) {
        // A circle in one stroke, a crane that leaves it, and the seal.
        let o = r.center, R = min(r.width, r.height) / 2 - 10
        var turned = c
        turned.translateBy(x: o.x, y: o.y)
        turned.rotate(by: .degrees(-70))
        turned.worn(.paint, in: CGRect(center: .zero, radius: R + 16)) { layer in
            for k in 0..<4 { layer.stroke(SkinPath.circle(.zero, R - CGFloat(k) * 3.4).trimmedPath(from: 0.015 * CGFloat(k), to: 0.93 - CGFloat(k) * 0.05), Self.ink, 5.6, cap: .round) }
        }
        if let crane = RealmAssets.frame("ionia/crane.heic", 4, of: 11) { c.draw(Image(decorative: crane, scale: 2), in: CGRect(center: o + CGPoint(x: -R * 0.10, y: -R * 0.05), radius: R * 1.05)) }
        let seal = CGRect(x: o.x + R * 0.52, y: o.y + R * 0.46, width: R * 0.44, height: R * 0.44)
        c.fill(SkinPath.torn(seal, seed: 4, rough: 1, step: 6), Self.seal)
        Self.stamp(c, "ionia/emblem.png", seal.insetBy(dx: seal.width * 0.10, dy: seal.width * 0.10), Self.ivory)
    }
}
