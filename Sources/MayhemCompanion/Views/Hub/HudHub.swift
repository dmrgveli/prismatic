import SwiftUI

/// The world after the last fight. A defeat has turned it grey, the death window says who to come back as.
struct HudHub: View {
    let facts: HubFacts
    let room: CGSize
    @Environment(AppState.self) private var app
    @State private var opened: CGFloat = 1

    private var isLost: Bool { facts.last.map { !$0.game.win } ?? false }

    var body: some View {
        let isWide = room.width >= HubStage.wideFrom, h = max(isWide ? 520 : 440, room.height)
        ZStack {
            HStack(alignment: .top, spacing: 0) {
                VStack(alignment: .leading, spacing: 0) {
                    deathWindow(isWide ? min(330, room.width * 0.27) : 218, h)
                    Spacer(minLength: 10)
                    // In a low window the console lies where the chat would be.
                    if isWide || room.height > 400 { chat(isWide) }
                }
                .padding(.leading, isWide ? 34 : 20)
                .padding(.top, 18)
                .padding(.bottom, 4)
                Spacer(minLength: 0)
                killFeed(isWide ? 6 : 4)
            }
            announcement(isWide, h)
        }
        .frame(height: h)
        .background { HudWorld(champion: app.staticData.championsById[facts.last?.game.championId ?? facts.next?.id ?? 0], grey: isLost ? opened : 0) }
        .environment(\.colorScheme, .dark)
        .modifier(OpeningClock(progress: $opened, animation: .linear(duration: 1.3).delay(0.1)))
    }

    // MARK: Death window

    @ViewBuilder private func deathWindow(_ w: CGFloat, _ h: CGFloat) -> some View {
        if let next = facts.next {
            let picture = min(w * 1.08, h * 0.50)
            HubLink(champion: next.id) {
                VStack(spacing: 7) {
                    SkinArt(champion: app.staticData.championsById[next.id], framing: .bust)
                        .frame(width: w, height: picture)
                        .clipShape(DeathWindow())
                        .overlay { DeathFrame() }
                    Text("\(isLost ? "Respawn as" : "Lock in") \(app.championName(next.id))")
                        .font(AppTheme.title(w > 260 ? 25 : 18))
                        .foregroundStyle(Color(hex: 0xFFE9B0))
                        .lineLimit(1)
                        .minimumScaleFactor(0.6)
                        .padding(.horizontal, 26)
                        .frame(maxWidth: w - 22)
                        .frame(height: w > 260 ? 50 : 40)
                        .background { HexBanner() }
                        .padding(.top, w > 260 ? -30 : -24)
                    Text(next.games == 0 ? "\(next.reason)." : "\(next.wins) of \(next.games) games won\(next.pentas > 0 ? ", \(next.pentaLine ?? "")" : "").")
                        .font(AppTheme.font(w > 260 ? 15.5 : 13.5))
                        .foregroundStyle(AppTheme.inkPrimary)
                        .multilineTextAlignment(.center)
                        .hudOutline()
                        .frame(maxWidth: w)
                }
            }
            .modifier(StaggerIn(progress: opened, order: 0, offset: CGSize(width: 0, height: -60), share: 0.4))
        }
    }

    // MARK: Announcement

    private func announcement(_ isWide: Bool, _ h: CGFloat) -> some View {
        let shift: CGFloat = isWide ? room.width * 0.09 : 70
        return VStack(spacing: isWide ? 8 : 4) {
            Spacer(minLength: 0)
            if let last = facts.last {
                VStack(spacing: 4) {
                    Text(app.championName(last.game.championId)).font(AppTheme.title(isWide ? 23 : 18)).foregroundStyle(AppTheme.inkPrimary).hudOutline()
                    HealthPlate(isEmpty: isLost, level: last.game.kills).frame(width: isWide ? 180 : 140, height: 20)
                }
                .modifier(StaggerIn(progress: opened, order: 0.15, scale: 0.8))
                Spacer(minLength: 0)
                HStack(alignment: .top, spacing: isWide ? 76 : 26) {
                    VStack(spacing: 18) {
                        float("\(last.game.kills) \(last.game.kills == 1 ? "kill" : "kills")", isWide ? 29 : 20, Color(hex: 0xF4ECD6), 0.30)
                        float("\(last.game.deaths) \(last.game.deaths == 1 ? "death" : "deaths")", isWide ? 29 : 20, Color(hex: 0xFF6A55), 0.42).offset(x: isWide ? -40 : -10)
                    }
                    VStack(spacing: 2) {
                        float("+\(last.game.assists) \(last.game.assists == 1 ? "assist" : "assists")", isWide ? 29 : 20, Color(hex: 0xFFD76A), 0.54)
                        float(last.damage.formatted(), isWide ? 43 : 28, Color(hex: 0xFF9D3C), 0.66)
                        Text("damage").font(AppTheme.font(isWide ? 16 : 13, .semibold)).foregroundStyle(Color(hex: 0xFFC089)).hudOutline()
                    }
                }
                Spacer(minLength: 0)
                Text(last.result)
                    .font(AppTheme.title(isWide ? min(94, h * 0.155) : 54))
                    .foregroundStyle(last.game.win ? Color(hex: 0x6FB8FF) : Color(hex: 0xF0503C))
                    .lineLimit(1)
                    .hudOutline(2)
                    .modifier(StaggerIn(progress: opened, order: 0.75, scale: 1.5))
                Text("\(last.time) \(facts.place)").font(AppTheme.font(isWide ? 20 : 15.5, .semibold)).foregroundStyle(AppTheme.inkPrimary).hudOutline()
                    .modifier(StaggerIn(progress: opened, order: 1, offset: CGSize(width: 0, height: 14)))
            } else {
                Text(facts.mode == .aram ? "Welcome to the bridge" : (facts.mode == .arena ? "Welcome to the Arena" : "Welcome to the Rift"))
                    .font(AppTheme.title(isWide ? 48 : 28)).foregroundStyle(Color(hex: 0xFFE9B0)).hudOutline(2)
                Text("Your first match will be told here.").font(AppTheme.font(18, .semibold)).foregroundStyle(AppTheme.inkPrimary).hudOutline()
                Spacer(minLength: 0)
            }
        }
        .padding(.top, isWide ? 26 : 34)
        .padding(.bottom, isWide ? 26 : 58)
        .offset(x: shift)
        .allowsHitTesting(false)
    }

    private func float(_ text: String, _ size: CGFloat, _ color: Color, _ order: CGFloat) -> some View {
        Text(text).font(AppTheme.title(size)).foregroundStyle(color).lineLimit(1).fixedSize().hudOutline()
            .modifier(StaggerIn(progress: opened, order: order, offset: CGSize(width: 0, height: 34), scale: 1.5, share: 0.3))
    }

    // MARK: Kill feed

    private func killFeed(_ count: Int) -> some View {
        VStack(alignment: .trailing, spacing: 6) {
            ForEach(Array(facts.recent.prefix(count).enumerated()), id: \.element.id) { i, game in
                HubLink(champion: game.championId, tip: app.gameLine(game)) {
                    HStack(spacing: 9) {
                        Text(game.line).font(AppTheme.font(14.5, .semibold)).foregroundStyle(AppTheme.inkPrimary)
                        Text(game.placement > 0 ? HubFacts.ordinal(game.placement) : (game.win ? "Victory" : "Defeat")).font(AppTheme.label(14)).foregroundStyle(game.win ? AppTheme.win : AppTheme.loss)
                        ChampionAvatarView(champion: app.staticData.championsById[game.championId], size: 33, borderColor: game.win ? AppTheme.win : AppTheme.loss)
                    }
                    .hudOutline(0.5)
                    .padding(.leading, 34)
                    .padding(.trailing, 4)
                    .frame(height: 37)
                    .background {
                        LinearGradient(colors: [.clear, (game.win ? Color(hex: 0x1D4D86) : Color(hex: 0x7E1F1A)).opacity(0.72)], startPoint: .leading, endPoint: .trailing)
                    }
                }
                .modifier(StaggerIn(progress: opened, order: CGFloat(i) / CGFloat(count), offset: CGSize(width: 180, height: 0)))
            }
            if !facts.recent.isEmpty {
                HubDoor(target: .matches) {
                    Text("All matches").font(AppTheme.label(13)).foregroundStyle(AppTheme.accent).hudOutline(0.5).padding(.trailing, 8)
                }
            }
        }
        .padding(.top, 14)
        .padding(.trailing, 8)
    }

    // MARK: Chat

    private struct Line: Identifiable { let id: Int; let name: String; let color: Color; let text: String }

    private var lines: [Line] {
        var out: [(String, Color, String)] = []
        let team = AppTheme.win, enemy = AppTheme.loss, system = AppTheme.accent
        for (i, pick) in facts.picks.dropFirst().filter({ $0.games > 0 }).prefix(2).enumerated() {
            out.append((app.championName(pick.id), team, i == 0 ? "\(pick.percent) over \(pick.games). Just saying." : "\(pick.wins) of our \(pick.games) were wins."))
        }
        if let worst = facts.seats.last, worst.winRate < 45, !facts.picks.prefix(3).contains(where: { $0.id == worst.id }) { out.append((app.championName(worst.id), enemy, "\(worst.percent). Leave me on the bench.")) }
        if let best = facts.rewards.first { out.append(("Prismatic", system, "\(best.name) wins \(best.value).")) }
        if facts.todayGames > 0 || facts.gamesLeft != nil { out.append(("Prismatic", system, facts.todayGames == 0 ? "No games yet today." : "\(facts.todayWins) won, \(facts.todayLosses) lost today.")) }
        out.append(("Prismatic", system, "\(facts.advice)."))
        return out.enumerated().map { Line(id: $0, name: $1.0, color: $1.1, text: $1.2) }
    }

    private func chat(_ isWide: Bool) -> some View {
        let lines = Array(lines.suffix(isWide ? 6 : 4))
        return VStack(alignment: .leading, spacing: 4) {
            ForEach(lines) { line in
                (Text("\(line.name): ").foregroundColor(line.color) + Text(line.text).foregroundColor(AppTheme.inkPrimary))
                    .font(AppTheme.font(isWide ? 15 : 13, .semibold))
                    .lineLimit(1)
                    .hudOutline(0.6)
                    .modifier(StaggerIn(progress: opened, order: 0.4 + 0.6 * CGFloat(line.id) / CGFloat(max(1, lines.count)), offset: CGSize(width: -30, height: 0)))
            }
        }
        .padding(.leading, isWide ? -14 : -4)
    }
}

// MARK: - Parts

extension View {
    /// Letters over the world carry a dark edge, as in the game.
    func hudOutline(_ width: CGFloat = 1) -> some View {
        shadow(color: .black.opacity(0.95), radius: 0.4 * width, x: width, y: width)
            .shadow(color: .black.opacity(0.95), radius: 0.4 * width, x: -width, y: -width * 0.4)
            .shadow(color: .black.opacity(0.7), radius: 4, y: 2)
    }
}

/// A window with a small gable and a pointed foot.
struct DeathWindow: Shape {
    func path(in r: CGRect) -> Path {
        let c = r.width * 0.03, gable = r.width * 0.10, rise = r.height * 0.035, foot = r.height * 0.075
        return SkinPath.polyline([
            CGPoint(x: r.minX, y: r.minY + rise + c), CGPoint(x: r.minX + c, y: r.minY + rise), CGPoint(x: r.midX - gable, y: r.minY + rise), CGPoint(x: r.midX, y: r.minY), CGPoint(x: r.midX + gable, y: r.minY + rise),
            CGPoint(x: r.maxX - c, y: r.minY + rise), CGPoint(x: r.maxX, y: r.minY + rise + c), CGPoint(x: r.maxX, y: r.maxY - foot), CGPoint(x: r.midX, y: r.maxY), CGPoint(x: r.minX, y: r.maxY - foot)
        ], closed: true)
    }
}

private struct DeathFrame: View {
    var body: some View {
        Canvas { context, size in
            let r = CGRect(origin: .zero, size: size).insetBy(dx: 8, dy: 8), path = DeathWindow().path(in: r)
            context.rim(path, .black.opacity(0.6), width: 16, blur: 6)
            context.stroke(path, HudCraft.key, 8.4, join: .miter)
            context.stroke(path, with: HudCraft.bronze(r, lit: true), lineWidth: 4.6)
            context.stroke(path, Color(hex: 0xFFF6D6, alpha: 0.6), 0.9)
        }
        .padding(-8)
        .allowsHitTesting(false)
    }
}

/// The name plate below the window.
private struct HexBanner: View {
    var body: some View {
        Canvas { context, size in
            let r = CGRect(origin: .zero, size: size).insetBy(dx: 12, dy: 12), n = r.height * 0.5
            let path = SkinPath.polyline([CGPoint(x: r.minX, y: r.midY), CGPoint(x: r.minX + n, y: r.minY), CGPoint(x: r.maxX - n, y: r.minY), CGPoint(x: r.maxX, y: r.midY), CGPoint(x: r.maxX - n, y: r.maxY), CGPoint(x: r.minX + n, y: r.maxY)], closed: true)
            HudCraft.frame(context, path, r, metal: 3, lit: true, seed: 6)
        }
        .padding(-12)
        .allowsHitTesting(false)
    }
}

/// The bar over a champion's head, with the number of kills where the level would be.
private struct HealthPlate: View {
    let isEmpty: Bool
    let level: Int
    var body: some View {
        HStack(spacing: 0) {
            Text("\(level)").font(AppTheme.label(12.5)).foregroundStyle(AppTheme.inkPrimary).frame(width: 24)
                .frame(maxHeight: .infinity)
                .background { Rectangle().fill(HudCraft.key).overlay { Rectangle().strokeBorder(Color(hex: 0x8D713E), lineWidth: 1.4) } }
            Canvas { context, size in
                HudCraft.bar(context, CGRect(origin: .zero, size: size).insetBy(dx: 1, dy: 3), [MeterPart(share: isEmpty ? 0 : 0.72, color: AppTheme.ally)], ticks: isEmpty ? 0 : 14)
            }
        }
    }
}
