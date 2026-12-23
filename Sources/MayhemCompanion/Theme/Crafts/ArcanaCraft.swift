import SwiftUI

/// Tarot cards on a patterned cloth: cream stock, one black ink, a few flat colours.
struct ArcanaCraft: SkinCraft {
    static let ink = Color(hex: 0x17110F)
    static let cream = Color(hex: 0xF3E8CA)
    static let gold = Color(hex: 0xE8A92C)
    static let sky = Color(hex: 0x8DB7C4)

    func scheme(_ s: PlateSpec, current: ColorScheme) -> ColorScheme {
        switch s.kind {
        case .panel, .selected: return .light
        case .field: return s.onGround ? .dark : current
        case .well: return .dark
        }
    }

    func bleed(_ s: PlateSpec) -> CGFloat { s.kind == .panel || (s.kind == .selected && s.onGround) ? 16 : 1 }
    func clipInset(_ s: PlateSpec) -> CGFloat { s.kind == .panel ? 3 : 1 }

    private func isLarge(_ r: CGRect) -> Bool { r.width > 200 && r.height > 84 }

    static func stock(_ c: GraphicsContext, _ r: CGRect, radius: CGFloat, seed: Int, shadow: Bool = true) {
        let path = RoundedRectangle(cornerRadius: radius).path(in: r)
        if shadow {
            c.shadow(path, Color(hex: 0x1E0503, alpha: 0.5), blur: 7, x: 2, y: 6)
            c.shadow(path, Color(hex: 0x1E0503, alpha: 0.35), blur: 1.5, y: 1)
        }
        c.fill(path, Color(hex: 0xF9F1DA))
        c.texture(.paper, in: path, bounds: r, opacity: 0.8, seed: seed)
        c.stroke(path, Color(hex: 0xC9B88C), 1)
    }

    func plate(_ c: GraphicsContext, _ r: CGRect, _ s: PlateSpec) {
        let large = isLarge(r)
        switch s.kind {
        case .panel:
            let radius = min(9, r.height * 0.14)
            Self.stock(c, r, radius: radius, seed: s.seed)
            let m: CGFloat = large ? 5.5 : 3.5, frame = r.insetBy(dx: m, dy: m)
            if let wash = s.wash { c.fill(Path(frame), wash) }
            c.stroke(Path(frame), s.isLit ? Self.gold : (s.edge ?? Self.ink), s.edge == nil ? (large ? 1.5 : 1.1) : 2.4)
            if large {
                c.stroke(Path(frame.insetBy(dx: 3.2, dy: 3.2)), Self.ink, 0.7)
                for p in [frame.at(0, 0), frame.at(1, 0), frame.at(1, 1), frame.at(0, 1)] {
                    c.fill(SkinPath.circle(p, 5.4), Color(hex: 0xF6EDD2))
                    c.fill(SkinPath.star(p, 6.2), s.edge == nil || s.isLit ? Self.gold : s.edge!)
                    c.stroke(SkinPath.star(p, 6.2), Self.ink, 1, join: .round)
                }
            }
        case .field:
            let path = RoundedRectangle(cornerRadius: min(5, r.height * 0.16)).path(in: r.insetBy(dx: 0.6, dy: 0.6))
            c.fill(path, AppTheme.surface)
            if let wash = s.wash { c.fill(path, wash) }
            if s.onGround {
                c.stroke(path, s.isLit ? Self.gold : (s.edge ?? Self.gold.opacity(0.75)), s.edge == nil ? 1 : 2)
            } else {
                c.stroke(path, s.isLit ? AppTheme.accent : (s.edge ?? Self.ink.opacity(0.8)), s.edge == nil ? 0.9 : 1.8)
            }
        case .selected:
            let path = RoundedRectangle(cornerRadius: min(6, r.height * 0.2)).path(in: r.insetBy(dx: 1, dy: 1))
            if s.onGround { c.shadow(path, Color(hex: 0x1E0503, alpha: 0.45), blur: 3, y: 2) }
            c.fill(path, s.onGround ? Self.cream : Self.gold)
            c.stroke(path, Self.ink, 2)
        case .well:
            let path = RoundedRectangle(cornerRadius: min(5, r.height * 0.16)).path(in: r.insetBy(dx: 0.6, dy: 0.6))
            c.fill(path, Color(hex: 0x2A1512))
            c.stroke(path, s.edge ?? Self.gold.opacity(0.7), 1)
        }
    }

    var ruleThickness: (thin: CGFloat, strong: CGFloat) { (1, 7) }

    func rule(_ c: GraphicsContext, _ r: CGRect, isStrong: Bool, isVertical: Bool, color: Color?, seed: Int) {
        let paper = c.environment.colorScheme == .light
        let line = color ?? (paper ? Self.ink : Self.gold)
        let a = isVertical ? r.at(0.5, 0) : r.at(0, 0.5), b = isVertical ? r.at(0.5, 1) : r.at(1, 0.5)
        guard isStrong, !isVertical, r.width > 60 else {
            c.stroke(SkinPath.line(a, b), line.opacity(paper ? 0.55 : 0.65), 0.9)
            return
        }
        // A rule that swells into a star.
        let m = r.center
        c.stroke(SkinPath.line(a, CGPoint(x: m.x - 12, y: m.y)), line, 1.2)
        c.stroke(SkinPath.line(CGPoint(x: m.x + 12, y: m.y), b), line, 1.2)
        c.fill(SkinPath.star(m, 6.5), paper ? Self.gold : line)
        c.stroke(SkinPath.star(m, 6.5), Self.ink, 0.9, join: .round)
        for d in [-13.0, 13.0] { c.fill(SkinPath.circle(CGPoint(x: m.x + d, y: m.y), 1.6), line) }
    }

    func meter(_ c: GraphicsContext, _ r: CGRect, _ parts: [MeterPart], segments: Int, centerTick: Bool, seed: Int) {
        let paper = c.environment.colorScheme == .light, line = paper ? Self.ink : Self.cream
        let box = Path(roundedRect: r, cornerRadius: min(2, r.height / 3))
        c.fill(box, paper ? Color(hex: 0xD8C799) : Color(hex: 0x4D0F0A, alpha: 0.75))
        var x = r.minX, layer = c
        layer.clip(to: box)
        for part in parts {
            let w = r.width * min(1, part.share)
            layer.fill(Path(CGRect(x: x, y: r.minY, width: w, height: r.height)), AppTheme.fill(part.color))
            x += w
            if x < r.maxX - 1 { layer.stroke(SkinPath.line(CGPoint(x: x, y: r.minY), CGPoint(x: x, y: r.maxY)), line, 1.2) }
        }
        if centerTick { c.stroke(SkinPath.line(r.at(0.5, -0.3), r.at(0.5, 1.3)), line, 1.6) }
        c.stroke(box, line, r.height > 7 ? 1.4 : 1)
        // A little sun marks how far it got.
        if parts.count == 1, r.height >= 7, x > r.minX + 4, x < r.maxX - 4 { Self.sun(c, CGPoint(x: x, y: r.midY), r.height * 0.95, face: false, line: 0.9) }
    }

    func buttonScheme(_ s: ButtonSpec, current: ColorScheme) -> ColorScheme { s.isPrimary ? .light : (s.onGround ? .dark : current) }

    func button(_ c: GraphicsContext, _ r: CGRect, _ s: ButtonSpec) {
        let radius = min(7, r.height * 0.24)
        let path = RoundedRectangle(cornerRadius: radius).path(in: r.insetBy(dx: 1, dy: 1))
        if s.isPrimary {
            let fill = s.color ?? (s.onGround ? Self.cream : Self.gold)
            let ring = RoundedRectangle(cornerRadius: radius + 2).path(in: r.insetBy(dx: -1.6, dy: -1.6))
            if s.onGround { c.shadow(ring, Color(hex: 0x1E0503, alpha: 0.5), blur: 4, y: s.isPressed ? 1 : 4) }
            c.fill(ring, fill)
            c.fill(path, s.isHovered && s.color == nil ? Self.gold : fill)
            c.stroke(path, Self.ink, 2.2)
        } else {
            c.fill(path, s.onGround ? Color(hex: 0x5E120B, alpha: 0.28) : AppTheme.surface)
            if s.isHovered { c.fill(path, s.onGround ? Self.gold.opacity(0.22) : Self.gold.opacity(0.4)) }
            c.stroke(path, s.onGround ? Self.gold : Self.ink, 1.3)
        }
        if s.isPressed { c.fill(path, Self.ink.opacity(0.16)) }
    }

    func toggle(_ c: GraphicsContext, _ r: CGRect, _ on: CGFloat, seed: Int) {
        // Night turns to day.
        let path = RoundedRectangle(cornerRadius: r.height / 2).path(in: r)
        c.fill(path, Color(hex: 0x23384F))
        for (x, y, k) in [(0.52, 0.3, 1.5), (0.68, 0.66, 1.9), (0.84, 0.32, 1.3)] { c.fill(SkinPath.star(r.at(x, y), r.height * 0.09 * k), Self.cream.opacity(1 - on)) }
        c.fill(path, Self.sky.opacity(on))
        c.stroke(path, Self.ink, 1.8)
        let p = CGPoint(x: r.minX + r.height / 2 + (r.width - r.height) * on, y: r.midY)
        if on < 0.5 {
            c.fill(SkinPath.circle(p, r.height * 0.36), Color(hex: 0x23384F))
            Self.moon(c, CGPoint(x: p.x + 1, y: p.y), r.height * 0.36, color: Self.cream, line: 1)
        } else {
            Self.sun(c, p, r.height * 0.52, line: 1)
        }
    }

    func tagScheme(filled: Bool, current: ColorScheme) -> ColorScheme { current }

    func tag(_ c: GraphicsContext, _ r: CGRect, _ color: Color, filled: Bool, seed: Int) {
        let path = RoundedRectangle(cornerRadius: r.height * 0.28).path(in: r.insetBy(dx: 0.6, dy: 0.6))
        c.fill(path, filled ? AppTheme.fill(color) : color.opacity(0.10))
        c.stroke(path, filled ? Self.ink : color.opacity(0.85), 1.1)
    }

    func pictureShape(_ r: CGRect) -> Path { RoundedRectangle(cornerRadius: min(6, r.height * 0.1)).path(in: r) }

    func pictureFrame(_ c: GraphicsContext, _ r: CGRect, _ edge: Color?, isLit: Bool, seed: Int) {
        let mat: CGFloat = min(r.width, r.height) > 60 ? 5 : 2.6
        c.stroke(pictureShape(r.insetBy(dx: mat / 2, dy: mat / 2)), Color(hex: 0xF9F1DA), mat)
        c.stroke(Path(r.insetBy(dx: mat, dy: mat)), isLit ? Self.gold : (edge ?? Self.ink), edge == nil ? 1.4 : 2.6)
        c.stroke(pictureShape(r.insetBy(dx: 0.5, dy: 0.5)), Color(hex: 0xC9B88C), 1)
    }

    // MARK: Ground

    /// The colour of the cloth on each map.
    static func cloth(_ mode: AppGameMode) -> UInt32 { SkinPalette.of(.arcana, mode).groundHex }

    func ground(_ c: GraphicsContext, _ size: CGSize, _ mode: AppGameMode) {
        let r = CGRect(origin: .zero, size: size)
        c.texture(.cloth, in: Path(r), bounds: r, tint: mode == .aram ? nil : Self.cloth(mode))
        // Card-back lattice: eyes in the diamonds, stars where the lines cross.
        let line = SkinPalette.of(.arcana, mode).hairline, u: CGFloat = 88
        var lattice = Path(), eyes = Path(), marks = Path()
        for row in 0...Int(size.height / u) + 1 {
            for column in 0...Int(size.width / u) + 1 {
                let o = CGPoint(x: CGFloat(column) * u, y: CGFloat(row) * u), m = o + CGPoint(x: 44, y: 44)
                lattice.addPath(SkinPath.diamond(m, 44, 44))
                lattice.addPath(SkinPath.diamond(m, 36, 36))
                eyes.addEllipse(in: CGRect(center: m, radius: 15))
                eyes.move(to: CGPoint(x: m.x - 15, y: m.y))
                eyes.addQuadCurve(to: CGPoint(x: m.x + 15, y: m.y), control: CGPoint(x: m.x, y: m.y - 14))
                eyes.addQuadCurve(to: CGPoint(x: m.x - 15, y: m.y), control: CGPoint(x: m.x, y: m.y + 14))
                marks.addEllipse(in: CGRect(center: m, radius: 4.5))
                marks.addPath(SkinPath.star(o, 13))
            }
        }
        var layer = c
        layer.opacity = 0.55
        layer.stroke(lattice, line, 1.5)
        layer.stroke(eyes, line, 1.5)
        layer.fill(marks, line)
    }

    func emblem(_ c: GraphicsContext, _ r: CGRect, _ mode: AppGameMode) {
        let o = r.center, h = min(r.height, r.width * 1.2) * 0.74, w = h * 0.62
        let card = CGRect(x: o.x - w / 2, y: o.y - h / 2, width: w, height: h)
        Self.rays(c, card, length: h * 0.16, step: 13, seed: 1)
        Self.stock(c, card, radius: 6, seed: 4)
        c.stroke(Path(card.insetBy(dx: 5, dy: 5)), Self.ink, 1.4)
        MapGlyph.draw(mode, in: CGRect(center: o, radius: w * 0.27), context: c, lineWidth: 2.4, ink: .color(Self.ink))
    }

    // MARK: Drawings

    static func sun(_ c: GraphicsContext, _ o: CGPoint, _ r: CGFloat, color: Color = gold, face: Bool = true, rays: Int = 12, line: CGFloat = 1.5, turn: CGFloat = 0) {
        var broad = Path(), thin = Path()
        for i in 0..<rays * 2 {
            let a = CGFloat(i) * 180 / CGFloat(rays) + turn, half = 180 / CGFloat(rays) * 0.46
            if i % 2 == 0 {
                broad.addPath(SkinPath.polyline([.dial(o, r * 0.56, a - half), .dial(o, r, a), .dial(o, r * 0.56, a + half)], closed: true))
            } else {
                thin.addPath(SkinPath.line(.dial(o, r * 0.6, a), .dial(o, r * 0.82, a)))
            }
        }
        c.stroke(thin, ink, line)
        c.fill(broad, color)
        c.stroke(broad, ink, line, join: .round)
        let disc = SkinPath.circle(o, r * 0.54)
        c.fill(disc, color)
        c.stroke(disc, ink, line)
        guard face, r > 9 else { return }
        let k = r * 0.54
        var features = Path()
        for x in [-0.52, 0.16] {
            features.move(to: CGPoint(x: o.x + k * x, y: o.y - k * 0.18))
            features.addQuadCurve(to: CGPoint(x: o.x + k * (x + 0.36), y: o.y - k * 0.18), control: CGPoint(x: o.x + k * (x + 0.18), y: o.y - k * 0.40))
        }
        features.move(to: CGPoint(x: o.x, y: o.y - k * 0.1))
        features.addLine(to: CGPoint(x: o.x, y: o.y + k * 0.24))
        features.addLine(to: CGPoint(x: o.x - k * 0.14, y: o.y + k * 0.24))
        features.move(to: CGPoint(x: o.x - k * 0.3, y: o.y + k * 0.44))
        features.addQuadCurve(to: CGPoint(x: o.x + k * 0.3, y: o.y + k * 0.44), control: CGPoint(x: o.x, y: o.y + k * 0.68))
        c.stroke(features, ink, line, cap: .round)
    }

    static func moon(_ c: GraphicsContext, _ o: CGPoint, _ r: CGFloat, color: Color = sky, line: CGFloat = 1.5) {
        let shape = SkinPath.crescent(o, r)
        c.fill(shape, color)
        c.stroke(shape, ink, line, join: .round)
        guard r > 11 else { return }
        var face = Path()
        face.move(to: CGPoint(x: o.x - r * 0.66, y: o.y - r * 0.1))
        face.addQuadCurve(to: CGPoint(x: o.x - r * 0.40, y: o.y - r * 0.1), control: CGPoint(x: o.x - r * 0.54, y: o.y - r * 0.24))
        face.move(to: CGPoint(x: o.x - r * 0.54, y: o.y + r * 0.42))
        face.addQuadCurve(to: CGPoint(x: o.x - r * 0.30, y: o.y + r * 0.42), control: CGPoint(x: o.x - r * 0.42, y: o.y + r * 0.52))
        c.stroke(face, ink, line, cap: .round)
    }

    /// The blaze behind the card that matters: straight and wavy rays in turn, all around it.
    static func rays(_ c: GraphicsContext, _ card: CGRect, length: CGFloat, step: CGFloat, color: Color = gold, seed: Int, turn: CGFloat = 0) {
        let hw = card.width / 2 - 8, hh = card.height / 2 - 8, around = 4 * (hw + hh)
        var n = Int((around / step).rounded())
        n += n % 2
        let bw = around / CGFloat(n) * 0.40
        var blaze = Path()
        for i in 0..<n {
            let s = (CGFloat(i) + 0.5 + turn).truncatingRemainder(dividingBy: CGFloat(n)) * around / CGFloat(n)
            var p: CGPoint
            if s < 2 * hw { p = CGPoint(x: -hw + s, y: -hh) }
            else if s < 2 * hw + 2 * hh { p = CGPoint(x: hw, y: -hh + (s - 2 * hw)) }
            else if s < 4 * hw + 2 * hh { p = CGPoint(x: hw - (s - 2 * hw - 2 * hh), y: hh) }
            else { p = CGPoint(x: -hw, y: hh - (s - 4 * hw - 2 * hh)) }
            var d = CGPoint(x: pow(p.x / hw, 3), y: pow(p.y / hh, 3))
            let q = max(0.001, hypot(d.x, d.y))
            d = d * (1 / q)
            let t = CGPoint(x: -d.y, y: d.x)
            p = p + card.center
            func at(_ u: CGFloat, _ v: CGFloat) -> CGPoint { p + d * u + t * v }
            if i % 2 == 0 {
                blaze.addPath(SkinPath.polyline([at(0, -bw), at(length, 0), at(0, bw)], closed: true))
            } else {
                blaze.move(to: at(0, -bw * 0.8))
                blaze.addCurve(to: at(length * 0.86, 0), control1: at(length * 0.34, -bw * 2), control2: at(length * 0.5, bw * 0.9))
                blaze.addCurve(to: at(0, bw * 0.8), control1: at(length * 0.55, bw * 2.2), control2: at(length * 0.36, -bw * 0.3))
                blaze.closeSubpath()
            }
        }
        c.fill(blaze, color)
        c.stroke(blaze, ink, min(2, length * 0.05 + 0.6), join: .round)
    }
}
