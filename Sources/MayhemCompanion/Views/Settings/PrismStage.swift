import SwiftUI

/// A prism that splits a beam of light into six colours. The beam follows the pointer; every skin builds the prism from its own material.
struct PrismStage: View {
    @State private var aim: CGFloat = 0.56
    @State private var isHeld = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        GeometryReader { geo in
            PrismFace(aim: aim)
                .contentShape(Rectangle())
                .onContinuousHover { phase in
                    guard case .active(let p) = phase else { return }
                    withAnimation(reduceMotion ? nil : .easeOut(duration: 0.25)) { aim = min(0.92, max(0.08, p.y / geo.size.height)) }
                }
        }
        .accessibilityElement()
        .accessibilityLabel("A prism splitting a beam of light")
    }
}

private struct PrismFace: View, Animatable {
    /// Where the beam comes from, from top to bottom.
    nonisolated var aim: CGFloat
    nonisolated var animatableData: CGFloat {
        get { aim }
        set { aim = newValue }
    }

    var body: some View {
        let aim = aim, skin = AppTheme.skin
        Canvas { c, size in PrismArt.draw(c, size, aim, skin) }
    }
}

private enum PrismArt {
    static let spectrum: [UInt32] = [0xE5383B, 0xF48C06, 0xF7D046, 0x3FA34D, 0x2A7BE4, 0x7B4BD0]

    static func colors(_ skin: AppSkin) -> [UInt32] {
        switch skin {
        case .arcana: [0xB5322B, 0xE0A93B, 0xF4E3B5, 0x4C8A6B, 0x3C6FA3, 0x243B63]
        case .bountyBoard: [0x9E2B20, 0xC4822B, 0xE3C26A, 0x4E7A5A, 0x2F6272, 0x3B2F4C]
        case .mayhem: [0xFF2D8A, 0xFFA51F, 0xF7EE00, 0x9BE22D, 0x19C5EE, 0xB04CFF]
        default: skin.realm.map(RealmMaps.prismColors) ?? spectrum
        }
    }

    static func draw(_ c: GraphicsContext, _ size: CGSize, _ aim: CGFloat, _ skin: AppSkin) {
        let o = CGPoint(x: size.width * 0.47, y: size.height * 0.54), side = min(size.height * 0.86, size.width * 0.42), high = side * 0.866
        let top = CGPoint(x: o.x, y: o.y - high * 0.62), left = CGPoint(x: o.x - side / 2, y: o.y + high * 0.38), right = CGPoint(x: o.x + side / 2, y: o.y + high * 0.38)
        let prism = SkinPath.polyline([top, left, right], closed: true)
        // The beam enters on the left side; inside it runs flatter, and it leaves on the right side in six directions.
        let share = 0.62 - (aim - 0.5) * 0.36, entry = CGPoint(x: top.x + (left.x - top.x) * share, y: top.y + (left.y - top.y) * share)
        let source = CGPoint(x: -30, y: size.height * aim)
        let exitShare = min(0.86, max(0.24, share + (entry.y - source.y) / size.height * 0.24)), exit = CGPoint(x: top.x + (right.x - top.x) * exitShare, y: top.y + (right.y - top.y) * exitShare)
        let slope = (entry.y - source.y) / max(1, entry.x - source.x), base = 0.13 - slope * 0.5
        let colors = colors(skin).map { Color(hex: $0) }
        let far = size.width - exit.x + 60
        let ends = (0...6).map { i -> CGPoint in CGPoint(x: exit.x + far, y: exit.y + far * (base + (CGFloat(i) - 3) * 0.085)) }
        let starts = (0...6).map { i -> CGPoint in CGPoint(x: exit.x + (right.x - top.x) * (CGFloat(i) - 3) * 0.012, y: exit.y + (right.y - top.y) * (CGFloat(i) - 3) * 0.012) }
        let band: (Int) -> Path = { SkinPath.polyline([starts[$0], ends[$0], ends[$0 + 1], starts[$0 + 1]], closed: true) }
        let inside: (Int) -> Path = { SkinPath.polyline([entry, starts[$0], starts[$0 + 1]], closed: true) }

        switch skin {
        case .stainedGlass:
            // Coloured light on the stones, and a prism of real panes.
            c.drawLayer { layer in
                layer.addFilter(.blur(radius: 9))
                for i in 0..<6 { layer.fill(band(i), with: .linearGradient(Gradient(colors: [colors[i].opacity(0.95), colors[i].opacity(0.12)]), startPoint: exit, endPoint: CGPoint(x: exit.x + far, y: exit.y))) }
                layer.stroke(SkinPath.line(source, entry), Color(hex: 0xFFF3CF, alpha: 0.9), 15)
            }
            c.fill(prism, Color(hex: 0x2A3350))
            let centre = CGPoint(x: o.x, y: o.y + high * 0.05), corners = [top, left, right]
            for i in 0..<3 {
                let a = corners[i], b = corners[(i + 1) % 3], middle = CGPoint(x: (a.x + b.x) / 2, y: (a.y + b.y) / 2)
                for (k, pane) in [[a, middle, centre], [middle, b, centre]].enumerated() {
                    let path = SkinPath.polyline(pane, closed: true)
                    c.fill(path, Color(hex: [0x9CB7E8, 0xF6E7B4, 0xB8D7C4, 0xE3C4A0, 0xC9B7E6, 0xF3EBD2][i * 2 + k]))
                    c.texture(.glassPale, in: path, bounds: CGRect(center: o, radius: side * 0.6), opacity: 0.9, seed: i * 2 + k + 1, mode: .softLight)
                    c.stroke(path, GlassCraft.lead, 5, join: .round)
                }
            }
            c.stroke(prism, GlassCraft.lead, 11, join: .round)
            c.stroke(prism, Color(hex: 0x8D8A80, alpha: 0.7), 1.4, join: .round)
            c.fill(SkinPath.circle(centre, 10), GlassCraft.lead)
        case .arcana:
            let ink = ArcanaCraft.ink
            for i in 0..<6 {
                c.fill(band(i), colors[i])
                c.stroke(band(i), ink, 1.6)
            }
            for i in stride(from: 0.12, to: 1, by: 0.11) { let p = CGPoint(x: source.x + (entry.x - source.x) * i, y: source.y + (entry.y - source.y) * i); c.fill(SkinPath.star(p, 7), ArcanaCraft.gold) }
            c.stroke(SkinPath.line(source, entry), ArcanaCraft.gold, 2)
            c.shadow(prism, .black.opacity(0.4), blur: 7, y: 5)
            c.fill(prism, ArcanaCraft.cream)
            c.texture(.paper, in: prism, bounds: CGRect(center: o, radius: side), opacity: 0.5)
            c.stroke(prism, ink, 4, join: .round)
            c.stroke(SkinPath.polyline([top, left, right].map { CGPoint(x: o.x + ($0.x - o.x) * 0.86, y: o.y + ($0.y - o.y) * 0.86) }, closed: true), ArcanaCraft.gold, 2, join: .round)
            // The eye that is on every tarot pyramid.
            let e = side * 0.2, eye = CGPoint(x: o.x, y: o.y + high * 0.06)
            ArcanaCraft.rays(c, CGRect(center: eye, radius: e * 0.55), length: 13, step: 13, seed: 4)
            var lid = Path()
            lid.move(to: CGPoint(x: eye.x - e, y: eye.y))
            lid.addQuadCurve(to: CGPoint(x: eye.x + e, y: eye.y), control: CGPoint(x: eye.x, y: eye.y - e * 1.1))
            lid.addQuadCurve(to: CGPoint(x: eye.x - e, y: eye.y), control: CGPoint(x: eye.x, y: eye.y + e * 1.1))
            c.fill(lid, .white)
            c.stroke(lid, ink, 2.6)
            // It looks at where the beam comes from.
            let look = CGPoint(x: eye.x - e * 0.16, y: eye.y + (aim - 0.5) * e * 0.5)
            c.fill(SkinPath.circle(look, e * 0.42), Color(hex: 0x3C6FA3))
            c.stroke(SkinPath.circle(look, e * 0.42), ink, 1.8)
            c.fill(SkinPath.circle(look, e * 0.18), ink)
        case .bountyBoard:
            let ink = BountyCraft.ink
            c.worn(.stamp, in: CGRect(origin: .zero, size: size)) { layer in
                for i in 0..<6 {
                    layer.fill(band(i), colors[i].opacity(0.92))
                    layer.stroke(band(i), ink, 1.8)
                }
                layer.stroke(SkinPath.line(source, entry), ink, 6)
                layer.stroke(SkinPath.line(source, entry), BountyCraft.paper, 2)
                layer.fill(prism, BountyCraft.paper)
                // Shaded with a graver on the side away from the light.
                layer.drawLayer { shade in
                    shade.clip(to: prism)
                    for i in 0..<Int(side / 7) {
                        let x = o.x + CGFloat(i) * 7 - side * 0.12
                        shade.stroke(SkinPath.line(CGPoint(x: x, y: top.y), CGPoint(x: x + side * 0.3, y: right.y)), ink.opacity(0.75), 1 + CGFloat(i) * 0.09)
                    }
                    for i in 0..<9 { shade.stroke(SkinPath.line(CGPoint(x: left.x, y: right.y - CGFloat(i) * 6), CGPoint(x: right.x, y: right.y - CGFloat(i) * 6)), ink.opacity(0.5), 1) }
                }
                layer.stroke(prism, ink, 6, join: .miter)
            }
        case .inGame:
            c.drawLayer { layer in
                layer.addFilter(.blur(radius: 5))
                for i in 0..<6 { layer.fill(band(i), with: .linearGradient(Gradient(colors: [colors[i].opacity(0.95), colors[i].opacity(0.05)]), startPoint: exit, endPoint: CGPoint(x: exit.x + far * 0.94, y: exit.y))) }
                layer.stroke(SkinPath.line(source, entry), Color(hex: 0xFFE9A8), 12)
            }
            c.stroke(SkinPath.line(source, entry), .white, 3)
            HudCraft.frame(c, prism, CGRect(center: o, radius: side / 2), metal: 6, seed: 3, fill: Color(hex: 0x0A1A2A))
            c.drawLayer { layer in
                layer.clip(to: prism)
                layer.fill(prism, with: .linearGradient(Gradient(colors: [Color(hex: 0x8FD3FF, alpha: 0.75), Color(hex: 0x1C4B7A, alpha: 0.6), Color(hex: 0x0B1D33, alpha: 0.7)]), startPoint: top, endPoint: CGPoint(x: o.x, y: right.y)))
                layer.addFilter(.blur(radius: 4))
                for i in 0..<6 { layer.fill(inside(i), colors[i].opacity(0.75)) }
            }
            c.stroke(SkinPath.line(top, CGPoint(x: o.x - side * 0.1, y: right.y)), .white.opacity(0.35), 1.4)
        case .mayhem:
            for i in 0..<6 {
                let a = CGPoint(x: (starts[i].x + starts[i + 1].x) / 2, y: (starts[i].y + starts[i + 1].y) / 2), b = CGPoint(x: (ends[i].x + ends[i + 1].x) / 2, y: (ends[i].y + ends[i + 1].y) / 2)
                c.marker([a, CGPoint(x: (a.x + b.x) / 2, y: (a.y + b.y) / 2), b], max(8, size.height * 0.075), colors[i], seed: 40 + i)
            }
            c.marker([source, entry], 8, MayhemCraft.ink, seed: 21)
            MayhemCraft.scrap(c, CGRect(x: left.x - 14, y: top.y - 8, width: side + 28, height: high + 24), seed: 88)
            c.swash(CGRect(x: left.x + side * 0.2, y: o.y - high * 0.05, width: side * 0.6, height: high * 0.4), strokes: 4, MayhemCraft.yellow, seed: 5)
            c.marker([top, left, right, top], 9, MayhemCraft.ink, seed: 9, wobble: 3, sharp: true)
            let eye = CGPoint(x: o.x - side * 0.1, y: o.y + (aim - 0.5) * 8)
            for dx in [0, side * 0.2] {
                c.fill(SkinPath.circle(CGPoint(x: o.x - side * 0.1 + dx, y: o.y), side * 0.075), MayhemCraft.white)
                c.stroke(SkinPath.circle(CGPoint(x: o.x - side * 0.1 + dx, y: o.y), side * 0.075), MayhemCraft.ink, 4)
                c.fill(SkinPath.circle(CGPoint(x: eye.x + dx - 4, y: eye.y), side * 0.028), MayhemCraft.ink)
            }
            c.marker([CGPoint(x: o.x - side * 0.14, y: o.y + high * 0.18), CGPoint(x: o.x, y: o.y + high * 0.25), CGPoint(x: o.x + side * 0.15, y: o.y + high * 0.15)], 5, MayhemCraft.ink, seed: 12)
        case .roster:
            for i in 0..<6 { c.fill(band(i), with: .linearGradient(Gradient(colors: [colors[i], colors[i].opacity(0.25)]), startPoint: exit, endPoint: CGPoint(x: exit.x + far, y: exit.y))) }
            c.stroke(SkinPath.line(source, entry), .white, 9)
            c.fill(prism, with: .linearGradient(Gradient(colors: [Color(hex: 0xF7FBFF), Color(hex: 0xB9CFDD)]), startPoint: top, endPoint: right))
            c.texture(.ice, in: prism, bounds: CGRect(center: o, radius: side * 0.7), opacity: 0.8, seed: 3)
            c.fill(SkinPath.polyline([top, CGPoint(x: o.x + side * 0.08, y: right.y), right], closed: true), RosterCraft.navy.opacity(0.12))
            for i in 0..<6 { c.fill(inside(i), colors[i].opacity(0.35)) }
            c.stroke(prism, RosterCraft.navy, 3, join: .miter)
            c.fill(Path(CGRect(x: left.x, y: left.y, width: side, height: 5)), RosterCraft.gold)
        default:
            if let realm = skin.realm { RealmMaps.prism(c, .init(o: o, top: top, left: left, right: right, source: source, entry: entry, exit: exit, side: side, high: high, far: far, aim: aim, prism: prism, size: size, colors: colors, band: band, inside: inside), realm) }
        }
    }
}
