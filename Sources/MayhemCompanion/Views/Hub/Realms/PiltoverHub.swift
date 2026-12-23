import SwiftUI

/// The poster for Progress Day. The one who goes next stands in front of the hexagon in warm inks, the last one in cold ones,
/// the plaza at the Bridge of Progress is behind them, and every ray of the sun is a match: gold for a win.
struct PiltoverHub: View {
    let facts: HubFacts
    let room: CGSize
    @Environment(AppState.self) private var app
    @State private var opened: CGFloat = 1

    var body: some View {
        let words = HubWords(facts, app)
        RealmScene(room: room) { world, plan in
            let s = world.scale, w = plan.window.width, h = plan.window.height, isWide = plan.isWide, inks = facts.mode.index, low = h - plan.insets.bottom
            let next = facts.next.flatMap { app.staticData.championsById[$0.id] }, last = facts.last.flatMap { app.staticData.championsById[$0.game.championId] }, sun = world.at(FairSheet.sun.x, FairSheet.sun.y)
            let wished = FigureStand(FigureStore.shared.shape(next), face: CGPoint(x: sun.x + 96 * s, y: world.at(0, 232).y), size: 106 * s, low: 600 * s, high: 745 * s, within: sun.x - 330 * s...min(w + 20, sun.x + 420 * s))
            // The numbers stand in the upper or in the lower corner of the hexagon. Broad shoulders step aside until one of them is free.
            let anchor = CGPoint(x: wished.body.midX, y: wished.shape.outline.box.maxY < 640 ? wished.body.minY : wished.body.maxY)
            // With everything there is to say they need more height than with the numbers alone.
            let corners = [(-172, 214), (2, 200), (-172, 142), (30, 142)].map { (y: CGFloat, high: CGFloat) in CGRect(x: sun.x - 162 * s, y: sun.y + y * s, width: 126 * s, height: high * s) }
            let ways = [(1, 0), (1, 60), (0.92, 70), (0.92, 130), (0.84, 120), (0.84, 180), (0.76, 180)].flatMap { (k: CGFloat, dx: CGFloat) in corners.map { (wished.scaled(k, around: anchor).moved(dx * s, 0), $0) } }
            let (nextStand, numbers) = ways.first { $0.0.isClear(of: $0.1) } ?? ways[ways.count - 1]
            let lastStand = FigureStand(FigureStore.shared.shape(last), face: CGPoint(x: max(world.at(300, 0).x, 110 * s), y: world.at(0, 420).y), size: 100 * s, low: 300 * s, high: 430 * s, within: -90 * s...max(240 * s, world.at(470, 0).x))

            ForEach(Array(facts.recent.prefix(24).reversed().enumerated()), id: \.element.id) { i, game in ray(game, i, max(12, min(24, facts.recent.count)), sun, world) }
            if let last {
                Cutout(champion: last, look: .shade, stand: lastStand, inks: inks, fade: 0.24).modifier(StaggerIn(progress: opened, order: 0.1, offset: CGSize(width: -90, height: 0)))
                FigureLink(champion: last.id, stand: lastStand)
            }
            hexagon(words, world, nextStand, sun, numbers.minY, isShort: numbers.height < 170 * s)
            if let next {
                Cutout(champion: next, look: .stencil, stand: nextStand, inks: inks, fade: 0.20).modifier(StaggerIn(progress: opened, order: 0.2, offset: CGSize(width: 80, height: 0)))
                FigureLink(champion: next.id, stand: nextStand)
            }
            // The inked foot of the sheet comes up over the figures.
            LinearGradient(stops: [.init(color: PiltoverCraft.ink.opacity(0), location: 0), .init(color: PiltoverCraft.ink.opacity(0.90), location: 0.52), .init(color: PiltoverCraft.ink, location: 1)], startPoint: .top, endPoint: .bottom)
                .inBox(CGRect(x: 8, y: low - world.type(190, least: 150), width: w - 16, height: world.type(190, least: 150))).allowsHitTesting(false)
            let left = world.type(50, least: 30), wide = isWide ? min(w * 0.50, 700 * s) : w * 0.56, want = world.type(150, least: 74), size = RealmNameFit.size(words.next.uppercased(), want, wide)
            HubLink(champion: facts.next?.id ?? 0) { PosterName(text: words.next, size: size) }
                .fixedSize().offset(x: left, y: low - size * 0.92 - world.type(34, least: 28)).modifier(StaggerIn(progress: opened, order: 0.45, offset: CGSize(width: -60, height: 0)))
            Text(rays).font(AppTheme.font(world.type(15.5, least: 12))).foregroundStyle(AppTheme.inkPrimary).lineLimit(1).minimumScaleFactor(0.7).from(left + 2, low - world.type(28, least: 24), width: wide)
            columns(words, world, isWide).from(left + wide + world.type(26, least: 14), low - world.type(isWide ? 104 : 96, least: isWide ? 92 : 104), width: w - left * 1.1 - wide - world.type(60, least: 38))
        }
        .modifier(OpeningClock(progress: $opened, animation: .easeOut(duration: 1.2)))
    }

    private var rays: String {
        let n = facts.recent.count
        guard n > 0 else { return "One ray for every game you play" }
        return n == 1 ? "One ray for your first game" : "One ray for each of your last \(n) games: the gold ones were won, \(facts.recentWins) of them"
    }

    /// A match of the sky. It lights up under the pointer.
    private func ray(_ game: HubFacts.Game, _ i: Int, _ count: Int, _ sun: CGPoint, _ world: RealmWorld) -> some View {
        let wedge = RayWedge(sun: sun, index: i, count: count, inner: FairSheet.hexagon * world.scale)
        return GameButton(game: game, shape: AnyShape(wedge)) { isHovered in wedge.fill(.white.opacity(isHovered ? 0.34 : 0.001)) }
            .frame(width: world.size.width, height: world.size.height)
    }

    private func hexagon(_ words: HubWords, _ world: RealmWorld, _ stand: FigureStand, _ sun: CGPoint, _ y: CGFloat, isShort: Bool) -> some View {
        let s = world.scale, body = world.type(18, least: 12.5), left = sun.x - 162 * s, right = min(stand.reach(y, y + 170 * s)?.lowerBound ?? sun.x, sun.x + 60 * s) - 8 * s, room = max(104, right - left)
        return VStack(spacing: body * 0.22) {
            if let next = facts.next {
                Text(next.games > 0 ? "goes next" : "Next").font(AppTheme.font(body))
                Text(next.percent).font(AppTheme.font(world.type(58, least: 32), .bold)).lineLimit(1).minimumScaleFactor(0.5)
                if next.games > 0 { Text("\(next.wins) of \(next.games) games won" + (isShort ? "" : next.pentaLine.map { ", \($0)" } ?? "")).font(AppTheme.font(body)) }
                if next.swapRank != nil, !isShort { Text(next.reason).font(AppTheme.font(body)) }
            }
        }
        .multilineTextAlignment(.center)
        .foregroundStyle(PiltoverCraft.ink)
        .from(left, y, width: room, alignment: .top)
        .modifier(StaggerIn(progress: opened, order: 0.5, scale: 0.8))
    }

    private func columns(_ words: HubWords, _ world: RealmWorld, _ isWide: Bool) -> some View {
        let head = world.type(21, least: 15), body = world.type(15, least: 12)
        func column(_ title: String, _ first: String, _ second: String, _ color: Color = AppTheme.inkPrimary) -> some View {
            VStack(alignment: .leading, spacing: 2) { Text(title).font(AppTheme.title(head)); Text(first).foregroundStyle(color); Text(second) }.font(AppTheme.font(body)).foregroundStyle(AppTheme.inkPrimary).lineLimit(2).minimumScaleFactor(0.7)
        }
        return HStack(alignment: .top, spacing: world.type(22, least: 12)) {
            if let last = facts.last { HubDoor(target: .matches) { column(words.last, words.result, last.score, last.game.win ? AppTheme.win : AppTheme.loss) } }
            HubDoor(target: .rank) { column(words.rank, facts.standing?.points ?? words.rankLine, facts.standing?.next ?? "") }
            if isWide {
                column(words.today, facts.todayGames == 0 ? facts.advice : "\(facts.todayWins) won, \(facts.todayLosses) lost", facts.todayGames == 0 ? "" : facts.advice).frame(maxWidth: world.type(150, least: 118), alignment: .leading)
                if world.size.width >= 1120 { RealmRewards(facts: facts, size: body - 0.5, hasTitle: false, gap: 3).frame(minWidth: 130, maxWidth: 190) }
            }
        }
        .modifier(StaggerIn(progress: opened, order: 0.65, offset: CGSize(width: 0, height: 30)))
    }
}

enum RealmNameFit {
    /// The size at which the outlined name is as wide as it may be.
    static func size(_ text: String, _ want: CGFloat, _ width: CGFloat) -> CGFloat {
        let wide = RealmName.measure(text, 100) * 1.02 + CGFloat(text.count) * 1.5
        return min(want, width / max(1, wide) * 100)
    }
}

/// The part of the sky between two lines from the sun. The oldest match is on the left.
struct RayWedge: Shape {
    let sun: CGPoint
    let index: Int
    let count: Int
    let inner: CGFloat

    func path(in rect: CGRect) -> Path {
        // The same division as in the press: a little more than half a circle.
        let whole = 180 + 0.2 * 180 / CGFloat.pi, step = whole / CGFloat(count), from = -90 - 0.1 * 180 / CGFloat.pi + step * CGFloat(index), far = hypot(rect.width, rect.height)
        return SkinPath.polyline([.dial(sun, inner, from), .dial(sun, far, from), .dial(sun, far, from + step), .dial(sun, inner, from + step)], closed: true)
    }
}
