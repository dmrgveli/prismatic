import SwiftUI

/// A reading of three cards: the last match, today, and the champion to play next. The last 24 games lie below as a deck.
struct ArcanaHub: View {
    let facts: HubFacts
    let room: CGSize
    @Environment(AppState.self) private var app
    @State private var dealt: CGFloat = 1

    var body: some View {
        Group { if room.width >= HubStage.wideFrom { wide } else { compact } }
            .modifier(OpeningClock(progress: $dealt, animation: .linear(duration: 1.5).delay(0.05)))
    }

    private var wide: some View {
        let h = max(590, room.height - 4), step = (room.width - 64) / 24, deckHeight = step * 0.91 * 1.78 + step * 0.58 + 28
        let cards = h - deckHeight - 126, w = min(cards * 0.56, (room.width - 64) * 0.225), rest = room.width - 64 - w * 3.47
        return VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .center, spacing: w * 0.24) {
                spread(w, height: min(cards, w / 0.54))
                reading(min(400, rest)).frame(width: min(400, rest), alignment: .leading)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            deck(24, width: room.width - 64)
        }
        .padding(EdgeInsets(top: 22, leading: 32, bottom: 18, trailing: 32))
        .frame(height: h)
    }

    private var compact: some View {
        let w = min(214, (room.width - 44 - 48) / 3)
        return VStack(alignment: .leading, spacing: 22) {
            spread(w, height: w / 0.58).frame(maxWidth: .infinity)
            reading(room.width - 44)
            deck(room.width > 860 ? 20 : 16, width: room.width - 44)
        }
        .padding(EdgeInsets(top: 26, leading: 22, bottom: 24, trailing: 22))
    }

    // MARK: The spread

    private func spread(_ w: CGFloat, height: CGFloat) -> some View {
        HStack(alignment: .top, spacing: w * 0.115) {
            VStack(spacing: w * 0.075) {
                DealtCard(progress: dealt, index: 0, tilt: -2.2) { past }.frame(width: w, height: height)
                caption("Past")
            }
            VStack(spacing: w * 0.075) {
                DealtCard(progress: dealt, index: 1, tilt: 0.8) { present }.frame(width: w, height: height)
                caption("Present")
            }
            VStack(spacing: w * 0.185) {
                DealtCard(progress: dealt, index: 2, tilt: 1.6) { future }.frame(width: w, height: height)
                    .background { TarotBlaze(tilt: 1.6).padding(-w * 0.19).opacity(Double(max(0, dealt * 3 - 2))) }
                caption("Future")
            }
        }
    }

    private func caption(_ text: String) -> some View {
        Text(text).font(AppTheme.label(19)).foregroundStyle(AppTheme.accent).fixedSize().opacity(Double(max(0, dealt * 4 - 3)))
    }

    @ViewBuilder private var past: some View {
        if let last = facts.last {
            HubLink(champion: last.game.championId, tip: "Your last match: \(app.gameLine(last.game)). Open \(app.championName(last.game.championId))") {
                TarotCard(top: last.score, name: app.championName(last.game.championId), seed: 3) {
                    SkinArt(champion: app.staticData.championsById[last.game.championId], framing: .body).rotationEffect(.degrees(last.game.win ? 0 : 180))
                }
            }
        } else {
            TarotCard(top: "0", name: "The Fool", seed: 3) { TarotFigure(sign: .moon) }
        }
    }

    private var present: some View {
        HubDoor(target: .matches) {
            TarotCard(top: "Today", name: facts.todayGames == 0 ? "A fresh day" : "\(facts.todayWins) won, \(facts.todayLosses) lost", seed: 5) {
                TarotPips(results: facts.recent.prefix(facts.todayGames).map(\.win).reversed())
            }
        }
    }

    @ViewBuilder private var future: some View {
        if let next = facts.next {
            HubLink(champion: next.id) {
                TarotCard(top: HubFacts.roman(next.swapRank ?? 1), name: app.championName(next.id), seed: 8) {
                    SkinArt(champion: app.staticData.championsById[next.id], framing: .body)
                }
            }
        } else {
            TarotCard(top: "I", name: "The Star", seed: 8) { TarotFigure(sign: .star) }
        }
    }

    // MARK: What the cards say

    private var sentence: String {
        guard let next = facts.next else { return "Play a few games and the cards will have something to say." }
        var text = next.games == 0 ? "\(app.championName(next.id)) is on top of your list, but the two of you have no games yet." : "You win \(next.percent) of these games: \(next.wins) of \(next.games)\(next.pentas > 0 ? ", with \(next.pentaLine ?? "")" : "")."
        if let last = facts.last, !facts.recent.isEmpty {
            let name = app.championName(last.game.championId), count = facts.recent.count
            text += last.game.win
                ? " \(name) came up upright, like \(facts.recentWins) of your last \(count) cards."
                : " \(name) came up reversed, but \(facts.recentWins) of your last \(count) cards are upright."
        }
        return text
    }

    private func reading(_ width: CGFloat) -> some View {
        let slot = min(112, (width - 28) / 3)
        return VStack(alignment: .leading, spacing: 13) {
            Text(facts.next.map { "Play \(app.championName($0.id)) next" } ?? "Draw your first card")
                .font(AppTheme.title(room.width > 1180 ? 42 : 34))
                .foregroundStyle(AppTheme.inkPrimary)
                .lineLimit(2)
                .minimumScaleFactor(0.7)
            Text(sentence).font(AppTheme.font(16)).foregroundStyle(AppTheme.inkPrimary).lineSpacing(3).fixedSize(horizontal: false, vertical: true)
            Text("\(facts.advice).").font(AppTheme.font(16)).foregroundStyle(AppTheme.inkPrimary).fixedSize(horizontal: false, vertical: true)
            if let rank = facts.standing {
                HubDoor(target: .rank) {
                    VStack(alignment: .leading, spacing: 7) {
                        Text("\(rank.name), \(rank.points)").font(AppTheme.label(20)).foregroundStyle(AppTheme.inkPrimary)
                        TarotStars(share: rank.fraction).frame(width: min(280, width), height: 26)
                        Text(facts.mode == .arena ? rank.next : "\(rank.next)").font(AppTheme.font(14)).foregroundStyle(AppTheme.inkSecondary)
                    }
                }
            }
            if !facts.rewards.isEmpty {
                HubDoor(target: .augments) {
                    HStack(alignment: .top, spacing: 14) {
                        ForEach(facts.rewards) { reward in
                            VStack(spacing: 4) {
                                HubRewardIcon(reward: reward, size: 46)
                                Text(reward.name).font(AppTheme.font(13)).foregroundStyle(AppTheme.inkPrimary).lineLimit(2).multilineTextAlignment(.center)
                                Text(reward.value).font(AppTheme.font(16, .semibold)).foregroundStyle(AppTheme.inkPrimary)
                            }
                            .frame(width: slot)
                        }
                    }
                }
                .padding(.top, 2)
            }
        }
        .opacity(Double(max(0, dealt * 3 - 2)))
    }

    // MARK: The deck

    private func deck(_ count: Int, width: CGFloat) -> some View {
        let games = Array(facts.recent.prefix(count)), step = width / CGFloat(count), w = step * 0.91, high = w * 1.78
        return VStack(alignment: .leading, spacing: 8) {
            Text(games.isEmpty ? "Every game you play adds a card here." : "Last \(games.count) games, newest first. Raised cards were won, reversed cards were lost.")
                .font(AppTheme.font(15))
                .foregroundStyle(AppTheme.inkSecondary)
            ZStack(alignment: .topLeading) {
                Color.clear
                ForEach(Array(games.enumerated()), id: \.element.id) { i, game in
                    HubLink(champion: game.championId, tip: app.gameLine(game)) {
                        ZStack {
                            Canvas { context, size in ArcanaCraft.stock(context, CGRect(origin: .zero, size: size).insetBy(dx: 10, dy: 10), radius: 3, seed: game.championId) }.padding(-10)
                            Rectangle().fill(ArcanaCraft.ink).padding(2.6)
                            SkinIconArt(url: app.staticData.championsById[game.championId]?.iconURL)
                                .aspectRatio(contentMode: .fill)
                                .frame(width: w - 7.4, height: high - 7.4)
                                .clipped()
                                .rotationEffect(.degrees(game.win ? 0 : 180))
                        }
                        .frame(width: w, height: high)
                    }
                    .rotationEffect(.degrees(Double((game.championId * 7 + i) % 5 - 2) * 0.7))
                    .modifier(StaggerIn(progress: dealt, order: CGFloat(i) / 24, offset: CGSize(width: 140, height: -40), degrees: 28))
                    .offset(x: CGFloat(i) * step, y: game.win ? 0 : step * 0.58)
                }
            }
            .frame(height: high + step * 0.58)
        }
    }
}

// MARK: - Cards

/// Cream stock with a drawing between a title and a name.
struct TarotCard<Picture: View>: View {
    let top: String
    let name: String
    let seed: Int
    /// Larger lettering for cards that say more with their words than with their picture.
    var letters: CGFloat = 1
    @ViewBuilder let picture: () -> Picture

    var body: some View {
        GeometryReader { geo in
            let k = geo.size.width / 246, line = max(1, 2 * k), l = letters * k
            VStack(spacing: 0) {
                Text(top).font(AppTheme.title(21 * l)).lineLimit(1).minimumScaleFactor(0.5).padding(.horizontal, 6).frame(maxWidth: .infinity).frame(height: 35 * l)
                Rectangle().fill(ArcanaCraft.ink).frame(height: line)
                Color.clear.overlay { picture() }.clipped()
                Rectangle().fill(ArcanaCraft.ink).frame(height: line)
                Text(name).font(AppTheme.title(24 * k * (1 + (letters - 1) * 0.4))).lineLimit(1).minimumScaleFactor(0.5).padding(.horizontal, 10).frame(maxWidth: .infinity).frame(height: 46 * k)
            }
            .overlay { Rectangle().strokeBorder(ArcanaCraft.ink, lineWidth: line) }
            .padding(12 * k)
            .background {
                Canvas { context, size in ArcanaCraft.stock(context, CGRect(origin: .zero, size: size).insetBy(dx: 18, dy: 18), radius: 10 * k, seed: seed) }.padding(-18)
            }
            .foregroundStyle(ArcanaCraft.ink)
        }
        .environment(\.colorScheme, .light)
    }
}

/// The pattern on the other side: the cloth's lattice around an open eye.
struct TarotBack: View {
    var body: some View {
        let cloth = ArcanaCraft.cloth(ThemeState.shared.mode)
        Canvas { context, size in
            let r = CGRect(origin: .zero, size: size).insetBy(dx: 18, dy: 18), k = r.width / 246, inner = r.insetBy(dx: 12 * k, dy: 12 * k)
            ArcanaCraft.stock(context, r, radius: 10 * k, seed: 2)
            context.fill(Path(inner), Color(hex: cloth))
            var layer = context
            layer.clip(to: Path(inner))
            let u = inner.width / 5
            for row in 0...Int(inner.height / u) + 1 {
                for column in 0...5 {
                    let p = CGPoint(x: inner.minX + CGFloat(column) * u, y: inner.minY + CGFloat(row) * u)
                    layer.stroke(SkinPath.diamond(p + CGPoint(x: u / 2, y: u / 2), u / 2, u / 2), ArcanaCraft.gold.opacity(0.55), 1)
                    layer.fill(SkinPath.star(p, u * 0.16), ArcanaCraft.gold.opacity(0.8))
                }
            }
            let o = inner.center, e = inner.width * 0.30
            context.fill(SkinPath.circle(o, e * 1.15), Color(hex: cloth))
            var eye = Path()
            eye.move(to: CGPoint(x: o.x - e, y: o.y))
            eye.addQuadCurve(to: CGPoint(x: o.x + e, y: o.y), control: CGPoint(x: o.x, y: o.y - e * 1.1))
            eye.addQuadCurve(to: CGPoint(x: o.x - e, y: o.y), control: CGPoint(x: o.x, y: o.y + e * 1.1))
            context.fill(eye, ArcanaCraft.cream)
            context.stroke(eye, ArcanaCraft.ink, 2 * k)
            ArcanaCraft.sun(context, o, e * 0.5, face: false, line: 1.4 * k)
            context.stroke(Path(inner), ArcanaCraft.ink, 2 * k)
        }
        .padding(-18)
    }
}

/// Flies in from the deck and is turned over on its place.
struct DealtCard<Face: View>: View, Animatable {
    nonisolated var progress: CGFloat
    let index: Int
    let tilt: Double
    let face: Face
    nonisolated var animatableData: CGFloat {
        get { progress }
        set { progress = newValue }
    }

    init(progress: CGFloat, index: Int, tilt: Double, @ViewBuilder face: () -> Face) {
        self.progress = progress
        self.index = index
        self.tilt = tilt
        self.face = face()
    }

    private static func smooth(_ t: CGFloat) -> CGFloat { let u = min(1, max(0, t)); return u * u * (3 - 2 * u) }

    var body: some View {
        let t = progress * 1.75 - CGFloat(index) * 0.26, fly = 1 - pow(1 - min(1, max(0, t / 0.45)), 3), turn = Self.smooth((t - 0.40) / 0.60)
        FlipCard(turn) { face } back: { TarotBack() }
            .rotationEffect(.degrees(tilt + Double(1 - fly) * Double(18 - index * 14)))
            .offset(x: (1 - fly) * CGFloat(1 - index) * 150, y: (1 - fly) * 460)
            .opacity(fly > 0.01 ? 1 : 0)
    }
}

/// The blaze around the card that matters. Its rays wander slowly around the edge.
private struct TarotBlaze: View {
    let tilt: Double

    var body: some View {
        SkinClock(fps: 10) { t in
            let turn = CGFloat((t / 7).truncatingRemainder(dividingBy: 2))
            Canvas { context, size in
                // The padding of this view is 24 % of the card's width on every side.
                let w = size.width / 1.48, card = CGRect(origin: .zero, size: size).insetBy(dx: w * 0.24, dy: w * 0.24)
                ArcanaCraft.rays(context, card, length: w * 0.19, step: w * 0.108, seed: 1, turn: turn)
            }
        }
        .rotationEffect(.degrees(tilt))
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}

/// Today's games like the pips of a playing card: a sun for a win, a moon for a loss.
struct TarotPips: View {
    let results: [Bool]

    private static func columns(_ n: Int) -> [Int] {
        switch n {
        case ...3: return [n]
        case 4...6: return [n / 2 + (n % 2), n / 2].count == 2 && n % 2 == 1 ? [n / 2, 1, n / 2] : [n / 2, n / 2]
        case 7...8: return n == 7 ? [3, 1, 3] : [3, 2, 3]
        default:
            let columns = n <= 13 ? 3 : (n <= 20 ? 4 : 5), base = n / columns, extra = n % columns
            // The outer columns are the long ones.
            var counts = Array(repeating: base, count: columns)
            for i in 0..<extra { counts[i % 2 == 0 ? i / 2 : columns - 1 - i / 2] += 1 }
            return counts
        }
    }

    var body: some View {
        let results = results
        Canvas { context, size in
            let r = CGRect(origin: .zero, size: size)
            guard !results.isEmpty else {
                ArcanaCraft.sun(context, r.center, min(size.width, size.height) * 0.36, rays: 16, line: 1.8)
                return
            }
            let counts = Self.columns(results.count), most = CGFloat(counts.max() ?? 1), k = min(size.width / CGFloat(counts.count) * 0.42, size.height / most * 0.43, size.width * 0.24)
            var i = 0
            for (column, count) in counts.enumerated() {
                let x = r.minX + r.width * (counts.count == 1 ? 0.5 : 0.18 + 0.64 * CGFloat(column) / CGFloat(counts.count - 1))
                for row in 0..<count where i < results.count {
                    let t = (CGFloat(row) + 0.5) / CGFloat(count), y = r.minY + r.height * (0.03 + 0.94 * t)
                    if results[i] { ArcanaCraft.sun(context, CGPoint(x: x, y: y), k) } else { ArcanaCraft.moon(context, CGPoint(x: x + k * 0.2, y: y), k * 0.78) }
                    i += 1
                }
            }
        }
        .accessibilityHidden(true)
    }
}

/// Stands in for a champion while there is none.
struct TarotFigure: View {
    enum Sign { case moon, star }
    let sign: Sign
    var body: some View {
        Canvas { context, size in
            let r = CGRect(origin: .zero, size: size), k = min(size.width, size.height) * 0.34
            context.fill(Path(r), ArcanaCraft.sky.opacity(0.5))
            for i in 0..<9 { context.fill(SkinPath.star(r.at(0.1 + 0.8 * CGFloat((i * 37) % 10) / 9, 0.08 + 0.84 * CGFloat((i * 53) % 10) / 9), k * 0.12), ArcanaCraft.cream) }
            if sign == .moon {
                ArcanaCraft.moon(context, CGPoint(x: r.midX + k * 0.2, y: r.midY), k, color: ArcanaCraft.gold)
            } else {
                context.fill(SkinPath.star(r.center, k, points: 8, waist: 0.42), ArcanaCraft.gold)
                context.stroke(SkinPath.star(r.center, k, points: 8, waist: 0.42), ArcanaCraft.ink, 2, join: .round)
            }
        }
    }
}

/// Ten stars, filled as far as the rank has come.
struct TarotStars: View {
    let share: Double
    var body: some View {
        let share = share
        Canvas { context, size in
            let step = size.width / 10, k = min(step * 0.46, size.height * 0.48)
            for i in 0..<10 {
                let star = SkinPath.star(CGPoint(x: step * (CGFloat(i) + 0.5), y: size.height / 2), k)
                if Double(i) + 0.5 <= share * 10 {
                    context.fill(star, Color(hex: 0xFFD873))
                    context.stroke(star, ArcanaCraft.ink, 1.3, join: .round)
                } else {
                    context.stroke(star, Color(hex: 0xF3CFAE), 1.3, join: .round)
                }
            }
        }
        .accessibilityHidden(true)
    }
}
