import SwiftUI

/// Where the champions lie on the thing that hangs from the notch. Always one row: a full bench gets smaller champions, never a second line.
struct IslandPlan: Equatable {
    let skin: AppSkin
    let count: Int
    /// The first one is yours and stands a little apart.
    let hasHeld: Bool
    let slot: CGSize
    let gap: CGFloat
    let split: CGFloat
    let side: CGFloat
    let top: CGFloat
    let foot: CGFloat
    /// Win rates, for the seats of the loading screen.
    var rates: [Double] = []

    static let widest: CGFloat = 460

    init(_ skin: AppSkin, count: Int, hasHeld: Bool, rates: [Double] = []) {
        self.skin = skin
        self.count = max(1, count)
        self.hasHeld = hasHeld
        self.rates = rates
        let size: CGSize
        switch skin {
        case .stainedGlass: (size, gap, split, side, top, foot) = (CGSize(width: 31, height: 41), 6, 9, 13, 8, 15)
        case .arcana: (size, gap, split, side, top, foot) = (CGSize(width: 32, height: 42), 6, 10, 12, 17, 5)
        case .bountyBoard: (size, gap, split, side, top, foot) = (CGSize(width: 34, height: 34), 5, 11, 15, 13, 14)
        case .inGame: (size, gap, split, side, top, foot) = (CGSize(width: 34, height: 34), 5, 10, 13, 9, 15)
        case .mayhem: (size, gap, split, side, top, foot) = (CGSize(width: 34, height: 34), 5, 11, 17, 9, 14)
        case .roster: (size, gap, split, side, top, foot) = (CGSize(width: 34, height: 50), 2, 7, 0, 4, 0)
        case .ionia, .piltover, .shadowIsles, .starGuardian, .freljord:
            var measures = RealmIsland.measures(skin.realm ?? .ionia)
            // A very full bench moves closer together before the champions get too small.
            if count > 13 { measures.1 = min(measures.1, 5) }
            (size, gap, split, side, top, foot) = measures
        }
        let n = CGFloat(self.count), around = side * 2 + gap * (n - 1) + (hasHeld && count > 1 ? split : 0)
        let scale = min(1, (Self.widest - around) / (size.width * n))
        slot = CGSize(width: (size.width * scale).rounded(.down), height: (size.height * max(scale, 0.7)).rounded(.down))
    }

    var size: CGSize {
        let n = CGFloat(count)
        return CGSize(width: side * 2 + slot.width * n + gap * (n - 1) + (hasHeld && count > 1 ? split : 0), height: top + slot.height + foot)
    }

    /// The box of one champion. Seats are as long as their champion wins, between two thirds and all of the height.
    func frame(_ i: Int) -> CGRect {
        let x = side + CGFloat(i) * (slot.width + gap) + (hasHeld && i > 0 ? split : 0)
        var h = slot.height
        if skin == .roster, rates.indices.contains(i) { h = (h * (0.66 + 0.34 * CGFloat(min(1, max(0, (rates[i] - 42) / 18))))).rounded() }
        return CGRect(x: x, y: top, width: slot.width, height: h)
    }
}

/// What hangs from the notch in each skin: a stone arcade, a rod with cards, a plank on chains, the ability bar, a strip of tape, a row of seats.
enum IslandCraft {
    /// Room for shadows and for what sticks out.
    static let bleed: CGFloat = 14

    /// Everything behind the champions. `bar` is how wide the black part above is.
    static func back(_ c: GraphicsContext, _ plan: IslandPlan, bar: CGFloat, best: Int?, seed: Int) {
        let r = CGRect(origin: .zero, size: plan.size)
        switch plan.skin {
        case .stainedGlass:
            // A piece of the church wall with one window for everybody.
            let wall = UnevenRoundedRectangle(bottomLeadingRadius: 9, bottomTrailingRadius: 9, style: .circular).path(in: r)
            c.shadow(wall, .black.opacity(0.55), blur: 6, y: 4)
            c.fill(wall, Color(hex: 0x38322A))
            c.texture(.stone, in: wall, bounds: r, opacity: 0.9, seed: seed)
            c.rim(wall, .black.opacity(0.5), width: 9, blur: 4)
            c.stroke(wall, GlassCraft.stoneLight, 1.2)
            for i in 0..<plan.count {
                let window = SkinPath.lancet(plan.frame(i), curve: 0.72)
                if i == best {
                    // The sun stands behind this one.
                    c.fill(SkinPath.circle(plan.frame(i).center, plan.slot.height * 0.78), with: .radialGradient(Gradient(colors: [Color(hex: 0xFFD873, alpha: 0.85), .clear]), center: plan.frame(i).center, startRadius: plan.slot.width * 0.4, endRadius: plan.slot.height * 0.78))
                }
                c.stroke(window, GlassCraft.stoneLight, 6, join: .round)
                c.stroke(window, GlassCraft.stoneCut, 4, join: .round)
            }
        case .arcana:
            rod(c, r.width, bar: bar)
            for i in 0..<plan.count {
                let f = plan.frame(i)
                c.stroke(SkinPath.line(CGPoint(x: f.midX, y: 8), CGPoint(x: f.midX, y: f.minY + 3)), ArcanaCraft.ink, 2.6)
                c.stroke(SkinPath.line(CGPoint(x: f.midX, y: 8), CGPoint(x: f.midX, y: f.minY + 3)), ArcanaCraft.gold, 1.3)
            }
        case .bountyBoard:
            let plank = CGRect(x: 0, y: 7, width: r.width, height: r.height - 7)
            chains(c, r.width, bar: bar, to: plank.minY + 5)
            let path = SkinPath.torn(plank, seed: seed, rough: 0.7, step: 16)
            c.shadow(path, .black.opacity(0.6), blur: 5, x: 1, y: 5)
            c.fill(path, Color(hex: 0x4A3A26))
            c.texture(.wood, in: path, bounds: plank, opacity: 0.9, seed: seed)
            c.fill(path, Color(hex: 0x6B4520, alpha: 0.30))
            c.rim(path, .black.opacity(0.6), width: 8, blur: 3)
            c.stroke(path, Color(hex: 0x1A130B), 1.4)
            for x in hooks(r.width, bar: bar) { BountyCraft.nail(c, CGPoint(x: x, y: plank.minY + 5), 2.6) }
        case .inGame:
            let path = SkinPath.polyline([
                CGPoint(x: 0, y: 1), CGPoint(x: r.maxX, y: 1), CGPoint(x: r.maxX, y: r.maxY - 11), CGPoint(x: r.maxX - 11, y: r.maxY), CGPoint(x: 11, y: r.maxY), CGPoint(x: 0, y: r.maxY - 11)
            ], closed: true)
            HudCraft.frame(c, path, r, metal: 2, seed: seed)
            for i in 0..<plan.count {
                let socket = SkinPath.cut(plan.frame(i).insetBy(dx: -1.6, dy: -1.6), 4)
                c.fill(socket, .black.opacity(0.7))
            }
        case .mayhem:
            var tilted = c
            tilted.translateBy(x: r.midX, y: r.midY)
            tilted.rotate(by: .degrees(-0.7))
            tilted.translateBy(x: -r.midX, y: -r.midY)
            MayhemCraft.tape(tilted, CGRect(x: 0, y: 3, width: r.width, height: r.height - 5), MayhemCraft.ink, seed: seed)
            // Two strips hold it to the notch.
            for (x, color, turn) in [(r.width * 0.16, MayhemCraft.yellow, -9.0), (r.width * 0.86, MayhemCraft.cyan, 7.0)] {
                var strip = c
                strip.translateBy(x: x, y: 3)
                strip.rotate(by: .degrees(turn + 90))
                MayhemCraft.tape(strip, CGRect(x: -9, y: -6, width: 18, height: 12), color, seed: seed + Int(turn), shadow: false)
            }
        case .roster:
            for i in 0..<plan.count { c.shadow(Path(plan.frame(i)), .black.opacity(0.45), blur: 3, y: 2) }
        case .ionia, .piltover, .shadowIsles, .starGuardian, .freljord:
            if let realm = plan.skin.realm { RealmIsland.back(c, plan, bar: bar, best: best, seed: seed, hooks: hooks(r.width, bar: bar), realm) }
        }
        if plan.hasHeld, plan.count > 1, plan.skin == .inGame || plan.skin == .bountyBoard {
            let x = plan.frame(0).maxX + (plan.gap + plan.split) / 2, f = plan.frame(0)
            c.stroke(SkinPath.line(CGPoint(x: x, y: f.minY + 2), CGPoint(x: x, y: f.maxY - 2)), plan.skin == .inGame ? Color(hex: 0x8A6535) : Color(hex: 0x120C06), 1.4)
        }
    }

    /// Points at the best of them, in front of the pictures.
    static func mark(_ c: GraphicsContext, _ plan: IslandPlan, best: Int) {
        let f = plan.frame(best)
        switch plan.skin {
        case .stainedGlass:
            let boss = SkinPath.diamond(CGPoint(x: f.midX, y: f.minY), 5, 5)
            c.fill(boss, Color(hex: 0xFFD873))
            c.stroke(boss, GlassCraft.lead, 1.5)
        case .arcana:
            let p = CGPoint(x: f.midX, y: f.maxY - 1), star = SkinPath.star(p, 8)
            c.fill(star, ArcanaCraft.gold)
            c.stroke(star, ArcanaCraft.ink, 1.2, join: .round)
        case .bountyBoard:
            let p = CGPoint(x: f.maxX - 4, y: f.maxY - 5), star = SkinPath.star(p, 7.5, points: 5, waist: 0.45)
            c.stroke(star, BountyCraft.paper, 3, join: .round)
            c.fill(star, BountyCraft.red)
        case .inGame:
            // The button that levels an ability.
            let box = CGRect(x: f.midX - 7.5, y: f.minY - 7, width: 15, height: 11), path = SkinPath.cut(box, 2.5)
            c.fill(path, Color(hex: 0x7A5614))
            c.stroke(path, HudCraft.key, 3)
            c.stroke(path, with: HudCraft.bronze(box, lit: true), lineWidth: 1.4)
            c.fill(SkinPath.polyline([CGPoint(x: box.midX, y: box.minY + 2.6), CGPoint(x: box.midX + 4, y: box.maxY - 3), CGPoint(x: box.midX - 4, y: box.maxY - 3)], closed: true), Color(hex: 0xFFF1C9))
        case .mayhem:
            MayhemCraft.loop(c, f.center, f.width * 0.62, f.height * 0.60, 2.6, MayhemCraft.pink, turns: 1.4, seed: best + 5)
        case .roster:
            c.fill(SkinPath.polyline([CGPoint(x: f.midX - 6, y: f.maxY + 8), CGPoint(x: f.midX + 6, y: f.maxY + 8), CGPoint(x: f.midX, y: f.maxY + 2)], closed: true), RosterCraft.gold)
        case .ionia, .piltover, .shadowIsles, .starGuardian, .freljord:
            if let realm = plan.skin.realm { RealmIsland.mark(c, f, realm) }
        }
    }

    /// The time that is left: panes that go dark, the sun crossing the rod, coins being spent, a health bar, a burning fuse, the loading bar.
    static func time(_ c: GraphicsContext, _ plan: IslandPlan, share: CGFloat, isLate: Bool) {
        let w = plan.size.width, h = plan.size.height, share = min(1, max(0, share))
        switch plan.skin {
        case .stainedGlass:
            let strip = CGRect(x: 13, y: h - 10, width: w - 26, height: 5), n = max(8, Int(strip.width / 14)), step = strip.width / CGFloat(n)
            for i in 0..<n {
                let pane = Path(CGRect(x: strip.minX + CGFloat(i) * step, y: strip.minY, width: step, height: strip.height)), lit = min(1, max(0, share * CGFloat(n) - CGFloat(i)))
                c.fill(pane, GlassCraft.night)
                c.fill(pane, (isLate ? Color(hex: 0xE2474C) : Color(hex: 0xF0B429)).opacity(lit))
                c.stroke(pane, GlassCraft.lead, 1.4)
            }
        case .arcana:
            let p = CGPoint(x: 14 + (w - 28) * (1 - share), y: 8)
            if isLate { ArcanaCraft.moon(c, CGPoint(x: p.x + 2, y: p.y), 7, color: ArcanaCraft.cream, line: 1.1) } else { ArcanaCraft.sun(c, p, 9, face: false, line: 0.9) }
        case .bountyBoard:
            let n = 12, step = min(15, (w - 34) / CGFloat(n - 1)), x0 = w / 2 - step * CGFloat(n - 1) / 2
            for i in 0..<n {
                let p = CGPoint(x: x0 + CGFloat(i) * step, y: h - 7), isThere = CGFloat(i) < (share * CGFloat(n)).rounded(.up)
                c.fill(SkinPath.circle(p, 2.9), Color(hex: 0x120C06, alpha: 0.75))
                guard isThere else { continue }
                c.fill(SkinPath.circle(p, 2.7), isLate ? Color(hex: 0xD8452F) : Color(hex: 0xEBC05C))
                c.stroke(SkinPath.circle(p, 2.7), Color(hex: 0x4E330A), 0.8)
            }
        case .inGame:
            HudCraft.bar(c, CGRect(x: 16, y: h - 9.5, width: w - 32, height: 4), [MeterPart(share: share, color: isLate ? AppTheme.loss : AppTheme.ally)])
        case .mayhem:
            let y = h - 8, start: CGFloat = 20, end = start + (w - 44) * share
            c.stroke(SkinPath.freehand(CGPoint(x: start, y: y), CGPoint(x: max(start + 2, end), y: y - 1), seed: 4, wobble: 0.7), isLate ? MayhemCraft.pink : MayhemCraft.white, 2.4, cap: .round)
            MayhemCraft.bomb(c, CGPoint(x: start - 7, y: y), 5.5, face: false)
            c.stroke(SkinPath.circle(CGPoint(x: start - 7, y: y), 5.5), MayhemCraft.white, 1)
            MayhemCraft.spark(c, CGPoint(x: end + 4, y: y - 1), 6)
        case .roster:
            c.fill(Path(CGRect(x: 0, y: 0, width: w, height: 3)), RosterCraft.navy)
            c.fill(Path(CGRect(x: 0, y: 0, width: w * share, height: 3)), isLate ? Color(hex: 0xE0523F) : RosterCraft.gold)
        case .ionia, .piltover, .shadowIsles, .starGuardian, .freljord:
            if let realm = plan.skin.realm { RealmIsland.time(c, plan, share: share, isLate: isLate, realm) }
        }
    }

    /// How a plate with buttons on it is fixed to the notch.
    static func hang(_ c: GraphicsContext, _ skin: AppSkin, _ width: CGFloat, bar: CGFloat, gap: CGFloat) {
        switch skin {
        case .stainedGlass:
            for x in hooks(width, bar: bar) {
                c.stroke(SkinPath.line(CGPoint(x: x, y: -2), CGPoint(x: x, y: gap + 2)), GlassCraft.stoneLight, 7)
                c.stroke(SkinPath.line(CGPoint(x: x, y: -2), CGPoint(x: x, y: gap + 2)), GlassCraft.lead, 3.4)
            }
        case .arcana:
            for x in hooks(width, bar: bar) {
                c.stroke(SkinPath.line(CGPoint(x: x, y: -2), CGPoint(x: x, y: gap + 3)), ArcanaCraft.ink, 3)
                c.stroke(SkinPath.line(CGPoint(x: x, y: -2), CGPoint(x: x, y: gap + 3)), ArcanaCraft.gold, 1.6)
            }
        case .bountyBoard: chains(c, width, bar: bar, to: gap + 4)
        case .mayhem:
            for (x, color, turn) in zip3(hooks(width, bar: bar), [MayhemCraft.yellow, MayhemCraft.cyan], [82.0, 97.0]) {
                var strip = c
                strip.translateBy(x: x, y: gap - 5)
                strip.rotate(by: .degrees(turn))
                MayhemCraft.tape(strip, CGRect(x: -9, y: -8, width: 18, height: 16), color, seed: Int(turn))
            }
        case .ionia, .piltover, .shadowIsles, .starGuardian, .freljord:
            if let realm = skin.realm { RealmIsland.hang(c, hooks(width, bar: bar), gap: gap, realm) }
        case .inGame, .roster: break
        }
    }

    private static func zip3(_ a: [CGFloat], _ b: [Color], _ c: [Double]) -> [(CGFloat, Color, Double)] { a.indices.map { (a[$0], b[$0], c[$0]) } }

    /// Two places under the black bar, however narrow the thing below it is.
    private static func hooks(_ width: CGFloat, bar: CGFloat) -> [CGFloat] {
        let reach = max(8, min(bar / 2 - 16, width / 2 - 14))
        return [width / 2 - reach, width / 2 + reach]
    }

    private static func chains(_ c: GraphicsContext, _ width: CGFloat, bar: CGFloat, to end: CGFloat) {
        for x in hooks(width, bar: bar) {
            var y: CGFloat = -2, isFlat = false
            while y < end {
                let link = Path(ellipseIn: CGRect(x: x - (isFlat ? 1.1 : 2.4), y: y, width: isFlat ? 2.2 : 4.8, height: 6))
                c.stroke(link, Color(hex: 0x14110D), 2.8)
                c.stroke(link, Color(hex: 0x8E8874), 1.3)
                y += 4
                isFlat.toggle()
            }
        }
    }

    /// The golden rod the cards hang from.
    private static func rod(_ c: GraphicsContext, _ width: CGFloat, bar: CGFloat) {
        for x in hooks(width, bar: bar) {
            c.stroke(SkinPath.line(CGPoint(x: x, y: -2), CGPoint(x: x, y: 8)), ArcanaCraft.ink, 3.4)
            c.stroke(SkinPath.line(CGPoint(x: x, y: -2), CGPoint(x: x, y: 8)), ArcanaCraft.gold, 1.8)
        }
        let a = CGPoint(x: 3, y: 8), b = CGPoint(x: width - 3, y: 8)
        c.shadow(SkinPath.line(a, b).strokedPath(StrokeStyle(lineWidth: 4)), .black.opacity(0.5), blur: 3, y: 3)
        c.stroke(SkinPath.line(a, b), ArcanaCraft.ink, 5, cap: .round)
        c.stroke(SkinPath.line(a, b), ArcanaCraft.gold, 2.8, cap: .round)
        for p in [a, b] {
            c.fill(SkinPath.star(p, 6), ArcanaCraft.gold)
            c.stroke(SkinPath.star(p, 6), ArcanaCraft.ink, 1, join: .round)
        }
    }
}

/// One champion on the island.
struct IslandFace: View {
    let champion: ChampionSummary?
    let size: CGSize
    let isHeld: Bool
    let isBest: Bool
    let place: Int

    var body: some View {
        let skin = AppTheme.skin
        Group {
            switch skin {
            case .stainedGlass:
                let window = LancetShape()
                ZStack {
                    GlassCraft.night
                    art
                }
                .clipShape(window)
                .overlay { window.stroke(isHeld ? Color(hex: 0xF0B429) : (isBest ? Color(hex: 0x8DB8FF) : GlassCraft.stoneLight), lineWidth: isHeld || isBest ? 4 : 0) }
                .overlay { window.stroke(GlassCraft.lead, lineWidth: 1.8) }
            case .arcana:
                ZStack {
                    RoundedRectangle(cornerRadius: 3.5).fill(ArcanaCraft.cream)
                    art.clipShape(Rectangle().inset(by: 3))
                    Rectangle().inset(by: 3).stroke(isHeld ? ArcanaCraft.gold : ArcanaCraft.ink, lineWidth: isHeld ? 2.4 : 1.1)
                }
                .clipShape(RoundedRectangle(cornerRadius: 3.5))
                .overlay { RoundedRectangle(cornerRadius: 3.5).stroke(ArcanaCraft.ink, lineWidth: 1) }
                .shadow(color: .black.opacity(0.45), radius: 2, x: 1, y: 2)
                .rotationEffect(.degrees([-2.2, 1.4, -0.8, 2.0, -1.5, 0.9][place % 6]), anchor: .top)
            case .roster:
                ZStack(alignment: .bottom) {
                    RosterCraft.navy
                    art
                    Rectangle().fill(isHeld || isBest ? RosterCraft.gold : RosterCraft.navy).frame(height: 3)
                }
                .clipped()
            case .ionia, .piltover, .shadowIsles, .starGuardian, .freljord:
                RealmIslandFace(champion: champion, size: size, isHeld: isHeld, isBest: isBest, place: place, realm: skin.realm ?? .ionia)
            case .bountyBoard, .inGame, .mayhem:
                ChampionAvatarView(champion: champion, size: size.width, borderColor: isHeld ? AppTheme.accent : (isBest && skin == .inGame ? AppTheme.win : nil))
            }
        }
        .frame(width: size.width, height: size.height)
    }

    /// The square icon, cut to the narrower shape.
    private var art: some View {
        SkinIconArt(url: champion?.iconURL)
            .frame(width: max(size.width, size.height), height: max(size.width, size.height))
            .frame(width: size.width, height: size.height)
            .clipped()
    }
}

extension AppSkin {
    /// How the island comes out of the notch and goes back into it.
    var islandDrop: AnyTransition {
        switch self {
        case .stainedGlass: return .offset(y: -30).combined(with: .opacity).combined(with: .modifier(active: LightThrough(amount: 1), identity: LightThrough(amount: 0)))
        case .arcana: return .modifier(active: CardTurn(degrees: -88, anchor: .top), identity: CardTurn(degrees: 0, anchor: .top)).combined(with: .opacity)
        case .bountyBoard: return .modifier(active: SwingIn(degrees: -3, lift: -90), identity: SwingIn(degrees: 0, lift: 0))
        case .inGame: return .scale(scale: 0.4, anchor: .top).combined(with: .opacity)
        case .mayhem: return .modifier(active: SwingIn(degrees: 8, lift: -70), identity: SwingIn(degrees: 0, lift: 0)).combined(with: .scale(scale: 1.2, anchor: .top))
        case .roster: return .modifier(active: LetDown(progress: 0), identity: LetDown(progress: 1))
        case .ionia, .piltover, .shadowIsles, .starGuardian, .freljord: return RealmIsland.drop(realm ?? .ionia)
        }
    }
}

/// Seats come down one after the other.
struct LetDown: ViewModifier, Animatable {
    nonisolated var progress: CGFloat
    nonisolated var animatableData: CGFloat {
        get { progress }
        set { progress = newValue }
    }

    func body(content: Content) -> some View { content.clipShape(Curtain(progress: progress)) }

    private struct Curtain: Shape {
        let progress: CGFloat
        func path(in r: CGRect) -> Path {
            guard progress < 0.999 else { return Path(r.insetBy(dx: -20, dy: -20)) }
            var path = Path()
            let n = 10, w = r.width / CGFloat(n)
            for i in 0..<n {
                let t = min(1, max(0, progress * 1.8 - CGFloat(i) / CGFloat(n) * 0.8))
                path.addRect(CGRect(x: r.minX + CGFloat(i) * w, y: r.minY, width: w + 0.5, height: r.height * t))
            }
            return path
        }
    }
}
