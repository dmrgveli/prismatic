import SwiftUI

/// A camp on the bridge of the Howling Abyss. Everything is made of the bridge's own planks: snow lies on the upper edge,
/// ice hangs from the lower one, and what matters is painted red.
struct FreljordCraft: SkinCraft {
    static let char = Color(hex: 0x160E0A)
    static let cream = Color(hex: 0xFFF3DC)
    static let red = Color(hex: 0xB5301F)
    static let ember = Color(hex: 0xFF9A3C)
    static let ice = Color(hex: 0xA9D8F5)
    static let snow = Color(hex: 0xEEF5FF)
    static let night = Color(hex: 0x0A1226)

    func scheme(_ s: PlateSpec, current: ColorScheme) -> ColorScheme { .dark }
    func bleed(_ s: PlateSpec) -> CGFloat { s.onGround ? 30 : 6 }
    func clipInset(_ s: PlateSpec) -> CGFloat { s.kind == .panel ? 1.5 : 0.5 }
    private func isLarge(_ r: CGRect) -> Bool { r.width > 190 && r.height > 74 }

    // MARK: Timber, snow and ice

    /// Boards from the walls of the lane, laid one above the other, each taken from another part of the beam.
    static func planks(_ c: GraphicsContext, _ path: Path, _ r: CGRect, board: CGFloat = 62, texture: String = "plank", seed: Int, calm: Double = 0.30) {
        var layer = c
        layer.clip(to: path)
        let rows = max(1, Int((r.height / board).rounded())), h = r.height / CGFloat(rows), image = RealmAssets.image("freljord/\(texture).jpg"), wide = h * 1024 / 134
        var random = SkinRandom(seed)
        for row in 0..<rows {
            let y = r.minY + CGFloat(row) * h
            var x = r.minX - random.unit() * wide
            while x < r.maxX { layer.draw(image, in: CGRect(x: x, y: y - 0.5, width: wide + 0.5, height: h + 1)); x += wide }
            if row > 0 {
                layer.stroke(SkinPath.line(CGPoint(x: r.minX, y: y), CGPoint(x: r.maxX, y: y)), .black.opacity(0.62), 2)
                layer.stroke(SkinPath.line(CGPoint(x: r.minX, y: y + 1.6), CGPoint(x: r.maxX, y: y + 1.6)), Color(hex: 0xE8C79A, alpha: 0.13), 1)
            }
        }
        // Quieter in the middle, where something is written.
        if calm > 0 { layer.fill(path, Color(hex: 0x231710).opacity(calm)) }
    }

    /// Snow that has settled on an edge. It hangs over a little.
    static func snowCap(_ c: GraphicsContext, _ a: CGPoint, _ b: CGPoint, _ depth: CGFloat, seed: Int) {
        var random = SkinRandom(seed)
        let l = b.x - a.x, n = max(3, Int(l / (depth * 2.6)))
        func at(_ t: CGFloat) -> CGPoint { a + (b - a) * t }
        var top: [CGPoint] = [at(0) + CGPoint(x: -depth * 0.25, y: depth * 0.12)], low: [CGPoint] = []
        for i in 0...n { let t = CGFloat(i) / CGFloat(n); top.append(at(t) + CGPoint(x: 0, y: -depth * (i == 0 || i == n ? 0.35 : random.range(0.62, 1.0)))) }
        top.append(at(1) + CGPoint(x: depth * 0.25, y: depth * 0.12))
        for i in stride(from: n * 2, through: 0, by: -1) { low.append(at(CGFloat(i) / CGFloat(n * 2)) + CGPoint(x: random.range(-1, 1), y: i % 2 == 0 ? random.range(0.30, 0.62) * depth : random.range(0.02, 0.22) * depth)) }
        var path = SkinPath.smooth(top)
        path.addPath(SkinPath.smooth(low))
        let shape = SkinPath.smooth(top + low + [top[0]])
        c.shadow(shape, .black.opacity(0.35), blur: 2, y: 1.6)
        c.fill(shape, with: .linearGradient(Gradient(colors: [.white, Color(hex: 0xDCE9FB), Color(hex: 0x9DB9E2)]), startPoint: CGPoint(x: 0, y: min(a.y, b.y) - depth), endPoint: CGPoint(x: 0, y: max(a.y, b.y) + depth * 0.6)))
    }

    /// The ice of the bridge, hanging from a lower edge. `at` says where along it, from nought to one.
    static func icicles(_ c: GraphicsContext, _ r: CGRect, _ at: [CGFloat], size: CGFloat, seed: Int) {
        // How much of the picture is the sheet of ice above the points.
        let kinds: [(w: CGFloat, h: CGFloat, sheet: CGFloat)] = [(246, 210, 0.34), (102, 154, 0.33), (174, 230, 0.33)]
        for (i, t) in at.enumerated() {
            let n = (seed + i) % 3, kind = kinds[n], w = size * kind.w / kind.h * (n == 1 ? 1 : 0.9), x = r.minX + r.width * t - w / 2
            var layer = c
            layer.translateBy(x: x + w / 2, y: 0)
            if (seed + i) % 2 == 0 { layer.scaleBy(x: -1, y: 1) }
            layer.clip(to: Path(CGRect(x: -w / 2, y: r.maxY - size * 0.06, width: w, height: size)))
            layer.draw(RealmAssets.image("freljord/ice-\(n).heic"), in: CGRect(x: -w / 2, y: r.maxY - size * kind.sheet, width: w, height: size))
        }
    }

    /// The outline of a board on a signpost: `points` says to which side it shows, nought for a plain board.
    static func board(_ r: CGRect, points: CGFloat = 0, seed: Int) -> Path {
        var random = SkinRandom(seed)
        let tip = min(r.height * 0.52, r.width * 0.2), w: CGFloat = 1.6
        func p(_ x: CGFloat, _ y: CGFloat) -> CGPoint { CGPoint(x: x + random.range(-w, w), y: y + random.range(-w, w) * 0.6) }
        if points > 0 { return SkinPath.polyline([p(r.minX, r.minY), p(r.maxX - tip, r.minY), CGPoint(x: r.maxX, y: r.midY), p(r.maxX - tip, r.maxY), p(r.minX, r.maxY), p(r.minX + 2, r.midY)], closed: true) }
        if points < 0 { return SkinPath.polyline([p(r.minX + tip, r.minY), p(r.maxX, r.minY), p(r.maxX - 2, r.midY), p(r.maxX, r.maxY), p(r.minX + tip, r.maxY), CGPoint(x: r.minX, y: r.midY)], closed: true) }
        return SkinPath.polyline([p(r.minX, r.minY), p(r.midX, r.minY), p(r.maxX, r.minY), p(r.maxX - 1.4, r.midY), p(r.maxX, r.maxY), p(r.midX, r.maxY), p(r.minX, r.maxY), p(r.minX + 1.4, r.midY)], closed: true)
    }

    /// One painted or bare board, with its snow.
    static func sign(_ c: GraphicsContext, _ r: CGRect, points: CGFloat = 0, paint: Color? = nil, isLit: Bool = false, snow: CGFloat = 5, seed: Int) {
        let path = board(r, points: points, seed: seed)
        c.shadow(path, .black.opacity(0.55), blur: 4, y: 4)
        planks(c, path, r, board: 400, texture: "sign", seed: seed, calm: paint == nil ? 0.10 : 0)
        if let paint {
            var layer = c
            layer.blendMode = .multiply
            layer.fill(path, .white.opacity(0))
            c.fill(path, paint.opacity(0.80))
            c.texture(.wood, in: path, bounds: r, opacity: 0.18, seed: seed)
        }
        if isLit { c.fill(path, Color(hex: 0xFFC78A, alpha: 0.18)) }
        c.fill(path, with: .linearGradient(Gradient(colors: [.white.opacity(0.10), .clear, .black.opacity(0.28)]), startPoint: r.origin, endPoint: r.at(0, 1)))
        c.stroke(path, char, 1.4, join: .round)
        if snow > 0 {
            let tip = points == 0 ? 0 : min(r.height * 0.52, r.width * 0.2)
            snowCap(c, CGPoint(x: r.minX + (points < 0 ? tip : 1), y: r.minY + 1), CGPoint(x: r.maxX - (points > 0 ? tip : 1), y: r.minY + 1), snow, seed: seed + 3)
        }
    }

    static func nail(_ c: GraphicsContext, _ p: CGPoint, _ k: CGFloat) {
        c.fill(SkinPath.circle(p + CGPoint(x: 0.6, y: 1), k), .black.opacity(0.6))
        c.fill(SkinPath.circle(p, k), with: .linearGradient(Gradient(colors: [Color(hex: 0xA9B6C4), Color(hex: 0x3A4450)]), startPoint: p + CGPoint(x: -k, y: -k), endPoint: p + CGPoint(x: k, y: k)))
    }

    // MARK: Plates

    func plate(_ c: GraphicsContext, _ r: CGRect, _ s: PlateSpec) {
        let large = isLarge(r)
        switch s.kind {
        case .panel:
            let path = SkinPath.torn(r, seed: s.seed, rough: 0.8, step: 14)
            if s.onGround { c.shadow(path, .black.opacity(0.6), blur: 9, y: 7) }
            Self.planks(c, path, r, seed: s.seed, calm: 0.34)
            if let wash = s.wash { c.fill(path, wash) }
            c.rim(path, .black.opacity(0.55), width: large ? 16 : 8, blur: large ? 7 : 3)
            c.stroke(path, Self.char, 2)
            edge(c, path, r, s)
            guard s.onGround else { return }
            if large {
                Self.icicles(c, r, r.width > 420 ? [0.06, 0.62, 0.93] : [0.88], size: min(40, max(24, r.height * 0.12)), seed: s.seed)
                for x in [r.minX + 9, r.maxX - 9] { Self.nail(c, CGPoint(x: x, y: r.minY + 15), 2.4) }
            }
            Self.snowCap(c, CGPoint(x: r.minX - 2, y: r.minY + 1), CGPoint(x: r.maxX + 2, y: r.minY + 1), large ? 8 : 5, seed: s.seed)
        case .field:
            let path = SkinPath.cut(r, min(4, r.height * 0.12))
            if s.onGround {
                // Clear ice in front of the night.
                c.fill(path, Color(hex: 0x0B1530, alpha: 0.72))
                c.fill(path, with: .linearGradient(Gradient(colors: [Self.ice.opacity(0.16), .clear, Self.ice.opacity(0.05)]), startPoint: r.origin, endPoint: r.at(0.6, 1)))
                c.stroke(path, Self.ice.opacity(0.42), 1)
            } else {
                c.fill(path, .black.opacity(0.34))
                c.rim(path, .black.opacity(0.5), width: 5, blur: 2)
                c.stroke(SkinPath.line(r.at(0, 1), r.at(1, 1)), Color(hex: 0xE8C79A, alpha: 0.20), 1)
            }
            if let wash = s.wash { c.fill(path, wash) }
            edge(c, path, r, s)
        case .selected:
            let path = Self.board(r.insetBy(dx: 0.8, dy: 0.8), seed: s.seed)
            Self.planks(c, path, r, board: 400, texture: "sign", seed: s.seed, calm: 0)
            c.fill(path, AppTheme.accentFill.opacity(0.78))
            c.stroke(path, Self.char, 1.3, join: .round)
            if r.height > 16 { Self.snowCap(c, CGPoint(x: r.minX + 2, y: r.minY + 1.5), CGPoint(x: r.maxX - 2, y: r.minY + 1.5), 3, seed: s.seed) }
        case .well:
            let path = SkinPath.cut(r, min(4, r.height * 0.12))
            c.fill(path, Color(hex: 0x120B07, alpha: s.onGround ? 0.84 : 0.55))
            c.rim(path, .black.opacity(0.8), width: 9, blur: 3.5)
            c.stroke(path, Color(hex: 0xE8C79A, alpha: 0.16), 1)
            edge(c, path, r, s)
        }
    }

    private func edge(_ c: GraphicsContext, _ path: Path, _ r: CGRect, _ s: PlateSpec) {
        guard let color = s.edge else { return }
        let tint = s.isLit ? AppTheme.accent : AppTheme.fill(color), w: CGFloat = isLarge(r) ? 3 : 2
        if s.isLit { c.drawLayer { layer in layer.addFilter(.blur(radius: 5)); layer.stroke(path, tint.opacity(0.8), w * 1.6) } }
        c.stroke(path, tint, w)
    }

    var ruleThickness: (thin: CGFloat, strong: CGFloat) { (1.6, 4) }

    func rule(_ c: GraphicsContext, _ r: CGRect, isStrong: Bool, isVertical: Bool, color: Color?, seed: Int) {
        let a = isVertical ? r.at(0.5, 0) : r.at(0, 0.5), b = isVertical ? r.at(0.5, 1) : r.at(1, 0.5), over = isVertical ? CGPoint(x: 1.1, y: 0) : CGPoint(x: 0, y: 1.1)
        // A saw cut: dark, with light on its lower edge.
        guard isStrong else {
            c.stroke(SkinPath.line(a, b), color ?? .black.opacity(0.42), 1.1)
            if color == nil { c.stroke(SkinPath.line(a + over, b + over), Color(hex: 0xE8C79A, alpha: 0.18), 0.9) }
            return
        }
        c.stroke(SkinPath.freehand(a, b, seed: seed, wobble: 0.8), color ?? Self.red, 3.4, cap: .round)
        c.stroke(SkinPath.freehand(a, b, seed: seed, wobble: 0.8), .white.opacity(0.14), 1, cap: .round)
    }

    func meter(_ c: GraphicsContext, _ r: CGRect, _ parts: [MeterPart], segments: Int, centerTick: Bool, seed: Int) {
        // A groove in the wood, filled with ice of that colour.
        let groove = Path(roundedRect: r, cornerRadius: r.height * 0.28)
        c.fill(groove, Color(hex: 0x120B07, alpha: 0.85))
        var layer = c
        layer.clip(to: Path(roundedRect: r.insetBy(dx: 1.2, dy: 1.2), cornerRadius: r.height * 0.22))
        var x = r.minX
        for part in parts where part.share > 0 {
            let w = r.width * min(1, part.share), box = CGRect(x: x, y: r.minY, width: w, height: r.height), fill = AppTheme.fill(part.color)
            layer.fill(Path(box), fill)
            // Cracks and light in the ice.
            var random = SkinRandom(seed + Int(x))
            var cx = box.minX + random.range(5, 18)
            while cx < box.maxX { layer.stroke(SkinPath.line(CGPoint(x: cx, y: box.minY), CGPoint(x: cx + random.range(-7, 7), y: box.maxY)), .white.opacity(0.28), 0.8); cx += random.range(13, 30) }
            layer.fill(Path(CGRect(x: box.minX, y: box.minY, width: box.width, height: box.height * 0.42)), .white.opacity(0.30))
            x += w
            if x < r.maxX - 1 { layer.fill(Path(CGRect(x: x - 1.2, y: r.minY, width: 1.6, height: r.height)), .white.opacity(0.65)) }
        }
        c.stroke(groove, Self.char, 1.2)
        if centerTick { c.stroke(SkinPath.line(r.at(0.5, -0.35), r.at(0.5, 1.35)), AppTheme.inkPrimary, 2) }
    }

    func buttonScheme(_ s: ButtonSpec, current: ColorScheme) -> ColorScheme { .dark }
    func buttonInk(_ s: ButtonSpec) -> Color { s.color.map { AppTheme.ink(on: $0) } ?? Self.cream }

    func button(_ c: GraphicsContext, _ r: CGRect, _ s: ButtonSpec) {
        let box = r.offsetBy(dx: 0, dy: s.isPressed ? 1.5 : 0)
        Self.sign(c, box, paint: s.isPrimary ? (s.color ?? AppTheme.accentFill) : nil, isLit: s.isHovered, snow: s.isPrimary ? 4.5 : 3, seed: s.seed)
        if !s.isPrimary { c.fill(Self.board(box, seed: s.seed), Color(hex: 0x1A100A).opacity(s.isHovered ? 0.05 : 0.32)) }
    }

    func toggle(_ c: GraphicsContext, _ r: CGRect, _ on: CGFloat, seed: Int) {
        // A coal in a groove. It glows when it lies on the right.
        let track = Capsule().path(in: r.insetBy(dx: 0, dy: r.height * 0.14))
        c.fill(track, Color(hex: 0x120B07, alpha: 0.9))
        c.drawLayer { layer in layer.opacity = on; layer.fill(track, with: .linearGradient(Gradient(colors: [Color(hex: 0x7A2410), Color(hex: 0xE8722A)]), startPoint: r.at(0, 0.5), endPoint: r.at(1, 0.5))) }
        c.stroke(track, Color(hex: 0xC9A77C, alpha: 0.65), 1.2)
        let k = r.height * 0.46, p = CGPoint(x: r.minX + k + (r.width - k * 2) * on, y: r.midY), ball = SkinPath.ragged(p, k, seed: 7, rough: k * 0.06, points: 18)
        if on > 0.05 { c.fill(SkinPath.circle(p, k * 2), with: .radialGradient(Gradient(colors: [Self.ember.opacity(0.75 * on), Self.ember.opacity(0)]), center: p, startRadius: k * 0.6, endRadius: k * 2)) }
        c.fill(ball, with: .radialGradient(Gradient(colors: [Color(hex: 0xDCE9FB), Color(hex: 0x7F9CC8)]), center: p + CGPoint(x: -k * 0.3, y: -k * 0.35), startRadius: 0, endRadius: k * 1.5))
        c.drawLayer { layer in layer.opacity = on; layer.fill(ball, with: .radialGradient(Gradient(colors: [Color(hex: 0xFFF0B8), Color(hex: 0xFF9A3C), Color(hex: 0xC8401A)]), center: p, startRadius: 0, endRadius: k * 1.1)) }
        c.stroke(ball, Self.char, 1.2)
    }

    func tagScheme(filled: Bool, current: ColorScheme) -> ColorScheme { .dark }

    func tag(_ c: GraphicsContext, _ r: CGRect, _ color: Color, filled: Bool, seed: Int) {
        let path = Self.board(r, seed: seed), fill = AppTheme.fill(color)
        c.fill(path, filled ? fill : .black.opacity(0.36))
        if filled { c.fill(path, with: .linearGradient(Gradient(colors: [.white.opacity(0.22), .clear, .black.opacity(0.16)]), startPoint: r.origin, endPoint: r.at(0, 1))) }
        c.stroke(path, filled ? Self.char : fill, filled ? 1 : 1.2, join: .round)
    }

    func pictureShape(_ r: CGRect) -> Path { Path(roundedRect: r, cornerRadius: min(3, r.height * 0.05)) }

    func pictureFrame(_ c: GraphicsContext, _ r: CGRect, _ edge: Color?, isLit: Bool, seed: Int) {
        let w: CGFloat = min(r.width, r.height) > 90 ? 5 : 2.4, tint = isLit ? AppTheme.accent : edge.map { AppTheme.fill($0) }, path = Path(roundedRect: r.insetBy(dx: w / 2, dy: w / 2), cornerRadius: min(3, r.height * 0.05))
        c.stroke(path, Color(hex: 0x4A3322), w)
        c.stroke(path, Self.char, 1)
        if let tint { c.stroke(Path(roundedRect: r.insetBy(dx: w, dy: w), cornerRadius: 2), tint, max(1.6, w * 0.5)) }
        if r.height > 90 { Self.snowCap(c, CGPoint(x: r.minX, y: r.minY + 1), CGPoint(x: r.maxX, y: r.minY + 1), 5, seed: seed) }
    }

    // MARK: Ground

    /// Only for the moment before the picture of the bridge is there.
    func ground(_ c: GraphicsContext, _ size: CGSize, _ mode: AppGameMode) {
        let r = CGRect(origin: .zero, size: size)
        c.fill(Path(r), with: .linearGradient(Gradient(colors: [AppTheme.canvas, Color(hex: 0x101F40)]), startPoint: r.origin, endPoint: r.at(0, 1)))
    }

    func emblem(_ c: GraphicsContext, _ r: CGRect, _ mode: AppGameMode) {
        // One poro waits in the snow.
        let side = min(r.width, r.height) * 1.12, foot = r.at(0.5, 0.94)
        c.fill(Path(ellipseIn: CGRect(x: foot.x - side * 0.52, y: foot.y - side * 0.13, width: side * 1.04, height: side * 0.24)), with: .radialGradient(Gradient(colors: [Self.snow.opacity(0.9), Self.snow.opacity(0.25), .clear]), center: foot, startRadius: 0, endRadius: side * 0.55))
        if let poro = RealmAssets.frame("freljord/poro-\(["sit", "wave", "pant"][mode.index]).heic", 0, of: 4) {
            c.draw(Image(decorative: poro, scale: 2), in: CGRect(x: foot.x - side / 2, y: foot.y - side * 0.72, width: side, height: side))
        }
    }
}
