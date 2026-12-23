import SwiftUI

/// A wall of bills: who is wanted, what the sea took, how much is on your own head, and what the last games paid.
struct BountyHub: View {
    let facts: HubFacts
    let room: CGSize
    @Environment(AppState.self) private var app
    @State private var hung: CGFloat = 1

    var body: some View {
        Group { if room.width >= HubStage.wideFrom { wide } else { compact } }
            .modifier(OpeningClock(progress: $hung, animation: .linear(duration: 1.15).delay(0.1)))
    }

    private var wide: some View {
        let h = max(600, room.height - 6), w = room.width - 56
        return HStack(alignment: .top, spacing: 22) {
            wanted(w * 0.335, h - 34).rotationEffect(.degrees(-0.9)).modifier(swing(0))
            VStack(spacing: 18) {
                lastMatch(w * 0.40, (h - 52) * 0.555).rotationEffect(.degrees(0.7)).modifier(swing(0.25))
                ledger(w * 0.40, (h - 52) * 0.445, columns: 8).rotationEffect(.degrees(-0.5)).modifier(swing(0.55))
            }
            VStack(spacing: 18) {
                onYou.rotationEffect(.degrees(1.5)).modifier(swing(0.4))
                pays.rotationEffect(.degrees(-1.3)).modifier(swing(0.7))
                today.rotationEffect(.degrees(1.0)).modifier(swing(1))
            }
            .frame(maxWidth: .infinity)
        }
        .padding(EdgeInsets(top: 8, leading: 28, bottom: 20, trailing: 28))
        .frame(height: h, alignment: .top)
    }

    private var compact: some View {
        let w = room.width - 48
        return VStack(spacing: 20) {
            HStack(alignment: .top, spacing: 18) {
                wanted(w * 0.47, 520).rotationEffect(.degrees(-0.9)).modifier(swing(0))
                VStack(spacing: 16) {
                    onYou.rotationEffect(.degrees(1.2)).modifier(swing(0.3))
                    pays.rotationEffect(.degrees(-1)).modifier(swing(0.6))
                }
                .frame(maxWidth: .infinity)
            }
            HStack(alignment: .top, spacing: 18) {
                lastMatch(w * 0.62, 296).rotationEffect(.degrees(0.6)).modifier(swing(0.5))
                today.rotationEffect(.degrees(1.4)).modifier(swing(0.9))
            }
            ledger(w, 258, columns: 12).rotationEffect(.degrees(-0.4)).modifier(swing(1))
        }
        .padding(EdgeInsets(top: 10, leading: 24, bottom: 24, trailing: 24))
    }

    private func swing(_ order: CGFloat) -> StaggerIn {
        StaggerIn(progress: hung, order: order, offset: CGSize(width: 0, height: -46), degrees: order == 0 ? -7 : (order > 0.5 ? 9 : -8), share: 0.5, anchor: UnitPoint(x: 0.5, y: 0.02))
    }

    // MARK: Bills

    @ViewBuilder private func wanted(_ w: CGFloat, _ h: CGFloat) -> some View {
        let k = w / 412, next = facts.next
        let bill = Bill(seed: 11, tears: [1: 26 * k], nails: [CGPoint(x: 0.07, y: 0.026), CGPoint(x: 0.90, y: 0.028), CGPoint(x: 0.06, y: 0.974)], folds: true) {
            VStack(spacing: 0) {
                PosterLine(text: "WANTED", height: 54 * k)
                PosterLine(text: "FOR YOUR NEXT GAME", role: .strong, height: 24 * k).padding(.horizontal, w * 0.11).padding(.top, 1)
                SkinRule(.strong).padding(.vertical, 6)
                Print(champion: next.flatMap { app.staticData.championsById[$0.id] }, framing: .bust)
                PosterLine(text: next.map { app.championName($0.id).uppercased() } ?? "ANYONE", height: 50 * k).padding(.top, 9 * k)
                HStack(spacing: 12 * k) {
                    if let next, next.games > 0 {
                        PosterLine(text: next.percent, height: 40 * k, color: BountyCraft.red)
                        VStack(spacing: 3 * k) {
                            PosterLine(text: "GAMES", role: .strong, height: 17 * k, stretch: 2.4)
                            PosterLine(text: "WON", role: .strong, height: 17 * k, stretch: 2.4)
                        }
                        .frame(width: w * 0.29)
                    } else {
                        PosterLine(text: "NEW FACE", height: 34 * k, color: BountyCraft.red)
                    }
                }
                .padding(.top, 4 * k)
                Swell().frame(height: 12).padding(.vertical, 3)
                Text(next.map { [$0.pentaLine, $0.games > 0 ? "\($0.wins) wins in \($0.games) games" : "No games together yet"].compactMap { $0 }.joined(separator: ", ") } ?? "Mark some favourites first")
                    .font(AppTheme.font(17 * max(0.86, k))).lineLimit(1).minimumScaleFactor(0.7)
            }
            .padding(EdgeInsets(top: 26 * k, leading: 26 * k, bottom: 20 * k, trailing: 26 * k))
        }
        .frame(width: w, height: h)
        if let next { HubLink(champion: next.id) { bill } } else { bill }
    }

    private var lastTitle: String {
        guard let last = facts.last else { return "NO NEWS YET" }
        switch facts.mode {
        case .aram: return last.game.win ? "SAFE IN PORT" : "LOST AT SEA"
        case .summonersRift: return last.game.win ? "BACK WITH LOOT" : "LOST IN THE WOODS"
        case .arena: return last.game.win ? "STILL STANDING" : "CARRIED OUT"
        }
    }

    @ViewBuilder private func lastMatch(_ w: CGFloat, _ h: CGFloat) -> some View {
        let k = min(w / 502, h / 372), last = facts.last
        let bill = Bill(seed: 23, stock: last?.game.win == false ? .blue : .gold, tears: [2: 34 * k], nails: [CGPoint(x: 0.05, y: 0.05), CGPoint(x: 0.95, y: 0.05)]) {
            VStack(alignment: .leading, spacing: 0) {
                PosterLine(text: lastTitle, role: .strong, height: 45 * k, stretch: 2.1)
                Print(champion: last.flatMap { app.staticData.championsById[$0.game.championId] }, framing: .scene)
                    .overlay {
                        if let last { GeometryReader { geo in
                            InkStamp(text: last.result.uppercased(), color: last.game.win ? Color(hex: 0x1F5B49) : BountyCraft.red, progress: hung)
                                .frame(width: min(230 * k, geo.size.width * 0.5), height: 74 * k)
                                .rotationEffect(.degrees(-9))
                                .position(x: geo.size.width * 0.23, y: geo.size.height * 0.76)
                        } }
                    }
                    .padding(.top, 8 * k)
                if let last {
                    HStack(spacing: 16 * k) {
                        PosterLine(text: app.championName(last.game.championId).uppercased(), height: 30 * k, alignment: .leading)
                        PosterLine(text: last.game.line, role: .figure, height: 32 * k, stretch: 1.35, alignment: .trailing).frame(width: w * 0.34)
                    }
                    .padding(.top, 8 * k)
                    Text("\(last.game.win ? "Won" : "Lost") in \(last.time), \(last.damage.formatted()) damage dealt").font(AppTheme.font(16.5 * max(0.86, k))).lineLimit(1).minimumScaleFactor(0.7).padding(.top, 2)
                } else {
                    Text("Your next match gets a bill of its own.").font(AppTheme.font(16)).padding(.top, 8)
                }
            }
            .padding(EdgeInsets(top: 22 * k, leading: 25 * k, bottom: 15 * k, trailing: 25 * k))
        }
        .frame(width: w, height: h)
        if let last { HubLink(champion: last.game.championId) { bill } } else { bill }
    }

    private func ledger(_ w: CGFloat, _ h: CGFloat, columns: Int) -> some View {
        let inner = w - 40, rows = Int((24 / Double(columns)).rounded(.up)), step = min(inner / CGFloat(columns), (h - 92) / CGFloat(rows)), coin = step * 0.90
        return Bill(seed: 31, tears: [3: 20], nails: [CGPoint(x: 0.5, y: 0.05)], folds: true) {
            VStack(alignment: .leading, spacing: 6) {
                HStack(alignment: .firstTextBaseline) {
                    Text(facts.recent.isEmpty ? "NO GAMES YET" : "LAST \(facts.recent.count) GAMES").font(AppTheme.label(25))
                    Spacer()
                    Text("\(facts.recentWins) won").font(AppTheme.font(19))
                    Text("\(facts.recentLosses) lost").font(AppTheme.font(19)).padding(.leading, 22)
                }
                SkinRule(.thin, color: BountyCraft.ink)
                Grid(horizontalSpacing: 0, verticalSpacing: 0) {
                    ForEach(0..<rows, id: \.self) { row in
                        GridRow {
                            ForEach(0..<columns, id: \.self) { column in
                                let i = row * columns + column
                                Group {
                                    if facts.recent.indices.contains(i) {
                                        let game = facts.recent[i]
                                        HubLink(champion: game.championId, tip: app.gameLine(game)) {
                                            ChampionAvatarView(champion: app.staticData.championsById[game.championId], size: coin, borderColor: game.win ? AppTheme.win : AppTheme.loss)
                                        }
                                        .modifier(StaggerIn(progress: hung, order: 0.35 + 0.65 * CGFloat(i) / 24, offset: CGSize(width: 0, height: -90), degrees: 240, scale: 1.3, share: 0.24))
                                    } else {
                                        Circle().strokeBorder(BountyCraft.ink.opacity(0.35), style: StrokeStyle(lineWidth: 1.2, dash: [3, 3])).frame(width: coin * 0.86, height: coin * 0.86)
                                    }
                                }
                                .frame(width: inner / CGFloat(columns), height: step)
                            }
                        }
                    }
                }
                Text(facts.recent.isEmpty ? "A coin for every win, a black spot for every loss." : "Newest first. Black spots are losses.").font(AppTheme.font(15))
            }
            .padding(EdgeInsets(top: 17, leading: 20, bottom: 12, trailing: 20))
        }
        .frame(width: w, height: h)
    }

    private var onYou: some View {
        HubDoor(target: .rank) {
            Bill(seed: 41, stock: .gold, tears: [0: 17], nails: [CGPoint(x: 0.5, y: 0.04), CGPoint(x: 0.07, y: 0.95)]) {
                VStack(spacing: 6) {
                    PosterLine(text: facts.mode == .arena ? "CROWNS WON" : "BOUNTY ON YOU", role: .strong, height: 25, stretch: 1.6)
                    SkinRule(.strong)
                    if let rank = facts.standing {
                        HStack(spacing: 10) {
                            SkinCrest(height: rank.height, color: rank.color, size: 58)
                            VStack(alignment: .leading, spacing: 2) {
                                PosterLine(text: facts.mode == .arena ? "\(rank.points.components(separatedBy: " ").first ?? "")" : rank.points.uppercased(), height: 25, stretch: 1.4, alignment: .leading)
                                Text(rank.name).font(AppTheme.font(16)).lineLimit(1).minimumScaleFactor(0.7)
                            }
                        }
                        SkinMeter(rank.fraction, color: BountyCraft.ink).frame(height: 13).padding(.top, 2)
                        Text(rank.next).font(AppTheme.font(16)).lineLimit(1)
                    } else {
                        PosterLine(text: "NOTHING", height: 26)
                        Text(facts.mode == .summonersRift ? "Play your placements and a price appears." : "Play a game and a price appears.").font(AppTheme.font(15.5)).multilineTextAlignment(.center)
                    }
                }
                .padding(EdgeInsets(top: 25, leading: 19, bottom: 17, trailing: 19))
            }
        }
    }

    private var pays: some View {
        HubDoor(target: .augments) {
            Bill(seed: 53, stock: .rose, tears: [1: 18], nails: [CGPoint(x: 0.06, y: 0.07), CGPoint(x: 0.93, y: 0.93)]) {
                VStack(alignment: .leading, spacing: 7) {
                    PosterLine(text: facts.mode == .summonersRift ? "ROLES THAT PAY" : "AUGMENTS THAT PAY", role: .strong, height: 21, stretch: 1.6).padding(.leading, 10)
                    SkinRule(.thin, color: BountyCraft.ink)
                    if facts.rewards.isEmpty { Text("Nothing on the list yet.").font(AppTheme.font(15.5)) }
                    ForEach(facts.rewards) { reward in
                        HStack(spacing: 9) {
                            HubRewardIcon(reward: reward, size: 30)
                            Text(reward.name).font(AppTheme.font(15.5)).lineLimit(1).minimumScaleFactor(0.75)
                            Spacer(minLength: 4)
                            Text(reward.value).font(AppTheme.font(18, .semibold)).fixedSize()
                        }
                    }
                }
                .padding(EdgeInsets(top: 16, leading: 17, bottom: 15, trailing: 17))
            }
        }
    }

    private var today: some View {
        HubDoor(target: .matches) {
            Bill(seed: 67, nails: [CGPoint(x: 0.5, y: 0.09)]) {
                VStack(spacing: 5) {
                    HStack(spacing: 7) {
                        Text("TODAY")
                        Text(facts.todayGames == 0 ? "NOTHING YET" : "\(facts.todayWins) WON, \(facts.todayLosses) LOST").foregroundStyle(BountyCraft.red)
                    }
                    .font(AppTheme.label(21))
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
                    Text(advice).font(AppTheme.font(16.5)).multilineTextAlignment(.center).fixedSize(horizontal: false, vertical: true)
                }
                .padding(EdgeInsets(top: 25, leading: 16, bottom: 16, trailing: 16))
                .frame(maxWidth: .infinity)
            }
        }
    }

    private var advice: String {
        guard let left = facts.gamesLeft else { return "The tide is in. Set sail." }
        if left == 0 { return "Drop anchor. The sea will wait." }
        return facts.todayGames == 0 ? "\(HubFacts.word(left)) \(left == 1 ? "game" : "games"), then drop anchor." : "\(HubFacts.word(left)) more \(left == 1 ? "game" : "games"), then drop anchor."
    }
}

// MARK: - Paper

/// A bill on its nails, with anything printed on it.
struct Bill<Content: View>: View {
    let seed: Int
    var stock: BountyCraft.Stock = .cream
    var tears: [Int: CGFloat] = [:]
    /// In shares of the paper.
    var nails: [CGPoint] = []
    var folds = false
    @ViewBuilder let content: () -> Content

    var body: some View {
        content()
            .foregroundStyle(BountyCraft.ink)
            .background {
                Canvas { context, size in
                    let r = CGRect(origin: .zero, size: size).insetBy(dx: 22, dy: 22)
                    BountyCraft.bill(context, r, seed: seed, stock: stock, tears: tears, folds: folds)
                    for nail in nails { BountyCraft.nail(context, r.at(nail.x, nail.y)) }
                }
                .padding(-22)
                .allowsHitTesting(false)
            }
            .environment(\.colorScheme, .light)
            .environment(\.skinDepth, 1)
    }
}

/// An engraving between two hairlines.
private struct Print: View {
    let champion: ChampionSummary?
    let framing: ArtFraming

    var body: some View {
        Group {
            if champion == nil {
                Canvas { context, size in
                    let r = CGRect(origin: .zero, size: size), k = min(size.width, size.height) * 0.3
                    // Nobody has seen this face: a hat and a question mark.
                    context.stroke(SkinPath.circle(CGPoint(x: r.midX, y: r.midY + k * 0.25), k * 0.62), BountyCraft.ink, 3, dash: [6, 5])
                    context.fill(SkinPath.polyline([CGPoint(x: r.midX - k * 1.3, y: r.midY - k * 0.12), CGPoint(x: r.midX - k * 0.7, y: r.midY - k * 0.95), CGPoint(x: r.midX, y: r.midY - k * 0.62), CGPoint(x: r.midX + k * 0.7, y: r.midY - k * 0.95), CGPoint(x: r.midX + k * 1.3, y: r.midY - k * 0.12)], closed: true), BountyCraft.ink)
                }
            } else {
                SkinArt(champion: champion, framing: framing)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .padding(4.5)
        .overlay { Rectangle().strokeBorder(BountyCraft.ink, lineWidth: 1.6).padding(3) }
        .overlay { Rectangle().strokeBorder(BountyCraft.ink, lineWidth: 0.7) }
    }
}

private struct Swell: View {
    var body: some View { Canvas { context, size in BountyCraft.swell(context, CGRect(origin: .zero, size: size)) }.accessibilityHidden(true) }
}

/// A rubber stamp. It comes down near the end of the opening.
struct InkStamp: View, Animatable {
    let text: String
    let color: Color
    nonisolated var progress: CGFloat
    nonisolated var animatableData: CGFloat {
        get { progress }
        set { progress = newValue }
    }

    var body: some View {
        let t = min(1, max(0, (progress - 0.82) / 0.12))
        ZStack {
            Canvas { context, size in
                let r = CGRect(origin: .zero, size: size).insetBy(dx: 3, dy: 3)
                context.worn(.stamp, in: r) { layer in
                    layer.stroke(Path(r.insetBy(dx: 2, dy: 2)), color, 4.4)
                    layer.stroke(Path(r.insetBy(dx: 7.5, dy: 7.5)), color, 1.4)
                }
            }
            GeometryReader { geo in
                PosterLine(text: text, height: geo.size.height * 0.42, color: color, stretch: 1.5)
                    .padding(.horizontal, geo.size.width * 0.10)
                    .frame(maxHeight: .infinity)
            }
        }
        .scaleEffect(1 + 0.9 * (1 - t))
        .opacity(Double(t))
        .allowsHitTesting(false)
    }
}
