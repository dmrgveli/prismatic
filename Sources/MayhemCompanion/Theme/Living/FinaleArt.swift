import SwiftUI

/// The picture that plays behind the result of a match, once, from nought to one. Every look has one for a win and one for a loss.
enum FinaleArt {
    static func ease(_ t: CGFloat) -> CGFloat { let u = 1 - min(1, max(0, t)); return 1 - u * u * u }
    /// The part of the whole time that belongs to one step.
    static func part(_ t: CGFloat, _ from: CGFloat, _ to: CGFloat) -> CGFloat { min(1, max(0, (t - from) / (to - from))) }

    static func draw(_ c: GraphicsContext, _ size: CGSize, _ t: CGFloat, won: Bool, _ skin: AppSkin) {
        let r = CGRect(origin: .zero, size: size), o = r.at(0.5, 0.46), far = hypot(size.width, size.height) / 2
        c.fill(Path(r), Color(hex: ground(skin, won), alpha: Double(ease(t * 5))))
        switch skin {
        case .stainedGlass: won ? glassWon(c, o, far, t) : glassLost(c, r, o, far, t)
        case .arcana: won ? arcanaWon(c, r, o, far, t) : arcanaLost(c, r, o, t)
        case .bountyBoard: won ? bountyWon(c, r, t) : bountyLost(c, r, o, far, t)
        case .inGame: won ? gameWon(c, r, o, far, t) : gameLost(c, r, o, far, t)
        case .mayhem: won ? mayhemWon(c, r, t) : mayhemLost(c, r, t)
        case .roster: won ? rosterWon(c, r, t) : rosterLost(c, r, t)
        default: if let realm = skin.realm { RealmFinale.draw(c, r, t, won: won, realm) }
        }
    }

    private static func ground(_ skin: AppSkin, _ won: Bool) -> UInt32 {
        switch skin {
        case .stainedGlass: 0x12100E
        case .arcana: won ? 0xA82B20 : 0x1D2348
        case .bountyBoard: 0x2A2720
        case .inGame: won ? 0x0A1522 : 0x140A0A
        case .mayhem: won ? 0xF1EFE8 : 0x141016
        case .roster: won ? 0xDDE6E8 : 0x2A3A48
        default: skin.realm.map { RealmFinale.ground($0, won) } ?? 0x101010
        }
    }

    // MARK: Stained glass — a rose window lights up petal by petal, or breaks

    private static func rose(_ c: GraphicsContext, _ o: CGPoint, _ R: CGFloat, light: (Int) -> CGFloat) {
        let glass: [UInt32] = [0x2D63C6, 0xB9252C, 0xE9AF38, 0x3E8C55, 0x7D4BC0, 0xE07A2C]
        c.fill(SkinPath.circle(o, R), GlassCraft.lead)
        for (ring, n, inner, outer) in [(0, 24, CGFloat(0.66), CGFloat(0.97)), (1, 12, 0.30, 0.64)] {
            for i in 0..<n {
                let petal = SkinPath.petal(o, inner: R * inner, outer: R * outer * (ring == 0 ? 0.90 : 0.86), angle: CGFloat(i) * 360 / CGFloat(n), half: 180 / CGFloat(n), gap: 4), on = light(ring * 24 + i)
                c.fill(petal, Color(hex: 0x1A2446)); c.fill(petal, Color(hex: glass[(i + ring) % glass.count]).opacity(Double(on))); c.fill(petal, .white.opacity(Double(on) * 0.18))
                c.stroke(petal, GlassCraft.lead, 5)
            }
        }
        c.fill(SkinPath.circle(o, R * 0.24), Color(hex: 0xF6E7B4).opacity(0.25 + 0.75 * Double(light(30)))); c.stroke(SkinPath.circle(o, R * 0.24), GlassCraft.lead, 6)
    }

    private static func glassWon(_ c: GraphicsContext, _ o: CGPoint, _ far: CGFloat, _ t: CGFloat) {
        let R = far * 0.86, sun = ease(part(t, 0.45, 1))
        rose(c, o, R) { ease(part(t, 0.05 + CGFloat($0) / 36 * 0.5, 0.25 + CGFloat($0) / 36 * 0.5)) }
        var layer = c
        layer.blendMode = .screen
        for i in 0..<12 { let a = CGFloat(i) * 30 + t * 14; layer.fill(SkinPath.polyline([o, .dial(o, far * 1.6, a - 5), .dial(o, far * 1.6, a + 5)], closed: true), Color(hex: 0xFFE3A0, alpha: 0.17 * Double(sun))) }
        layer.fill(SkinPath.circle(o, far), with: .radialGradient(Gradient(colors: [Color(hex: 0xFFF0C4, alpha: 0.65 * Double(sun)), .clear]), center: o, startRadius: 0, endRadius: far * 0.8))
    }

    private static func glassLost(_ c: GraphicsContext, _ r: CGRect, _ o: CGPoint, _ far: CGFloat, _ t: CGFloat) {
        let R = far * 0.86, hit = part(t, 0.16, 0.42)
        rose(c, o, R) { _ in 0.55 - 0.42 * ease(part(t, 0.2, 0.8)) }
        guard hit > 0 else { return }
        var random = SkinRandom(8), cracks = Path()
        for i in 0..<15 {
            var p = o, a = CGFloat(i) * 24 + random.range(-8, 8), points = [p]
            for _ in 0..<9 { a += random.range(-13, 13); p = .dial(p, far * 0.14, a); points.append(p) }
            cracks.addPath(SkinPath.polyline(points).trimmedPath(from: 0, to: ease(hit)))
        }
        c.stroke(cracks, .black, 5); c.stroke(cracks, .white.opacity(0.75), 1.6)
        // Some panes come out.
        for _ in 0..<26 {
            let from = CGPoint.dial(o, random.range(0.1, 0.9) * R, random.range(0, 360)), start = random.range(0.3, 0.6), fall = part(t, start, start + 0.45), k = random.range(9, 26)
            guard fall > 0 else { continue }
            var shard = c
            shard.translateBy(x: from.x + random.range(-30, 30) * fall, y: from.y + fall * fall * r.height * 1.1); shard.rotate(by: .degrees(Double(fall * random.range(-260, 260))))
            shard.fill(SkinPath.polyline([CGPoint(x: -k, y: -k * 0.4), CGPoint(x: k * 0.5, y: -k), CGPoint(x: k, y: k * 0.7), CGPoint(x: -k * 0.2, y: k)], closed: true), Color(hex: random.pick([0x2D63C6, 0xB9252C, 0xE9AF38, 0x7D4BC0]))); }
        c.fill(Path(r), Color(hex: 0x0A0A14, alpha: 0.45 * Double(ease(part(t, 0.5, 1)))))
    }

    // MARK: Arcana — the sun comes up, or the tower falls

    private static func arcanaWon(_ c: GraphicsContext, _ r: CGRect, _ o: CGPoint, _ far: CGFloat, _ t: CGFloat) {
        let up = ease(part(t, 0, 0.6)), p = CGPoint(x: o.x, y: r.maxY + far * 0.4 + (o.y - r.maxY - far * 0.4) * up)
        for i in 0..<24 { let a = CGFloat(i) * 15 + t * 20; c.fill(SkinPath.polyline([p, .dial(p, far * 2, a - 3.7), .dial(p, far * 2, a + 3.7)], closed: true), Color(hex: i % 2 == 0 ? 0xE8A92C : 0xC1462F, alpha: 0.85 * Double(up))) }
        ArcanaCraft.sun(c, p, far * 0.52, rays: 24, line: 3, turn: t * 40)
        var random = SkinRandom(4)
        for i in 0..<34 {
            let q = r.at(random.unit(), random.unit()), k = ease(part(t, 0.35 + CGFloat(i) * 0.012, 0.6 + CGFloat(i) * 0.012)) * random.range(7, 17), star = SkinPath.star(q, max(0.1, k), points: i % 3 == 0 ? 8 : 4)
            c.fill(star, ArcanaCraft.cream); c.stroke(star, ArcanaCraft.ink, 1.1, join: .round)
        }
    }

    private static func arcanaLost(_ c: GraphicsContext, _ r: CGRect, _ o: CGPoint, _ t: CGFloat) {
        let k = min(r.width, r.height)
        ArcanaCraft.moon(c, r.at(0.80, 0.22), k * 0.13 * ease(part(t, 0, 0.3)), line: 2.4)
        let ink = ArcanaCraft.ink, w = k * 0.24, base = CGRect(x: r.width * 0.5 - w / 2, y: r.height * 0.18, width: w, height: r.height * 0.9), fall = ease(part(t, 0.34, 0.9))
        for i in 0..<9 {
            // Stone upon stone, and none of them stays.
            let h = base.height / 9, side: CGFloat = i % 2 == 0 ? 1 : -1, high = CGFloat(8 - i) / 8
            var block = c
            block.translateBy(x: base.midX + side * fall * high * r.width * 0.34, y: base.maxY - h * (CGFloat(8 - i) + 0.5) + fall * fall * high * r.height * 0.5); block.rotate(by: .degrees(Double(side * fall * high * 70)))
            let box = CGRect(x: -w / 2, y: -h / 2, width: w, height: h + 1)
            block.fill(Path(box), ArcanaCraft.cream); block.stroke(Path(box), ink, 3); block.stroke(SkinPath.line(box.at(0.5, 0), box.at(0.5, 1)), ink, 1.6)
            if i == 1 || i == 4 { block.fill(SkinPath.lancet(CGRect(x: -w * 0.1, y: -h * 0.36, width: w * 0.2, height: h * 0.7)), ink) }
        }
        let strike = part(t, 0.18, 0.34)
        if strike > 0 {
            let bolt = [r.at(0.70, -0.05), r.at(0.60, 0.10), r.at(0.66, 0.13), r.at(0.53, 0.30)]
            c.stroke(SkinPath.polyline(bolt).trimmedPath(from: 0, to: min(1, strike * 2)), ink, 15, join: .miter); c.stroke(SkinPath.polyline(bolt).trimmedPath(from: 0, to: min(1, strike * 2)), ArcanaCraft.gold, 9, join: .miter)
            c.fill(Path(r), .white.opacity(Double(max(0, 0.5 - abs(strike - 0.5)))))
        }
        var random = SkinRandom(9)
        for i in 0..<40 { let y = (random.unit() + t * random.range(0.6, 1.3)).truncatingRemainder(dividingBy: 1), x = random.unit(); c.stroke(SkinPath.line(r.at(x, y), r.at(x - 0.012, y + 0.05)), ArcanaCraft.cream.opacity(0.35), i % 3 == 0 ? 1.8 : 1.1, cap: .round) }
    }

    // MARK: Bounty board — it rains coins, or the black spot spreads

    private static func bountyWon(_ c: GraphicsContext, _ r: CGRect, _ t: CGFloat) {
        c.texture(.wood, in: Path(r), bounds: r, opacity: 0.8 * Double(ease(t * 4)))
        c.fill(Path(r), with: .radialGradient(Gradient(colors: [Color(hex: 0xFFB95C, alpha: 0.45 * Double(ease(t * 2))), .clear]), center: r.at(0.5, 0.2), startRadius: 0, endRadius: r.width * 0.6))
        var random = SkinRandom(6)
        for i in 0..<120 {
            let x = random.unit(), start = random.range(0, 0.55), time = random.range(0.28, 0.42), heap = 1 - 0.20 * (1 - pow(abs(x - 0.5) * 2, 2)) * random.unit(), fall = part(t, start, start + time), k = random.range(11, 21), spin = random.range(3, 7)
            guard fall > 0 else { continue }
            let y = -0.08 + (heap + 0.06) * fall * fall, bounce = fall >= 1 ? 0 : 1.0
            var coin = c
            coin.translateBy(x: r.width * x, y: r.height * y); coin.rotate(by: .degrees(Double(i * 37 % 40 - 20))); coin.scaleBy(x: bounce > 0 ? max(0.15, abs(cos(fall * spin * 3))) : 1, y: bounce > 0 ? 1 : 0.62)
            BountyCraft.coinRim(coin, .zero, k); coin.fill(SkinPath.star(.zero, k * 0.5, points: 5, waist: 0.45), Color(hex: 0x6B4508))
        }
    }

    private static func bountyLost(_ c: GraphicsContext, _ r: CGRect, _ o: CGPoint, _ far: CGFloat, _ t: CGFloat) {
        c.texture(.poster, in: Path(r), bounds: r, opacity: Double(ease(t * 5)))
        let grow = ease(part(t, 0.12, 0.7)), ink = Color(hex: 0x120C08)
        c.fill(SkinPath.ragged(o, max(1, far * 0.74 * grow), seed: 5, rough: 16 * grow, points: 90), ink)
        var random = SkinRandom(12)
        for _ in 0..<60 { let a = random.range(0, 360), d = random.range(0.68, 1.05) * far * grow, k = random.range(2, 17) * grow; c.fill(SkinPath.circle(.dial(o, d, a), k), ink) }
        for i in 0..<11 { let x = random.range(0.18, 0.82), run = ease(part(t, 0.45 + CGFloat(i) * 0.02, 1)); let from = CGPoint(x: r.width * x, y: o.y + far * 0.5 * grow); c.stroke(SkinPath.line(from, from + CGPoint(x: 0, y: r.height * random.range(0.2, 0.5) * run)), ink, random.range(4, 11), cap: .round) }
    }

    // MARK: In game — the banner of light, or the grey screen

    private static func gameWon(_ c: GraphicsContext, _ r: CGRect, _ o: CGPoint, _ far: CGFloat, _ t: CGFloat) {
        let on = ease(part(t, 0.08, 0.5))
        for i in 0..<30 { let a = CGFloat(i) * 12 + t * 9; c.fill(SkinPath.polyline([o, .dial(o, far * 1.5, a - 2), .dial(o, far * 1.5, a + 2)], closed: true), with: .radialGradient(Gradient(colors: [Color(hex: 0x7FC4FF, alpha: 0.5 * Double(on)), .clear]), center: o, startRadius: 0, endRadius: far * 1.3)) }
        c.fill(Path(r), with: .radialGradient(Gradient(colors: [Color(hex: 0xFFE3A0, alpha: 0.75 * Double(on)), Color(hex: 0x3A86D8, alpha: 0.35 * Double(on)), .clear]), center: o, startRadius: 0, endRadius: far))
        for side in [CGFloat(-1), 1] {
            for i in 0..<5 {
                let lift = CGFloat(i) * 0.15, spread = on * (1.05 - CGFloat(i) * 0.13)
                let wing = SkinPath.polyline([o + CGPoint(x: side * far * 0.20, y: far * (0.10 - lift * 0.4)), o + CGPoint(x: side * far * 0.98 * spread, y: -far * (0.08 + lift * 0.9) * on), o + CGPoint(x: side * far * 0.84 * spread, y: -far * (lift * 0.8 - 0.05) * on), o + CGPoint(x: side * far * 0.22, y: far * (0.20 - lift * 0.4))], closed: true)
                c.fill(wing, with: HudCraft.bronze(wing.boundingRect, lit: true)); c.stroke(wing, HudCraft.key, 3)
            }
        }
        let ring = part(t, 0.25, 0.75)
        if ring > 0 { c.stroke(SkinPath.circle(o, far * 1.2 * ease(ring)), Color(hex: 0xFFF3C8, alpha: Double(1 - ring)), 9) }
    }

    private static func gameLost(_ c: GraphicsContext, _ r: CGRect, _ o: CGPoint, _ far: CGFloat, _ t: CGFloat) {
        let on = ease(part(t, 0.05, 0.6))
        c.texture(.slate, in: Path(r), bounds: r, opacity: 0.5)
        c.fill(Path(r), with: .radialGradient(Gradient(colors: [.clear, Color(hex: 0x8E1A10, alpha: 0.7 * Double(on)), Color(hex: 0x2A0504, alpha: 0.95 * Double(on))]), center: o, startRadius: far * 0.2, endRadius: far * 1.05))
        // The nexus falls apart.
        var random = SkinRandom(3)
        for i in 0..<16 {
            let a = CGFloat(i) * 22.5 + random.range(-6, 6), away = far * (0.24 + 0.62 * on * random.range(0.5, 1)), p = CGPoint.dial(o, away, a), k = far * random.range(0.05, 0.12)
            var shard = c
            shard.translateBy(x: p.x, y: p.y); shard.rotate(by: .degrees(Double(a + on * random.range(-140, 140))))
            let gem = SkinPath.polyline([CGPoint(x: 0, y: -k), CGPoint(x: k * 0.5, y: 0), CGPoint(x: 0, y: k * 0.8), CGPoint(x: -k * 0.42, y: 0.1 * k)], closed: true)
            shard.fill(gem, with: .linearGradient(Gradient(colors: [Color(hex: 0xFF9A7A), Color(hex: 0x7A140C)]), startPoint: CGPoint(x: -k, y: -k), endPoint: CGPoint(x: k, y: k))); shard.stroke(gem, HudCraft.key, 2)
        }
        for i in 0..<50 { let x = random.unit(), y = (random.unit() - t * random.range(0.15, 0.5) + 1).truncatingRemainder(dividingBy: 1); c.fill(SkinPath.circle(r.at(x, y), random.range(0.8, 2.6)), Color(hex: i % 3 == 0 ? 0xFF8A4A : 0x9A9088, alpha: 0.7)) }
    }

    // MARK: Mayhem — paint everywhere, or crossed out

    private static func mayhemWon(_ c: GraphicsContext, _ r: CGRect, _ t: CGFloat) {
        c.texture(.copy, in: Path(r), bounds: r, opacity: 0.6)
        var random = SkinRandom(15)
        let paints = [MayhemCraft.yellow, MayhemCraft.pink, MayhemCraft.cyan]
        for i in 0..<20 {
            let p = r.at(random.range(0.02, 0.98), random.range(0.03, 0.97)), start = CGFloat(i) * 0.032, k = part(t, start, start + 0.05), big = random.range(46, 150), run = ease(part(t, start + 0.06, start + 0.6)), paint = paints[i % 3]
            guard k > 0 else { continue }
            c.fill(SkinPath.ragged(p, big * k, seed: i + 2, rough: big * 0.16, points: 34), paint); c.splat(p, big * 1.8 * k, paint, count: 26, seed: i * 5 + 1)
            for d in 0..<3 { let from = p + CGPoint(x: (CGFloat(d) - 1) * big * 0.42, y: big * 0.4); c.stroke(SkinPath.line(from, from + CGPoint(x: 0, y: random.range(30, 150) * run)), paint, random.range(4, 9), cap: .round) }
        }
        let crown = part(t, 0.62, 0.8)
        if crown > 0 { for (x, y, s, a) in [(0.10, 0.16, 120.0, -14.0), (0.91, 0.20, 96.0, 12.0), (0.88, 0.86, 110.0, -8.0)] { MayhemCraft.crown(c, r.at(x, y), s * crown, 8, MayhemCraft.ink, seed: Int(s), turn: a) } }
    }

    private static func mayhemLost(_ c: GraphicsContext, _ r: CGRect, _ t: CGFloat) {
        c.texture(.copy, in: Path(r), bounds: r, opacity: 0.12)
        let one = part(t, 0.08, 0.26), two = part(t, 0.28, 0.46)
        func slash(_ a: CGPoint, _ b: CGPoint, _ k: CGFloat, _ seed: Int) { guard k > 0 else { return }; let end = CGPoint(x: a.x + (b.x - a.x) * k, y: a.y + (b.y - a.y) * k); c.marker([a, CGPoint(x: (a.x + end.x) / 2 + 12, y: (a.y + end.y) / 2 - 9), end], 92, MayhemCraft.pink, seed: seed, passes: 3, wobble: 10) }
        slash(r.at(0.04, 0.06), r.at(0.96, 0.96), one, 4); slash(r.at(0.96, 0.05), r.at(0.05, 0.95), two, 9)
        var random = SkinRandom(22)
        for i in 0..<34 {
            let start = 0.4 + CGFloat(i) * 0.013, k = part(t, start, start + 0.08), a = r.at(random.unit(), random.unit()), b = a + CGPoint(x: random.range(-150, 150), y: random.range(-46, 46))
            if k > 0 { c.stroke(SkinPath.freehand(a, a + (b - a) * k, seed: i, wobble: 4), MayhemCraft.white.opacity(0.7), random.range(2, 5), cap: .round) }
        }
    }

    // MARK: Loading screen — the seats rise to the top, or snow buries them

    private static func rosterWon(_ c: GraphicsContext, _ r: CGRect, _ t: CGFloat) {
        c.texture(.ice, in: Path(r), bounds: r, opacity: 0.8)
        let n = 10, w = r.width / CGFloat(n)
        for i in 0..<n {
            let mid = abs(CGFloat(i) - 4.5) / 4.5, up = ease(part(t, mid * 0.28, mid * 0.28 + 0.5)), h = r.height * (1.02 - mid * 0.42) * up, seat = CGRect(x: CGFloat(i) * w + 1.5, y: r.maxY - h, width: w - 3, height: h)
            c.fill(Path(seat), with: .linearGradient(Gradient(colors: [Color(hex: i < 5 ? 0x2A63C8 : 0x1652A8), RosterCraft.navy]), startPoint: seat.origin, endPoint: seat.at(0, 1))); c.fill(Path(CGRect(x: seat.minX, y: seat.minY, width: seat.width, height: 7)), RosterCraft.gold)
        }
        let bar = ease(part(t, 0.25, 0.9)); c.fill(Path(CGRect(x: 0, y: r.maxY - 16, width: r.width, height: 16)), RosterCraft.navy); c.fill(Path(CGRect(x: 0, y: r.maxY - 16, width: r.width * bar, height: 16)), RosterCraft.gold)
        let flash = part(t, 0.86, 1); if flash > 0 { c.fill(Path(r), RosterCraft.gold.opacity(0.35 * Double(1 - flash))) }
    }

    private static func rosterLost(_ c: GraphicsContext, _ r: CGRect, _ t: CGFloat) {
        let n = 10, w = r.width / CGFloat(n), snow = ease(part(t, 0.2, 1))
        for i in 0..<n { let down = ease(part(t, CGFloat(i) * 0.03, CGFloat(i) * 0.03 + 0.6)), h = r.height * (0.86 - 0.62 * down) * (0.8 + 0.2 * CGFloat(i % 3) / 2), seat = CGRect(x: CGFloat(i) * w + 1.5, y: r.maxY - h, width: w - 3, height: h); c.fill(Path(seat), Color(hex: 0x15212B)); c.fill(Path(CGRect(x: seat.minX, y: seat.minY, width: seat.width, height: 5)), Color(hex: 0xC02E22)) }
        var drift = Path(), random = SkinRandom(9)
        drift.move(to: r.at(0, 1.02))
        for i in 0...14 { drift.addLine(to: CGPoint(x: r.width * CGFloat(i) / 14, y: r.maxY - r.height * (0.10 + 0.12 * sin(CGFloat(i) * 0.8 + 1) + 0.06) * snow)) }
        drift.addLine(to: r.at(1, 1.02)); c.fill(drift, Color(hex: 0xE6EEF2))
        for i in 0..<190 { let speed = random.range(0.7, 1.9), y = (random.unit() + t * speed).truncatingRemainder(dividingBy: 1), x = (random.unit() + t * speed * 0.6).truncatingRemainder(dividingBy: 1), k = random.range(1.2, i % 9 == 0 ? 7 : 3.4); c.fill(SkinPath.circle(r.at(x, y), k), .white.opacity(0.85)) }
    }
}
