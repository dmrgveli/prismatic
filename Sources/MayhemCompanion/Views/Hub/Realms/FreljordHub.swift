import SwiftUI

/// Evening on the bridge of the Howling Abyss. Whoever goes next has the place at the fire, whoever played last stands out in the snow,
/// and every match is a poro: winners sit close to the fire and are cheerful, the others are cold.
struct FreljordHub: View {
    let facts: HubFacts
    let room: CGSize
    @Environment(AppState.self) private var app
    @State private var opened: CGFloat = 1

    var body: some View {
        let words = HubWords(facts, app)
        RealmScene(room: room) { world, plan in
            let s = world.scale, w = plan.window.width - plan.insets.trailing, fire = world.at(Campfire.place.x, Campfire.place.y), top = plan.insets.top, isWide = plan.isWide
            let next = facts.next.flatMap { app.staticData.championsById[$0.id] }, last = facts.last.flatMap { app.staticData.championsById[$0.game.championId] }
            let wished = FigureStand(FigureStore.shared.shape(next), face: CGPoint(x: w * 0.735, y: world.at(0, 196).y), size: 104 * s, low: 600 * s, high: 745 * s, within: w * 0.36...w * 1.03)
            // Tall hats stay below the menu.
            let nextStand = wished.shape.isCutAbove ? wished : wished.moved(0, min(56 * s, max(0, top + 2 - wished.body.minY)))
            let lastStand = FigureStand(FigureStore.shared.shape(last), face: CGPoint(x: w * 0.175, y: world.at(0, 356).y), size: 108 * s, low: 330 * s, high: 480 * s, within: -w * 0.10...w * 0.35)

            if let last, facts.last?.game.championId != facts.next?.id || facts.recent.count > 1 {
                FigureLink(champion: last.id, stand: lastStand)
                Cutout(champion: last, look: .frozen, stand: lastStand, fade: 0.40).modifier(StaggerIn(progress: opened, order: 0.1, offset: CGSize(width: -80, height: 0)))
            }
            if let next {
                Cutout(champion: next, look: .fireside, stand: nextStand, fade: 0.22).modifier(StaggerIn(progress: opened, order: 0.15, offset: CGSize(width: 60, height: 0)))
                FigureLink(champion: next.id, stand: nextStand)
            }
            if nextStand.body.minY < top - 4 { WorldBrim(world: world, realm: .freljord, mode: facts.mode, height: top + 26 * s) }
            // Mist over the stones, between the big figures and the poros.
            LinearGradient(stops: [.init(color: Color(hex: 0x14264E, alpha: 0), location: 0), .init(color: Color(hex: 0x182A52, alpha: 0.50), location: 0.5), .init(color: Color(hex: 0x14264E, alpha: 0), location: 1)], startPoint: .top, endPoint: .bottom)
                .inBox(CGRect(x: 0, y: world.at(0, 555).y, width: plan.window.width, height: 190 * s)).allowsHitTesting(false)

            ForEach(Self.camp(facts.recent, width: w, fire: fire, world: world)) { seat in poro(seat, s) }

            headline(words, world, nextStand, w, top, isWide)
            if let last = facts.last {
                HubDoor(target: .matches) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(words.last).font(AppTheme.title(world.type(29, least: 19)))
                        Text(Self.story(last)).font(AppTheme.font(world.type(16.5, least: 13), .semibold)).foregroundStyle(last.game.win ? AppTheme.win : AppTheme.loss)
                        Text("\(last.time), \(last.score)").font(AppTheme.font(world.type(16.5, least: 13), .semibold))
                    }
                    .foregroundStyle(AppTheme.inkPrimary)
                    .lineLimit(1)
                    .night()
                }
                .from(world.type(62, least: 22), world.at(0, isWide ? 492 : 480).y, width: w * 0.32)
            }
        }
        .modifier(OpeningClock(progress: $opened, animation: .easeOut(duration: 1.3)))
    }

    /// What became of the last one.
    private static func story(_ last: HubFacts.Last) -> String {
        if last.game.placement > 0 { return last.game.win ? "\(last.result), and still warm from it" : "\(last.result), and waits outside" }
        return last.game.win ? "won the last one and is still warm" : "lost the last one and waits outside"
    }

    private func headline(_ words: HubWords, _ world: RealmWorld, _ stand: FigureStand, _ w: CGFloat, _ top: CGFloat, _ isWide: Bool) -> some View {
        let s = world.scale, x = world.type(62, least: 20), size = max(50, 118 * s), y = top + (isWide ? 10 : 4) * max(1, s)
        // As far as the figure lets it.
        let right = min(stand.reach(y, y + size * 1.1)?.lowerBound ?? w * 0.62, w * 0.66) - 18 * s, body = world.type(19.5, least: 14)
        return VStack(alignment: .leading, spacing: body * 0.28) {
            HubLink(champion: facts.next?.id ?? 0) { RealmName(text: words.next, size: size, width: max(150, right - x), color: AppTheme.inkPrimary) }
            Group {
                if facts.next?.games ?? 0 > 0 { Text("has the place by the fire.") }
                ForEach(words.lines, id: \.self) { Text($0) }
            }
            .font(AppTheme.font(body, .semibold))
            HubDoor(target: .rank) {
                ViewThatFits(in: .horizontal) {
                    HStack(alignment: .firstTextBaseline, spacing: 8) { Text(words.rank).font(AppTheme.title(body * 1.28)); Text(words.rankLine).font(AppTheme.font(body * 0.94, .semibold)) }.lineLimit(1).fixedSize()
                    VStack(alignment: .leading, spacing: 0) { Text(words.rank).font(AppTheme.title(body * 1.28)); Text(words.rankLine).font(AppTheme.font(body * 0.94, .semibold)) }
                }
            }
            .padding(.top, body * 0.35)
            HStack(alignment: .firstTextBaseline, spacing: 8) { Text(words.today).font(AppTheme.title(body * 1.28)); Text(words.todayScore).font(AppTheme.font(body * 0.94, .semibold)) }
        }
        .foregroundStyle(AppTheme.inkPrimary)
        .night()
        .from(x, y, width: min(isWide ? 470 * max(1, s) : w * 0.52, max(260, right - x + 60 * s)))
        .modifier(StaggerIn(progress: opened, order: 0.35, offset: CGSize(width: -40, height: 0)))
    }

    // MARK: Poros

    struct Seat: Identifiable {
        let id: Int
        let game: HubFacts.Game?
        let foot: CGPoint
        let size: CGFloat
        let isWarm: Bool
        let isFlipped: Bool
    }

    /// Places on the stones around the fire, in the picture: middle of the feet, and how near they are.
    nonisolated private static let places: [(x: CGFloat, y: CGFloat, s: CGFloat)] = [
        (690, 640, 0.60), (760, 646, 0.62), (835, 640, 0.60), (912, 646, 0.60), (300, 640, 0.60), (225, 648, 0.60),
        (205, 728, 0.80), (105, 722, 0.78), (20, 716, 0.76), (790, 722, 0.80), (892, 728, 0.80), (995, 722, 0.80), (1098, 728, 0.80), (1200, 722, 0.78),
        (60, 836, 1.05), (178, 846, 1.08), (300, 852, 1.10), (425, 858, 1.12), (552, 858, 1.12), (680, 852, 1.12), (808, 858, 1.12), (936, 852, 1.10), (1062, 846, 1.08), (1186, 838, 1.05)
    ]

    static func camp(_ games: [HubFacts.Game], width: CGFloat, fire: CGPoint, world: RealmWorld) -> [Seat] {
        let f = Campfire.place
        let order = places.indices.sorted { a, b in
            func far(_ i: Int) -> CGFloat { abs(places[i].x - f.x) + 1.3 * abs(places[i].y - f.y) }
            return far(a) < far(b)
        }
        // The newest first, winners before losers: that is how close they get.
        let games = Array(games.prefix(places.count)), row = games.filter(\.win) + games.filter { !$0.win }
        let seats = row.enumerated().map { i, game in
            let p = places[order[i]], x = p.x < f.x ? fire.x * p.x / f.x : fire.x + (p.x - f.x) * (width - fire.x) / (1262 - f.x)
            return Seat(id: order[i], game: game, foot: CGPoint(x: x, y: world.at(0, p.y).y), size: p.s * world.scale, isWarm: game.win, isFlipped: (p.x < f.x) == game.win)
        }
        guard seats.isEmpty else { return seats.sorted { $0.foot.y < $1.foot.y } }
        // Nobody has played yet. A few are there already.
        return [16, 18, 19, 4, 9].map { i in Seat(id: i, game: nil, foot: CGPoint(x: fire.x + (places[i].x - f.x) * (width - fire.x) / (1262 - f.x), y: world.at(0, places[i].y).y), size: places[i].s * world.scale, isWarm: i != 9, isFlipped: places[i].x < f.x) }
    }

    @ViewBuilder private func poro(_ seat: Seat, _ s: CGFloat) -> some View {
        let side = 172 * seat.size, n = seat.id
        Group {
            if let game = seat.game {
                GameButton(game: game) { isHovered in PoroSeat(champion: app.staticData.championsById[game.championId], isWarm: seat.isWarm, isFlipped: seat.isFlipped, seed: n + Int(game.id % 97), side: side, isHovered: isHovered) }
            } else { PoroSeat(champion: nil, isWarm: seat.isWarm, isFlipped: seat.isFlipped, seed: n, side: side, isHovered: false) }
        }
        .frame(width: side * 0.72, height: side * 0.80)
        .position(x: seat.foot.x, y: seat.foot.y - side * 0.30)
        .modifier(StaggerIn(progress: opened, order: 0.3 + 0.7 * CGFloat(n % 12) / 12, offset: CGSize(width: 0, height: -46), scale: 0.6, share: 0.3, anchor: .bottom))
    }
}

/// One poro with the medal of the champion it has seen. It hops when the pointer comes near.
struct PoroSeat: View {
    let champion: ChampionSummary?
    let isWarm: Bool
    let isFlipped: Bool
    let seed: Int
    let side: CGFloat
    let isHovered: Bool

    static func strip(_ isWarm: Bool, _ seed: Int, jumps: Bool = false) -> SpriteStrip {
        if jumps { return SpriteStrip(path: "freljord/poro-\(isWarm ? "jump" : "cold").heic", frames: 4, pace: 9) }
        let name = isWarm ? ["sit", "laugh", "wave", "pant", "sit"][seed % 5] : ["cold", "away", "down"][seed % 3]
        return SpriteStrip(path: "freljord/poro-\(name).heic", frames: 4, pace: name == "pant" || name == "laugh" || name == "cold" ? 7 : 4.5, rest: isWarm ? 1.5...6 : 2...7, swings: true)
    }

    var body: some View {
        let medal = max(15, 34 * side / 172)
        ZStack {
            Ellipse().fill(RadialGradient(colors: [.black.opacity(0.60), .black.opacity(0)], center: .center, startRadius: 0, endRadius: side * 0.34)).frame(width: side * 0.74, height: side * 0.17).offset(y: side * 0.285)
            Sprite(strip: Self.strip(isWarm, seed, jumps: isHovered), isFlipped: isFlipped, seed: seed).frame(width: side, height: side).offset(y: isHovered && isWarm ? -side * 0.10 : 0)
            if let champion {
                SkinIconArt(url: champion.iconURL, drawn: isWarm ? nil : .frost)
                    .frame(width: medal, height: medal).clipShape(Circle())
                    .overlay { Circle().strokeBorder(isWarm ? Color(hex: 0xF0C060) : Color(hex: 0x7F96B8), lineWidth: max(1.4, medal * 0.06)) }
                    .shadow(color: .black.opacity(0.5), radius: 1.5, y: 1)
                    .scaleEffect(isHovered ? 1.25 : 1)
                    .offset(y: side * 0.26)
            }
        }
        .animation(.spring(response: 0.28, dampingFraction: 0.5), value: isHovered)
    }
}

extension View {
    /// Lettering in front of the night.
    func night() -> some View { shadow(color: Color(hex: 0x050A1C, alpha: 0.85), radius: 2.5, y: 1).shadow(color: Color(hex: 0x050A1C, alpha: 0.45), radius: 9) }
}
