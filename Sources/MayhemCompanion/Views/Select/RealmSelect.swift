import InkEngine
import SwiftUI

/// Champion select in the five regions, in the same world the hub shows. What you hold stands where the next champion usually stands;
/// the bench waits in front of it: poros around the fire, fans on the gold screen, prints on the velvet, stickers on the page, tickets of the fair.
struct RealmSelect: View {
    let facts: SelectFacts
    let room: CGSize
    @Environment(AppState.self) private var app
    @State private var opened: CGFloat = 1
    /// How tall the words at the top turned out.
    @State private var spoken: CGFloat = 0

    private var realm: Realm { AppTheme.skin.realm ?? .ionia }

    var body: some View {
        RealmScene(room: room) { world, plan in
            let w = plan.window.width - plan.insets.trailing, s = world.scale, top = plan.insets.top, isWide = plan.window.width >= HubStage.wideFrom, margin = world.type(40, least: 18)
            let low = plan.window.height - plan.insets.bottom, count = facts.options.count, perRow = count <= (isWide ? 10 : 8) ? max(1, count) : (count + 1) / 2, rows = count > perRow ? 2 : 1
            let bench = CGRect(x: margin, y: 0, width: w - margin * 2, height: min((low - top) * (rows == 2 ? 0.50 : 0.36), (rows == 2 ? 400 : 270) * max(0.8, s))), benchTop = low - bench.height - 10
            let held = facts.held.flatMap { app.staticData.championsById[$0.id] }
            let wished = FigureStand(FigureStore.shared.shape(held), face: CGPoint(x: w * 0.79, y: top + max(74, 150 * s)), size: 96 * s, low: max(300, (benchTop - top) * 1.02), high: max(420, 690 * s), within: w * 0.50...w * 1.02), ceiling = CGPoint(x: wished.face.midX, y: top + 6)
            // It ends where the bench begins, so that nothing dark lies behind the names.
            let stand = wished.scaled(min(1, max(0.5, (benchTop + 22 * s - ceiling.y) / max(1, wished.body.maxY - ceiling.y))), around: ceiling)

            // The better one on the bench stands across from the one in hand, below the words, and the clock runs between the two.
            let across = isWide ? rival(stand, w, from: top + 12 + max(spoken, 120 * s) + 14 * s, to: benchTop + 16 * s, left: margin * 0.5, right: realm == .freljord ? world.at(Campfire.place.x, 0).x - 76 * s : w) : nil, dial: CGFloat = isWide ? 70 : 48
            // At the camp it hangs over the fire, where the pot is.
            let clock = realm == .freljord && isWide ? world.at(Campfire.place.x, 506) : across.map { CGPoint(x: ($0.body.maxX + (stand.reach(benchTop - dial * 2.4, benchTop)?.lowerBound ?? w * 0.75)) / 2, y: benchTop - dial * 1.3) } ?? CGPoint(x: margin + (isWide ? 72 : 50), y: benchTop - (isWide ? 84 : 60))

            backdrop(plan, w, benchTop)
            if let across, let best = facts.best {
                Cutout(champion: app.staticData.championsById[best.id], look: realm == .freljord ? .frozen : realm.look, stand: across, inks: facts.mode.index, fade: realm == .star ? 0 : 0.30)
                    .opacity(realm == .isles ? 0.72 : 1)
                    .modifier(StaggerIn(progress: opened, order: 0.1, offset: CGSize(width: -70, height: 0)))
                    .id(best.id).transition(.opacity)
            }
            if let held { Cutout(champion: held, look: realm.look, stand: stand, inks: facts.mode.index, fade: 0.34).modifier(StaggerIn(progress: opened, order: 0, offset: CGSize(width: 70, height: 0))) }
            words(world, isWide).onGeometryChange(for: CGFloat.self) { $0.size.height } action: { spoken = $0 }.from(margin, top + (isWide ? 12 : 4), width: max(w * 0.34, min(w * 0.55, 620 * max(1, s), (stand.reach(top, top + 190 * s)?.lowerBound ?? w) - margin - 14)))
            SelectCountdown(facts: facts) { reading, share, isUrgent in RealmClock(reading: reading, share: share, isUrgent: isUrgent) }
                .geometryGroup().inBox(CGRect(center: clock, radius: dial))
            caption(world, stand, w, benchTop)
            VStack(spacing: 6) {
                if facts.options.isEmpty { EmptyStage(facts.headline(app), message: facts.sentences(app)) }
                ForEach(0..<rows, id: \.self) { r in
                    let row = Array(facts.options.dropFirst(r * perRow).prefix(perRow))
                    HStack(alignment: .bottom, spacing: isWide ? 8 : 4) {
                        ForEach(Array(row.enumerated()), id: \.element.id) { i, option in
                            SelectButton(option: option, canSwap: facts.canSwap) {
                                BenchPlace(champion: app.staticData.championsById[option.id], name: app.championName(option.id), value: option.value, note: option.note, color: option.color, isLead: option.id == facts.best?.id, isCard: option.isCard, isWarm: option.isStrong, seed: i + r * perRow, isWide: isWide)
                            }
                            .frame(maxWidth: perRow < 4 ? 210 : 178)
                            .modifier(StaggerIn(progress: opened, order: CGFloat(i + r * perRow) / CGFloat(max(1, count)), offset: CGSize(width: 0, height: 70), degrees: realm == .star ? 14 : 0, share: 0.4, anchor: .bottom))
                        }
                    }
                    .frame(maxWidth: .infinity)
                }
            }
            .animation(AppTheme.skin.arrive, value: facts.options.map(\.id))
            .frame(width: bench.width, height: bench.height, alignment: .bottom)
            .offset(x: bench.minX, y: benchTop)
        }
        .modifier(OpeningClock(progress: $opened, animation: .easeOut(duration: 0.95)))
    }

    /// As large as the room between the words, the bench and the champion in hand allows. Nil when it would only be a small picture.
    private func rival(_ held: FigureStand, _ w: CGFloat, from top: CGFloat, to foot: CGFloat, left: CGFloat, right most: CGFloat) -> FigureStand? {
        guard let best = facts.best, facts.held != nil, let champion = app.staticData.championsById[best.id], foot - top > 180 else { return nil }
        let right = min(most, (held.reach(top, foot)?.lowerBound ?? w * 0.6) - 60), h = foot - top, clock: CGFloat = most < w ? 0 : 90
        guard right - left > 200 else { return nil }
        let stand = FigureStand(FigureStore.shared.shape(champion), face: .zero, size: 1, low: h, high: h, within: left...right, over: 1)
        return stand.moved(min(max((left + right - clock) / 2, left + stand.body.width / 2), right - stand.body.width / 2) - stand.body.midX, foot - stand.body.maxY)
    }

    /// Something calmer to read on, and a ground for the row in front.
    @ViewBuilder private func backdrop(_ plan: RealmPlan, _ w: CGFloat, _ benchTop: CGFloat) -> some View {
        switch realm {
        case .freljord: LinearGradient(colors: [Color(hex: 0x0A1430, alpha: 0), Color(hex: 0x0A1430, alpha: 0.62)], startPoint: .top, endPoint: .bottom).inBox(CGRect(x: 0, y: benchTop - 60, width: plan.window.width, height: plan.window.height - benchTop + 60)).allowsHitTesting(false)
        case .ionia, .isles, .star, .piltover: EmptyView()
        }
    }

    private func words(_ world: RealmWorld, _ isWide: Bool) -> some View {
        let lead = world.type(34, least: 23), body = world.type(17, least: 13.5)
        return VStack(alignment: .leading, spacing: body * 0.45) {
            Text(facts.headline(app)).font(AppTheme.title(lead)).lineLimit(2).minimumScaleFactor(0.6)
            Text(facts.sentences(app)).font(AppTheme.font(body, .semibold)).lineLimit(isWide ? 4 : 3).minimumScaleFactor(0.85)
            if facts.coverage != nil { Text("\(facts.advice): \(facts.damageLine).").font(AppTheme.font(body * 0.92)).lineLimit(2).minimumScaleFactor(0.85) }
            SelectActions(facts: facts).padding(.top, body * 0.5)
        }
        .foregroundStyle(AppTheme.inkPrimary)
        .modifier(RealmReadable(realm: realm))
        .modifier(StaggerIn(progress: opened, order: 0.3, offset: CGSize(width: -40, height: 0)))
    }

    /// Who is in hand, next to the figure.
    @ViewBuilder private func caption(_ world: RealmWorld, _ stand: FigureStand, _ w: CGFloat, _ benchTop: CGFloat) -> some View {
        if let option = facts.held {
            let body = world.type(15, least: 12), width: CGFloat = 260 * max(0.8, world.scale), y = benchTop - body * 5.6
            VStack(alignment: .trailing, spacing: 1) {
                Text(facts.heldCaption).font(AppTheme.font(body, .semibold))
                Text(app.championName(option.id)).font(AppTheme.title(body * 1.75)).lineLimit(1).minimumScaleFactor(0.5)
                Text(option.pick.games > 0 ? "\(option.value) won, \(option.pick.record)" : "\(option.value) \(option.note)").font(AppTheme.font(body, .semibold)).lineLimit(1).minimumScaleFactor(0.7)
            }
            .foregroundStyle(AppTheme.inkPrimary)
            .modifier(NameCard())
            .from(w - width - 14, y - 12, width: width, alignment: .topTrailing)
        }
    }
}

/// A few words on a small card of the region's material, where a figure stands behind them.
struct NameCard: ViewModifier {
    func body(content: Content) -> some View {
        content.padding(EdgeInsets(top: 9, leading: 15, bottom: 8, trailing: 15))
            .background { SkinMaterial(spec: PlateSpec(kind: .panel, onGround: true, seed: 6)) }
            .environment(\.colorScheme, AppTheme.skin.panelScheme)
    }
}

extension Realm {
    /// How the champion to look at is shown.
    var look: FigureLook {
        switch self {
        case .ionia: .pigment
        case .piltover: .stencil
        case .isles: .silver
        case .star: .foil
        case .freljord: .fireside
        }
    }
}

/// Lettering straight on the picture of a region.
struct RealmReadable: ViewModifier {
    let realm: Realm
    func body(content: Content) -> some View {
        switch realm {
        case .freljord: content.night()
        case .piltover: content.shadow(color: PiltoverCraft.ink.opacity(0.9), radius: 1.5, y: 1).shadow(color: PiltoverCraft.ink.opacity(0.6), radius: 8)
        case .isles: content.shadow(color: .black.opacity(0.9), radius: 3, y: 1)
        case .ionia: content.shadow(color: IoniaCraft.gold.opacity(0.9), radius: 5)
        case .star: content.shadow(color: .white, radius: 3)
        }
    }
}

/// Somebody on the bench, or on one of the two teams, as the region sets them out.
struct BenchPlace: View {
    let champion: ChampionSummary?
    let name: String
    let value: String
    let note: String
    let color: Color
    var isLead = false
    var isCard = false
    var isWarm = true
    let seed: Int
    let isWide: Bool
    @State private var isHovered = false

    var body: some View {
        let realm = AppTheme.skin.realm ?? .ionia
        VStack(spacing: isWide ? 3 : 1) {
            GeometryReader { geo in picture(realm, geo.size) }
            VStack(spacing: 0) {
                Text(name).font(AppTheme.title(isWide ? 15.5 : 13)).foregroundStyle(isLead ? AppTheme.accent : AppTheme.inkPrimary)
                Text(value).font(AppTheme.font(isWide ? 15 : 13, .bold)).foregroundStyle(color)
                if isWide { Text(note).font(AppTheme.font(12)).foregroundStyle(AppTheme.inkSecondary) }
            }
            .lineLimit(1)
            .minimumScaleFactor(0.5)
            .modifier(RealmReadable(realm: realm))
        }
        .onHover { isHovered = $0 }
    }

    @ViewBuilder private func picture(_ realm: Realm, _ size: CGSize) -> some View {
        let w = size.width, h = size.height, k = min(w, h * 1.05)
        ZStack(alignment: .bottom) {
            switch realm {
            case .freljord:
                // The feet are at 72 percent of the strip, the medal hangs at them.
                let side = min(w * 1.46, h / 0.82), medal = side * 0.31
                if isLead { Ellipse().fill(RadialGradient(colors: [FreljordCraft.ember.opacity(0.75), .clear], center: .center, startRadius: 0, endRadius: side * 0.55)).frame(width: side * 1.1, height: side * 0.42) }
                Ellipse().fill(RadialGradient(colors: [.black.opacity(0.6), .clear], center: .center, startRadius: 0, endRadius: side * 0.34)).frame(width: side * 0.74, height: side * 0.17).offset(y: -side * 0.06)
                Sprite(strip: PoroSeat.strip(isWarm || isLead, seed, jumps: isLead || isHovered), isFlipped: seed % 2 == 1, seed: seed * 5 + 1).frame(width: side, height: side).offset(y: side * 0.13)
                CachedRemoteImage(url: champion?.iconURL) { Color.black }.scaleEffect(1.16).frame(width: medal, height: medal).clipShape(Circle())
                    .overlay { Circle().strokeBorder(isLead ? Color(hex: 0xFFD37C) : (isCard ? AppTheme.fill(AppTheme.win) : Color(hex: 0xC79A4E)), lineWidth: max(2, medal * 0.07)) }
                    .shadow(color: .black.opacity(0.6), radius: 3, y: 2)
            case .ionia:
                // A painted fan.
                let fan = FanShape()
                RealmPortrait(champion: champion, framing: .bust, realm: .ionia).frame(width: w, height: w * 0.62)
                    .overlay { FanRibs().stroke(IoniaCraft.ink.opacity(0.20), lineWidth: 1) }
                    .clipShape(fan)
                    .overlay { fan.stroke(isLead ? IoniaCraft.seal : (isCard ? AppTheme.fill(AppTheme.win) : IoniaCraft.ink), lineWidth: isLead || isCard ? 3 : 1.4) }
                    .background(alignment: .bottom) { FanSticks().stroke(Color(hex: 0x3A1D10), style: StrokeStyle(lineWidth: 2.4, lineCap: .round)).frame(width: w, height: w * 0.62) }
                    .shadow(color: Color(hex: 0x2A1604, alpha: 0.55), radius: 3, y: 3)
                    .rotationEffect(.degrees([-4, 3, -2, 5, -3][seed % 5]), anchor: .bottom)
                    .offset(y: isLead ? -h * 0.10 : 0)
            case .isles:
                VStack(spacing: 0) {
                    SkinArt(champion: champion, framing: .bust)
                    Color(hex: 0xF3E8D0).frame(height: k * 0.07)
                }
                .padding(EdgeInsets(top: k * 0.045, leading: k * 0.045, bottom: 0, trailing: k * 0.045))
                .background(Color(hex: 0xF3E8D0))
                .frame(width: min(w * 0.94, h * 0.84), height: min(h * 0.96, w * 1.30))
                .shadow(color: .black.opacity(0.7), radius: 4, x: 1, y: 3)
                .overlay { if isLead || isCard { Canvas { c, box in IslesCraft.ring(c, CGRect(origin: .zero, size: box).insetBy(dx: 9, dy: 9), seed: seed, color: isLead ? IslesCraft.pencil : AppTheme.fill(AppTheme.win), width: 2.8) }.padding(-12) } }
                .rotationEffect(.degrees([-2.4, 1.6, -1, 2.6, -1.8][seed % 5]))
            case .star:
                let wide = min(w, h * 0.92), high = min(h * 0.96, w * 1.38), stand = FigureStand(FigureStore.shared.shape(champion), face: CGPoint(x: wide / 2, y: high * 0.40), size: high * 0.34, low: high * 0.92, high: high * 1.9)
                ZStack {
                    RoundedRectangle(cornerRadius: 14, style: .continuous).fill(.white)
                    RealmBackdrop(realm: .star, seed: seed).clipShape(RoundedRectangle(cornerRadius: 11, style: .continuous)).padding(3)
                    Cutout(champion: champion, look: .vinyl, stand: stand, fade: 0).frame(width: wide, height: high).clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous).inset(by: 3))
                    if isLead { RoundedRectangle(cornerRadius: 14, style: .continuous).strokeBorder(AngularGradient(colors: [StarlightCraft.pink, StarlightCraft.star, StarlightCraft.mint, StarlightCraft.cyan, StarlightCraft.violet, StarlightCraft.pink], center: .center), lineWidth: 4) } else if isCard { RoundedRectangle(cornerRadius: 14, style: .continuous).strokeBorder(AppTheme.fill(AppTheme.win), lineWidth: 3) }
                }
                .frame(width: min(w, h * 0.92), height: high)
                .shadow(color: Color(hex: 0x3A2F6E, alpha: 0.35), radius: 3, y: 3)
                .overlay(alignment: .topTrailing) { if isLead { Image(decorative: RealmAssets.picture("star/gem.heic") ?? RealmAssets.frame("star/gem.heic", 0, of: 1)!, scale: 2).resizable().frame(width: 34, height: 32).offset(x: 9, y: -9) } }
                .rotationEffect(.degrees([-3, 2, -1.4, 3.2, -2][seed % 5]))
            case .piltover:
                let gem = HexagonShape()
                RealmPortrait(champion: champion, framing: .bust, realm: .piltover).clipShape(gem)
                    .overlay { gem.stroke(isLead ? PiltoverCraft.gold : (isCard ? AppTheme.fill(AppTheme.win) : PiltoverCraft.cream), lineWidth: isLead ? 5 : 2.4) }
                    .background { gem.fill(PiltoverCraft.rust).offset(x: 3, y: 3).opacity(isLead ? 1 : 0) }
                    .frame(width: min(w, h * 1.12), height: min(h * 0.96, w * 0.88))
            }
        }
        .frame(width: w, height: h, alignment: .bottom)
        .animation(.spring(response: 0.3, dampingFraction: 0.55), value: isHovered)
    }
}

// MARK: - Fans

/// The painted leaf of an open fan. Its pin lies below the frame.
private struct FanShape: Shape {
    static let half: Double = 62
    static func pin(_ r: CGRect) -> (CGPoint, CGFloat, CGFloat) { let R = r.width / 2 / CGFloat(sin(half * .pi / 180)); return (CGPoint(x: r.midX, y: r.minY + R), R, R * 0.42) }
    func path(in r: CGRect) -> Path {
        let (o, R, inner) = Self.pin(r)
        var path = Path()
        path.addArc(center: o, radius: R - 1, startAngle: .degrees(-90 - Self.half), endAngle: .degrees(-90 + Self.half), clockwise: false)
        path.addArc(center: o, radius: inner, startAngle: .degrees(-90 + Self.half), endAngle: .degrees(-90 - Self.half), clockwise: true)
        path.closeSubpath()
        return path
    }
}

private struct FanRibs: Shape {
    func path(in r: CGRect) -> Path {
        let (o, R, inner) = FanShape.pin(r)
        var path = Path()
        for i in 0...10 { let a = CGFloat(-FanShape.half) + CGFloat(i) * CGFloat(FanShape.half) / 5; path.addPath(SkinPath.line(.dial(o, inner, a), .dial(o, R, a))) }
        return path
    }
}

private struct FanSticks: Shape {
    func path(in r: CGRect) -> Path {
        let (o, _, inner) = FanShape.pin(r)
        var path = Path()
        for i in 0...6 { let a = CGFloat(-FanShape.half) * 0.94 + CGFloat(i) * CGFloat(FanShape.half) * 0.94 / 3; path.addPath(SkinPath.line(.dial(o, inner * 0.55, a), .dial(o, inner, a))) }
        return path
    }
}

// MARK: - The clock

/// The time left: a ring of coals, the red sun, the lantern, a wreath of stars, or the rays of the fair going dark.
struct RealmClock: View {
    let reading: String
    let share: Double
    let isUrgent: Bool

    var body: some View {
        let realm = AppTheme.skin.realm ?? .ionia, share = CGFloat(share), isUrgent = isUrgent
        GeometryReader { geo in
            let side = min(geo.size.width, geo.size.height)
            ZStack {
                Canvas { c, size in
                    let o = CGPoint(x: size.width / 2, y: size.height / 2), R = min(size.width, size.height) / 2 - 3
                    switch realm {
                    case .freljord:
                        c.fill(SkinPath.circle(o, R), Color(hex: 0x0A1430, alpha: 0.66))
                        let n = 20
                        for i in 0..<n {
                            let p = CGPoint.dial(o, R * 0.86, CGFloat(i) * 360 / CGFloat(n)), on = CGFloat(i) < share * CGFloat(n), k = R * 0.088
                            if on { c.fill(SkinPath.circle(p, k * 2.4), with: .radialGradient(Gradient(colors: [(isUrgent ? Color(hex: 0xFF5230) : FreljordCraft.ember).opacity(0.85), .clear]), center: p, startRadius: 0, endRadius: k * 2.4)) }
                            c.fill(SkinPath.ragged(p, k, seed: i, rough: k * 0.12, points: 9), on ? Color(hex: 0xFFE2A0) : Color(hex: 0x3A2E28))
                        }
                    case .ionia:
                        c.fill(SkinPath.circle(o, R * 0.78), isUrgent ? Color(hex: 0x7A120A) : IoniaCraft.seal)
                        var turned = c
                        turned.rotateAround(o, -90)
                        turned.worn(.paint, in: CGRect(origin: .zero, size: size)) { l in for k in 0..<3 { l.stroke(SkinPath.circle(o, R - 2 - CGFloat(k) * 2.4).trimmedPath(from: 0, to: max(0.01, share - CGFloat(k) * 0.012)), IoniaCraft.ink, 4.2, cap: .round) } }
                    case .isles:
                        c.fill(SkinPath.circle(o, R), with: .radialGradient(Gradient(colors: [(isUrgent ? Color(hex: 0xFF7A60) : IslesCraft.soul).opacity(0.20 + 0.50 * Double(share)), .clear]), center: o, startRadius: 0, endRadius: R))
                        c.draw(RealmAssets.image("isles/lantern.heic"), in: CGRect(center: o + CGPoint(x: 0, y: -R * 0.10), radius: R * 0.86))
                        var arc = c
                        arc.rotateAround(o, -90)
                        arc.stroke(SkinPath.circle(o, R - 2), .white.opacity(0.14), 2.4); arc.stroke(SkinPath.circle(o, R - 2).trimmedPath(from: 0, to: max(0.004, share)), isUrgent ? Color(hex: 0xFF7A60) : IslesCraft.soul, 2.8, cap: .round)
                    case .star:
                        c.draw(RealmAssets.image("star/frame.heic"), in: CGRect(center: o, radius: R * 0.86))
                        for i in 0..<12 { let on = CGFloat(i) < (share * 12).rounded(.up); StarlightCraft.plump(c, .dial(o, R * 0.93, CGFloat(i) * 30), R * 0.085, color: on ? (isUrgent ? StarlightCraft.pink : StarlightCraft.star) : Color(hex: 0xE6E1F4), turn: CGFloat(i) * 30, line: 0.7) }
                    case .piltover:
                        let n = 24, hexagon = SkinPath.polyline((0..<6).map { .dial(o, R, CGFloat($0) * 60 + 90) }, closed: true)
                        var layer = c
                        layer.clip(to: hexagon)
                        layer.fill(hexagon, PiltoverCraft.petrol)
                        for i in 0..<n where CGFloat(i) < share * CGFloat(n) { layer.fill(SkinPath.polyline([o, .dial(o, R * 1.2, CGFloat(i) * 15), .dial(o, R * 1.2, CGFloat(i + 1) * 15)], closed: true), isUrgent ? PiltoverCraft.rust : (i % 2 == 0 ? PiltoverCraft.gold : PiltoverCraft.cream)) }
                        c.stroke(hexagon, PiltoverCraft.ink, 4); c.stroke(SkinPath.polyline((0..<6).map { .dial(o, R - 4, CGFloat($0) * 60 + 90) }, closed: true), PiltoverCraft.cream, 1.4)
                        let core = SkinPath.polyline((0..<6).map { .dial(o, R * 0.62, CGFloat($0) * 60 + 90) }, closed: true)
                        c.fill(core, PiltoverCraft.cream); c.stroke(core, PiltoverCraft.ink, 2.4)
                    }
                }
                Text(reading).font(AppTheme.font(side * 0.20, .bold)).monospacedDigit().lineLimit(1).fixedSize()
                    .foregroundStyle(ink(realm))
                    .padding(.horizontal, realm == .isles ? 6 : 0)
                    .background { if realm == .isles { Capsule().fill(Color(hex: 0x070708, alpha: 0.78)) } }
                    .offset(y: realm == .isles ? side * 0.34 : (realm == .star ? side * 0.03 : 0))
            }
            .animation(.easeOut(duration: 0.3), value: share)
        }
        .accessibilityElement()
        .accessibilityLabel("\(reading) left")
    }

    private func ink(_ realm: Realm) -> Color {
        switch realm {
        case .freljord: isUrgent ? Color(hex: 0xFF9A80) : FreljordCraft.cream
        case .ionia: IoniaCraft.ivory
        case .isles: isUrgent ? Color(hex: 0xFFB3A2) : IslesCraft.soulPale
        case .star: isUrgent ? Color(hex: 0xC8283F) : StarlightCraft.ink
        case .piltover: isUrgent ? PiltoverCraft.rust : PiltoverCraft.ink
        }
    }
}
