import SwiftUI

/// The large drawings every look has its own version of: the playstyle wheel, the Arena, the Rift and the prism.
enum RealmMaps {
    // MARK: Playstyle

    static func wheel(_ c: GraphicsContext, _ o: CGPoint, _ R: CGFloat, axes: [DNAAxis], n: Int, step: CGFloat, lit: Int?, own: Color?, body: Path, tip: (Int, CGFloat) -> CGPoint, reach: (DNAAxis) -> CGFloat, _ realm: Realm) {
        let ink = AppTheme.inkPrimary, area = CGRect(center: o, radius: R), fill = own.map { AppTheme.fill($0) } ?? AppTheme.accentFill
        func net(_ rings: [CGFloat], _ color: Color, _ width: CGFloat, dash: [CGFloat] = [], cap: CGLineCap = .butt) {
            for ring in rings { c.stroke(SkinPath.polyline((0..<n).map { tip($0, R * ring) }, closed: true), color, width, dash: dash, cap: cap, join: .round) }
        }
        switch realm {
        case .ionia:
            // A disc of gold leaf in one round stroke; the player is a wash of pigment on it.
            c.fill(SkinPath.circle(o, R + 2), Color(hex: 0xDDB052))
            for i in 0..<9 { for j in 0..<9 where (i + j) % 2 == 0 { let box = CGRect(x: area.minX + CGFloat(i) * R / 4.5, y: area.minY + CGFloat(j) * R / 4.5, width: R / 4.5, height: R / 4.5); c.fill(Path(box).intersection(SkinPath.circle(o, R + 2)), .white.opacity(0.07)) } }
            net([0.33, 0.66], IoniaCraft.ink.opacity(0.30), 0.9)
            for i in 0..<n { c.stroke(SkinPath.freehand(o, tip(i, R), seed: i + 2, wobble: 0.8), IoniaCraft.ink.opacity(0.34), 0.9) }
            c.worn(.paint, in: area.insetBy(dx: -14, dy: -14)) { l in for k in 0..<4 { l.stroke(SkinPath.circle(o, R + 6 - CGFloat(k) * 2.2).trimmedPath(from: 0.03, to: 0.96 - CGFloat(k) * 0.02), IoniaCraft.ink, 4, cap: .round) } }
            c.fill(body, (own.map { AppTheme.fill($0) } ?? Color(hex: 0x1F6B5C)).opacity(0.86)); c.stroke(body, IoniaCraft.ink, 2, join: .round)
            for (i, axis) in axes.enumerated() { IoniaCraft.flower(c, tip(i, R * reach(axis)), lit == i ? 14 : 9.5, turn: CGFloat(i) * step) }
        case .piltover:
            var layer = c
            layer.clip(to: SkinPath.circle(o, R + 6))
            PiltoverCraft.rays(layer, area.insetBy(dx: -8, dy: -8), sun: CGPoint(x: 0.5, y: 0.5), count: max(12, n * 2))
            c.stroke(SkinPath.circle(o, R + 6), PiltoverCraft.ink, 4); c.stroke(SkinPath.circle(o, R), PiltoverCraft.cream, 1.4)
            net([0.33, 0.66], PiltoverCraft.ink.opacity(0.4), 1)
            c.fill(body.offsetBy(dx: 3, dy: 3), PiltoverCraft.ink.opacity(0.85)); c.fill(body, own.map { AppTheme.fill($0) } ?? PiltoverCraft.teal); c.stroke(body, PiltoverCraft.ink, 2)
            for (i, axis) in axes.enumerated() { let p = tip(i, R * reach(axis)), k: CGFloat = lit == i ? 10 : 6.5, gem = SkinPath.polyline((0..<6).map { .dial(p, k, CGFloat($0) * 60 + 90) }, closed: true); c.fill(gem, PiltoverCraft.rust); c.stroke(gem, PiltoverCraft.ink, 1.6) }
        case .isles:
            IslesCraft.glass(c, SkinPath.circle(o, R + 7), area.insetBy(dx: -7, dy: -7), seed: 3, isStrong: true)
            net([0.33, 0.66, 1], Color.white.opacity(0.18), 0.9)
            for i in 0..<n { c.stroke(SkinPath.line(o, tip(i, R)), .white.opacity(0.14), 0.8) }
            let light = own ?? IslesCraft.soul
            c.drawLayer { l in l.addFilter(.blur(radius: 9)); l.fill(body, light.opacity(0.65)) }
            c.fill(body, with: .radialGradient(Gradient(colors: [IslesCraft.soulPale.opacity(0.80), light.opacity(0.42), light.opacity(0.16)]), center: o, startRadius: 0, endRadius: R))
            c.stroke(body, IslesCraft.soulPale.opacity(0.9), 1.4, join: .round)
            for (i, axis) in axes.enumerated() { IslesCraft.wisp(c, tip(i, R * reach(axis)), lit == i ? 6 : 4) }
        case .star:
            c.fill(SkinPath.circle(o, R + 10), Color(hex: 0x3A2F6E, alpha: 0.16)); c.fill(SkinPath.circle(o, R + 9), .white); c.stroke(SkinPath.circle(o, R + 9), with: StarlightCraft.holo(area), lineWidth: 4)
            net([0.33, 0.66, 1], Color(hex: 0x8E7FD0, alpha: 0.6), 1.5, dash: [0.1, 5.5], cap: .round)
            for i in 0..<n { c.stroke(SkinPath.line(o, tip(i, R)), Color(hex: 0x8E7FD0, alpha: 0.25), 1) }
            let pen = own.map { AppTheme.fill($0) } ?? StarlightCraft.pink
            c.fill(body, pen.opacity(0.42)); SkinChart.hatch(c, body, pen, step: 9, width: 3.2)
            c.stroke(body, StarlightCraft.ink, 2.2, join: .round)
            for (i, axis) in axes.enumerated() { StarlightCraft.plump(c, tip(i, R * reach(axis)), lit == i ? 12 : 8, turn: CGFloat(i) * 20) }
        case .freljord:
            // A round shield out of planks, and the shape in ice on it.
            let disc = SkinPath.circle(o, R + 9)
            c.shadow(disc, .black.opacity(0.6), blur: 8, y: 6)
            FreljordCraft.planks(c, disc, area.insetBy(dx: -9, dy: -9), board: R * 0.36, seed: 7, calm: 0.1)
            c.stroke(SkinPath.circle(o, R + 5.5), Color(hex: 0x52606E), 7); c.stroke(SkinPath.circle(o, R + 8.6), FreljordCraft.char, 1.4); c.stroke(SkinPath.circle(o, R + 2.2), FreljordCraft.char, 1.2)
            for i in 0..<16 { FreljordCraft.nail(c, .dial(o, R + 5.5, CGFloat(i) * 22.5), 2) }
            net([0.33, 0.66], FreljordCraft.cream.opacity(0.26), 1)
            for i in 0..<n { c.stroke(SkinPath.line(o, tip(i, R)), FreljordCraft.cream.opacity(0.18), 1) }
            let ice = own.map { AppTheme.fill($0) } ?? Color(hex: 0x6FB4EE)
            c.fill(body, ice.opacity(0.66)); c.fill(body, with: .linearGradient(Gradient(colors: [.white.opacity(0.55), .clear, ice.opacity(0.4)]), startPoint: area.origin, endPoint: area.at(1, 1)))
            c.stroke(body, FreljordCraft.snow, 2, join: .round)
            for (i, axis) in axes.enumerated() { let p = tip(i, R * reach(axis)), k: CGFloat = lit == i ? 9 : 6; if lit == i { c.fill(SkinPath.circle(p, k * 2.4), with: .radialGradient(Gradient(colors: [FreljordCraft.ember.opacity(0.9), .clear]), center: p, startRadius: 0, endRadius: k * 2.4)) }; c.fill(SkinPath.circle(p, k), FreljordCraft.snow); c.stroke(SkinPath.circle(p, k), FreljordCraft.char, 1.2) }
        }
        _ = (ink, fill)
    }

    // MARK: Arena

    static func ring(_ c: GraphicsContext, _ o: CGPoint, R: CGFloat, F: CGFloat, inner: CGFloat, parts: [CGFloat], lit: Int?, k: CGFloat, step: CGFloat, color: (Int) -> Color, reach: (Int) -> CGFloat, shine: (Int) -> Double, slice: (Int, CGFloat, CGFloat, CGFloat) -> Path, _ realm: Realm) {
        let n = parts.count, area = CGRect(center: o, radius: R)
        switch realm {
        case .ionia:
            c.fill(SkinPath.circle(o, R), Color(hex: 0xDDB052)); c.fill(SkinPath.circle(o, F), IoniaCraft.paper)
            for i in 0..<n where parts[i] > 0 { let part = slice(i, inner, reach(i), 3); c.fill(part, color(i).opacity(0.88 * shine(i))); c.stroke(part, IoniaCraft.ink.opacity(0.75), lit == i ? 2 : 1) }
            for i in 0..<n { let a = (CGFloat(i) + 0.5) * step; c.stroke(SkinPath.freehand(.dial(o, inner, a), .dial(o, R - 4, a), seed: i, wobble: 0.8), IoniaCraft.ink.opacity(0.4), 1, cap: .round) }
            c.worn(.paint, in: area) { l in for j in 0..<4 { l.stroke(SkinPath.circle(o, R - 3 - CGFloat(j) * 2.2).trimmedPath(from: 0.02, to: 0.95 - CGFloat(j) * 0.02), IoniaCraft.ink, 4, cap: .round) } }
            c.fill(SkinPath.circle(o, inner), IoniaCraft.seal); IoniaCraft.stamp(c, "ionia/emblem.png", CGRect(center: o, radius: inner * 0.8), IoniaCraft.ivory)
        case .piltover:
            var layer = c
            layer.clip(to: SkinPath.circle(o, R))
            PiltoverCraft.rays(layer, area, sun: CGPoint(x: 0.5, y: 0.5), count: n * 2)
            c.stroke(SkinPath.circle(o, R - 2), PiltoverCraft.ink, 4)
            c.fill(SkinPath.circle(o, F), PiltoverCraft.ink)
            for i in 0..<n where parts[i] > 0 { let part = slice(i, inner, reach(i), 3); c.fill(part, color(i).opacity(shine(i))); c.stroke(part, PiltoverCraft.cream.opacity(lit == i ? 1 : 0.55), lit == i ? 2.4 : 1) }
            c.stroke(SkinPath.circle(o, F), PiltoverCraft.cream, 2)
            let core = SkinPath.polyline((0..<6).map { .dial(o, inner * 1.05, CGFloat($0) * 60 + 90 + k * 60) }, closed: true)
            c.fill(core, PiltoverCraft.rust); c.stroke(core, PiltoverCraft.cream, 1.8); IoniaCraft.stamp(c, "piltover/emblem.png", CGRect(center: o, radius: inner * 0.66), PiltoverCraft.cream)
        case .isles:
            c.fill(SkinPath.circle(o, R), IslesCraft.paper); c.stroke(SkinPath.circle(o, R - 4), IslesCraft.pencil.opacity(0.85), 1.8); c.stroke(SkinPath.circle(o, R - 7.4), IslesCraft.pencil.opacity(0.7), 0.8)
            IslesCraft.glass(c, SkinPath.circle(o, F), CGRect(center: o, radius: F), seed: 5, isStrong: true)
            for i in 0..<n where parts[i] > 0 {
                let part = slice(i, inner, reach(i), 4)
                c.drawLayer { l in l.addFilter(.blur(radius: 6)); l.fill(part, color(i).opacity(0.6 * shine(i))) }
                c.fill(part, with: .radialGradient(Gradient(colors: [IslesCraft.soulPale.opacity(0.6 * shine(i)), color(i).opacity(0.62 * shine(i))]), center: o, startRadius: inner, endRadius: reach(i)))
                c.stroke(part, IslesCraft.soulPale.opacity(lit == i ? 0.95 : 0.4), lit == i ? 2 : 0.9)
            }
            c.fill(SkinPath.circle(o, inner), IslesCraft.black); c.stroke(SkinPath.circle(o, inner), Color(hex: 0x9DB5AC, alpha: 0.6), 1.2)
            c.draw(RealmAssets.image("isles/lantern.heic"), in: CGRect(center: o, radius: inner * 0.95))
        case .star:
            c.fill(SkinPath.circle(o + CGPoint(x: 0, y: 2.4), R), Color(hex: 0x3A2F6E, alpha: 0.18)); c.fill(SkinPath.circle(o, R), .white); c.stroke(SkinPath.circle(o, R - 2.4), with: StarlightCraft.holo(area), lineWidth: 4.4)
            c.fill(SkinPath.circle(o, F), Color(hex: 0xF1ECFB))
            for i in 0..<n where parts[i] > 0 { let part = slice(i, inner, reach(i), 4); c.fill(part, color(i).opacity(0.55 * shine(i))); SkinChart.hatch(c, part, color(i).opacity(shine(i)), step: 8, width: 3); c.stroke(part, StarlightCraft.ink, lit == i ? 2.4 : 1.3, join: .round) }
            for i in 0..<n { StarlightCraft.plump(c, .dial(o, F, (CGFloat(i) + 0.5) * step), 6, turn: CGFloat(i) * 33, line: 0.8) }
            c.draw(RealmAssets.image("star/gem.heic"), in: CGRect(center: o, radius: inner * 1.15))
        case .freljord:
            let disc = SkinPath.circle(o, R)
            FreljordCraft.planks(c, disc, area, board: R * 0.30, seed: 5, calm: 0.05)
            c.stroke(SkinPath.circle(o, R - 4), Color(hex: 0x52606E), 7); c.stroke(disc, FreljordCraft.char, 1.4)
            for i in 0..<24 { FreljordCraft.nail(c, .dial(o, R - 4, CGFloat(i) * 15), 1.8) }
            c.fill(SkinPath.circle(o, F), Color(hex: 0x0B1530, alpha: 0.88))
            for i in 0..<n where parts[i] > 0 { let part = slice(i, inner, reach(i), 4); c.fill(part, color(i).opacity(0.92 * shine(i))); c.fill(part, with: .radialGradient(Gradient(colors: [.white.opacity(0.5 * shine(i)), .clear]), center: o, startRadius: inner, endRadius: F)); c.stroke(part, FreljordCraft.snow.opacity(shine(i)), lit == i ? 2.4 : 1.1) }
            c.stroke(SkinPath.circle(o, F), FreljordCraft.char, 2.4)
            c.fill(SkinPath.circle(o, inner * 1.6), with: .radialGradient(Gradient(colors: [FreljordCraft.ember.opacity(0.8), .clear]), center: o, startRadius: inner * 0.7, endRadius: inner * 1.6))
            if let poro = RealmAssets.frame("freljord/poro-sit.heic", 0, of: 4) { c.draw(Image(decorative: poro, scale: 2), in: CGRect(center: o, radius: inner * 1.5)) }
        }
    }

    // MARK: The Rift

    /// The Rift itself, seen from above, in the technique of the region. The camps and lanes are in the picture; only the bases and towers are marked.
    static func rift(_ c: GraphicsContext, _ square: CGRect, k: CGFloat, outer: Path, mid: Path, river: Path, blue: CGPoint, red: CGPoint, towers: [CGPoint], pits: [CGPoint], _ realm: Realm) {
        let w = square.width, corner: CGFloat = realm == .star ? 16 : (realm == .freljord ? 4 : 0), whole = Path(roundedRect: square, cornerRadius: corner, style: .continuous)
        let folder: String = switch realm { case .ionia: "ionia"; case .piltover: "piltover"; case .isles: "isles"; case .star: "star"; case .freljord: "freljord" }
        var layer = c
        layer.clip(to: whole)
        layer.draw(RealmAssets.image("\(folder)/rift.heic"), in: square)
        let sides: [(CGPoint, Color)] = switch realm {
        case .ionia: [(blue, Color(hex: 0x24408C)), (red, IoniaCraft.seal)]
        case .piltover: [(blue, PiltoverCraft.teal), (red, PiltoverCraft.rust)]
        case .isles: [(blue, Color(hex: 0x2E6E8E)), (red, IslesCraft.pencil)]
        case .star: [(blue, StarlightCraft.cyan), (red, StarlightCraft.pink)]
        case .freljord: [(blue, Color(hex: 0x5FB0F0)), (red, FreljordCraft.red)]
        }
        for (p, color) in sides {
            switch realm {
            case .ionia: let seal = CGRect(center: p, radius: w * 0.05); c.fill(SkinPath.torn(seal, seed: 5, rough: 1, step: 6), color); IoniaCraft.stamp(c, "ionia/emblem.png", seal.insetBy(dx: w * 0.012, dy: w * 0.012), IoniaCraft.ivory)
            case .piltover: let gem = SkinPath.polyline((0..<6).map { .dial(p, w * 0.055, CGFloat($0) * 60 + 90) }, closed: true); c.fill(gem, color); c.stroke(gem, PiltoverCraft.cream, 2.4); c.stroke(gem.insetBy(-2), PiltoverCraft.ink, 1.4)
            case .isles: IslesCraft.ring(c, CGRect(center: p, radius: w * 0.07), seed: 5, color: color, width: 2.6)
            case .star: StarlightCraft.plump(c, p, w * 0.055, color: color, line: 1.6)
            case .freljord: c.fill(SkinPath.circle(p, w * 0.11), with: .radialGradient(Gradient(colors: [color.opacity(0.9), .clear]), center: p, startRadius: 0, endRadius: w * 0.11)); c.fill(SkinPath.circle(p, w * 0.022), FreljordCraft.snow)
            }
        }
        for p in towers {
            let dot = SkinPath.circle(p, max(2.4, w * 0.010))
            switch realm {
            case .ionia: c.fill(dot, IoniaCraft.ivory); c.stroke(dot, IoniaCraft.ink, 1.4)
            case .piltover: c.fill(dot, PiltoverCraft.cream); c.stroke(dot, PiltoverCraft.ink, 1.4)
            case .isles: c.stroke(dot, IslesCraft.pencil, 1.5)
            case .star: c.fill(dot, .white); c.stroke(dot, StarlightCraft.ink, 1.3)
            case .freljord: c.fill(dot, FreljordCraft.ember); c.stroke(dot, FreljordCraft.char, 1.3)
            }
        }
        switch realm {
        case .ionia: c.stroke(whole, Color(hex: 0x1B0D09), 5); c.stroke(Path(square.insetBy(dx: 3.4, dy: 3.4)), IoniaCraft.gold, 1.2)
        case .piltover: c.stroke(whole, PiltoverCraft.ink, 3); c.stroke(Path(square.insetBy(dx: 4, dy: 4)), PiltoverCraft.cream, 1.6)
        case .isles: c.stroke(whole, Color(hex: 0xF3E8D0), 12); c.stroke(Path(square.insetBy(dx: 6, dy: 6)), IslesCraft.sepia.opacity(0.7), 0.9); IslesCraft.corners(c, square.insetBy(dx: -4, dy: -4), 20)
        case .star: c.stroke(whole, .white, 9); c.stroke(whole.insetBy(-4), Color(hex: 0x6A5CA8, alpha: 0.4), 1); for (i, p) in [square.at(0.02, 0.02), square.at(0.98, 0.03)].enumerated() { StarlightCraft.washi(c, CGRect(x: p.x - 34, y: p.y - 9, width: 68, height: 18), seed: i + 1, degrees: i == 0 ? -40 : 38) }
        case .freljord: c.stroke(whole, Color(hex: 0x4A3322), 8); c.stroke(whole, FreljordCraft.char, 1.4); FreljordCraft.snowCap(c, square.at(-0.01, 0.0), square.at(1.01, 0.0), 8, seed: 4)
        }
    }

    // MARK: The prism on the last page

    struct PrismShape { let o, top, left, right, source, entry, exit: CGPoint; let side, high, far, aim: CGFloat; let prism: Path; let size: CGSize; let colors: [Color]; let band: (Int) -> Path; let inside: (Int) -> Path }

    static func prismColors(_ realm: Realm) -> [UInt32] {
        switch realm {
        case .ionia: [0xB0251A, 0xD06A2C, 0xD8A437, 0x3E8C5E, 0x2B4C9E, 0x6B3E8C]
        case .piltover: [0xC9622C, 0xE8A93F, 0xF6E4B8, 0x7FB8A8, 0x3F8A86, 0x1D4A52]
        case .isles: [0xF1EDE2, 0xCDE8D8, 0x9FE6CB, 0x4FE3B4, 0x3A8FA0, 0x5A5A9A]
        case .star: [0xF47BAA, 0xF6A04E, 0xF9CF45, 0x74D8BD, 0x7FC4F4, 0xA594EC]
        case .freljord: [0xFF9A3C, 0xFFD37C, 0x7CF0C4, 0x52C8E8, 0x6A8CF0, 0xB07CF0]
        }
    }

    static func prism(_ c: GraphicsContext, _ s: PrismShape, _ realm: Realm) {
        func bands(_ high: Double, _ low: Double) { for i in 0..<6 { c.fill(s.band(i), with: .linearGradient(Gradient(colors: [s.colors[i].opacity(high), s.colors[i].opacity(low)]), startPoint: s.exit, endPoint: CGPoint(x: s.exit.x + s.far, y: s.exit.y))) } }
        let box = CGRect(center: s.o, radius: s.side / 2), beam = SkinPath.line(s.source, s.entry), emblem = CGRect(center: CGPoint(x: s.o.x, y: s.o.y + s.high * 0.10), radius: s.side * 0.17)
        switch realm {
        case .ionia:
            c.worn(.paint, in: CGRect(origin: .zero, size: s.size)) { l in for i in 0..<6 { l.fill(s.band(i), s.colors[i].opacity(0.9)) } }
            bands(0.75, 0.30)
            c.stroke(beam, IoniaCraft.ink, 6, cap: .round)
            c.fill(s.prism, IoniaCraft.paper); for i in 0..<6 { c.fill(s.inside(i), s.colors[i].opacity(0.45)) }
            c.worn(.paint, in: box.insetBy(dx: -40, dy: -40)) { $0.stroke(s.prism, IoniaCraft.ink, 13, join: .round) }
            c.fill(SkinPath.torn(emblem.insetBy(dx: 6, dy: 6), seed: 4, rough: 1, step: 6), IoniaCraft.seal); IoniaCraft.stamp(c, "ionia/emblem.png", emblem.insetBy(dx: 11, dy: 11), IoniaCraft.ivory)
        case .piltover:
            bands(1, 1)
            for i in 0..<6 { c.stroke(s.band(i), PiltoverCraft.ink, 1.6) }
            c.stroke(beam, PiltoverCraft.ink, 11); c.stroke(beam, PiltoverCraft.cream, 7)
            c.fill(s.prism.offsetBy(dx: 6, dy: 6), PiltoverCraft.ink.opacity(0.8)); c.fill(s.prism, PiltoverCraft.cream)
            for i in 0..<6 { c.fill(s.inside(i), s.colors[i].opacity(0.8)) }
            c.stroke(s.prism, PiltoverCraft.ink, 11, join: .miter); c.stroke(s.prism, PiltoverCraft.gold, 4, join: .miter)
            IoniaCraft.stamp(c, "piltover/emblem.png", emblem, PiltoverCraft.ink)
        case .isles:
            c.drawLayer { l in l.addFilter(.blur(radius: 10)); for i in 0..<6 { l.fill(s.band(i), s.colors[i].opacity(0.6)) }; l.stroke(beam, IslesCraft.soul, 16) }
            bands(0.35, 0.04); c.stroke(beam, IslesCraft.soulPale, 3)
            IslesCraft.glass(c, s.prism, box, seed: 4, isStrong: true)
            for i in 0..<6 { c.fill(s.inside(i), s.colors[i].opacity(0.35)) }
            c.stroke(s.prism, Color(hex: 0xBFD3CA, alpha: 0.9), 2.4, join: .round)
            c.draw(RealmAssets.image("isles/lantern.heic"), in: emblem.insetBy(dx: -emblem.width * 0.3, dy: -emblem.width * 0.3))
        case .star:
            bands(0.85, 0.55)
            for i in 0..<6 { c.stroke(s.band(i), .white, 2) }
            c.stroke(beam, StarlightCraft.ink, 13, cap: .round); c.stroke(beam, StarlightCraft.star, 9, cap: .round)
            c.stroke(s.prism, .white, 24, join: .round); c.fill(s.prism, with: StarlightCraft.holo(box)); c.fill(s.prism, .white.opacity(0.45)); c.stroke(s.prism, StarlightCraft.ink, 3, join: .round)
            c.draw(RealmAssets.image("star/gem.heic"), in: emblem.insetBy(dx: -8, dy: -8))
        case .freljord:
            c.drawLayer { l in l.addFilter(.blur(radius: 9)); for i in 0..<6 { l.fill(s.band(i), s.colors[i].opacity(0.75)) } }
            bands(0.55, 0.10); c.stroke(beam, FreljordCraft.ember.opacity(0.5), 14, cap: .round); c.stroke(beam, Color(hex: 0xFFF0C0), 5, cap: .round)
            c.fill(s.prism, with: .linearGradient(Gradient(colors: [Color(hex: 0xEAF6FF, alpha: 0.95), Color(hex: 0x8FC0EE, alpha: 0.80), Color(hex: 0x3E6CB0, alpha: 0.85)]), startPoint: s.top, endPoint: s.right))
            for i in 0..<6 { c.fill(s.inside(i), s.colors[i].opacity(0.40)) }
            c.stroke(s.prism, .white, 4, join: .round); c.stroke(s.prism, Color(hex: 0x23406E, alpha: 0.7), 1.2, join: .round)
            FreljordCraft.snowCap(c, s.left + CGPoint(x: -14, y: 10), s.right + CGPoint(x: 14, y: 10), 20, seed: 6)
            if let poro = RealmAssets.frame("freljord/poro-wave.heic", 0, of: 4) { let k = s.side * 0.30; c.draw(Image(decorative: poro, scale: 2), in: CGRect(x: s.o.x - k, y: s.left.y + 12 - k * 2 * 0.72, width: k * 2, height: k * 2)) }
        }
    }
}
