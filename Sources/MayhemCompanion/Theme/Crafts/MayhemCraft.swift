import SwiftUI

/// Photocopies ripped by hand, taped to a wall and drawn over with three markers.
struct MayhemCraft: SkinCraft {
    static let ink = Color(hex: 0x141016)
    static let pink = Color(hex: 0xFF2D8A)
    static let cyan = Color(hex: 0x19C5EE)
    static let yellow = Color(hex: 0xF7EE00)
    static let white = Color(hex: 0xF7F5EF)

    func scheme(_ s: PlateSpec, current: ColorScheme) -> ColorScheme {
        s.kind == .well ? .dark : .light
    }

    func bleed(_ s: PlateSpec) -> CGFloat { s.onGround ? 18 : 4 }
    func clipInset(_ s: PlateSpec) -> CGFloat { s.onGround ? 1 : 0 }

    /// A piece of paper: torn outline, white core showing at the tear, hard shadow.
    static func scrap(_ c: GraphicsContext, _ r: CGRect, seed: Int, fill: Color? = nil, rough: CGFloat = 2.4) {
        let path = SkinPath.torn(r, seed: seed, rough: rough, step: 9)
        c.shadow(path, .black.opacity(0.36), blur: 2.4, x: 3, y: 5)
        c.stroke(path, white, 5, join: .round)
        c.fill(path, fill ?? AppTheme.panel)
        if fill == nil, r.height > 60 { c.texture(.copy, in: path, bounds: r, opacity: 0.6, seed: seed) }
    }

    static func tape(_ c: GraphicsContext, _ r: CGRect, _ color: Color, seed: Int, shadow: Bool = true) {
        let path = SkinPath.tape(r, seed: seed)
        if shadow { c.shadow(path, .black.opacity(0.34), blur: 2, x: 1.5, y: 3) }
        c.fill(path, color)
        var layer = c
        layer.clip(to: path)
        var random = SkinRandom(seed &+ 3)
        let crease = color == ink ? Color.white : Color.black
        for _ in 0..<max(2, Int(r.height / 4)) {
            let y = random.range(r.minY, r.maxY)
            layer.stroke(SkinPath.line(CGPoint(x: r.minX - 6, y: y), CGPoint(x: r.maxX + 6, y: y + (random.unit() < 0.2 ? random.range(-5, 5) : 0))), crease.opacity(0.09), 1)
        }
        layer.stroke(SkinPath.line(CGPoint(x: r.minX - 4, y: r.minY + 0.8), CGPoint(x: r.maxX + 4, y: r.minY + 0.8)), .white.opacity(0.32), 1.2)
    }

    func plate(_ c: GraphicsContext, _ r: CGRect, _ s: PlateSpec) {
        let large = r.width > 200 && r.height > 84
        switch s.kind {
        case .panel:
            Self.scrap(c, r, seed: s.seed, rough: large ? 2.4 : 1.6)
            if let wash = s.wash { c.fill(SkinPath.torn(r.insetBy(dx: 2, dy: 2), seed: s.seed, rough: 2), wash) }
            outline(c, r, s, large ? 3 : 2.2)
            if large {
                var random = SkinRandom(s.seed)
                let w = random.range(58, 96), color = random.pick([Self.yellow, Self.ink, Self.pink, Self.cyan, Self.yellow])
                var strip = c
                let p = CGPoint(x: r.minX + r.width * random.pick([0.14, 0.5, 0.82]), y: r.minY)
                strip.translateBy(x: p.x, y: p.y)
                strip.rotate(by: .degrees(random.range(-7, 7)))
                Self.tape(strip, CGRect(x: -w / 2, y: -8, width: w, height: 15), color, seed: s.seed)
            }
        case .field:
            if s.onGround {
                Self.scrap(c, r, seed: s.seed, rough: 1.3)
                if let wash = s.wash { c.fill(Path(r.insetBy(dx: 2, dy: 2)), wash) }
                outline(c, r, s, 2)
            } else {
                c.fill(SkinPath.torn(r.insetBy(dx: 1, dy: 1), seed: s.seed, rough: 0.9, step: 14), AppTheme.surface.opacity(0.75))
                if let wash = s.wash { c.fill(SkinPath.torn(r.insetBy(dx: 1, dy: 1), seed: s.seed, rough: 0.9, step: 14), wash) }
                if s.edge == nil {
                    c.stroke(SkinPath.freehandBox(r.insetBy(dx: 1.5, dy: 1.5), seed: s.seed, wobble: 0.9), Self.ink.opacity(0.85), 1.2, cap: .round, join: .round)
                } else {
                    outline(c, r, s, 2)
                }
            }
        case .selected:
            Self.tape(c, r, s.onGround ? Self.pink : Self.yellow, seed: s.seed, shadow: s.onGround)
        case .well:
            Self.tape(c, r, Self.ink, seed: s.seed, shadow: s.onGround)
            outline(c, r, s, 1.8)
        }
    }

    private func outline(_ c: GraphicsContext, _ r: CGRect, _ s: PlateSpec, _ width: CGFloat) {
        guard let edge = s.edge else { return }
        let color = s.isLit ? Self.pink : (edge == AppTheme.win ? Self.cyan : (edge == AppTheme.loss ? Self.pink : edge))
        c.worn(.marker, in: r) { layer in
            layer.stroke(SkinPath.freehandBox(r.insetBy(dx: 3, dy: 3), seed: s.seed, wobble: 1.4), with: .color(color), style: StrokeStyle(lineWidth: width, lineCap: .round, lineJoin: .round))
            layer.stroke(SkinPath.freehandBox(r.insetBy(dx: 4, dy: 4), seed: s.seed + 1, wobble: 1.6), with: .color(color), style: StrokeStyle(lineWidth: width * 0.5, lineCap: .round, lineJoin: .round))
        }
    }

    var ruleThickness: (thin: CGFloat, strong: CGFloat) { (1.4, 5) }

    func rule(_ c: GraphicsContext, _ r: CGRect, isStrong: Bool, isVertical: Bool, color: Color?, seed: Int) {
        let a = isVertical ? r.at(0.5, 0) : r.at(0, 0.5), b = isVertical ? r.at(0.5, 1) : r.at(1, 0.5)
        let paper = c.environment.colorScheme == .light
        if isStrong {
            c.worn(.marker, in: r.insetBy(dx: -4, dy: -6)) { layer in
                let pen = color ?? [Self.pink, Self.cyan, Self.ink][abs(seed) % 3]
                layer.stroke(SkinPath.freehand(a, b, seed: seed, wobble: 1.6), pen, 3.6, cap: .round)
                layer.stroke(SkinPath.freehand(a + CGPoint(x: 6, y: 1.5), b + CGPoint(x: -9, y: 1), seed: seed + 1, wobble: 1.8), pen, 1.8, cap: .round)
            }
        } else {
            c.stroke(SkinPath.freehand(a, b, seed: seed, wobble: 0.7), color ?? (paper ? Self.ink.opacity(0.45) : Self.white.opacity(0.4)), 1.1, cap: .round)
        }
    }

    func meter(_ c: GraphicsContext, _ r: CGRect, _ parts: [MeterPart], segments: Int, centerTick: Bool, seed: Int) {
        // Brushed on, so the end is never quite straight.
        let line = c.environment.colorScheme == .light ? Self.ink : Self.white
        c.stroke(SkinPath.freehand(r.at(0, 0.5), r.at(1, 0.5), seed: seed, wobble: 0.5), line.opacity(0.22), max(1.6, r.height * 0.4), cap: .round)
        var x = r.minX
        for (i, part) in parts.enumerated() {
            let w = r.width * min(1, part.share), h = r.height * 1.15
            let pen = part.color == AppTheme.accent ? Self.yellow : AppTheme.fill(part.color)
            if w > 2 {
                c.worn(.paint, in: r.insetBy(dx: -6, dy: -4)) { layer in
                    for k in 0..<3 {
                        let y = r.midY + (CGFloat(k) - 1) * h * 0.24
                        layer.stroke(SkinPath.freehand(CGPoint(x: x + h * 0.3, y: y), CGPoint(x: max(x + h * 0.4, x + w - h * 0.3), y: y), seed: seed + i * 5 + k, wobble: min(1.2, h * 0.09)), pen, h * 0.52, cap: .round)
                    }
                }
                if pen == Self.yellow { c.stroke(SkinPath.freehandBox(CGRect(x: x, y: r.midY - h / 2, width: w, height: h), seed: seed, wobble: 0.6), line, 0.9, cap: .round) }
            }
            x += w
        }
        if centerTick { c.stroke(SkinPath.freehand(r.at(0.5, -0.5), r.at(0.5, 1.5), seed: seed, wobble: 0.6), line, 1.8, cap: .round) }
    }

    func buttonScheme(_ s: ButtonSpec, current: ColorScheme) -> ColorScheme { .light }

    func button(_ c: GraphicsContext, _ r: CGRect, _ s: ButtonSpec) {
        if s.isPrimary {
            let paint = s.color ?? Self.pink
            c.swash(r.insetBy(dx: 5, dy: -1), strokes: r.height > 34 ? 2 : 1, paint, seed: s.seed, slant: 0.015)
            c.fill(SkinPath.torn(r.insetBy(dx: 3, dy: 2), seed: s.seed, rough: 1.6, step: 7), paint.opacity(0.82))
            if s.isHovered {
                // Drips when it is loaded.
                var random = SkinRandom(s.seed)
                for _ in 0..<4 {
                    let x = random.range(r.minX + 10, r.maxX - 10)
                    c.stroke(SkinPath.line(CGPoint(x: x, y: r.maxY - 3), CGPoint(x: x, y: r.maxY + random.range(3, 11))), paint, random.range(1.8, 3.2), cap: .round)
                }
            }
            if s.isPressed { c.fill(SkinPath.torn(r.insetBy(dx: 3, dy: 2), seed: s.seed, rough: 1.6, step: 7), Self.ink.opacity(0.22)) }
        } else {
            let box = r.insetBy(dx: 1.5, dy: 1.5)
            c.fill(Path(box), s.isPressed ? Self.yellow : (s.isHovered ? Self.yellow.opacity(0.75) : AppTheme.panel))
            c.stroke(SkinPath.freehandBox(box, seed: s.seed, wobble: 1), Self.ink, 1.6, cap: .round, join: .round)
        }
    }

    func toggle(_ c: GraphicsContext, _ r: CGRect, _ on: CGFloat, seed: Int) {
        // A box and a tick, both drawn in a hurry.
        let side = r.height - 1, box = CGRect(x: r.maxX - side - 3, y: r.minY + 0.5, width: side, height: side)
        c.fill(Path(box), AppTheme.panel)
        if on > 0.02 { c.swash(CGRect(x: r.minX, y: r.minY + 2, width: r.width * on, height: r.height - 4), strokes: 1, Self.cyan, seed: 5, slant: 0) }
        c.stroke(SkinPath.freehandBox(box, seed: 7, wobble: 0.9), Self.ink, 2.2, cap: .round, join: .round)
        guard on > 0.02 else { return }
        let points = [box.at(0.14, 0.52), box.at(0.42, 0.86), box.at(1.12, -0.12)]
        c.marker(points, 3.4, Self.ink, seed: 3, passes: 1, wobble: 0.4, sharp: true)
    }

    func tagScheme(filled: Bool, current: ColorScheme) -> ColorScheme { current }

    func tag(_ c: GraphicsContext, _ r: CGRect, _ color: Color, filled: Bool, seed: Int) {
        let pen = AppTheme.fill(color)
        if filled {
            Self.tape(c, r, pen, seed: seed, shadow: false)
        } else {
            c.worn(.paint, in: r) { layer in
                layer.fill(SkinPath.tape(CGRect(x: r.minX + 1, y: r.minY + r.height * 0.24, width: r.width - 2, height: r.height * 0.62), seed: seed), pen.opacity(pen == Self.yellow ? 0.9 : 0.42))
            }
        }
    }

    func pictureShape(_ r: CGRect) -> Path { SkinPath.torn(r.insetBy(dx: 1.5, dy: 1.5), seed: Int(r.width * 3 + r.height), rough: 1.8, step: 8) }

    func pictureFrame(_ c: GraphicsContext, _ r: CGRect, _ edge: Color?, isLit: Bool, seed: Int) {
        c.stroke(pictureShape(r), Self.white, 5, join: .round)
        guard let edge else { return }
        let pen = isLit ? Self.pink : (edge == AppTheme.win ? Self.cyan : (edge == AppTheme.loss ? Self.pink : edge))
        c.worn(.marker, in: r) { $0.stroke(SkinPath.freehandBox(r.insetBy(dx: 5, dy: 5), seed: seed, wobble: 1.4), pen, 3, cap: .round, join: .round) }
    }

    func tab(_ c: GraphicsContext, _ r: CGRect, onGround: Bool, seed: Int) { Self.tape(c, r, Self.yellow, seed: seed, shadow: onGround) }

    // MARK: Ground

    func ground(_ c: GraphicsContext, _ size: CGSize, _ mode: AppGameMode) {
        let r = CGRect(origin: .zero, size: size)
        c.texture(.copy, in: Path(r), bounds: r)
        let pens: [Color]
        switch mode {
        case .aram: pens = [Self.yellow, Self.pink, Self.cyan]
        case .summonersRift: pens = [Color(hex: 0x9BE22D), Self.cyan, Self.yellow]
        case .arena: pens = [Color(hex: 0xFFA51F), Self.cyan, Self.pink]
        }
        // One big swash up here, one down there, and what dripped off the brush. Black ink stays readable on all of them.
        c.swash(CGRect(x: size.width * 0.66, y: -20, width: size.width * 0.42, height: min(210, size.height * 0.24)), strokes: 4, pens[0], seed: 31 + mode.index, slant: 0.10)
        c.swash(CGRect(x: -80, y: size.height - 62, width: size.width * 0.26, height: 170), strokes: 3, pens[2].opacity(0.9), seed: 37 + mode.index, slant: 0.06)
        c.splat(r.at(0.58, 0.10), 80, pens[0], count: 20, seed: 5)
        c.splat(r.at(0.27, 0.965), 60, pens[2], count: 16, seed: 6)
        c.splat(r.at(0.94, 0.70), 60, pens[1], count: 16, seed: 7)
    }

    func emblem(_ c: GraphicsContext, _ r: CGRect, _ mode: AppGameMode) {
        c.swash(r.insetBy(dx: r.width * 0.06, dy: r.height * 0.20), strokes: 4, Self.yellow, seed: 21)
        Self.loop(c, r.center, r.width * 0.40, r.height * 0.36, 4.5, Self.pink, seed: 23)
        MapGlyph.draw(mode, in: CGRect(center: r.center, radius: min(r.width, r.height) * 0.20), context: c, lineWidth: 5, ink: .color(Self.ink))
    }

    // MARK: Drawings

    static func cross(_ c: GraphicsContext, _ o: CGPoint, _ r: CGFloat, _ width: CGFloat, _ color: Color, seed: Int) {
        c.marker([CGPoint(x: o.x - r, y: o.y - r * 0.9), CGPoint(x: o.x - r * 0.1, y: o.y + r * 0.05), CGPoint(x: o.x + r * 0.95, y: o.y + r)], width, color, seed: seed, wobble: r * 0.06)
        c.marker([CGPoint(x: o.x + r * 0.95, y: o.y - r), CGPoint(x: o.x + r * 0.05, y: o.y), CGPoint(x: o.x - r, y: o.y + r * 0.92)], width, color, seed: seed + 1, wobble: r * 0.06)
    }

    static func loop(_ c: GraphicsContext, _ o: CGPoint, _ rx: CGFloat, _ ry: CGFloat, _ width: CGFloat, _ color: Color, turns: CGFloat = 2.15, seed: Int) {
        var random = SkinRandom(seed)
        let points = (0...Int(turns * 12)).map { i -> CGPoint in
            let a = -2 + CGFloat(i) * .pi / 6, k = 1 + random.range(-0.045, 0.045) + CGFloat(i) * 0.004
            return CGPoint(x: o.x + cos(a) * rx * k, y: o.y + sin(a) * ry * k)
        }
        c.marker(points, width, color, seed: seed, passes: 1, wobble: 0.5)
    }

    static func crown(_ c: GraphicsContext, _ o: CGPoint, _ w: CGFloat, _ width: CGFloat, _ color: Color, seed: Int, turn: CGFloat = 0) {
        var layer = c
        layer.translateBy(x: o.x, y: o.y)
        layer.rotate(by: .degrees(turn))
        let h = w * 0.62
        layer.marker([
            CGPoint(x: -w / 2, y: h * 0.45), CGPoint(x: -w * 0.56, y: -h * 0.36), CGPoint(x: -w * 0.27, y: h * 0.05), CGPoint(x: -w * 0.02, y: -h * 0.62),
            CGPoint(x: w * 0.24, y: h * 0.05), CGPoint(x: w * 0.56, y: -h * 0.40), CGPoint(x: w / 2, y: h * 0.45), CGPoint(x: -w / 2, y: h * 0.47), CGPoint(x: w * 0.47, y: h * 0.52)
        ], width, color, seed: seed, wobble: w * 0.018, sharp: true)
        for p in [CGPoint(x: -w * 0.56, y: -h * 0.50), CGPoint(x: -w * 0.02, y: -h * 0.78), CGPoint(x: w * 0.56, y: -h * 0.54)] { layer.fill(SkinPath.circle(p, width * 0.9), color) }
    }

    static func bolt(_ c: GraphicsContext, _ o: CGPoint, _ r: CGFloat, _ color: Color, seed: Int) {
        c.marker([CGPoint(x: o.x + r * 0.3, y: o.y - r), CGPoint(x: o.x - r * 0.4, y: o.y + r * 0.1), CGPoint(x: o.x + r * 0.25, y: o.y), CGPoint(x: o.x - r * 0.3, y: o.y + r)], 4.5, color, seed: seed, wobble: 1, sharp: true)
    }

    static func arrow(_ c: GraphicsContext, _ points: [CGPoint], _ width: CGFloat, _ color: Color, head: CGFloat = 16, seed: Int) {
        guard points.count > 1 else { return }
        let a = points[points.count - 2], b = points[points.count - 1], t = atan2(b.y - a.y, b.x - a.x)
        c.marker(points, width, color, seed: seed, wobble: 1.2)
        c.marker([
            CGPoint(x: b.x - cos(t - 0.6) * head, y: b.y - sin(t - 0.6) * head), b, CGPoint(x: b.x - cos(t + 0.6) * head, y: b.y - sin(t + 0.6) * head)
        ], width, color, seed: seed + 1, wobble: 1, sharp: true)
    }

    /// A bomb with a bad mood. `open` leaves the face away so a number fits on it.
    static func bomb(_ c: GraphicsContext, _ o: CGPoint, _ r: CGFloat, face: Bool = true) {
        c.worn(.marker, in: CGRect(center: o, radius: r * 1.5)) { b in
            var cap = b
            cap.translateBy(x: o.x + r * 0.70, y: o.y - r * 0.72)
            cap.rotate(by: .degrees(43))
            cap.fill(Path(CGRect(x: -r * 0.20, y: -r * 0.20, width: r * 0.40, height: r * 0.42)), ink)
            b.fill(SkinPath.circle(o, r), ink)
            var glint = Path()
            glint.addArc(center: o, radius: r * 0.78, startAngle: .degrees(-154), endAngle: .degrees(-110), clockwise: false)
            b.stroke(glint, white, r * 0.09, cap: .round)
            guard face else { return }
            var lines = Path()
            for x in [-0.33, 0.31] {
                lines.addPath(SkinPath.line(CGPoint(x: o.x + r * (x - 0.13), y: o.y - r * 0.22), CGPoint(x: o.x + r * (x + 0.13), y: o.y + r * 0.04)))
                lines.addPath(SkinPath.line(CGPoint(x: o.x + r * (x + 0.13), y: o.y - r * 0.22), CGPoint(x: o.x + r * (x - 0.13), y: o.y + r * 0.04)))
            }
            lines.addPath(SkinPath.polyline((0...6).map { CGPoint(x: o.x - r * 0.5 + CGFloat($0) * r * 0.17, y: o.y + r * ($0 % 2 == 0 ? 0.34 : 0.54)) }))
            b.stroke(lines, white, r * 0.09, cap: .round, join: .round)
        }
    }

    static func spark(_ c: GraphicsContext, _ o: CGPoint, _ r: CGFloat, seed: Int = 0) {
        for i in 0..<12 {
            let a = CGFloat(i) * 30 + CGFloat(seed) * 15
            c.stroke(SkinPath.line(.dial(o, r * 0.35, a), .dial(o, r * (i % 2 == 0 ? 0.72 : 1), a)), i % 2 == 0 ? yellow : pink, max(1.6, r * 0.12), cap: .round)
        }
    }

    /// A rocket with teeth, pointing right.
    static func rocket(_ c: GraphicsContext, _ o: CGPoint, _ k: CGFloat, turn: CGFloat) {
        var g = c
        g.translateBy(x: o.x, y: o.y)
        g.rotate(by: .degrees(turn))
        g.scaleBy(x: k, y: k)
        func poly(_ p: [(CGFloat, CGFloat)], _ fill: Color) {
            let path = SkinPath.polyline(p.map { CGPoint(x: $0.0, y: $0.1) }, closed: true)
            g.fill(path, fill)
            g.stroke(path, ink, 4, cap: .round, join: .round)
        }
        poly([(-62, -16), (-92, -38), (-84, 0), (-92, 38), (-62, 16)], cyan)
        var body = Path()
        body.move(to: CGPoint(x: -66, y: -20))
        body.addLine(to: CGPoint(x: 34, y: -20))
        body.addCurve(to: CGPoint(x: 98, y: 0), control1: CGPoint(x: 66, y: -20), control2: CGPoint(x: 88, y: -10))
        body.addCurve(to: CGPoint(x: 34, y: 20), control1: CGPoint(x: 88, y: 10), control2: CGPoint(x: 66, y: 20))
        body.addLine(to: CGPoint(x: -66, y: 20))
        body.closeSubpath()
        g.fill(body, pink)
        g.stroke(body, ink, 4, join: .round)
        let teeth = SkinPath.polyline([(40, 2), (50, 12), (58, 2), (67, 11), (75, 1), (84, 8), (96, 0)].map { CGPoint(x: CGFloat($0.0), y: CGFloat($0.1)) })
        g.fill(teeth, white)
        g.stroke(teeth, ink, 4, join: .round)
        g.fill(SkinPath.circle(CGPoint(x: 50, y: -8), 5), white)
        g.stroke(SkinPath.circle(CGPoint(x: 50, y: -8), 5), ink, 3)
        for x in [-40.0, -10.0] { g.stroke(SkinPath.line(CGPoint(x: x, y: -20), CGPoint(x: x, y: 20)), ink, 4) }
        poly([(-30, -20), (-44, -40), (-6, -20)], cyan)
        poly([(-30, 20), (-44, 40), (-6, 20)], cyan)
    }
}
