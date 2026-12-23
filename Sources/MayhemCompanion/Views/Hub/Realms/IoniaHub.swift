import SwiftUI

/// A folding screen of gold leaf. The champion who goes next is painted large among the flowers of the Kinkou, the last one stands in the river,
/// and the last matches are cranes above them: blue ones were won, black ones lost.
struct IoniaHub: View {
    let facts: HubFacts
    let room: CGSize
    @Environment(AppState.self) private var app
    @State private var opened: CGFloat = 1

    var body: some View {
        let words = HubWords(facts, app)
        RealmScene(room: room) { world, plan in
            let s = world.scale, w = plan.window.width, h = plan.window.height, isWide = plan.isWide, low = h - plan.insets.bottom
            let next = facts.next.flatMap { app.staticData.championsById[$0.id] }, last = facts.last.flatMap { app.staticData.championsById[$0.game.championId] }
            let wished = FigureStand(FigureStore.shared.shape(next), face: CGPoint(x: w * (isWide ? 0.715 : 0.755), y: world.at(0, 292).y), size: 104 * s, low: 560 * s, high: 740 * s, within: w * 0.40...w * 1.02)
            let (nextStand, spot) = settle(words, world, wished, w)
            let shore = world.at(560, 0).x, lastStand = FigureStand(FigureStore.shared.shape(last), face: CGPoint(x: world.at(250, 0).x, y: world.at(0, 560).y), size: 88 * s, low: 260 * s, high: 380 * s, within: -60 * s...max(180 * s, shore - 190 * s))

            if let last { Cutout(champion: last, look: .pigment, stand: lastStand, fade: 0.42).modifier(StaggerIn(progress: opened, order: 0.25, offset: CGSize(width: 0, height: 60))); FigureLink(champion: last.id, stand: lastStand) }
            if let next {
                Cutout(champion: next, look: .pigment, stand: nextStand, fade: 0.16).modifier(StaggerIn(progress: opened, order: 0.15, offset: CGSize(width: 70, height: 0)))
                FigureLink(champion: next.id, stand: nextStand)
            }
            if let flora = RealmAssets.picture("ionia/flora.heic") {
                let wide = 800 * s
                Image(decorative: flora, scale: 2).resizable().interpolation(.high).frame(width: wide, height: wide * 0.4).position(x: w + 6 - wide / 2, y: low + 6 - wide * 0.2).allowsHitTesting(false).modifier(StaggerIn(progress: opened, order: 0.4, offset: CGSize(width: 0, height: 80)))
            }
            if nextStand.body.minY < plan.insets.top - 4 { WorldBrim(world: world, realm: .ionia, mode: facts.mode, height: plan.insets.top + 22 * s) }
            Folds().allowsHitTesting(false)
            ForEach(Array(facts.recent.prefix(24).enumerated()), id: \.element.id) { i, game in crane(game, i, min(24, facts.recent.count), world, w, plan.insets.top) }
            headline(words, world, spot)
            if facts.last != nil { river(words, world, lastStand, shore, low) }
            ledger(words, world, low)
            rewards(world, nextStand, w)
        }
        .modifier(OpeningClock(progress: $opened, animation: .easeOut(duration: 1.4)))
    }

    /// The newest leads on the right.
    private func crane(_ game: HubFacts.Game, _ i: Int, _ count: Int, _ world: RealmWorld, _ w: CGFloat, _ top: CGFloat) -> some View {
        let s = max(0.62, world.scale), t = count > 1 ? 1 - CGFloat(i) / CGFloat(max(12, count - 1)) : 1, side = (112 + 14 * sin(CGFloat(i) * 1.7)) * s
        let x = 46 * s + t * (w - 100 * s), y = top + (118 - 58 * sin(t * 2.9 + 0.18) + CGFloat(i % 3 - 1) * 23 + (i % 2 == 0 ? -7 : 17)) * s
        return GameButton(game: game) { isHovered in
            Sprite(strip: SpriteStrip(path: game.win ? "ionia/crane.heic" : "ionia/crane-ink.heic", frames: 11, pace: 13, rest: 0.4...2.2), seed: i * 7 + 3, still: (i * 4) % 11)
                .frame(width: side, height: side).scaleEffect(isHovered ? 1.28 : 1).shadow(color: Color(hex: 0x3A2204, alpha: 0.35), radius: 1.5, x: 1, y: 2).animation(.spring(duration: 0.3, bounce: 0.4), value: isHovered)
        }
        .frame(width: side * 0.62, height: side * 0.56)
        .position(x: x, y: y)
        .modifier(StaggerIn(progress: opened, order: 1 - t, offset: CGSize(width: -260 * s, height: 60 * s), share: 0.5))
    }

    /// Where the name is written, and how well it fits there: 1.45 is perfect.
    private struct Spot { let x, y, name, text, clear, worth: CGFloat }

    /// Somebody very large steps back until the name can be read.
    private func settle(_ words: HubWords, _ world: RealmWorld, _ stand: FigureStand, _ w: CGFloat) -> (FigureStand, Spot) {
        let anchor = CGPoint(x: stand.body.midX, y: stand.shape.outline.box.maxY < 640 ? stand.body.minY : stand.body.maxY)
        let ways = [(1, 0), (0.93, 26), (0.86, 52), (0.79, 80), (0.72, 108), (0.65, 132)].map { (k: CGFloat, dx: CGFloat) in stand.scaled(k, around: anchor).moved(dx * world.scale, 0) }, spots = ways.map { spot(words, world, $0, w) }
        let i = spots.firstIndex { $0.worth > 1.16 } ?? spots.indices.max { spots[$0].worth < spots[$1].worth } ?? 0
        return (ways[i], spots[i])
    }

    /// Between the temple and the figure, at the height where there is most room.
    private func spot(_ words: HubWords, _ world: RealmWorld, _ stand: FigureStand, _ w: CGFloat) -> Spot {
        let s = world.scale, x = max(world.at(486, 0).x, 22), body = world.type(18.5, least: 13.5), want = max(52, 108 * s)
        // The lines stand clear of the trees.
        let long = RealmName.measure(words.next, want), clear = max(0, world.at(566, 0).x - x)
        func free(_ from: CGFloat, _ to: CGFloat) -> CGFloat { min(stand.reach(from, to)?.lowerBound ?? w, w * 0.80) - x - 12 * s }
        let places = stride(from: CGFloat(214), through: 330, by: 13).map { y -> (y: CGFloat, name: CGFloat, text: CGFloat) in
            let top = world.at(0, y).y
            return (top, free(top + want * 0.1, top + want), free(top + want, top + want + body * 3.1) - clear)
        }
        // The name counts most, the lines below it may be broken.
        func worth(_ p: (y: CGFloat, name: CGFloat, text: CGFloat)) -> CGFloat { min(1, max(0, p.name) / long) + 0.45 * min(1, max(0, p.text) / (body * 15)) }
        let best = places.max { worth($0) < worth($1) } ?? (world.at(0, 240).y, w * 0.3, w * 0.3)
        return Spot(x: x, y: best.y, name: max(130, best.name), text: max(120, best.text), clear: clear, worth: worth(best))
    }

    private func headline(_ words: HubWords, _ world: RealmWorld, _ spot: Spot) -> some View {
        let body = world.type(18.5, least: 13.5), want = max(52, 108 * world.scale)
        return VStack(alignment: .leading, spacing: body * 0.30) {
            HubLink(champion: facts.next?.id ?? 0) { RealmName(text: words.next, size: want, width: spot.name) }
            ForEach(words.lines, id: \.self) { Text($0).frame(width: spot.text, alignment: .leading) }.padding(.leading, spot.clear)
        }
        .font(AppTheme.font(body, .semibold))
        .lineLimit(2)
        .foregroundStyle(AppTheme.inkPrimary)
        .shadow(color: IoniaCraft.gold.opacity(0.7), radius: 4)
        .from(spot.x, spot.y, width: max(spot.name, spot.text + spot.clear))
        .modifier(StaggerIn(progress: opened, order: 0.35, offset: CGSize(width: 0, height: 24)))
    }

    /// What became of the last one, written on the water.
    private func river(_ words: HubWords, _ world: RealmWorld, _ stand: FigureStand, _ shore: CGFloat, _ low: CGFloat) -> some View {
        let body = world.type(15.5, least: 12.5), x = max(shore - world.type(190, least: 150), stand.face.maxX + 6), y = world.at(0, 648).y
        return HubDoor(target: .matches) {
            VStack(alignment: .leading, spacing: 2) {
                RealmName(text: words.last, size: world.type(30, least: 20), width: world.type(170, least: 136))
                Text(words.result).foregroundStyle(facts.last?.game.win == true ? AppTheme.win : AppTheme.loss)
                Text(facts.last?.score ?? "")
            }
            .font(AppTheme.font(body, .semibold))
            .foregroundStyle(AppTheme.inkPrimary)
            .shadow(color: IoniaCraft.indigo, radius: 3)
        }
        .environment(\.colorScheme, .dark)
        .from(x, y, width: world.type(180, least: 146))
    }

    private func ledger(_ words: HubWords, _ world: RealmWorld, _ low: CGFloat) -> some View {
        let body = world.type(15, least: 12), head = world.type(23, least: 17), x = world.type(30, least: 18), bank = world.at(572, 0).x - x
        return HStack(alignment: .top, spacing: world.type(30, least: 14)) {
            HubDoor(target: .rank) { VStack(alignment: .leading, spacing: 1) { Text(words.rank).font(AppTheme.title(head)); Text(words.rankLine).font(AppTheme.font(body, .semibold)) } }
            VStack(alignment: .leading, spacing: 1) { Text(words.today).font(AppTheme.title(head)); Text(words.todayScore).font(AppTheme.font(body, .semibold)) }
        }
        .lineLimit(2)
        .minimumScaleFactor(0.85)
        .foregroundStyle(AppTheme.inkPrimary)
        .shadow(color: IoniaCraft.indigo, radius: 3)
        .environment(\.colorScheme, .dark)
        .from(x, low - world.type(76, least: 66), width: min(world.type(470, least: 330), bank))
    }

    @ViewBuilder private func rewards(_ world: RealmWorld, _ stand: FigureStand, _ w: CGFloat) -> some View {
        let y = world.at(0, 262).y, high = world.type(104, least: 86), x = (stand.reach(y - 4, y + high)?.upperBound ?? w * 0.8) + 14, room = min(world.type(204, least: 150), w - x - 16)
        if room > 128 { RealmRewards(facts: facts, size: world.type(14, least: 12)).shadow(color: IoniaCraft.gold.opacity(0.7), radius: 3).from(w - room - 14, y, width: room) }
    }
}
