import SwiftUI

/// The fly-posted wall: the last match torn out and crossed over, the next pick crowned, the last 24 games on a strip of tape.
struct MayhemHub: View {
    let facts: HubFacts
    let room: CGSize
    @Environment(AppState.self) private var app
    @State private var pasted: CGFloat = 1

    var body: some View {
        Group { if room.width >= HubStage.wideFrom { wide } else { compact } }
            .modifier(OpeningClock(progress: $pasted, animation: .linear(duration: 1.2).delay(0.05)))
    }

    private var wide: some View {
        let h = max(600, room.height), band: CGFloat = 104, w = room.width, top = h - band - 6
        return VStack(spacing: 6) {
            ZStack(alignment: .topLeading) {
                hero.frame(width: w * 0.385, height: top).offset(x: w * 0.345)
                VStack(alignment: .leading, spacing: 0) {
                    lastPhoto(w * 0.335, top * 0.60)
                    shout.padding(.top, 2).padding(.leading, 26)
                    Spacer(minLength: 4)
                    rewards.padding(.leading, 20)
                }
                .frame(width: w * 0.40, height: top - 8, alignment: .topLeading)
                .padding(.top, 8)
                nextNotes(1).frame(width: w * 0.245, height: top - 8, alignment: .topLeading).offset(x: w * 0.745, y: 4)
            }
            .frame(width: w, height: top, alignment: .topLeading)
            strip(24)
        }
        .frame(height: h)
    }

    private var compact: some View {
        let w = room.width
        return VStack(spacing: 12) {
            ZStack(alignment: .topLeading) {
                hero.frame(width: w * 0.55, height: 430)
                nextNotes(0.86).frame(width: w * 0.42, height: 420, alignment: .topLeading).offset(x: w * 0.555, y: 8)
            }
            .frame(width: w, height: 430, alignment: .topLeading)
            HStack(alignment: .top, spacing: 10) {
                lastPhoto(w * 0.50, 262)
                VStack(alignment: .leading, spacing: 16) { shout; rewards }.frame(maxWidth: .infinity, alignment: .leading)
            }
            .padding(.trailing, 12)
            strip(16)
        }
    }

    // MARK: Last match

    @ViewBuilder private func lastPhoto(_ w: CGFloat, _ h: CGFloat) -> some View {
        if let last = facts.last {
            HubLink(champion: last.game.championId, tip: "Your last match: \(app.gameLine(last.game))") {
                ZStack(alignment: .bottomLeading) {
                    ZStack {
                        Canvas { context, size in context.swash(CGRect(origin: .zero, size: size).insetBy(dx: -30, dy: 10), strokes: 6, last.game.win ? MayhemCraft.yellow : MayhemCraft.cyan, seed: 5, slant: 0.05) }
                        SkinArt(champion: app.staticData.championsById[last.game.championId], framing: .bust)
                    }
                    .clipShape(TornShape(seed: 41, rough: 2.6, step: 9))
                    .padding(7)
                    .background { Canvas { context, size in MayhemCraft.scrap(context, CGRect(origin: .zero, size: size).insetBy(dx: 14, dy: 14), seed: 5) }.padding(-14) }
                    .overlay {
                        Canvas { context, size in
                            let r = CGRect(origin: .zero, size: size)
                            MayhemCraft.tape(context, CGRect(x: r.width * 0.36, y: -8, width: r.width * 0.28, height: 27), MayhemCraft.yellow, seed: 8)
                            if last.game.win {
                                MayhemCraft.crown(context, r.at(0.60, 0.16), r.width * 0.22, 8, MayhemCraft.pink, seed: 6, turn: 6)
                            } else {
                                MayhemCraft.cross(context, r.at(0.62, 0.30), r.width * 0.075, 12, MayhemCraft.pink, seed: 15)
                                MayhemCraft.cross(context, r.at(0.80, 0.28), r.width * 0.062, 11, MayhemCraft.pink, seed: 14)
                            }
                        }
                    }
                    VStack(alignment: .leading, spacing: -3) {
                        TapeLabel(text: last.score, size: 24, color: MayhemCraft.ink, seed: 21).rotationEffect(.degrees(-2.4)).padding(.leading, w * 0.08)
                        TapeLabel(text: "\(last.damage.formatted()) dmg, \(last.minutes) min", size: 17, color: MayhemCraft.pink, seed: 22).rotationEffect(.degrees(1.2)).padding(.leading, w * 0.40)
                    }
                    .padding(.bottom, 13)
                }
            }
            .frame(width: w, height: h)
            .rotationEffect(.degrees(-2.4))
            .padding(.leading, 14)
            .modifier(StaggerIn(progress: pasted, order: 0, offset: CGSize(width: -120, height: -40), degrees: -16, scale: 1.15, share: 0.4))
        } else {
            VStack(alignment: .leading, spacing: 10) {
                Text("No match yet").font(AppTheme.title(38))
                Text("Your next one gets pasted up right here.").font(AppTheme.font(17))
            }
            .foregroundStyle(AppTheme.inkPrimary)
            .padding(26)
            .frame(width: w, height: h * 0.7)
            .skinPlate(AppTheme.panel)
            .rotationEffect(.degrees(-1.6))
            .padding(14)
        }
    }

    private var word: String {
        guard let last = facts.last else { return "ready?" }
        if last.game.win { return last.game.deaths == 0 ? "flawless" : (last.game.kills >= 20 ? "boom!" : "yesss") }
        return last.game.deaths >= 15 ? "whoops" : (last.game.kills + last.game.assists >= 40 ? "so close" : "ouch")
    }

    private var shout: some View {
        let isWin = facts.last?.game.win ?? true
        return Text(word)
            .font(AppTheme.title(room.width >= HubStage.wideFrom ? 74 : 52))
            .foregroundStyle(AppTheme.inkPrimary)
            .lineLimit(1)
            .fixedSize()
            .rotationEffect(.degrees(-3.5))
            .background(alignment: .bottom) { MarkerLine(color: isWin ? MayhemCraft.cyan : MayhemCraft.pink, width: 7, seed: 2).frame(height: 18).offset(y: -4) }
            .modifier(StaggerIn(progress: pasted, order: 0.6, scale: 1.7))
    }

    private var rewards: some View {
        HubDoor(target: .augments) {
            HStack(alignment: .center, spacing: 14) {
                ForEach(Array(facts.rewards.enumerated()), id: \.element.id) { i, reward in
                    HStack(spacing: 7) {
                        HubRewardIcon(reward: reward, size: 42)
                            .overlay { MarkerRing(color: [MayhemCraft.pink, MayhemCraft.cyan, MayhemCraft.yellow][i % 3], seed: i + 4).padding(-5) }
                        VStack(alignment: .leading, spacing: 0) {
                            Text(reward.name).font(AppTheme.font(13)).lineLimit(2).fixedSize(horizontal: false, vertical: true)
                            Text(reward.value).font(AppTheme.font(18, .semibold)).fixedSize()
                        }
                        .foregroundStyle(AppTheme.inkPrimary)
                    }
                    .frame(maxWidth: 158, alignment: .leading)
                    .modifier(StaggerIn(progress: pasted, order: 0.6 + CGFloat(i) * 0.12, scale: 1.4))
                }
            }
        }
    }

    // MARK: Next pick

    @ViewBuilder private var hero: some View {
        ZStack {
            BrushSwash(progress: pasted, color: MayhemCraft.yellow, seed: 8).padding(.vertical, 4).padding(.horizontal, -50)
            if let next = facts.next {
                HubLink(champion: next.id) {
                    SkinArt(champion: app.staticData.championsById[next.id], framing: .body)
                        .mask(LinearGradient(stops: [.init(color: .clear, location: 0), .init(color: .black, location: 0.05), .init(color: .black, location: 0.95), .init(color: .clear, location: 1)], startPoint: .leading, endPoint: .trailing))
                        .contentShape(Rectangle())
                }
                .modifier(StaggerIn(progress: pasted, order: 0.35, scale: 1.06))
                Crown(seed: 9).frame(height: 78).frame(maxHeight: .infinity, alignment: .top).padding(.top, 4).offset(x: 8)
                    .modifier(StaggerIn(progress: pasted, order: 0.95, offset: CGSize(width: 0, height: -120), degrees: -24))
            }
        }
    }

    @ViewBuilder private func nextNotes(_ k: CGFloat) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            if let next = facts.next {
                let name = app.championName(next.id)
                Text(name)
                    .font(AppTheme.title((name.count > 9 ? 56 : 78) * k))
                    .lineLimit(1)
                    .minimumScaleFactor(0.45)
                    .rotationEffect(.degrees(-3), anchor: .leading)
                    .overlay(alignment: .bottom) { MarkerLine(color: MayhemCraft.cyan, width: 8, seed: 3).frame(height: 20).offset(y: 10) }
                    .modifier(StaggerIn(progress: pasted, order: 0.4, offset: CGSize(width: 90, height: 0), degrees: 5))
                HStack(spacing: 0) {
                    ArrowDoodle().frame(width: 74 * k, height: 44 * k).offset(x: -26 * k, y: 6)
                    Text(next.games == 0 ? "try this one" : "go get 'em").font(AppTheme.title(31 * k)).rotationEffect(.degrees(-2)).fixedSize().offset(x: -18 * k)
                }
                .padding(.top, 18 * k)
                VStack(alignment: .leading, spacing: 5) {
                    if next.games > 0 {
                        TapeLabel(text: "\(next.percent) wins", size: 27 * k, color: MayhemCraft.ink, seed: 34).rotationEffect(.degrees(-1.6))
                        TapeLabel(text: "\(next.wins) of \(next.games) games", size: 19 * k, color: MayhemCraft.ink, seed: 24).rotationEffect(.degrees(1.2)).padding(.leading, 22)
                    } else {
                        TapeLabel(text: "never played", size: 24 * k, color: MayhemCraft.ink, seed: 34).rotationEffect(.degrees(-1.6))
                    }
                    if let pentas = next.pentaLine { TapeLabel(text: pentas, size: 19 * k, color: MayhemCraft.pink, seed: 25).rotationEffect(.degrees(-1.2)) }
                }
                .padding(.top, 14 * k)
                .modifier(StaggerIn(progress: pasted, order: 0.6, offset: CGSize(width: 140, height: 0), degrees: 6))
            }
            Spacer(minLength: 6)
            if let rank = facts.standing {
                HubDoor(target: .rank) {
                    VStack(alignment: .leading, spacing: 0) {
                        Text(rank.points).font(AppTheme.title(29 * k)).rotationEffect(.degrees(-2))
                        RocketMeter(share: rank.fraction).frame(height: 40 * k)
                        Text("\(rank.name), \(rank.next)").font(AppTheme.font(16 * k)).lineLimit(1).minimumScaleFactor(0.7)
                    }
                }
                .modifier(StaggerIn(progress: pasted, order: 0.8, offset: CGSize(width: 60, height: 0)))
            }
            HubDoor(target: .matches) {
                HStack(spacing: 10) {
                    BombDoodle().frame(width: 84 * k, height: 84 * k)
                    VStack(alignment: .leading, spacing: 1) {
                        Text(facts.todayGames == 0 ? "nothing today" : "\(facts.todayWins) won, \(facts.todayLosses) lost today")
                        Text(facts.gamesLeft.map { $0 == 0 ? "stop. now." : "\($0) more, then stop" } ?? "light the fuse")
                    }
                    .font(AppTheme.font(17.5 * k))
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
                }
            }
            .modifier(StaggerIn(progress: pasted, order: 0.95, offset: CGSize(width: 60, height: 0)))
        }
        .foregroundStyle(AppTheme.inkPrimary)
    }

    // MARK: Strip

    private func strip(_ count: Int) -> some View {
        let games = Array(facts.recent.prefix(count))
        return GeometryReader { geo in
            let step = (geo.size.width - 36) / CGFloat(count), side = min(step * 0.96, 56)
            VStack(alignment: .leading, spacing: 5) {
                Text(games.isEmpty ? "nothing taped up yet" : "last \(games.count): \(games.filter(\.win).count) won, \(games.filter { !$0.win }.count) lost").font(AppTheme.title(20)).foregroundStyle(MayhemCraft.white)
                HStack(spacing: 0) {
                    ForEach(Array(games.enumerated()), id: \.element.id) { i, game in
                        HubLink(champion: game.championId, tip: app.gameLine(game)) {
                            ChampionAvatarView(champion: app.staticData.championsById[game.championId], size: side, borderColor: game.win ? AppTheme.win : AppTheme.loss)
                        }
                        .rotationEffect(.degrees(Double((game.championId * 5 + i * 3) % 9) - 4))
                        .offset(y: CGFloat(i % 3 - 1) * 2)
                        .frame(width: step)
                        .modifier(StaggerIn(progress: pasted, order: CGFloat(i) / CGFloat(count), offset: CGSize(width: 0, height: 70), degrees: 30))
                    }
                }
            }
            .padding(.horizontal, 18)
            .padding(.top, 9)
        }
        .frame(height: 104)
        .background { Canvas { context, size in MayhemCraft.tape(context, CGRect(x: -20, y: 12, width: size.width + 40, height: size.height - 12), MayhemCraft.ink, seed: 3) }.padding(.top, -12).padding(.bottom, -4) }
        .environment(\.colorScheme, .light)
    }
}

// MARK: - Doodles

/// Words on a strip of tape.
struct TapeLabel: View {
    let text: String
    let size: CGFloat
    let color: Color
    let seed: Int

    var body: some View {
        Text(text)
            .font(AppTheme.font(size, .semibold))
            .foregroundStyle(color == MayhemCraft.ink ? MayhemCraft.white : MayhemCraft.ink)
            .lineLimit(1)
            .fixedSize()
            .padding(.horizontal, size * 0.8)
            .padding(.vertical, size * 0.15)
            .background { Canvas { context, box in MayhemCraft.tape(context, CGRect(origin: .zero, size: box).insetBy(dx: 6, dy: 6), color, seed: seed) }.padding(-6) }
    }
}

struct MarkerLine: View {
    let color: Color
    let width: CGFloat
    let seed: Int
    var body: some View {
        Canvas { context, size in
            let r = CGRect(origin: .zero, size: size)
            context.marker([r.at(0.01, 0.62), r.at(0.35, 0.42), r.at(0.99, 0.32)], width, color, seed: seed, passes: 3)
        }
        .accessibilityHidden(true)
        .allowsHitTesting(false)
    }
}

struct MarkerRing: View {
    let color: Color
    let seed: Int
    var body: some View {
        Canvas { context, size in MayhemCraft.loop(context, CGPoint(x: size.width / 2, y: size.height / 2), size.width / 2 - 3, size.height / 2 - 3, 3.4, color, turns: 1.4, seed: seed) }.allowsHitTesting(false)
    }
}

/// A wide brush going back and forth, as far as the opening has come.
private struct BrushSwash: View {
    let progress: CGFloat
    let color: Color
    let seed: Int
    var body: some View {
        ProgressCanvas(progress) { context, size, t in
            let open = min(1, t * 2.2)
            context.clip(to: Path(CGRect(x: 0, y: 0, width: size.width, height: size.height * open)))
            context.swash(CGRect(origin: .zero, size: size).insetBy(dx: 56, dy: 28), strokes: 9, color, seed: seed, slant: 0.09)
            context.splat(CGPoint(x: size.width * 0.93, y: size.height * 0.10), 60, color, count: 18, seed: 22)
        }
    }
}

private struct Crown: View {
    let seed: Int
    var body: some View {
        Canvas { context, size in MayhemCraft.crown(context, CGPoint(x: size.width * 0.44, y: size.height * 0.56), min(108, size.width * 0.3), 8.5, MayhemCraft.pink, seed: seed, turn: -7) }.allowsHitTesting(false)
    }
}

private struct ArrowDoodle: View {
    var body: some View {
        Canvas { context, size in
            let r = CGRect(origin: .zero, size: size)
            MayhemCraft.arrow(context, [r.at(0.96, 0.70), r.at(0.62, 0.92), r.at(0.34, 0.62), r.at(0.08, 0.18)], 6.5, AppTheme.inkPrimary, head: 17, seed: 7)
        }
        .allowsHitTesting(false)
    }
}

/// How far the rocket has flown is how far the rank has come.
struct RocketMeter: View {
    let share: Double
    var body: some View {
        let share = CGFloat(min(max(share, 0), 1))
        Canvas { context, size in
            let r = CGRect(origin: .zero, size: size), k = size.height / 72, x = size.height * 0.9 + (size.width - size.height * 1.9) * share
            context.stroke(SkinPath.line(r.at(0.02, 0.6), r.at(0.98, 0.6)), AppTheme.inkPrimary.opacity(0.3), 1.6, dash: [3, 6], cap: .round)
            if x > 40 {
                context.marker([r.at(0.01, 0.66), CGPoint(x: x * 0.5, y: r.height * 0.36), CGPoint(x: x - 34 * k, y: r.height * 0.54)], 4.2, AppTheme.inkPrimary, seed: 4)
                context.marker([r.at(0, 0.84), CGPoint(x: x * 0.5, y: r.height * 0.58), CGPoint(x: x - 38 * k, y: r.height * 0.76)], 4.2, MayhemCraft.cyan, seed: 5)
            }
            MayhemCraft.rocket(context, CGPoint(x: x, y: r.height * 0.52), k * 0.78, turn: -7)
        }
        .accessibilityHidden(true)
    }
}

/// The fuse burns while there is still something to win.
struct BombDoodle: View {
    var body: some View {
        Canvas { context, size in
            let r = CGRect(origin: .zero, size: size), k = size.width * 0.30, o = r.at(0.40, 0.62)
            MayhemCraft.bomb(context, o, k)
            context.marker([CGPoint(x: o.x + k * 0.62, y: o.y - k * 0.86), r.at(0.70, 0.20), r.at(0.82, 0.22)], 4, AppTheme.inkPrimary, seed: 2)
        }
        .overlay {
            SkinClock(fps: 7) { t in
                let beat = Int(t * 7) % 6
                Canvas { context, size in MayhemCraft.spark(context, CGRect(origin: .zero, size: size).at(0.86, 0.20), size.width * (beat % 2 == 0 ? 0.13 : 0.10), seed: beat) }
            }
        }
        .accessibilityHidden(true)
    }
}
