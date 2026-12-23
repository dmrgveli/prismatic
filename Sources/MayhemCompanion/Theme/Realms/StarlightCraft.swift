import SwiftUI

/// A diary that belongs to a Star Guardian: dotted white pages, pastel notes held by patterned tape, stickers with a white border
/// and a pink marker for what is important.
struct StarlightCraft: SkinCraft {
    static let ink = Color(hex: 0x2F2A63)
    static let pink = Color(hex: 0xF47BAA)
    static let orange = Color(hex: 0xF6A04E)
    static let star = Color(hex: 0xF9CF45)
    static let mint = Color(hex: 0x74D8BD)
    static let cyan = Color(hex: 0x7FC4F4)
    static let violet = Color(hex: 0xA594EC)
    static let lilac = Color(hex: 0xD9D1F1)
    static let pearl = Color(hex: 0xFFFFFF)
    static let night = ink
    static let sweets: [Color] = [pink, star, mint, violet, orange, cyan]

    func scheme(_ s: PlateSpec, current: ColorScheme) -> ColorScheme { .light }
    func bleed(_ s: PlateSpec) -> CGFloat { s.onGround ? 18 : 4 }
    func clipInset(_ s: PlateSpec) -> CGFloat { s.kind == .panel ? 0.5 : 0.5 }
    private func isLarge(_ r: CGRect) -> Bool { r.width > 200 && r.height > 84 }

    /// The shimmer of a foil sticker.
    static func holo(_ r: CGRect) -> GraphicsContext.Shading {
        .linearGradient(Gradient(colors: [Color(hex: 0xFF9ECF), Color(hex: 0xFFE08A), Color(hex: 0x9FF0D0), Color(hex: 0x9FC8FF), Color(hex: 0xC9A6FF), Color(hex: 0xFF9ECF)]), startPoint: r.at(0, 0), endPoint: r.at(1, 1))
    }

    /// Patterned paper tape, torn off at both ends.
    static func washi(_ c: GraphicsContext, _ r: CGRect, seed: Int, degrees: Double = 0) {
        var c = c
        c.rotateAround(r.center, degrees)
        let path = SkinPath.tape(r, seed: seed), color = sweets[seed % sweets.count]
        c.fill(path.offsetBy(dx: 0.6, dy: 1.4), .black.opacity(0.12))
        c.fill(path, color.opacity(0.72))
        var layer = c
        layer.clip(to: path)
        switch seed % 4 {
        case 0: var x = r.minX - r.height; while x < r.maxX { layer.stroke(SkinPath.line(CGPoint(x: x, y: r.maxY), CGPoint(x: x + r.height, y: r.minY)), .white.opacity(0.62), r.height * 0.18); x += r.height * 0.55 }
        case 1: var x = r.minX + 7; while x < r.maxX { layer.fill(SkinPath.star(CGPoint(x: x, y: r.midY), r.height * 0.28, points: 5, waist: 0.46), .white.opacity(0.85)); x += r.height * 0.95 }
        case 2: var x = r.minX + 4, i = 0; while x < r.maxX { layer.fill(SkinPath.circle(CGPoint(x: x, y: r.minY + r.height * (i % 2 == 0 ? 0.30 : 0.70)), r.height * 0.13), .white.opacity(0.85)); x += r.height * 0.42; i += 1 }
        default: for y in [CGFloat(0.28), 0.72] { layer.stroke(SkinPath.line(r.at(0, y), r.at(1, y)), .white.opacity(0.75), r.height * 0.13) }
        }
        layer.fill(path, with: .linearGradient(Gradient(colors: [.white.opacity(0.24), .clear]), startPoint: r.origin, endPoint: r.at(0, 1)))
    }

    /// Paper to wrap something in, behind a champion.
    static func wrapping(_ c: GraphicsContext, _ r: CGRect, seed: Int, isPale: Bool = false) {
        let color = sweets[seed % sweets.count]
        c.fill(Path(r), .white)
        c.fill(Path(r), color.opacity(isPale ? 0.18 : 0.46))
        let step = max(12, min(r.width, r.height) * 0.15)
        var y = r.minY + step * 0.4, row = 0
        while y < r.maxY + step {
            var x = r.minX + (row % 2 == 0 ? step * 0.4 : step * 0.9)
            while x < r.maxX + step { (seed + row) % 3 == 0 ? c.fill(SkinPath.star(CGPoint(x: x, y: y), step * 0.24, points: 5, waist: 0.48), .white.opacity(0.8)) : c.fill(SkinPath.circle(CGPoint(x: x, y: y), step * 0.12), .white.opacity(0.75)); x += step }
            y += step * 0.75
            row += 1
        }
        c.fill(Path(r), with: .radialGradient(Gradient(colors: [.white.opacity(0.55), .clear]), center: r.at(0.5, 0.35), startRadius: 0, endRadius: max(r.width, r.height) * 0.6))
    }

    /// A round star, as it is drawn by somebody with a gel pen.
    static func plump(_ c: GraphicsContext, _ p: CGPoint, _ k: CGFloat, color: Color = star, turn: CGFloat = 0, line: CGFloat = 1.2) {
        guard k > 0.5 else { return }
        let path = SkinPath.star(p, k, points: 5, waist: 0.56, turn: turn)
        c.stroke(path, .white, line * 3.4 + k * 0.12, join: .round)
        c.stroke(path, ink, line * 1.5, join: .round)
        c.fill(path, color)
        c.stroke(path, color, k * 0.14, join: .round)
        c.stroke(path, ink, line * 0.8, join: .round)
        c.fill(SkinPath.circle(p + CGPoint(x: -k * 0.24, y: -k * 0.26), k * 0.13), .white.opacity(0.9))
    }

    static func glint(_ c: GraphicsContext, _ p: CGPoint, _ k: CGFloat, color: Color) { c.fill(SkinPath.star(p, k, points: 4, waist: 0.22), color) }

    static func heart(_ c: GraphicsContext, _ p: CGPoint, _ k: CGFloat, color: Color, width: CGFloat = 1.8, isFilled: Bool = true) {
        var path = Path()
        path.move(to: p + CGPoint(x: 0, y: k * 0.9))
        path.addCurve(to: p + CGPoint(x: 0, y: -k * 0.42), control1: p + CGPoint(x: -k * 1.5, y: 0), control2: p + CGPoint(x: -k * 0.8, y: -k * 1.25))
        path.addCurve(to: p + CGPoint(x: 0, y: k * 0.9), control1: p + CGPoint(x: k * 0.8, y: -k * 1.25), control2: p + CGPoint(x: k * 1.5, y: 0))
        if isFilled { c.fill(path, color.opacity(0.35)) }
        c.stroke(path, color, width, join: .round)
    }

    /// A felt marker over the words.
    static func highlight(_ c: GraphicsContext, _ r: CGRect, _ color: Color, seed: Int) {
        var random = SkinRandom(seed)
        let path = SkinPath.polyline([r.at(0.005, 0.18 + random.range(-0.05, 0.05)), r.at(0.5, 0.06), r.at(0.99, 0.12 + random.range(-0.06, 0.06)), r.at(1.0, 0.86), r.at(0.5, 0.97), r.at(0.0, 0.92 + random.range(-0.05, 0.04))], closed: true)
        c.fill(path, color)
        c.stroke(path, color, 2.4, join: .round)
    }

    func plate(_ c: GraphicsContext, _ r: CGRect, _ s: PlateSpec) {
        let large = isLarge(r), corner: CGFloat = large ? 9 : 7
        switch s.kind {
        case .panel:
            let isNote = r.width < 330 && r.height < 330, path = isNote ? SkinPath.torn(r, seed: s.seed, rough: 0.3, step: 16) : Path(roundedRect: r, cornerRadius: corner, style: .continuous)
            if s.onGround { c.shadow(path, Color(hex: 0x3A2F6E, alpha: 0.30), blur: 5, x: 1, y: 4) }
            c.fill(path, .white)
            let papers: [UInt32] = [0xFFF6D2, 0xFFE8F1, 0xE3F8F0, 0xEAE6FD, 0xE4F2FE]
            if isNote { c.fill(path, Color(hex: papers[s.seed % papers.count])) } else {
                // Squared paper.
                var lines = Path(), layer = c
                layer.clip(to: path)
                if r.width * r.height < 1_600_000 {
                    var x = r.minX + 18; while x < r.maxX { lines.addPath(SkinPath.line(CGPoint(x: x, y: r.minY), CGPoint(x: x, y: r.maxY))); x += 18 }
                    var y = r.minY + 18; while y < r.maxY { lines.addPath(SkinPath.line(CGPoint(x: r.minX, y: y), CGPoint(x: r.maxX, y: y))); y += 18 }
                    layer.stroke(lines, Color(hex: 0x8E9BE0, alpha: 0.13), 0.7)
                }
                c.stroke(path, Color(hex: 0xB9AEE2, alpha: 0.75), 1)
            }
            if let wash = s.wash { c.fill(path, wash) }
            edge(c, path, r, s)
            guard s.onGround, r.height > 40, r.width > 90 else { return }
            if isNote { Self.washi(c, CGRect(x: r.midX - 30, y: r.minY - 8, width: 60, height: 16), seed: s.seed, degrees: Double(s.seed % 7) - 3) } else {
                Self.washi(c, CGRect(x: r.minX - 13, y: r.minY - 3, width: 62, height: 17), seed: s.seed, degrees: -34)
                if r.width > 420 { Self.washi(c, CGRect(x: r.maxX - 49, y: r.minY - 3, width: 62, height: 17), seed: s.seed + 2, degrees: 34) }
            }
        case .field:
            let path = Path(roundedRect: r.insetBy(dx: 0.6, dy: 0.6), cornerRadius: corner, style: .continuous)
            c.fill(path, s.onGround ? Color(hex: 0xF4F0FD) : Color(hex: 0x8E7FE0, alpha: 0.10))
            if let wash = s.wash { c.fill(path, wash) }
            if s.onGround { c.stroke(path, Self.violet.opacity(0.75), 1.3, dash: [5, 4], cap: .round) }
            edge(c, path, r, s)
        case .selected:
            if r.height < 46 { Self.highlight(c, r.insetBy(dx: 1.5, dy: 2), AppTheme.accentFill.opacity(0.78), seed: s.seed) } else { c.fill(Path(roundedRect: r, cornerRadius: corner, style: .continuous), AppTheme.accentFill.opacity(0.42)) }
        case .well:
            let path = Path(roundedRect: r, cornerRadius: corner, style: .continuous)
            c.fill(path, Color(hex: 0xECE5FA))
            c.rim(path, Color(hex: 0x6A55B8, alpha: 0.26), width: 6, blur: 3)
            edge(c, path, r, s)
        }
    }

    private func edge(_ c: GraphicsContext, _ path: Path, _ r: CGRect, _ s: PlateSpec) {
        guard let color = s.edge else { return }
        let w: CGFloat = isLarge(r) ? 3.4 : 2.4
        s.isLit ? c.stroke(path, with: Self.holo(r), lineWidth: w + 1) : c.stroke(path, AppTheme.fill(color), w)
    }

    var ruleThickness: (thin: CGFloat, strong: CGFloat) { (2, 6) }

    func rule(_ c: GraphicsContext, _ r: CGRect, isStrong: Bool, isVertical: Bool, color: Color?, seed: Int) {
        let a = isVertical ? r.at(0.5, 0) : r.at(0, 0.5), b = isVertical ? r.at(0.5, 1) : r.at(1, 0.5)
        guard isStrong else { c.stroke(SkinPath.line(a, b), color ?? Color(hex: 0x8E7FD0, alpha: 0.55), 1.5, dash: [0.1, 5.5], cap: .round); return }
        c.stroke(SkinPath.freehand(a, b, seed: seed, wobble: 0.6), (color ?? Self.pink).opacity(0.62), 5.4, cap: .round)
    }

    func meter(_ c: GraphicsContext, _ r: CGRect, _ parts: [MeterPart], segments: Int, centerTick: Bool, seed: Int) {
        // Coloured in by hand between two lines.
        let track = Path(roundedRect: r, cornerRadius: r.height / 2)
        c.fill(track, .white)
        var layer = c, x = r.minX
        layer.clip(to: track)
        for part in parts where part.share > 0 {
            let w = r.width * min(1, part.share), box = CGRect(x: x, y: r.minY, width: w, height: r.height), fill = AppTheme.fill(part.color)
            layer.fill(Path(box), fill.opacity(0.55))
            var hatch = layer, lines = Path(), lx = box.minX - r.height
            hatch.clip(to: Path(box))
            while lx < box.maxX { lines.addPath(SkinPath.line(CGPoint(x: lx, y: box.maxY), CGPoint(x: lx + r.height * 0.8, y: box.minY))); lx += max(3.6, r.height * 0.42) }
            hatch.stroke(lines, fill, max(1.5, r.height * 0.18), cap: .round)
            x += w
        }
        layer.fill(Path(CGRect(x: r.minX, y: r.minY, width: r.width, height: r.height * 0.36)), .white.opacity(0.34))
        c.stroke(track, Self.ink, 1.4)
        if centerTick { c.stroke(SkinPath.line(r.at(0.5, -0.35), r.at(0.5, 1.35)), Self.ink, 2, cap: .round) }
    }

    func buttonScheme(_ s: ButtonSpec, current: ColorScheme) -> ColorScheme { .light }
    func buttonInk(_ s: ButtonSpec) -> Color { s.color.map { AppTheme.ink(on: $0) } ?? Self.ink }

    func button(_ c: GraphicsContext, _ r: CGRect, _ s: ButtonSpec) {
        let k = min(12, r.height * 0.42), path = Path(roundedRect: r, cornerRadius: k, style: .continuous)
        if s.isPrimary {
            // A sticker with a white border.
            let border = Path(roundedRect: r.insetBy(dx: -2.6, dy: -2.6), cornerRadius: k + 2.6, style: .continuous)
            c.shadow(border, Color(hex: 0x3A2F6E, alpha: 0.38), blur: 2.5, y: s.isPressed ? 1 : 2.4)
            c.fill(border, .white)
            c.fill(path, s.color ?? AppTheme.accentFill)
            c.fill(Path(roundedRect: CGRect(x: r.minX + 4, y: r.minY + 2.4, width: r.width - 8, height: r.height * 0.32), cornerRadius: r.height * 0.16, style: .continuous), .white.opacity(s.isHovered ? 0.62 : 0.42))
        } else {
            c.fill(path, .white.opacity(s.isHovered ? 1 : 0.82))
            if s.isHovered { c.fill(path, Self.star.opacity(0.30)) }
            if s.isPressed { c.fill(path, Self.pink.opacity(0.28)) }
            c.stroke(path, Self.ink.opacity(0.82), 1.4)
        }
    }

    func toggle(_ c: GraphicsContext, _ r: CGRect, _ on: CGFloat, seed: Int) {
        let box = r.insetBy(dx: 0, dy: r.height * 0.12), track = Capsule().path(in: box)
        c.fill(track, Color(hex: 0xE3DCF4))
        c.drawLayer { layer in layer.opacity = on; layer.fill(track, AppTheme.accentFill) }
        c.stroke(track, Self.ink, 1.4)
        let k = r.height * 0.52, p = CGPoint(x: r.minX + k + (r.width - k * 2) * on, y: r.midY)
        var turned = c
        turned.rotateAround(p, Double(on) * 144)
        Self.plump(turned, p, k * 0.92, color: on > 0.5 ? Self.star : .white, line: 1)
    }

    func tagScheme(filled: Bool, current: ColorScheme) -> ColorScheme { .light }

    func tag(_ c: GraphicsContext, _ r: CGRect, _ color: Color, filled: Bool, seed: Int) {
        let k = r.height * 0.42, fill = AppTheme.fill(color)
        if filled {
            c.fill(Path(roundedRect: r.insetBy(dx: -0.6, dy: -0.6).offsetBy(dx: 0, dy: 0.9), cornerRadius: k, style: .continuous), Color(hex: 0x3A2F6E, alpha: 0.28))
            c.fill(Path(roundedRect: r, cornerRadius: k, style: .continuous), .white)
            c.fill(Path(roundedRect: r.insetBy(dx: 1.5, dy: 1.5), cornerRadius: k * 0.85, style: .continuous), fill)
        } else {
            let path = Path(roundedRect: r.insetBy(dx: 0.7, dy: 0.7), cornerRadius: k, style: .continuous)
            c.fill(path, fill.opacity(0.18)); c.stroke(path, fill, 1.3)
        }
    }

    func pictureShape(_ r: CGRect) -> Path { Path(roundedRect: r, cornerRadius: min(11, min(r.width, r.height) * 0.14), style: .continuous) }

    func pictureFrame(_ c: GraphicsContext, _ r: CGRect, _ edge: Color?, isLit: Bool, seed: Int) {
        let w: CGFloat = min(r.width, r.height) > 90 ? 5 : 2.6, k = min(11, min(r.width, r.height) * 0.14), path = Path(roundedRect: r.insetBy(dx: w / 2, dy: w / 2), cornerRadius: k * 0.9, style: .continuous)
        c.stroke(path, .white, w)
        if isLit { c.stroke(Path(roundedRect: r, cornerRadius: k, style: .continuous), with: Self.holo(r), lineWidth: 3) } else if let edge { c.stroke(Path(roundedRect: r, cornerRadius: k, style: .continuous), AppTheme.fill(edge), 2.4) }
        else { c.stroke(Path(roundedRect: r.insetBy(dx: -0.4, dy: -0.4), cornerRadius: k, style: .continuous), Color(hex: 0x6A5CA8, alpha: 0.35), 0.8) }
    }

    // MARK: Ground

    func ground(_ c: GraphicsContext, _ size: CGSize, _ mode: AppGameMode) {
        let r = CGRect(origin: .zero, size: size)
        c.fill(Path(r), AppTheme.canvas)
        var marks = Path()
        let step: CGFloat = 21
        switch mode {
        case .aram:
            var y: CGFloat = 12
            while y < size.height { var x: CGFloat = 12; while x < size.width { marks.addEllipse(in: CGRect(x: x - 0.8, y: y - 0.8, width: 1.6, height: 1.6)); x += step }; y += step }
            c.fill(marks, Color(hex: 0x8C84B8, alpha: 0.50))
        case .summonersRift:
            var x: CGFloat = 12; while x < size.width { marks.addPath(SkinPath.line(CGPoint(x: x, y: 0), CGPoint(x: x, y: size.height))); x += step }
            var y: CGFloat = 12; while y < size.height { marks.addPath(SkinPath.line(CGPoint(x: 0, y: y), CGPoint(x: size.width, y: y))); y += step }
            c.stroke(marks, Color(hex: 0x74B8A4, alpha: 0.24), 0.8)
        case .arena:
            var y: CGFloat = 54; while y < size.height { marks.addPath(SkinPath.line(CGPoint(x: 0, y: y), CGPoint(x: size.width, y: y))); y += step * 1.25 }
            c.stroke(marks, Color(hex: 0xE88BA8, alpha: 0.30), 0.9)
        }
        c.fill(Path(r), with: .linearGradient(Gradient(colors: [Color(hex: 0x6A5CA8, alpha: 0.10), .clear, .clear, Color(hex: 0x6A5CA8, alpha: 0.07)]), startPoint: r.origin, endPoint: r.at(1, 0)))
    }

    /// The cloth the diary lies on, and the edge of its pages above it.
    static func cloth(_ c: GraphicsContext, _ r: CGRect, _ mode: AppGameMode) {
        let color = [Color(hex: 0xBDB2E6), Color(hex: 0xA9DCCB), Color(hex: 0xF4B9CB)][mode.index], step: CGFloat = 13
        c.fill(Path(r), color.opacity(0.55))
        c.fill(Path(r), .white.opacity(0.25))
        var a = Path(), b = Path(), x = r.minX, y: CGFloat = 0
        while x < r.maxX { a.addRect(CGRect(x: x, y: r.minY, width: step / 2, height: r.height)); x += step }
        while y < r.maxY { b.addRect(CGRect(x: r.minX, y: y, width: r.width, height: step / 2)); y += step }
        c.fill(a, color.opacity(0.42)); c.fill(b, color.opacity(0.42))
        c.fill(Path(r), with: .linearGradient(Gradient(stops: [.init(color: Color(hex: 0x2F2A63, alpha: 0.42), location: 0), .init(color: Color(hex: 0x2F2A63, alpha: 0), location: 0.26)]), startPoint: r.origin, endPoint: r.at(1, 0)))
    }

    func emblem(_ c: GraphicsContext, _ r: CGRect, _ mode: AppGameMode) {
        // Three friends wait for the first star.
        let k = min(r.width, r.height)
        for (name, x, y, s) in [("kiko", CGFloat(0.24), CGFloat(0.42), CGFloat(0.78)), ("cat", 0.76, 0.40, 0.74), ("pig", 0.50, 0.68, 0.80)] {
            let box = CGRect(center: r.at(x, y), radius: k * s * 0.5)
            c.draw(RealmAssets.image("star/\(name).heic"), in: box)
        }
        for (x, y, color) in [(CGFloat(0.06), CGFloat(0.14), Self.pink), (0.94, 0.10, Self.violet)] { Self.heart(c, r.at(x, y), 8, color: color) }
        Self.plump(c, r.at(0.5, 0.10), 10, turn: 12, line: 1)
    }
}
