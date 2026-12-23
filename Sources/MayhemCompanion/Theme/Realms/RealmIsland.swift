import SwiftUI

/// What the five regions hang from the notch: a small folding screen, a marquee of hexagons, prints drying on a line,
/// a sheet of stickers, and a plank of the bridge with a poro on it. Always one row.
enum RealmIsland {
    /// Size of one champion, the space between two, the extra space after yours, the space at the sides, above and below.
    static func measures(_ realm: Realm) -> (CGSize, CGFloat, CGFloat, CGFloat, CGFloat, CGFloat) {
        switch realm {
        case .ionia: (CGSize(width: 34, height: 46), 1, 9, 7, 7, 11)
        case .piltover: (CGSize(width: 37, height: 34), 4, 11, 21, 9, 15)
        case .isles: (CGSize(width: 34, height: 39), 7, 11, 14, 15, 7)
        case .star: (CGSize(width: 34, height: 34), 6, 11, 16, 11, 17)
        case .freljord: (CGSize(width: 34, height: 34), 6, 11, 15, 19, 15)
        }
    }

    static func back(_ c: GraphicsContext, _ plan: IslandPlan, bar: CGFloat, best: Int?, seed: Int, hooks: [CGFloat], _ realm: Realm) {
        let r = CGRect(origin: .zero, size: plan.size)
        switch realm {
        case .ionia:
            // Lacquer around the panels.
            let body = CGRect(x: 1, y: 2, width: r.width - 2, height: r.height - 4), path = Path(roundedRect: body, cornerRadius: 2)
            c.shadow(path, .black.opacity(0.6), blur: 5, y: 4)
            c.fill(path, Color(hex: 0x1B0D09))
            c.stroke(path, IoniaCraft.gold, 1)
        case .piltover:
            let path = PiltoverCraft.hexagon(CGRect(x: 0, y: 2, width: r.width, height: r.height - 3), 15)
            c.shadow(path, .black.opacity(0.6), blur: 5, y: 4)
            c.fill(path, PiltoverCraft.ink); c.stroke(path, PiltoverCraft.cream, 2)
            c.stroke(PiltoverCraft.hexagon(r.insetBy(dx: 4.4, dy: 5).offsetBy(dx: 0, dy: 0.5), 12.6), PiltoverCraft.rust, 1)
            if let best {
                var layer = c
                let f = plan.frame(best)
                layer.clip(to: PiltoverCraft.hexagon(r.insetBy(dx: 5, dy: 5.6), 12))
                for i in 0..<14 where i % 2 == 0 { layer.fill(SkinPath.polyline([f.center, .dial(f.center, 60, CGFloat(i) * 360 / 14), .dial(f.center, 60, CGFloat(i + 1) * 360 / 14)], closed: true), PiltoverCraft.gold.opacity(0.85)) }
            }
        case .isles:
            for x in hooks { c.stroke(SkinPath.line(CGPoint(x: x, y: -3), CGPoint(x: x, y: 8)), Color(hex: 0xA99C82), 1.1) }
            c.stroke(line(r.width), .black.opacity(0.7), 2.6, cap: .round)
            c.stroke(line(r.width), Color(hex: 0xCDBF9F), 1.2, cap: .round)
        case .star:
            let path = UnevenRoundedRectangle(topLeadingRadius: 6, bottomLeadingRadius: 18, bottomTrailingRadius: 18, topTrailingRadius: 6, style: .continuous).path(in: CGRect(x: 0, y: 1, width: r.width, height: r.height - 1))
            c.shadow(path, Color(hex: 0x1A1440, alpha: 0.6), blur: 5, y: 4)
            c.fill(path, .white)
            var layer = c, y: CGFloat = 7
            layer.clip(to: path)
            while y < r.maxY { var x: CGFloat = 6; while x < r.maxX { layer.fill(SkinPath.circle(CGPoint(x: x, y: y), 0.7), Color(hex: 0x8C84B8, alpha: 0.6)); x += 10 }; y += 10 }
            c.stroke(path, with: StarlightCraft.holo(r), lineWidth: 2.6)
            for (i, x) in hooks.enumerated() { StarlightCraft.washi(c, CGRect(x: x - 17, y: -5, width: 34, height: 13), seed: seed + i * 2 + 1, degrees: i == 0 ? -5 : 4) }
        case .freljord:
            for x in hooks {
                // Rope around the plank.
                c.stroke(SkinPath.line(CGPoint(x: x, y: -3), CGPoint(x: x, y: 18)), Color(hex: 0x2A1C10), 4.4)
                c.stroke(SkinPath.line(CGPoint(x: x, y: -3), CGPoint(x: x, y: 18)), Color(hex: 0xB08A5C), 2.8, dash: [3, 1.2])
            }
            let plank = CGRect(x: 2, y: 13, width: r.width - 4, height: r.height - 18), path = FreljordCraft.board(plank, seed: seed)
            FreljordCraft.icicles(c, plank, r.width > 210 ? [0.10, 0.90] : [0.88], size: 21, seed: seed)
            c.shadow(path, .black.opacity(0.65), blur: 5, y: 4)
            FreljordCraft.planks(c, path, plank, board: 200, seed: seed, calm: 0.10)
            c.rim(path, .black.opacity(0.55), width: 7, blur: 3)
            c.stroke(path, FreljordCraft.char, 1.4)
            FreljordCraft.snowCap(c, CGPoint(x: plank.minX - 1, y: plank.minY + 1), CGPoint(x: plank.maxX + 1, y: plank.minY + 1), 6, seed: seed)
            if let best { poro(c, plan.frame(best)) }
        }
        if plan.hasHeld, plan.count > 1, realm != .ionia, realm != .isles {
            let f = plan.frame(0), x = f.maxX + (plan.gap + plan.split) / 2, color = [Realm.piltover: PiltoverCraft.gold, .star: Color(hex: 0xE0357C), .freljord: Color.black.opacity(0.6)][realm] ?? .white
            c.stroke(SkinPath.line(CGPoint(x: x, y: f.minY + 3), CGPoint(x: x, y: f.maxY - 3)), color, 1.5, dash: realm == .star ? [0.1, 4] : [], cap: .round)
        }
    }

    private static func line(_ w: CGFloat) -> Path {
        var path = Path()
        path.move(to: CGPoint(x: 2, y: 6))
        path.addQuadCurve(to: CGPoint(x: w - 2, y: 6), control: CGPoint(x: w / 2, y: 12))
        return path
    }

    /// The poro sits on the edge of the plank, behind the champion it likes best.
    private static func poro(_ c: GraphicsContext, _ f: CGRect) {
        guard let frame = RealmAssets.frame("freljord/poro-pant.heic", 0, of: 4) else { return }
        let side: CGFloat = 40
        c.draw(Image(decorative: frame, scale: 2), in: CGRect(x: f.midX - side / 2, y: f.minY + 3 - side * 0.72, width: side, height: side))
    }

    static func mark(_ c: GraphicsContext, _ f: CGRect, _ realm: Realm) {
        switch realm {
        case .ionia:
            let seal = CGRect(x: f.maxX - 13, y: f.maxY - 14, width: 12, height: 12)
            c.fill(SkinPath.torn(seal, seed: 3, rough: 0.5, step: 4), IoniaCraft.seal)
            IoniaCraft.stamp(c, "ionia/emblem.png", seal.insetBy(dx: 1.4, dy: 1.4), IoniaCraft.ivory)
        case .piltover: break
        case .isles: IslesCraft.wisp(c, CGPoint(x: f.maxX - 4, y: f.minY + 9), 3.2)
        case .star: c.draw(RealmAssets.image("star/gem.heic"), in: CGRect(x: f.maxX - 11, y: f.minY - 7, width: 18, height: 17))
        case .freljord: break
        }
    }

    /// The river runs dry, a row of lights goes out, the lantern travels along the line, stars fade, an ember eats its way along the plank.
    static func time(_ c: GraphicsContext, _ plan: IslandPlan, share: CGFloat, isLate: Bool, _ realm: Realm) {
        let w = plan.size.width, h = plan.size.height
        switch realm {
        case .ionia:
            let bed = CGRect(x: 8, y: h - 10, width: w - 16, height: 4.6)
            c.fill(Path(bed), .black.opacity(0.7))
            let water = CGRect(x: bed.minX, y: bed.minY, width: max(2, bed.width * share), height: bed.height)
            if isLate { c.fill(Path(water), IoniaCraft.seal) } else { c.fill(Path(water), Color(hex: 0x3A5CC0)); c.stroke(SkinPath.line(water.at(0, 0.3), water.at(1, 0.3)), IoniaCraft.gold, 1) }
        case .piltover:
            let n = 14, step = min(13, (w - 56) / CGFloat(n - 1)), x0 = w / 2 - step * CGFloat(n - 1) / 2
            for i in 0..<n {
                let on = min(1, max(0, share * CGFloat(n) - CGFloat(i))), p = CGPoint(x: x0 + CGFloat(i) * step, y: h - 9.5), gem = SkinPath.polyline((0..<6).map { .dial(p, 3.6, CGFloat($0) * 60 + 90) }, closed: true)
                c.fill(gem, .white.opacity(0.14))
                if on > 0 { c.fill(gem, (isLate ? Color(hex: 0xF0643C) : PiltoverCraft.gold).opacity(Double(on))) }
            }
        case .isles:
            let t = max(0.02, min(0.98, share)), x = 2 + (w - 4) * t, y = 6 + 4 * 3 * t * (1 - t) * 0.5, k: CGFloat = 11
            c.fill(SkinPath.circle(CGPoint(x: x, y: y + 9), 15), with: .radialGradient(Gradient(colors: [(isLate ? Color(hex: 0xFF7A60) : IslesCraft.soul).opacity(0.65), .clear]), center: CGPoint(x: x, y: y + 9), startRadius: 0, endRadius: 15))
            c.draw(RealmAssets.image("isles/lantern.heic"), in: CGRect(x: x - k, y: y - 3, width: k * 2, height: k * 2))
        case .star:
            let n = 12, step = min(14, (w - 44) / CGFloat(n - 1)), x0 = w / 2 - step * CGFloat(n - 1) / 2
            for i in 0..<n {
                let on = share * CGFloat(n) - CGFloat(i) > 0, p = CGPoint(x: x0 + CGFloat(i) * step, y: h - 8.5)
                StarlightCraft.plump(c, p, 3.7, color: on ? (isLate ? Color(hex: 0xF25C7A) : StarlightCraft.star) : Color(hex: 0xE6E1F4), turn: CGFloat(i) * 20, line: 0.6)
            }
        case .freljord:
            let groove = CGRect(x: 14, y: h - 14, width: w - 28, height: 4.4), burnt = CGRect(x: groove.minX, y: groove.minY, width: max(3, groove.width * share), height: groove.height), end = burnt.at(1, 0.5)
            c.fill(Path(roundedRect: groove, cornerRadius: 2.2), .black.opacity(0.75))
            c.fill(Path(roundedRect: burnt, cornerRadius: 2.2), with: .linearGradient(Gradient(colors: isLate ? [Color(hex: 0x7A1408), Color(hex: 0xFF5A36)] : [Color(hex: 0x8A3A12), FreljordCraft.ember]), startPoint: burnt.origin, endPoint: burnt.at(1, 0)))
            c.fill(SkinPath.circle(end, 9), with: .radialGradient(Gradient(colors: [FreljordCraft.ember.opacity(0.9), .clear]), center: end, startRadius: 0, endRadius: 9))
            c.fill(SkinPath.circle(end, 2.4), Color(hex: 0xFFF0C0))
        }
    }

    /// How a plate with buttons is fixed to the notch.
    static func hang(_ c: GraphicsContext, _ xs: [CGFloat], gap: CGFloat, _ realm: Realm) {
        for (i, x) in xs.enumerated() {
            switch realm {
            case .ionia: c.stroke(SkinPath.line(CGPoint(x: x, y: -2), CGPoint(x: x, y: gap + 4)), Color(hex: 0x1B0D09), 4.6); c.stroke(SkinPath.line(CGPoint(x: x, y: -2), CGPoint(x: x, y: gap + 4)), IoniaCraft.gold, 1.6)
            case .piltover: let rod = CGRect(x: x - 3, y: -3, width: 6, height: gap + 6); c.fill(Path(rod), PiltoverCraft.gold); c.stroke(Path(rod), PiltoverCraft.ink, 1.1)
            case .isles: c.stroke(SkinPath.line(CGPoint(x: x, y: -3), CGPoint(x: x, y: gap + 3)), Color(hex: 0xCDBF9F), 1.3); peg(c, CGPoint(x: x, y: gap + 1))
            case .star: StarlightCraft.washi(c, CGRect(x: x - 11, y: gap - 12, width: 22, height: 14), seed: i * 2 + 1, degrees: 90)
            case .freljord: c.stroke(SkinPath.line(CGPoint(x: x, y: -3), CGPoint(x: x, y: gap + 6)), Color(hex: 0x2A1C10), 4.4); c.stroke(SkinPath.line(CGPoint(x: x, y: -3), CGPoint(x: x, y: gap + 6)), Color(hex: 0xB08A5C), 2.8, dash: [3, 1.2])
            }
        }
    }

    /// A wooden peg.
    static func peg(_ c: GraphicsContext, _ p: CGPoint) {
        let body = CGRect(x: p.x - 2.6, y: p.y - 5, width: 5.2, height: 13)
        c.fill(Path(roundedRect: body.offsetBy(dx: 0.7, dy: 1), cornerRadius: 1.2), .black.opacity(0.5))
        c.fill(Path(roundedRect: body, cornerRadius: 1.2), Color(hex: 0xC99F68)); c.stroke(Path(roundedRect: body, cornerRadius: 1.2), Color(hex: 0x5A3D1E), 0.8)
        c.stroke(SkinPath.line(CGPoint(x: body.minX, y: p.y), CGPoint(x: body.maxX, y: p.y)), Color(hex: 0x6E6E70), 1.2)
    }

    static func drop(_ realm: Realm) -> AnyTransition {
        switch realm {
        case .ionia: .modifier(active: Unfold(progress: 0), identity: Unfold(progress: 1))
        case .piltover: .modifier(active: LetDown(progress: 0), identity: LetDown(progress: 1))
        case .isles: .modifier(active: Develop(amount: 1), identity: Develop(amount: 0)).combined(with: .offset(y: -14))
        case .star: .modifier(active: SwingIn(degrees: 9, lift: -40), identity: SwingIn(degrees: 0, lift: 0)).combined(with: .scale(scale: 0.5, anchor: .top)).combined(with: .opacity)
        case .freljord: .modifier(active: SwingIn(degrees: 5, lift: -90), identity: SwingIn(degrees: 0, lift: 0))
        }
    }
}

/// A folding screen opens from the middle.
struct Unfold: ViewModifier, Animatable {
    nonisolated var progress: CGFloat
    nonisolated var animatableData: CGFloat {
        get { progress }
        set { progress = newValue }
    }

    func body(content: Content) -> some View {
        content.scaleEffect(x: max(0.02, progress), y: 0.86 + 0.14 * progress, anchor: .top).brightness(Double(1 - progress) * -0.25).opacity(progress < 0.02 ? 0 : 1)
    }
}

/// A picture that comes up in the tray: first a pale shape, then the shadows.
struct Develop: ViewModifier, Animatable {
    nonisolated var amount: CGFloat
    nonisolated var animatableData: CGFloat {
        get { amount }
        set { amount = newValue }
    }

    func body(content: Content) -> some View {
        content.brightness(Double(amount) * 0.45).contrast(1 - Double(amount) * 0.7).blur(radius: amount * 5).opacity(Double(min(1, (1 - amount) * 1.6)))
    }
}

/// One champion on the region's island.
struct RealmIslandFace: View {
    let champion: ChampionSummary?
    let size: CGSize
    let isHeld: Bool
    let isBest: Bool
    let place: Int
    let realm: Realm

    var body: some View {
        let edge: Color? = isHeld ? AppTheme.fill(AppTheme.accent) : (isBest ? AppTheme.fill(AppTheme.win) : nil)
        switch realm {
        case .ionia:
            RealmPortrait(champion: champion, framing: .bust, realm: .ionia)
                .overlay { LinearGradient(colors: place % 2 == 0 ? [.black.opacity(0.30), .clear, .white.opacity(0.10)] : [.white.opacity(0.14), .clear, .black.opacity(0.34)], startPoint: .leading, endPoint: .trailing) }
                .overlay { Rectangle().strokeBorder(isHeld ? IoniaCraft.seal : Color(hex: 0x1B0D09), lineWidth: isHeld ? 2.4 : 0.8) }
        case .piltover:
            let gem = HexagonShape()
            RealmPortrait(champion: champion, framing: .face, realm: .piltover).clipShape(gem)
                .overlay { gem.stroke(isHeld ? PiltoverCraft.rust : PiltoverCraft.cream, lineWidth: isHeld ? 3 : 1.6) }
        case .isles:
            SkinIconArt(url: champion?.iconURL).frame(width: size.width - 6, height: size.width - 6).clipped()
                .padding(EdgeInsets(top: 3, leading: 3, bottom: max(3, size.height - size.width + 3), trailing: 3))
                .background(Color(hex: 0xF1E6CE))
                .overlay { if isHeld { Canvas { c, box in IslesCraft.ring(c, CGRect(origin: .zero, size: box).insetBy(dx: 6, dy: 6), width: 1.8) }.padding(-5) } }
                .shadow(color: .black.opacity(0.6), radius: 2, x: 1, y: 2)
                .overlay(alignment: .top) { Canvas { c, box in RealmIsland.peg(c, CGPoint(x: box.width / 2, y: 8)) }.frame(width: 14, height: 18).offset(y: -9) }
                .rotationEffect(.degrees([-2, 1.2, -0.8, 2.2, -1.4][place % 5]), anchor: .top)
        case .star:
            CachedRemoteImage(url: champion?.iconURL) { StarlightCraft.lilac }.scaleEffect(1.16)
                .frame(width: size.width - 5, height: size.width - 5).clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
                .padding(2.5).background(.white, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
                .overlay { if let edge { RoundedRectangle(cornerRadius: 10, style: .continuous).strokeBorder(edge, lineWidth: 2) } }
                .shadow(color: Color(hex: 0x3A2F6E, alpha: 0.5), radius: 1.5, y: 1.4)
                .rotationEffect(.degrees([-3, 2, -1.5, 3.2, -2.2][place % 5]))
        case .freljord:
            CachedRemoteImage(url: champion?.iconURL) { Color.black }.scaleEffect(1.16)
                .frame(width: size.width, height: size.width).clipShape(Circle())
                .overlay { Circle().strokeBorder(isHeld ? FreljordCraft.red : (isBest ? Color(hex: 0xF7CE74) : Color(hex: 0xB98F4A)), lineWidth: isHeld || isBest ? 3 : 2) }
                .overlay { Circle().stroke(FreljordCraft.char, lineWidth: 1) }
        }
    }
}

/// Six sides, a corner to the left and one to the right.
struct HexagonShape: InsettableShape {
    var amount: CGFloat = 0
    func inset(by amount: CGFloat) -> HexagonShape { HexagonShape(amount: self.amount + amount) }
    func path(in rect: CGRect) -> Path { PiltoverCraft.hexagon(rect.insetBy(dx: amount, dy: amount), rect.width * 0.25) }
}
