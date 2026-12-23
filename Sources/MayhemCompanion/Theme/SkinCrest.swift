import SwiftUI

/// A rank crest: shield, wings and gem, with more feathers and at last a crown the higher the tier, drawn in the skin's technique.
struct SkinCrest: View {
    /// From nought, the lowest tier, to one, the highest.
    let height: Double
    let color: Color
    var size: CGFloat = 56
    @State private var seed = SkinSeed.next()

    var body: some View {
        let skin = AppTheme.skin, height = height, color = color, seed = seed
        Canvas { context, box in Self.draw(context, CGRect(origin: .zero, size: box).insetBy(dx: box.width * 0.04, dy: box.height * 0.04), skin, height, color, seed) }
            .frame(width: size, height: size)
            .accessibilityHidden(true)
    }

    struct Parts {
        var shield: Path, inner: Path, gem: Path, facets: Path
        var crown: Path? = nil
        var feathers: [Path] = []
    }

    private nonisolated static func parts(_ r: CGRect, _ height: Double, jitter: CGFloat, seed: Int) -> Parts {
        var random = SkinRandom(seed)
        func at(_ x: CGFloat, _ y: CGFloat) -> CGPoint { CGPoint(x: r.midX + x * r.width / 2, y: r.minY + y * r.height) }
        func shape(_ points: [CGPoint]) -> Path { SkinPath.polyline(jitter > 0 ? SkinPath.jitter(points, jitter, &random) : points, closed: true) }
        let hasCrown = height >= 0.8, top: CGFloat = hasCrown ? 0.30 : 0.14
        func shield(_ k: CGFloat) -> Path {
            let mid: CGFloat = 0.55
            func p(_ x: CGFloat, _ y: CGFloat) -> CGPoint { at(x * k, mid + (y - mid) * k) }
            return shape([p(0, top - 0.03), p(0.16, top + 0.05), p(0.42, top + 0.04), p(0.42, 0.60), p(0.26, 0.80), p(0, 0.96), p(-0.26, 0.80), p(-0.42, 0.60), p(-0.42, top + 0.04), p(-0.16, top + 0.05)])
        }
        let g = CGPoint(x: r.midX, y: r.minY + r.height * (hasCrown ? 0.60 : 0.53)), w = r.width * 0.11, h = r.height * 0.17
        var facets = Path()
        facets.move(to: CGPoint(x: g.x - w, y: g.y)); facets.addLine(to: CGPoint(x: g.x + w, y: g.y))
        facets.move(to: CGPoint(x: g.x, y: g.y - h)); facets.addLine(to: CGPoint(x: g.x, y: g.y + h))
        var parts = Parts(shield: shield(1), inner: shield(0.78), gem: shape([CGPoint(x: g.x, y: g.y - h), CGPoint(x: g.x + w, y: g.y), CGPoint(x: g.x, y: g.y + h), CGPoint(x: g.x - w, y: g.y)]), facets: facets)
        let count = 1 + Int((height * 5).rounded())
        for side in [CGFloat(-1), 1] {
            for i in 0..<count {
                let t = CGFloat(i) / CGFloat(max(count - 1, 1)), root = 0.32 + t * 0.30
                let reach = 0.98 - t * 0.26, lift = 0.10 + t * 0.30
                parts.feathers.append(shape([at(side * 0.40, root), at(side * reach, lift), at(side * (reach - 0.10), lift + 0.13), at(side * 0.40, root + 0.09)]))
            }
        }
        if hasCrown {
            parts.crown = shape([at(-0.30, 0.27), at(-0.36, 0.08), at(-0.16, 0.16), at(0, 0), at(0.16, 0.16), at(0.36, 0.08), at(0.30, 0.27)])
        }
        return parts
    }

    private nonisolated static func draw(_ c: GraphicsContext, _ r: CGRect, _ skin: AppSkin, _ height: Double, _ color: Color, _ seed: Int) {
        let p = parts(r, height, jitter: skin == .mayhem ? r.width * 0.022 : 0, seed: seed), line = max(1, r.width * 0.022)
        switch skin {
        case .stainedGlass:
            var glass = c
            glass.clip(to: p.shield.union(p.feathers.reduce(Path()) { $0.union($1) }).union(p.crown ?? Path()))
            for (i, feather) in p.feathers.enumerated() { c.fill(feather, i % 2 == 0 ? Color(hex: 0xBFD3DC) : Color(hex: 0x8FB2C4)); c.stroke(feather, GlassCraft.lead, line * 1.5, join: .round) }
            if let crown = p.crown { c.fill(crown, Color(hex: 0xE9AF38)); c.stroke(crown, GlassCraft.lead, line * 1.6, join: .round) }
            c.fill(p.shield, Color(hex: 0x23425E)); c.fill(p.inner, color.opacity(0.62)); c.fill(p.gem, color)
            c.fill(p.gem, Color.white.opacity(0.28))
            glass.texture(.glassPale, in: Path(r), bounds: r, opacity: 0.30)
            for path in [p.shield, p.inner, p.gem] { c.stroke(path, GlassCraft.lead, line * 1.7, join: .round) }
            c.stroke(p.facets, GlassCraft.lead, line * 0.9)
        case .arcana:
            let cream = Color(hex: 0xF6EDD2), gold = ArcanaCraft.gold
            for feather in p.feathers { c.fill(feather, cream); c.stroke(feather, ArcanaCraft.ink, line * 1.1, join: .round) }
            if let crown = p.crown { c.fill(crown, gold); c.stroke(crown, ArcanaCraft.ink, line * 1.2, join: .round) }
            c.fill(p.shield, gold); c.stroke(p.shield, ArcanaCraft.ink, line * 1.4, join: .round)
            c.fill(p.inner, color); c.stroke(p.inner, ArcanaCraft.ink, line * 0.9, join: .round)
            let star = SkinPath.star(p.gem.boundingRect.center, r.width * 0.20, points: 8, waist: 0.42)
            c.fill(star, cream); c.stroke(star, ArcanaCraft.ink, line * 0.8, join: .round)
        case .bountyBoard:
            let ink = BountyCraft.ink, paper = BountyCraft.paper
            for feather in p.feathers {
                c.fill(feather, paper); c.stroke(feather, ink, line * 1.3, join: .miter)
                var hatch = c
                hatch.clip(to: feather)
                for i in stride(from: r.minX - r.height, to: r.maxX, by: max(2.2, r.width * 0.05)) { hatch.stroke(SkinPath.line(CGPoint(x: i, y: r.maxY), CGPoint(x: i + r.height, y: r.minY)), ink, 0.7) }
            }
            if let crown = p.crown { c.fill(crown, ink) }
            c.fill(p.shield, ink); c.fill(p.inner, paper); c.stroke(p.inner, color, line * 2.2, join: .miter)
            c.fill(p.gem, color); c.stroke(p.gem, ink, line * 1.2, join: .miter); c.stroke(p.facets, ink, line * 0.8)
        case .inGame:
            for feather in p.feathers { c.fill(feather, with: HudCraft.bronze(r, lit: false)); c.stroke(feather, HudCraft.key, line, join: .miter) }
            if let crown = p.crown { c.fill(crown, with: HudCraft.bronze(r, lit: true)); c.stroke(crown, HudCraft.key, line) }
            c.fill(p.shield, with: HudCraft.bronze(r, lit: true)); c.stroke(p.shield, HudCraft.key, line * 1.4)
            c.fill(p.inner, Color(hex: 0x0D1518)); c.fill(p.inner, color.opacity(0.30)); c.stroke(p.inner, HudCraft.key, line)
            c.fill(p.gem, color); c.stroke(p.gem, .white.opacity(0.5), line * 0.7)
        case .mayhem:
            c.worn(.paint, in: r) { l in
                for feather in p.feathers { l.fill(feather, color) }
                l.fill(p.shield, MayhemCraft.white)
            }
            c.worn(.marker, in: r) { l in
                for path in p.feathers + [p.shield, p.inner] { l.stroke(path, MayhemCraft.ink, line * 1.9, cap: .round, join: .round) }
                l.fill(p.gem, MayhemCraft.ink)
                if let crown = p.crown { l.fill(crown, MayhemCraft.yellow); l.stroke(crown, MayhemCraft.ink, line * 2, join: .round) }
            }
        case .roster:
            for (i, feather) in p.feathers.enumerated() { c.fill(feather, RosterCraft.navy.opacity(i % 2 == 0 ? 1 : 0.72)) }
            if let crown = p.crown { c.fill(crown, RosterCraft.gold) }
            c.fill(p.shield, RosterCraft.navy); c.fill(p.inner, color); c.fill(p.gem, Color(hex: 0xFBF7EC))
        default:
            if let realm = skin.realm { RealmMarks.crest(c, r, p, color, line: line, seed: seed, realm) }
        }
    }
}
