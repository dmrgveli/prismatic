import SwiftUI

/// The end of a match, told by the regions. Drawn once from nought to one, with the things that are at home there.
enum RealmFinale {
    static func ground(_ realm: Realm, _ won: Bool) -> UInt32 {
        switch realm {
        case .ionia: won ? 0xD8A63C : 0x6E7178
        case .piltover: won ? 0xE8A93F : 0x10292F
        case .isles: 0x060707
        case .star: won ? 0xFBF9FF : 0xEDEAF6
        case .freljord: won ? 0x0A1430 : 0x0A1020
        }
    }

    private static func ease(_ t: CGFloat) -> CGFloat { FinaleArt.ease(t) }
    private static func part(_ t: CGFloat, _ from: CGFloat, _ to: CGFloat) -> CGFloat { FinaleArt.part(t, from, to) }
    /// Overshoots a little before it settles.
    private static func pop(_ t: CGFloat) -> CGFloat { let u = min(1, max(0, t)); return u <= 0 ? 0 : 1 + 2.2 * pow(u - 1, 3) + 1.2 * pow(u - 1, 2) }

    static func draw(_ c: GraphicsContext, _ r: CGRect, _ t: CGFloat, won: Bool, _ realm: Realm) {
        switch realm {
        case .freljord: won ? fireWon(c, r, t) : fireLost(c, r, t)
        case .ionia: won ? screenWon(c, r, t) : screenLost(c, r, t)
        case .piltover: won ? fairWon(c, r, t) : fairLost(c, r, t)
        case .isles: won ? plateWon(c, r, t) : plateLost(c, r, t)
        case .star: won ? pageWon(c, r, t) : pageLost(c, r, t)
        }
    }

    /// The picture of the world over the whole scene.
    private static func world(_ c: GraphicsContext, _ r: CGRect, _ realm: Realm, _ picture: CGImage?, alpha: Double) -> RealmWorld {
        let world = RealmWorld(r.size, realm)
        guard let picture else { return world }
        var layer = c
        layer.opacity = alpha
        let box = CGRect(origin: world.origin, size: CGSize(width: 1440 * world.scale, height: 900 * world.scale))
        layer.draw(Image(decorative: picture, scale: 2), in: box)
        if box.minX > 0 { for x in [box.minX - box.width, box.maxX] { var side = layer; side.translateBy(x: x + box.width / 2, y: 0); side.scaleBy(x: -1, y: 1); side.draw(Image(decorative: picture, scale: 2), in: CGRect(x: -box.width / 2, y: box.minY, width: box.width, height: box.height)) } }
        return world
    }

    private static func snow(_ c: GraphicsContext, _ r: CGRect, _ t: CGFloat, count: Int, wind: CGFloat, alpha: Double) {
        var random = SkinRandom(5)
        for i in 0..<count {
            let v = random.range(0.3, 0.9), x = (random.unit() + t * wind * v).truncatingRemainder(dividingBy: 1), y = (random.unit() + t * v).truncatingRemainder(dividingBy: 1), p = r.at(x < 0 ? x + 1 : x, y), k = random.range(1, i % 7 == 0 ? 4.6 : 2.6)
            if abs(wind) > 1.5 { c.stroke(SkinPath.line(p, p + CGPoint(x: -wind * v * 15, y: -v * 9)), .white.opacity(alpha), k * 0.6, cap: .round) } else { c.fill(SkinPath.circle(p, k), .white.opacity(alpha)) }
        }
    }

    // MARK: Freljord — the whole camp dances, or a blizzard comes and the fire goes out

    private static func poro(_ c: GraphicsContext, _ name: String, _ frame: Int, foot: CGPoint, side: CGFloat, isFlipped: Bool) {
        guard let picture = RealmAssets.frame("freljord/poro-\(name).heic", frame % 4, of: 4) else { return }
        var layer = c
        layer.translateBy(x: foot.x, y: foot.y)
        if isFlipped { layer.scaleBy(x: -1, y: 1) }
        layer.fill(Path(ellipseIn: CGRect(x: -side * 0.36, y: -side * 0.08, width: side * 0.72, height: side * 0.16)), with: .radialGradient(Gradient(colors: [.black.opacity(0.5), .clear]), center: .zero, startRadius: 0, endRadius: side * 0.36))
        layer.draw(Image(decorative: picture, scale: 2), in: CGRect(x: -side / 2, y: -side * 0.72, width: side, height: side))
    }

    private static func fireWon(_ c: GraphicsContext, _ r: CGRect, _ t: CGFloat) {
        let w = world(c, r, .freljord, RealmAssets.picture(Realm.freljord.plate(ThemeState.shared.mode) ?? ""), alpha: Double(ease(t * 5))), s = w.scale, fire = w.at(Campfire.place.x, Campfire.place.y), on = ease(part(t, 0.1, 0.7))
        c.drawLayer { l in
            l.blendMode = .screen
            l.fill(Path(r), with: .linearGradient(Gradient(colors: [Color(hex: 0x3BE8B0, alpha: 0.42 * Double(on)), .clear]), startPoint: r.at(0.7, 0.1), endPoint: r.at(0.4, 0.62)))
            l.fill(Path(r), with: .radialGradient(Gradient(colors: [Color(hex: 0xFF8A2A, alpha: 0.55 * Double(on)), .clear]), center: fire, startRadius: 0, endRadius: 520 * s))
        }
        if let flame = RealmAssets.frame("freljord/fire.heic", Int(t * 2.6 * 12.5) % 16, of: 16) { let k = 1 + 0.9 * on; c.draw(Image(decorative: flame, scale: 2), in: CGRect(x: fire.x - 105 * s * k, y: fire.y + 32 * s - 294 * s * k, width: 210 * s * k, height: 294 * s * k)) }
        var random = SkinRandom(9)
        for _ in 0..<70 { let begin = random.range(0.05, 0.8), k = part(t, begin, begin + 0.34), x = random.range(-60, 60), up = random.range(180, 620); if k > 0, k < 1 { c.fill(SkinPath.circle(fire + CGPoint(x: (x + sin(k * 9 + x) * 30) * s, y: (-60 - up * k) * s), random.range(1.4, 3.6) * (1 - k * 0.6)), Color(hex: 0xFFC46A).opacity(Double(1 - k))) } }
        // They come running from both sides and jump.
        let n = 13
        for i in 0..<n {
            let back = i % 2 == 0, u = (CGFloat(i) + 0.5) / CGFloat(n), come = ease(part(t, 0.06 + abs(u - 0.5) * 0.3, 0.42 + abs(u - 0.5) * 0.3)), side = r.height * (back ? 0.17 : 0.23), hop = abs(sin((t * 2.6 * 1.7 + CGFloat(i) * 0.37) * .pi)) * side * 0.30 * come
            let from: CGFloat = u < 0.5 ? -0.25 : 1.25, x = r.width * (from + (u - from) * come)
            poro(c, hop > side * 0.05 ? "jump" : "laugh", Int(t * 20) + i, foot: CGPoint(x: x, y: r.height * (back ? 0.93 : 1.0) - hop), side: side, isFlipped: u < 0.5)
        }
        snow(c, r, t, count: 80, wind: 0.2, alpha: 0.85)
    }

    private static func fireLost(_ c: GraphicsContext, _ r: CGRect, _ t: CGFloat) {
        let storm = ease(part(t, 0.05, 0.75)), w = world(c, r, .freljord, RealmAssets.soft(Realm.freljord.plate(ThemeState.shared.mode) ?? ""), alpha: Double(ease(t * 5))), s = w.scale, fire = w.at(Campfire.place.x, Campfire.place.y), left = 1 - ease(part(t, 0.15, 0.8))
        c.fill(Path(r), Color(hex: 0x0A1226).opacity(0.35 + 0.30 * Double(storm)))
        if left > 0.04, let flame = RealmAssets.frame("freljord/fire.heic", Int(t * 2.6 * 12.5) % 16, of: 16) { c.draw(Image(decorative: flame, scale: 2), in: CGRect(x: fire.x - 105 * s * left, y: fire.y + 32 * s - 294 * s * left, width: 210 * s * left, height: 294 * s * left)) }
        for (i, u) in [CGFloat(0.09), 0.20, 0.83, 0.94].enumerated() { poro(c, i % 2 == 0 ? "cold" : "away", Int(t * 26) + i, foot: CGPoint(x: r.width * u, y: r.height * (i % 2 == 0 ? 0.99 : 0.95)), side: r.height * 0.21, isFlipped: u > 0.5) }
        c.fill(Path(r), Color(hex: 0xC9DAF4).opacity(0.16 * Double(storm)))
        snow(c, r, t * 1.6, count: Int(60 + 240 * storm), wind: -3.2, alpha: 0.75)
    }

    // MARK: Ionia — a flock crosses the gold, or the river rises

    private static func leaf(_ c: GraphicsContext, _ r: CGRect, alpha: Double) {
        guard let picture = RealmAssets.picture(Realm.ionia.plate(ThemeState.shared.mode) ?? "") , let bare = picture.cropping(to: CGRect(x: Double(picture.width) * 0.515, y: 0, width: Double(picture.width) * 0.485, height: Double(picture.height))) else { return }
        let half = max(r.width / 2, r.height * 0.776), high = half / 0.776, image = Image(decorative: bare, scale: 2)
        var layer = c
        layer.opacity = alpha
        layer.draw(image, in: CGRect(x: r.midX, y: 0, width: half, height: high))
        layer.translateBy(x: r.midX, y: 0)
        layer.scaleBy(x: -1, y: 1)
        layer.draw(image, in: CGRect(x: 0, y: 0, width: half, height: high))
    }

    private static func folds(_ c: GraphicsContext, _ r: CGRect, _ strength: Double) {
        let n = 7, w = r.width / CGFloat(n)
        for i in 0..<n { let box = CGRect(x: CGFloat(i) * w, y: 0, width: w + 0.5, height: r.height); c.fill(Path(box), with: .linearGradient(Gradient(colors: i % 2 == 1 ? [.black.opacity(0.34 * strength), .white.opacity(0.10 * strength)] : [.white.opacity(0.10 * strength), .black.opacity(0.42 * strength)]), startPoint: box.origin, endPoint: box.at(1, 0))) }
    }

    private static func crane(_ c: GraphicsContext, _ frame: Int, _ p: CGPoint, _ side: CGFloat, isInk: Bool, toRight: Bool) {
        guard let picture = RealmAssets.frame(isInk ? "ionia/crane-ink.heic" : "ionia/crane.heic", frame % 11, of: 11) else { return }
        var layer = c
        layer.translateBy(x: p.x, y: p.y)
        // The strip looks to the left.
        if toRight { layer.scaleBy(x: -1, y: 1) }
        layer.draw(Image(decorative: picture, scale: 2), in: CGRect(center: .zero, radius: side / 2))
    }

    private static func screenWon(_ c: GraphicsContext, _ r: CGRect, _ t: CGFloat) {
        leaf(c, r, alpha: Double(ease(t * 5)))
        // The red sun behind the flock.
        c.fill(SkinPath.circle(r.at(0.5, 0.40), r.height * 0.36 * ease(part(t, 0, 0.45))), IoniaCraft.seal.opacity(0.92))
        folds(c, r, 1.0 - 0.45 * Double(ease(t)))
        var random = SkinRandom(12)
        for i in 0..<26 {
            let begin = random.range(-0.25, 0.45), k = (t - begin) / 0.95, lane = random.unit(), size = r.height * random.range(0.16, 0.34)
            guard k > 0, k < 1.15 else { continue }
            crane(c, Int(t * 2.6 * 13) + i * 3, r.at(1.18 - 1.36 * k, 0.80 - 0.72 * lane * 0.9 - 0.20 * k + 0.04 * sin(k * 8 + CGFloat(i))), size, isInk: false, toRight: false)
        }
        if let flora = RealmAssets.picture("ionia/flora.heic") {
            let up = ease(part(t, 0.12, 0.75)), w = r.width * 0.62, h = w * 0.4
            c.draw(Image(decorative: flora, scale: 2), in: CGRect(x: r.maxX - w + 14, y: r.maxY - h * up + 6, width: w, height: h))
            var left = c
            left.translateBy(x: r.minX - 14, y: 0); left.scaleBy(x: -1, y: 1)
            left.draw(Image(decorative: flora, scale: 2), in: CGRect(x: -w, y: r.maxY - h * up + 6, width: w, height: h))
        }
    }

    private static func screenLost(_ c: GraphicsContext, _ r: CGRect, _ t: CGFloat) {
        leaf(c, r, alpha: Double(ease(t * 5)))
        c.fill(Path(r), Color(hex: 0x1A2040).opacity(0.52 * Double(ease(part(t, 0, 0.5)))))
        folds(c, r, 1)
        for i in 0..<9 { let k = part(t, CGFloat(i) * 0.05, 0.85 + CGFloat(i) * 0.05); guard k > 0, k < 1 else { continue }; crane(c, Int(t * 34) + i * 4, r.at(0.95 - 0.95 * k - CGFloat(i % 3) * 0.05, 0.62 - 0.52 * k + CGFloat(i % 4) * 0.07), r.height * (0.26 - 0.16 * k), isInk: true, toRight: false) }
        let rise = ease(part(t, 0.12, 0.95)), y = r.maxY - r.height * 0.46 * rise
        var bank = [CGPoint(x: -20, y: r.maxY + 20)]
        for i in 0...16 { let u = CGFloat(i) / 16; bank.append(CGPoint(x: r.width * (u * 1.04 - 0.02), y: y + sin(u * 7 + t * 3) * 16 + sin(u * 17 - t * 4) * 5)) }
        bank.append(CGPoint(x: r.maxX + 20, y: r.maxY + 20))
        IoniaCraft.water(c, SkinPath.polyline(bank, closed: true), CGRect(x: 0, y: y - 20, width: r.width, height: r.maxY - y + 20), seed: 3, strength: 0.7)
        for i in 0..<22 { var random = SkinRandom(40 + i); let fall = part(t, random.range(0, 0.4), 1), p = r.at(random.unit() + fall * 0.1, -0.05 + fall * random.range(0.7, 1.1)); if fall > 0 { var petal = c; petal.translateBy(x: p.x, y: p.y); petal.rotate(by: .degrees(Double(fall * 420 + CGFloat(i) * 50))); petal.fill(Path(ellipseIn: CGRect(x: -7, y: -3.4, width: 14, height: 6.8)), Color(hex: 0xF3E6F0, alpha: 0.9)) } }
    }

    // MARK: Piltover — the sun of the fair, or the lights go out

    private static func fairWon(_ c: GraphicsContext, _ r: CGRect, _ t: CGFloat) {
        let o = r.at(0.5, 0.46), far = hypot(r.width, r.height) * 0.62, n = 28, turn = t * 16
        for i in 0..<n {
            let open = ease(part(t, CGFloat(i % 7) * 0.02, 0.36 + CGFloat(i % 7) * 0.02)), a = CGFloat(i) * 360 / CGFloat(n) + turn
            c.fill(SkinPath.polyline([o, .dial(o, far * open, a), .dial(o, far * open, a + 360 / CGFloat(n) + 0.3)], closed: true), i % 2 == 0 ? PiltoverCraft.cream : (i % 4 == 1 ? PiltoverCraft.gold : PiltoverCraft.rust))
        }
        c.texture(.poster, in: Path(r), bounds: r, opacity: 0.28, mode: .multiply)
        for k in 0..<3 { let grow = ease(part(t, 0.1 + CGFloat(k) * 0.12, 0.7 + CGFloat(k) * 0.12)), R = r.height * (0.36 + 0.16 * CGFloat(k)) * grow; guard R > 1 else { continue }; c.stroke(SkinPath.polyline((0..<6).map { .dial(o, R, CGFloat($0) * 60 + 90) }, closed: true), k == 1 ? PiltoverCraft.gold : PiltoverCraft.ink, k == 1 ? 5 : 8, join: .miter) }
        if let ship = RealmAssets.picture("piltover/airship-\(["aram", "rift", "arena"][ThemeState.shared.mode.index]).heic") { let h = r.height * 0.52, x = -0.3 + 1.0 * ease(part(t, 0.1, 1)); c.draw(Image(decorative: ship, scale: 2), in: CGRect(x: r.width * x * 0.42, y: -h * 0.10, width: h * 0.75, height: h)) }
        var random = SkinRandom(21)
        let tints = [PiltoverCraft.ink, PiltoverCraft.rust, PiltoverCraft.cream, PiltoverCraft.teal]
        for i in 0..<120 { let v = random.range(0.5, 1.2), y = -0.15 + part(t, random.range(0, 0.3), 1) * v * 1.3, x = random.unit() + 0.05 * sin(t * 7 + CGFloat(i)); guard y > -0.14 else { continue }; var bit = c; bit.translateBy(x: r.width * x, y: r.height * y); bit.rotate(by: .degrees(Double(t * 900 * v + CGFloat(i) * 31))); bit.fill(Path(CGRect(x: -5, y: -3, width: 10, height: 6)), tints[i % 4]) }
    }

    private static func fairLost(_ c: GraphicsContext, _ r: CGRect, _ t: CGFloat) {
        let o = r.at(0.5, 0.46), far = hypot(r.width, r.height) * 0.62, n = 28
        for i in 0..<n {
            let out = ease(part(t, 0.08 + 0.62 * CGFloat((i * 11) % n) / CGFloat(n), 0.20 + 0.62 * CGFloat((i * 11) % n) / CGFloat(n))), a = CGFloat(i) * 360 / CGFloat(n), wedge = SkinPath.polyline([o, .dial(o, far, a), .dial(o, far, a + 360 / CGFloat(n) + 0.3)], closed: true)
            c.fill(wedge, i % 2 == 0 ? PiltoverCraft.petrol : PiltoverCraft.ink)
            c.fill(wedge, (i % 2 == 0 ? PiltoverCraft.cream : PiltoverCraft.gold).opacity(Double(1 - out) * Double(ease(t * 5))))
        }
        c.texture(.poster, in: Path(r), bounds: r, opacity: 0.20, mode: .multiply)
        c.stroke(SkinPath.polyline((0..<6).map { .dial(o, r.height * 0.46, CGFloat($0) * 60 + 90) }, closed: true), PiltoverCraft.teal.opacity(0.7), 5, join: .miter)
        // Ink runs down from the upper edge.
        var random = SkinRandom(8), x: CGFloat = 10
        while x < r.width { let w = random.range(5, 17), l = r.height * random.range(0.10, 0.52) * ease(part(t, random.range(0.2, 0.5), 1)); c.fill(Path(roundedRect: CGRect(x: x, y: -20, width: w, height: l + 20), cornerRadius: w / 2), PiltoverCraft.ink); x += random.range(26, 80) }
    }

    // MARK: Shadow Isles — the souls come home to the lantern, or the plate is scratched

    private static func plateWon(_ c: GraphicsContext, _ r: CGRect, _ t: CGFloat) {
        let lamp = r.at(0.5, 0.24), on = ease(part(t, 0.14, 0.8)), k = r.height * 0.24, swing = sin(t * 9) * 7 * (1 - t)
        c.fill(Path(r), with: .radialGradient(Gradient(colors: [IslesCraft.soul.opacity(0.62 * Double(on)), IslesCraft.soul.opacity(0.14 * Double(on)), .clear]), center: lamp, startRadius: 0, endRadius: r.width * 0.62))
        var random = SkinRandom(7)
        for i in 0..<110 {
            let begin = random.range(0.05, 0.62), way = part(t, begin, begin + 0.36), a = random.range(0, 360), d = hypot(r.width, r.height) * random.range(0.45, 0.7)
            guard way > 0, way < 1 else { continue }
            let e = way * way * (3 - 2 * way), p = CGPoint.dial(lamp, d * (1 - e), a + 110 * e)
            IslesCraft.wisp(c, p, random.range(3, 7) * (1 - e * 0.6)); if i % 9 == 0 { IslesCraft.wisp(c, p + CGPoint(x: 14, y: 9), 2) }
        }
        var hang = c
        hang.rotateAround(CGPoint(x: lamp.x, y: -40), Double(swing))
        hang.stroke(SkinPath.line(CGPoint(x: lamp.x, y: -40), CGPoint(x: lamp.x, y: lamp.y - k * 0.8)), Color(hex: 0x8E9A94), 2)
        hang.draw(RealmAssets.image("isles/lantern.heic"), in: CGRect(center: lamp, radius: k))
        // The magnesium flash.
        c.fill(Path(r), Color(hex: 0xF4FFF8).opacity(Double(max(0, 1 - abs(t - 0.09) * 11))))
    }

    private static func plateLost(_ c: GraphicsContext, _ r: CGRect, _ t: CGFloat) {
        c.fill(Path(r), with: .radialGradient(Gradient(colors: [Color(hex: 0x6B5B45, alpha: 0.75), Color(hex: 0x2A2018, alpha: 0.85), .clear]), center: r.at(0.5, 0.44), startRadius: 0, endRadius: r.width * 0.62))
        c.texture(.paper, in: Path(r), bounds: r, opacity: 0.25, mode: .multiply)
        // Somebody goes over the picture with a needle.
        var random = SkinRandom(14)
        for k in 0..<4 {
            let begin = CGFloat(k) * 0.16, on = part(t, begin + 0.06, begin + 0.40), a = [CGFloat(34), -30, 66, -58][k], n = 17, reach = r.height * 0.60
            var points: [CGPoint] = []
            for i in 0...n { let u = CGFloat(i) / CGFloat(n) * 2 - 1; points.append(CGPoint(x: u * reach * 1.25, y: (i % 2 == 0 ? -1 : 1) * reach * sqrt(max(0.08, 1 - u * u)) * random.range(0.75, 1.05))) }
            guard on > 0 else { continue }
            var turned = c
            turned.translateBy(x: r.midX, y: r.midY); turned.rotate(by: .degrees(Double(a)))
            turned.stroke(SkinPath.polyline(points).trimmedPath(from: 0, to: on), Color(hex: 0xF6ECD6, alpha: 0.80), [6, 4, 5, 3.4][k], join: .round)
        }
        c.fill(Path(r), .black.opacity(0.42 * Double(ease(part(t, 0.55, 1)))))
    }

    // MARK: Star Guardian — a page full of stickers, or a rainy one

    private static func dots(_ c: GraphicsContext, _ r: CGRect) {
        var marks = Path(), y: CGFloat = 12
        while y < r.height { var x: CGFloat = 12; while x < r.width { marks.addEllipse(in: CGRect(x: x - 0.8, y: y - 0.8, width: 1.6, height: 1.6)); x += 21 }; y += 21 }
        c.fill(marks, Color(hex: 0x8C84B8, alpha: 0.5))
    }

    private static func pageWon(_ c: GraphicsContext, _ r: CGRect, _ t: CGFloat) {
        dots(c, r)
        let o = r.at(0.5, 0.48), big = pop(part(t, 0.02, 0.32))
        for i in 0..<5 { let k = part(t, 0.05 + CGFloat(i) * 0.09, 0.62 + CGFloat(i) * 0.09); guard k > 0, k < 1 else { continue }; c.stroke(SkinPath.star(o, r.width * 0.75 * ease(k), points: 5, waist: 0.55, turn: k * 26), StarlightCraft.sweets[i % 6].opacity(Double(1 - k)), 26 * (1 - k) + 3, join: .round) }
        if big > 0 { var star = c; star.rotateAround(o, Double(t) * 24 - 14); star.opacity = 0.95; star.draw(RealmAssets.image("star/gem.heic"), in: CGRect(center: o, radius: r.height * 0.46 * big)) }
        let list: [(String, CGFloat, CGFloat, CGFloat)] = [("kiko", 0.09, 0.20, 0.27), ("saki", 0.91, 0.18, 0.25), ("cat", 0.10, 0.80, 0.24), ("shisa", 0.90, 0.80, 0.26), ("ina", 0.24, 0.09, 0.19), ("towa", 0.76, 0.08, 0.19), ("kaisa", 0.26, 0.92, 0.23), ("taliyah", 0.74, 0.92, 0.23), ("umi", 0.04, 0.50, 0.17), ("riku", 0.96, 0.50, 0.18), ("kuroshiro", 0.42, 0.06, 0.16), ("pig-up", 0.58, 0.95, 0.18), ("ran", 0.42, 0.95, 0.15), ("cat-hop", 0.59, 0.06, 0.15)]
        for (i, (name, x, y, s)) in list.enumerated() {
            let k = pop(part(t, 0.14 + CGFloat(i) * 0.042, 0.30 + CGFloat(i) * 0.042))
            guard k > 0 else { continue }
            let p = r.at(x, y), side = r.height * s * k
            var layer = c
            layer.rotateAround(p, Double([-9, 7, 5, -8, 10, -6][i % 6]) + sin(Double(t) * 12 + Double(i)) * 3)
            layer.draw(RealmAssets.image("star/\(name).heic"), in: CGRect(center: p, radius: side / 2))
        }
        var random = SkinRandom(6)
        for i in 0..<60 { let begin = random.range(0.1, 0.8), k = part(t, begin, begin + 0.16), p = r.at(random.unit(), random.unit()); if k > 0 { StarlightCraft.glint(c, p, random.range(7, 22) * sin(k * .pi), color: StarlightCraft.sweets[i % 6]) } }
    }

    private static func pageLost(_ c: GraphicsContext, _ r: CGRect, _ t: CGFloat) {
        dots(c, r)
        var random = SkinRandom(16)
        // Rain, drawn with a blue pen.
        for i in 0..<90 { let v = random.range(0.7, 1.3), y = (random.unit() + t * v * 1.4).truncatingRemainder(dividingBy: 1), p = r.at(random.unit(), y); c.stroke(SkinPath.line(p, p + CGPoint(x: -5, y: 22 * v)), StarlightCraft.cyan.opacity(0.75 * Double(ease(part(t, CGFloat(i % 9) * 0.03, 0.3)))), 2.2, cap: .round) }
        for i in 0..<14 { let k = ease(part(t, 0.08 + CGFloat(i) * 0.03, 0.4 + CGFloat(i) * 0.03)); guard k > 0 else { continue }; c.stroke(SkinPath.star(r.at(random.unit(), random.unit()), r.height * 0.05 * k, points: 5, waist: 0.54, turn: CGFloat(i) * 17), StarlightCraft.ink.opacity(0.4), 1.8, dash: [5, 5], cap: .round, join: .round) }
        // A cloud over a friend.
        for (x, name) in [(CGFloat(0.12), "pig"), (0.88, "rigel")] {
            let k = pop(part(t, 0.2, 0.42)), p = r.at(x, 0.80), side = r.height * 0.26 * k
            guard k > 0 else { continue }
            c.draw(RealmAssets.image("star/\(name).heic"), in: CGRect(center: p, radius: side / 2))
            var cloud = Path()
            for (dx, dy, q) in [(CGFloat(-0.36), CGFloat(0.02), CGFloat(0.20)), (-0.10, -0.12, 0.27), (0.20, -0.06, 0.24), (0.40, 0.04, 0.17)] { cloud.addEllipse(in: CGRect(center: p + CGPoint(x: dx * side, y: -side * 0.78 + dy * side), radius: q * side)) }
            c.stroke(cloud, StarlightCraft.ink, 5); c.fill(cloud, Color(hex: 0xD5DCF2))
        }
    }
}

/// What climbs up the edges of the window while the wins keep coming.
enum RealmStreak {
    static func climb(_ c: GraphicsContext, _ h: CGFloat, _ reach: CGFloat, _ realm: Realm, seed: Int) {
        var random = SkinRandom(seed)
        let top = h - reach
        func each(_ step: CGFloat, _ draw: (CGFloat, Int, CGFloat) -> Void) {
            var y = h - step / 2, i = 0
            // The newest one is still growing.
            while y > top - step { draw(y, i, min(1, max(0, (y - top) / step + 0.5))); y -= step; i += 1 }
        }
        switch realm {
        case .freljord:
            // More and more of them look in from outside.
            each(47) { y, i, k in
                guard k > 0.05, let poro = RealmAssets.frame("freljord/poro-\(["sit", "pant", "laugh"][i % 3]).heic", 0, of: 4) else { return }
                let side: CGFloat = 66
                var turned = c
                turned.rotateAround(CGPoint(x: 0, y: y), 66 + Double(random.range(-9, 9)))
                turned.draw(Image(decorative: poro, scale: 2), in: CGRect(x: -side / 2, y: y - side * (0.10 + 0.40 * k), width: side, height: side))
            }
        case .ionia:
            var vine: [CGPoint] = [CGPoint(x: 6, y: h + 10)]
            each(44) { y, i, _ in vine.append(CGPoint(x: i % 2 == 0 ? 11 : 4, y: max(top, y))) }
            c.stroke(SkinPath.smooth(vine), IoniaCraft.ink, 4, cap: .round); c.stroke(SkinPath.smooth(vine), Color(hex: 0x3E7A4A), 2.4, cap: .round)
            for (i, p) in vine.dropFirst().enumerated() { IoniaCraft.flower(c, p + CGPoint(x: random.range(-1, 5), y: 0), random.range(8, 12), turn: CGFloat(i) * 33, color: i % 3 == 0 ? Color(hex: 0xF2A07E) : (i % 3 == 1 ? Color(hex: 0x6F78E8) : Color(hex: 0x5CC9C2))) }
        case .piltover:
            each(26) { y, i, k in
                let ray = SkinPath.polyline([CGPoint(x: -1, y: y + 13), CGPoint(x: 13 * k, y: y + 3), CGPoint(x: 13 * k, y: y - 10), CGPoint(x: -1, y: y - 13)], closed: true)
                c.fill(ray, i % 2 == 0 ? PiltoverCraft.gold : PiltoverCraft.rust); c.stroke(ray, PiltoverCraft.ink, 1.2)
            }
        case .isles:
            c.stroke(SkinPath.line(CGPoint(x: 9, y: h), CGPoint(x: 9, y: top)), Color(hex: 0xCDBF9F, alpha: 0.8), 1.2)
            each(50) { y, _, k in IslesCraft.wisp(c, CGPoint(x: 9 + random.range(-1.5, 1.5), y: y), 5 * k) }
        case .star:
            each(33) { y, i, k in
                guard k > 0.05 else { return }
                var turned = c
                let p = CGPoint(x: 11 + random.range(-3, 3), y: y)
                turned.rotateAround(p, Double(i) * 23)
                turned.draw(RealmAssets.image("star/gem\(i % 6 == 0 ? "" : "-\(i % 6)").heic"), in: CGRect(center: p, radius: 15 * k))
            }
        }
    }
}
