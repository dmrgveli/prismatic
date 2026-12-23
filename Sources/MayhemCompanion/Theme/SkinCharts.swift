import SwiftUI

/// How each skin draws data. Charts everywhere in the app are put together from these few marks.
enum SkinChart {
    /// Quiet lines behind the data.
    static func grid(_ c: GraphicsContext, _ r: CGRect, rows: Int, seed: Int = 1) {
        let skin = AppTheme.skin, line = AppTheme.hairline
        for i in 0...max(1, rows) {
            let y = r.minY + r.height * CGFloat(i) / CGFloat(max(1, rows)), a = CGPoint(x: r.minX, y: y), b = CGPoint(x: r.maxX, y: y), isBase = i == max(1, rows)
            switch skin {
            case .stainedGlass: c.stroke(SkinPath.line(a, b), AppTheme.inkPrimary.opacity(isBase ? 0.85 : 0.22), isBase ? 2 : 1.4)
            case .arcana: c.stroke(SkinPath.line(a, b), AppTheme.inkPrimary.opacity(isBase ? 0.9 : 0.3), isBase ? 1.4 : 0.8, dash: isBase ? [] : [1, 4], cap: .round)
            case .bountyBoard: c.stroke(SkinPath.line(a, b), AppTheme.inkPrimary.opacity(isBase ? 1 : 0.35), isBase ? 1.8 : 0.7)
            case .inGame: c.stroke(SkinPath.line(a, b), isBase ? AppTheme.hairlineStrong : line, isBase ? 1.2 : 0.7)
            case .mayhem: c.stroke(SkinPath.freehand(a, b, seed: seed + i, wobble: 1), AppTheme.inkPrimary.opacity(isBase ? 0.95 : 0.2), isBase ? 2.4 : 1.2, cap: .round)
            case .roster: c.stroke(SkinPath.line(a, b), AppTheme.inkPrimary.opacity(isBase ? 1 : 0.18), isBase ? 1.6 : 0.8, dash: isBase ? [] : [4, 4])
            default: if let realm = skin.realm { RealmMarks.grid(c, a, b, isBase: isBase, seed: seed + i, realm) }
            }
        }
    }

    /// A run of values, with the ground below it filled in the skin's manner.
    static func line(_ c: GraphicsContext, _ points: [CGPoint], base: CGFloat, color: Color, width: CGFloat = 2, isFilled: Bool = true, seed: Int = 3) {
        guard points.count > 1, let first = points.first, let last = points.last else { return }
        let skin = AppTheme.skin, fill = AppTheme.fill(color), path = SkinPath.polyline(points)
        let area = SkinPath.polyline([CGPoint(x: first.x, y: base)] + points + [CGPoint(x: last.x, y: base)], closed: true), box = area.boundingRect
        switch skin {
        case .stainedGlass:
            if isFilled {
                c.fill(area, fill.opacity(0.42))
                c.texture(.glassPale, in: area, bounds: box, opacity: 0.35, seed: seed)
                // A pane for every step.
                for p in points.dropFirst().dropLast() where box.width / CGFloat(points.count) > 9 { c.stroke(SkinPath.line(p, CGPoint(x: p.x, y: base)), GlassCraft.lead.opacity(0.75), 1.3) }
            }
            c.stroke(path, GlassCraft.lead, width + 2.6, join: .round)
            c.stroke(path, fill, width * 0.9, join: .round)
        case .arcana:
            if isFilled { c.fill(area, fill.opacity(0.34)) }
            c.stroke(path, AppTheme.inkPrimary, width * 0.9, join: .round)
            if box.width / CGFloat(points.count) > 12 { for p in points { dot(c, p, 3.6, color, seed: seed) } }
        case .bountyBoard:
            if isFilled { hatch(c, area, fill, step: 4.5) }
            c.worn(.stamp, in: box.insetBy(dx: -4, dy: -6)) { $0.stroke(path, AppTheme.inkPrimary, width * 1.15, join: .miter) }
            c.stroke(path, AppTheme.inkPrimary.opacity(0.7), width * 0.9)
        case .inGame:
            if isFilled { c.fill(area, with: .linearGradient(Gradient(colors: [fill.opacity(0.46), fill.opacity(0.02)]), startPoint: CGPoint(x: 0, y: box.minY), endPoint: CGPoint(x: 0, y: base))) }
            c.stroke(path, HudCraft.key.opacity(0.8), width + 2.4, join: .round)
            c.stroke(path, fill, width, join: .round)
        case .mayhem:
            if isFilled { hatch(c, area, fill, step: 7, width: 3.4, seed: seed) }
            c.marker(points, width * 1.6, AppTheme.inkPrimary, seed: seed, passes: 2, wobble: 0.6, sharp: true)
        case .roster:
            if isFilled { c.fill(area, fill.opacity(0.20)) }
            c.stroke(path, fill, width * 1.3, join: .miter)
        default:
            if let realm = skin.realm { RealmMarks.line(c, points, area: area, box: box, base: base, color: color, fill: fill, width: width, isFilled: isFilled, seed: seed, realm) }
        }
    }

    /// Diagonal strokes inside a shape: an engraver's shading, or a marker going back and forth.
    static func hatch(_ c: GraphicsContext, _ path: Path, _ color: Color, step: CGFloat, width: CGFloat = 1.1, seed: Int = 1) {
        let r = path.boundingRect
        guard r.width > 1, r.height > 1 else { return }
        var layer = c, lines = Path()
        layer.clip(to: path)
        var x = r.minX - r.height
        var random = SkinRandom(seed)
        while x < r.maxX {
            let slip = width > 2 ? random.range(-1.5, 1.5) : 0
            lines.move(to: CGPoint(x: x + slip, y: r.maxY + 2))
            lines.addLine(to: CGPoint(x: x + r.height * 0.8, y: r.minY - 2))
            x += step
        }
        layer.stroke(lines, color.opacity(width > 2 ? 0.75 : 0.9), width)
    }

    /// One bar of a histogram, standing on its base.
    static func column(_ c: GraphicsContext, _ r: CGRect, _ color: Color, isLit: Bool = false, seed: Int = 1) {
        guard r.height > 0.6, r.width > 0.6 else { return }
        let skin = AppTheme.skin, fill = AppTheme.fill(color), box = Path(r)
        switch skin {
        case .stainedGlass:
            c.fill(box, fill)
            c.texture(.glassPale, in: box, bounds: r, opacity: isLit ? 0.55 : 0.28, seed: seed)
            var y = r.maxY - 16
            while y > r.minY + 5 { c.stroke(SkinPath.line(CGPoint(x: r.minX, y: y), CGPoint(x: r.maxX, y: y)), GlassCraft.lead, 1.3); y -= 16 }
            c.stroke(box, GlassCraft.lead, min(3, r.width * 0.2 + 1), join: .round)
        case .arcana:
            c.fill(box, fill)
            c.stroke(box, AppTheme.inkPrimary, 1.3)
            if isLit { c.fill(SkinPath.star(CGPoint(x: r.midX, y: r.minY - 8), 6), ArcanaCraft.gold); c.stroke(SkinPath.star(CGPoint(x: r.midX, y: r.minY - 8), 6), AppTheme.inkPrimary, 0.9) }
        case .bountyBoard:
            c.fill(box, fill.opacity(0.78))
            c.worn(.stamp, in: r) { $0.fill(box, fill) }
            if isLit { c.stroke(Path(r.insetBy(dx: -2.4, dy: -2.4)), AppTheme.inkPrimary, 1.2) }
        case .inGame:
            c.fill(box, with: .linearGradient(Gradient(colors: [fill, fill.opacity(0.55)]), startPoint: CGPoint(x: 0, y: r.minY), endPoint: CGPoint(x: 0, y: r.maxY)))
            c.fill(Path(CGRect(x: r.minX, y: r.minY, width: r.width, height: min(2, r.height))), .white.opacity(0.45))
            c.stroke(box, HudCraft.key, 1.2)
            if isLit { c.stroke(Path(r.insetBy(dx: -1.2, dy: -1.2)), with: HudCraft.bronze(r, lit: true), lineWidth: 1.2) }
        case .mayhem:
            hatch(c, box, fill, step: 3.2, width: 3, seed: seed)
            c.stroke(SkinPath.freehandBox(r.insetBy(dx: 0.6, dy: 0.6), seed: seed, wobble: 0.9), AppTheme.inkPrimary, isLit ? 2.6 : 1.7, join: .round)
        case .roster:
            c.fill(box, fill.opacity(isLit ? 1 : 0.82))
            c.fill(Path(CGRect(x: r.minX, y: r.minY, width: r.width, height: min(3, r.height))), AppTheme.inkPrimary)
        default:
            if let realm = skin.realm { RealmMarks.column(c, r, fill, isLit: isLit, seed: seed, realm) }
        }
    }

    /// A single reading.
    static func dot(_ c: GraphicsContext, _ p: CGPoint, _ k: CGFloat, _ color: Color, seed: Int = 1) {
        let fill = AppTheme.fill(color)
        switch AppTheme.skin {
        case .stainedGlass:
            c.fill(SkinPath.circle(p, k + 1.4), GlassCraft.lead)
            c.fill(SkinPath.circle(p, k), fill)
        case .arcana:
            c.fill(SkinPath.star(p, k * 1.6, waist: 0.42), fill)
            c.stroke(SkinPath.star(p, k * 1.6, waist: 0.42), AppTheme.inkPrimary, 0.9, join: .round)
        case .bountyBoard:
            c.fill(SkinPath.circle(p, k), fill)
            c.stroke(SkinPath.circle(p, k), AppTheme.inkPrimary, 1.1)
        case .inGame:
            c.fill(SkinPath.diamond(p, k * 1.35, k * 1.35), fill)
            c.stroke(SkinPath.diamond(p, k * 1.35, k * 1.35), HudCraft.key, 1.2)
        case .mayhem:
            c.fill(SkinPath.ragged(p, k * 1.15, seed: seed, rough: 0.7, points: 10), fill)
            c.stroke(SkinPath.ragged(p, k * 1.15, seed: seed, rough: 0.7, points: 10), AppTheme.inkPrimary, 1.2)
        case .roster:
            c.fill(Path(CGRect(center: p, radius: k)), fill)
        default:
            if let realm = AppTheme.skin.realm { RealmMarks.dot(c, p, k, fill, seed: seed, realm) }
        }
    }

    /// One day, one pairing: a square whose strength is its value. Nought is an empty square.
    static func cell(_ c: GraphicsContext, _ r: CGRect, _ color: Color, strength: Double, seed: Int = 1) {
        let fill = AppTheme.fill(color), on = strength > 0.001, k = 0.28 + 0.72 * min(1, strength)
        switch AppTheme.skin {
        case .stainedGlass:
            c.fill(Path(r), on ? fill.opacity(k) : AppTheme.inkPrimary.opacity(0.10))
            c.stroke(Path(r), GlassCraft.lead, 1.3)
        case .arcana:
            c.fill(Path(r), on ? fill.opacity(k) : .clear)
            c.stroke(Path(r.insetBy(dx: 0.4, dy: 0.4)), AppTheme.inkPrimary.opacity(on ? 0.9 : 0.28), 0.8)
        case .bountyBoard:
            if on { c.fill(SkinPath.circle(r.center, min(r.width, r.height) * (0.22 + 0.28 * min(1, strength))), fill) } else { c.fill(SkinPath.circle(r.center, 1), AppTheme.inkPrimary.opacity(0.35)) }
        case .inGame:
            c.fill(SkinPath.cut(r, 1.6), on ? fill.opacity(k) : Color.black.opacity(0.32))
            c.stroke(SkinPath.cut(r, 1.6), HudCraft.key, 0.8)
        case .mayhem:
            if on { hatch(c, Path(r), fill.opacity(0.35 + 0.65 * k), step: 2.6, width: 2.4, seed: seed) }
            c.stroke(Path(r.insetBy(dx: 0.5, dy: 0.5)), AppTheme.inkPrimary.opacity(on ? 0.6 : 0.2), 0.8)
        case .roster:
            c.fill(Path(r), on ? fill.opacity(k) : AppTheme.inkPrimary.opacity(0.07))
        default:
            if let realm = AppTheme.skin.realm { RealmMarks.cell(c, r, fill, on: on, strength: strength, k: k, seed: seed, realm) }
        }
    }
}
