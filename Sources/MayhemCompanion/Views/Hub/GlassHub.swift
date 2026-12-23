import SwiftUI

/// A cathedral wall: the last match and the next pick in two lancets, the last 24 games as a rose window between them.
struct GlassHub: View {
    let facts: HubFacts
    let room: CGSize
    @Environment(AppState.self) private var app

    var body: some View {
        if room.width >= HubStage.wideFrom { wide } else { compact }
    }

    private var wide: some View {
        let h = max(560, room.height - 8), side = min(max(room.width * 0.238, 232), 330)
        return HStack(alignment: .bottom, spacing: 24) {
            lastWindow.frame(width: side)
            VStack(spacing: 22) {
                GlassRose(facts: facts)
                predella.frame(height: min(max(h * 0.235, 142), 176))
            }
            nextWindow.frame(width: side)
        }
        .padding(EdgeInsets(top: 8, leading: 24, bottom: 22, trailing: 24))
        .frame(height: h)
    }

    private var compact: some View {
        VStack(spacing: 24) {
            HStack(alignment: .bottom, spacing: 22) {
                nextWindow.frame(width: max(208, room.width * 0.32))
                GlassRose(facts: facts)
            }
            .frame(height: 440)
            predella.frame(height: 150)
            lastPane
        }
        .padding(EdgeInsets(top: 8, leading: 22, bottom: 22, trailing: 22))
    }

    // MARK: Windows

    @ViewBuilder private var lastWindow: some View {
        if let last = facts.last {
            HubLink(champion: last.game.championId) {
                GlassWindow(champion: app.staticData.championsById[last.game.championId], isBroken: !last.game.win, first: .glassRed, second: .glassBlue) { k in
                    Text(app.championName(last.game.championId)).font(AppTheme.title(36 * k)).lineLimit(1).minimumScaleFactor(0.5)
                    Text("\(last.result), \(last.time)").font(AppTheme.font(15.5 * k, .semibold)).foregroundStyle(last.game.win ? AppTheme.win : AppTheme.loss)
                    Text(last.score).font(AppTheme.title(29 * k)).lineLimit(1).minimumScaleFactor(0.6).padding(.vertical, 2)
                    Text("\(last.damage.formatted()) damage").font(AppTheme.font(13.5 * k))
                    Text(last.habit).font(AppTheme.font(13.5 * k)).lineLimit(1).minimumScaleFactor(0.8)
                }
            }
        } else {
            GlassWindow(champion: nil, isBroken: false, first: .glassRed, second: .glassBlue) { k in
                Text("No match yet").font(AppTheme.title(30 * k))
                Text("Your next match will be set in this window.").font(AppTheme.font(14 * k)).foregroundStyle(AppTheme.inkSecondary)
            }
        }
    }

    @ViewBuilder private var nextWindow: some View {
        if let next = facts.next {
            HubLink(champion: next.id) {
                GlassWindow(champion: app.staticData.championsById[next.id], isBroken: false, first: .glassGold, second: .glassRed) { k in
                    Text(app.championName(next.id)).font(AppTheme.title(36 * k)).lineLimit(1).minimumScaleFactor(0.5)
                    Text(next.reason).font(AppTheme.font(15.5 * k, .semibold)).foregroundStyle(AppTheme.win).lineLimit(1).minimumScaleFactor(0.8)
                    if next.games > 0 { Text("\(next.percent) won").font(AppTheme.title(29 * k)).lineLimit(1).minimumScaleFactor(0.6).padding(.vertical, 2) }
                    Text(next.record).font(AppTheme.font(13.5 * k))
                    if let pentas = next.pentaLine { Text(pentas).font(AppTheme.font(13.5 * k)) }
                }
            }
        }
    }

    /// The last match as one wide pane, where there is no room for a second window.
    @ViewBuilder private var lastPane: some View {
        if let last = facts.last {
            HubLink(champion: last.game.championId) {
                SkinBanner(champion: app.staticData.championsById[last.game.championId], height: 148) {
                    VStack(alignment: .leading, spacing: 4) {
                        Text("\(last.result), \(last.time)").font(AppTheme.font(14, .semibold)).foregroundStyle(last.game.win ? AppTheme.win : AppTheme.loss)
                        Text(app.championName(last.game.championId)).font(AppTheme.title(32)).foregroundStyle(AppTheme.inkPrimary)
                        Text("\(last.score), \(last.damage.formatted()) damage").font(AppTheme.font(14)).foregroundStyle(AppTheme.inkSecondary)
                    }
                }
            }
        }
    }

    // MARK: Panes below the rose

    private var predella: some View {
        HStack(spacing: 18) {
            HubDoor(target: .matches) { today }
            HubDoor(target: .rank) { standing }
            HubDoor(target: .augments) { rewards }
        }
    }

    private var today: some View {
        VStack(spacing: 5) {
            Text("Today").font(AppTheme.font(15, .semibold))
            HStack(spacing: 9) {
                Text("\(facts.todayWins)").foregroundStyle(AppTheme.win)
                Text("–")
                Text("\(facts.todayLosses)").foregroundStyle(AppTheme.loss)
            }
            .font(AppTheme.title(38))
            .lineLimit(1)
            Text(facts.advice).font(AppTheme.font(14)).multilineTextAlignment(.center).lineLimit(2).minimumScaleFactor(0.85)
        }
        .foregroundStyle(AppTheme.inkPrimary)
        .padding(12)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .skinPlate(AppTheme.panel)
    }

    @ViewBuilder private var standing: some View {
        VStack(alignment: .leading, spacing: 5) {
            if let rank = facts.standing {
                HStack(spacing: 8) {
                    SkinCrest(height: rank.height, color: rank.color, size: 50)
                    VStack(alignment: .leading, spacing: 1) {
                        Text(rank.name).font(AppTheme.title(rank.name.count > 12 ? 17 : 21)).foregroundStyle(AppTheme.accent).lineLimit(2).minimumScaleFactor(0.7)
                        Text(rank.points).font(AppTheme.font(17, .semibold)).foregroundStyle(AppTheme.inkPrimary).lineLimit(1)
                    }
                }
                Spacer(minLength: 0)
                Text(rank.next).font(AppTheme.font(13.5)).foregroundStyle(AppTheme.inkSecondary)
                SkinMeter(rank.fraction, color: AppTheme.gold).frame(height: 14)
            } else {
                Text("No rank yet").font(AppTheme.title(22)).foregroundStyle(AppTheme.accent)
                Text(facts.mode == .summonersRift ? "Play your placements to fill this pane." : "It starts with your first synced game.").font(AppTheme.font(13.5)).foregroundStyle(AppTheme.inkSecondary)
                Spacer(minLength: 0)
            }
        }
        .padding(13)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .skinPlate(AppTheme.surface)
    }

    private var rewards: some View {
        VStack(alignment: .leading, spacing: 7) {
            if facts.rewards.isEmpty {
                Text(facts.rewardsTitle).font(AppTheme.font(15, .semibold))
                Text("They show up after a few games.").font(AppTheme.font(13.5)).foregroundStyle(AppTheme.inkSecondary)
            }
            ForEach(facts.rewards) { reward in
                HStack(spacing: 9) {
                    HubRewardIcon(reward: reward, size: 32)
                    VStack(alignment: .leading, spacing: -1) {
                        Text(reward.name).font(AppTheme.font(13.5)).lineLimit(1).minimumScaleFactor(0.8)
                        Text(reward.value).font(AppTheme.font(14, .semibold))
                    }
                }
            }
        }
        .foregroundStyle(AppTheme.inkPrimary)
        .padding(12)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
        .skinPlate(AppTheme.panel)
    }
}

/// An augment, or the champion that stands for a role.
struct HubRewardIcon: View {
    let reward: HubFacts.Reward
    var size: CGFloat = 32
    @Environment(AppState.self) private var app

    var body: some View {
        if let id = reward.championId {
            ChampionAvatarView(champion: app.staticData.championsById[id], size: size)
        } else {
            SkinBadge(url: reward.icon, size: size, color: reward.color)
        }
    }
}

// MARK: - Lancet

struct LancetShape: Shape {
    var inset: CGFloat = 0
    func path(in rect: CGRect) -> Path { SkinPath.lancet(rect.insetBy(dx: inset, dy: inset)) }
}

/// A pointed window with a champion in it and an inscription at its foot. A lost match has cracked it.
struct GlassWindow<Foot: View>: View {
    let champion: ChampionSummary?
    let isBroken: Bool
    let first: SkinTexture
    let second: SkinTexture
    /// Gets the scale for its lettering.
    @ViewBuilder let foot: (CGFloat) -> Foot
    @State private var opening: CGFloat = 1

    var body: some View {
        GeometryReader { geo in
            let k = min(1.12, max(0.76, geo.size.width / 280)), margin: CGFloat = 7
            ZStack(alignment: .bottom) {
                Canvas { context, size in
                    let path = SkinPath.lancet(CGRect(origin: .zero, size: size).insetBy(dx: margin, dy: margin))
                    GlassCraft.reveal(context, path, 1.05)
                    context.fill(path, GlassCraft.night)
                    context.texture(.glassField, in: path, bounds: path.boundingRect, opacity: 0.7)
                }
                SkinArt(champion: champion, framing: .body)
                    .clipShape(LancetShape())
                    .padding(margin)
                    .brightness(isBroken ? -0.06 : 0)
                    .saturation(isBroken ? 0.85 : 1)
                if isBroken { GlassCrack(progress: opening).clipShape(LancetShape(inset: 2)).padding(margin) }
                Canvas { context, size in
                    let path = SkinPath.lancet(CGRect(origin: .zero, size: size).insetBy(dx: margin, dy: margin))
                    GlassWork.border(context, path, width: 7, first: first, second: second)
                    context.stroke(path, GlassCraft.lead, 5, join: .round)
                }
                VStack(alignment: .leading, spacing: 1) { foot(k) }
                    .foregroundStyle(AppTheme.inkPrimary)
                    .padding(EdgeInsets(top: 24 * k, leading: 15 * k, bottom: 14, trailing: 12))
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background { InscriptionPane() }
                    .environment(\.colorScheme, .light)
                    .padding(.horizontal, margin + 14)
                    .padding(.bottom, margin)
            }
        }
        .modifier(OpeningClock(progress: $opening, animation: .easeOut(duration: 1.1).delay(0.55)))
    }
}

/// Parchment glass with an open-book top.
private struct InscriptionPane: View {
    var body: some View {
        Canvas { context, size in
            let w = size.width, h = size.height, rise: CGFloat = 14
            var path = Path()
            path.move(to: CGPoint(x: 0, y: rise))
            path.addQuadCurve(to: CGPoint(x: w / 2, y: rise * 0.8), control: CGPoint(x: w / 4, y: -rise * 0.5))
            path.addQuadCurve(to: CGPoint(x: w, y: rise), control: CGPoint(x: w * 0.75, y: -rise * 0.5))
            path.addLine(to: CGPoint(x: w, y: h))
            path.addLine(to: CGPoint(x: 0, y: h))
            path.closeSubpath()
            context.fill(path, AppTheme.panel)
            context.texture(.glassPale, in: path, bounds: CGRect(origin: .zero, size: size), opacity: 0.75, seed: 9)
            context.rim(path, GlassCraft.patina.opacity(0.5), width: 20, blur: 7)
            context.stroke(path, GlassCraft.lead, 5, join: .round)
        }
        .allowsHitTesting(false)
    }
}

/// Cracks run down from the point of impact, and two pieces drop out.
private struct GlassCrack: View {
    let progress: CGFloat

    private static let runs: [[(CGFloat, CGFloat)]] = [
        [(0.567, 0.204), (0.540, 0.258), (0.627, 0.312), (0.573, 0.380), (0.667, 0.448), (0.627, 0.510), (0.713, 0.584), (0.687, 0.697)],
        [(0.540, 0.258), (0.387, 0.289), (0.287, 0.272), (0.147, 0.326)], [(0.627, 0.312), (0.787, 0.295), (0.933, 0.334)],
        [(0.573, 0.380), (0.413, 0.428), (0.353, 0.501), (0.207, 0.541)], [(0.667, 0.448), (0.833, 0.479), (0.940, 0.465)],
        [(0.627, 0.510), (0.480, 0.567), (0.467, 0.637), (0.340, 0.697)]
    ]
    private static let holes: [[(CGFloat, CGFloat)]] = [
        [(0.540, 0.258), (0.440, 0.278), (0.460, 0.343), (0.573, 0.380), (0.627, 0.312)], [(0.667, 0.448), (0.787, 0.470), (0.747, 0.524), (0.687, 0.547), (0.627, 0.510)]
    ]

    var body: some View {
        ProgressCanvas(progress) { context, size, t in
            func at(_ p: (CGFloat, CGFloat)) -> CGPoint { CGPoint(x: p.0 * size.width, y: p.1 * size.height) }
            let opened = min(1, max(0, (t - 0.25) / 0.2))
            for hole in Self.holes {
                let path = SkinPath.polyline(hole.map(at), closed: true)
                context.fill(path, Color(hex: 0x0C0E14, alpha: Double(opened)))
            }
            var lines = Path()
            for (i, run) in Self.runs.enumerated() {
                let share = min(1, max(0, t * 2.4 - CGFloat(i) * 0.18))
                if share > 0.01 { lines.addPath(SkinPath.polyline(run.map(at)).trimmedPath(from: 0, to: share)) }
            }
            context.stroke(lines, Color(hex: 0x0A0C08), 4, join: .round)
            context.stroke(lines.offsetBy(dx: -1.4, dy: -0.9), Color(hex: 0xEEF6D8), 1.2, join: .round)
            // The pieces fall inward and are gone.
            let fall = (t - 0.28) / 0.72
            guard fall > 0, fall < 1 else { return }
            var random = SkinRandom(5)
            for hole in Self.holes {
                let start = at((hole.map(\.0).reduce(0, +) / CGFloat(hole.count), hole.map(\.1).reduce(0, +) / CGFloat(hole.count)))
                for _ in 0..<7 {
                    let drift = random.range(-70, 70), drop = random.range(0.7, 1.2) * size.height * 0.8 * fall * fall, turn = random.range(-260, 260) * fall, r = random.range(6, 15)
                    var piece = context
                    piece.translateBy(x: start.x + random.range(-14, 14) + drift * fall, y: start.y + random.range(-18, 18) + drop)
                    piece.rotate(by: .degrees(Double(turn)))
                    piece.opacity = Double(1 - fall * fall)
                    let shard = SkinPath.polyline([CGPoint(x: -r, y: -r * 0.4), CGPoint(x: r * 0.7, y: -r * 0.8), CGPoint(x: r * 0.3, y: r)], closed: true)
                    piece.fill(shard, Color(hex: random.pick([0x7FB04A, 0xD2742C, 0x2F9E8E, 0xE9DDB2])))
                    piece.stroke(shard, GlassCraft.lead, 1.4)
                }
            }
        }
    }
}

// MARK: - Rose window

/// One petal per game, newest at the top and then clockwise, with the champion of that game outside it.
struct GlassRose: View {
    let facts: HubFacts
    @Environment(AppState.self) private var app
    @State private var lit: CGFloat = 1
    @State private var pointed: Int?

    private static let count = 24

    var body: some View {
        GeometryReader { geo in
            let size = geo.size, reach = max(60, min((size.width / 2 - 10) / 1.09, size.height / 2 - 6)), center = CGPoint(x: size.width / 2, y: size.height / 2)
            ZStack {
                Canvas { context, _ in stone(context, size, center, reach) }
                petals(center, reach)
                ForEach(Array(facts.recent.enumerated()), id: \.element.id) { i, game in
                    let spot = CGPoint.dial(center, reach * 0.86, CGFloat(i) * 15), d = reach * 0.198
                    ChampionAvatarView(champion: app.staticData.championsById[game.championId], size: d, borderColor: game.win ? Color(hex: 0x3F86EE) : Color(hex: 0xD23A45))
                        .scaleEffect(pointed == i ? 1.24 : 1)
                        .opacity(Double(min(1, max(0, lit * 30 - CGFloat(i)))))
                        .position(spot)
                }
                eye(reach).position(center)
            }
            .contentShape(Circle().path(in: CGRect(center: center, radius: reach)))
            .onContinuousHover { phase in
                var found: Int?
                if case .active(let p) = phase {
                    let d = hypot(p.x - center.x, p.y - center.y) / reach
                    if d > 0.36, d < 1 {
                        let angle = (atan2(p.y - center.y, p.x - center.x) * 180 / .pi + 90 + 367.5).truncatingRemainder(dividingBy: 360), i = Int(angle / 15) % Self.count
                        if facts.recent.indices.contains(i) { found = i }
                    }
                }
                if found != pointed { withAnimation(.easeOut(duration: 0.2)) { pointed = found } }
            }
            .onTapGesture { if let pointed, facts.recent.indices.contains(pointed) { app.openMetaChampionDetail(facts.recent[pointed].championId) } }
        }
        .modifier(OpeningClock(progress: $lit, animation: .linear(duration: 1.25).delay(0.15)))
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Last \(facts.recent.count) games: \(facts.recentWins) won, \(facts.recentLosses) lost")
    }

    /// The carved stone, and field glass in the corners around the wheel.
    private func stone(_ c: GraphicsContext, _ size: CGSize, _ o: CGPoint, _ R: CGFloat) {
        let hw = min(size.width / 2 - 6, R * 1.32), hh = min(size.height / 2 - 6, R), arc = R * 1.085
        if hw > R * 1.10 {
            for (sx, sy) in [(-1.0, -1.0), (1, -1), (-1, 1), (1, 1)] {
                let foot: CGFloat = 6 * .pi / 180, cut = max(0, arc * arc - hh * hh).squareRoot()
                var path = Path()
                path.move(to: CGPoint(x: -hw, y: -hh))
                path.addLine(to: CGPoint(x: -cut, y: -hh))
                path.addArc(center: .zero, radius: arc, startAngle: .radians(Double(-atan2(hh, -cut))), endAngle: .radians(Double(-CGFloat.pi + foot)), clockwise: true)
                path.addLine(to: CGPoint(x: -hw, y: -arc * sin(foot)))
                path.closeSubpath()
                let placed = path.applying(CGAffineTransform(translationX: o.x, y: o.y).scaledBy(x: -sx, y: -sy))
                GlassCraft.reveal(c, placed, 0.95)
                c.texture(.glassField, in: placed, bounds: placed.boundingRect, seed: Int(sx * 3 + sy))
                c.rim(placed, .black.opacity(0.45), width: 14, blur: 5)
                c.stroke(placed, GlassCraft.lead, 4.5, join: .round)
                let p = CGPoint(x: o.x + sx * hw * 0.86, y: o.y + sy * hh * 0.845), r = R * 0.10
                for (k, texture) in [(CGFloat(1), SkinTexture.glassRed), (0.42, .glassGold)] {
                    let disc = SkinPath.circle(p, r * k)
                    c.texture(texture, in: disc, bounds: disc.boundingRect)
                    c.stroke(disc, GlassCraft.lead, k == 1 ? 4.5 : 3)
                }
            }
        }
        c.fill(SkinPath.circle(o, R), Color(hex: 0x332E27))
        c.stroke(SkinPath.circle(o, R), GlassCraft.stoneLight, 4)
        c.stroke(SkinPath.circle(o, R * 0.965), GlassCraft.stoneCut, 2.6)
        c.fill(SkinPath.circle(o, R * 0.345), Color(hex: 0x5A5246))
        for i in 0..<Self.count {
            let petal = SkinPath.petal(o, inner: R * 0.372, outer: R * 0.668, angle: CGFloat(i) * 15, half: 7.5, gap: R * 0.013)
            c.stroke(petal, Color(hex: 0x5A5246), R * 0.028)
            if facts.recent.indices.contains(i) {
                c.texture(facts.recent[i].win ? .glassBlue : .glassRed, in: petal, bounds: petal.boundingRect, seed: i + 3)
            } else {
                c.fill(petal, GlassCraft.night)
                c.texture(.glassField, in: petal, bounds: petal.boundingRect, opacity: 0.5, seed: i + 3)
            }
            c.stroke(petal, GlassCraft.lead, max(2.4, R * 0.017), join: .round)
        }
    }

    /// Light over the petals: they come on one by one, brighten under the pointer, and now and then the sun moves round.
    private func petals(_ o: CGPoint, _ R: CGFloat) -> some View {
        ZStack {
            ProgressCanvas(lit) { context, _, t in
                guard t < 1 else { return }
                for i in 0..<Self.count {
                    let dark = 1 - min(1, max(0, t * 30 - CGFloat(i)))
                    if dark > 0.01 { context.fill(SkinPath.petal(o, inner: R * 0.372, outer: R * 0.668, angle: CGFloat(i) * 15, half: 7.5, gap: R * 0.013), Color(hex: 0x0D0F1A, alpha: 0.9 * Double(dark))) }
                }
            }
            SkinClock(fps: 12) { t in
                let turn = (t / 9).truncatingRemainder(dividingBy: 1) * 360, pointed = pointed
                Canvas { context, _ in
                    for i in 0..<Self.count {
                        let away = abs((CGFloat(i) * 15 - turn + 540).truncatingRemainder(dividingBy: 360) - 180)
                        let glow = t == 0 ? 0 : max(0, 1 - away / 38) * 0.30, on: CGFloat = pointed == i ? 0.42 : 0
                        if glow + on > 0.01 { context.fill(SkinPath.petal(o, inner: R * 0.372, outer: R * 0.668, angle: CGFloat(i) * 15, half: 7.5, gap: R * 0.013), Color(hex: 0xFFF6D6, alpha: Double(glow + on))) }
                    }
                }
            }
        }
        .allowsHitTesting(false)
    }

    private func eye(_ R: CGFloat) -> some View {
        let d = R * 0.66, game = pointed.flatMap { facts.recent.indices.contains($0) ? facts.recent[$0] : nil }
        return ZStack {
            Canvas { context, size in
                let r = CGRect(origin: .zero, size: size).insetBy(dx: 3, dy: 3), disc = Path(ellipseIn: r)
                context.fill(disc, AppTheme.panel)
                context.texture(.glassPale, in: disc, bounds: r, opacity: 0.8, seed: 4)
                context.rim(disc, GlassCraft.patina.opacity(0.55), width: 22, blur: 8)
                context.stroke(disc, GlassCraft.lead, 5)
            }
            VStack(spacing: 2) {
                if let game {
                    Text(app.championName(game.championId)).font(AppTheme.title(d * 0.15)).lineLimit(1).minimumScaleFactor(0.5)
                    Text(game.line).font(AppTheme.title(d * 0.18)).lineLimit(1).minimumScaleFactor(0.5)
                    Text(game.placement > 0 ? HubFacts.ordinal(game.placement) : (game.win ? "Victory" : "Defeat")).font(AppTheme.font(d * 0.10, .semibold)).foregroundStyle(game.win ? AppTheme.win : AppTheme.loss)
                } else {
                    Text("\(facts.recentWins)–\(facts.recentLosses)").font(AppTheme.title(d * 0.30)).lineLimit(1).minimumScaleFactor(0.5)
                    Text(facts.recent.isEmpty ? "no games yet" : "last \(facts.recent.count) games").font(AppTheme.font(d * 0.10, .semibold))
                }
            }
            .foregroundStyle(AppTheme.inkPrimary)
            .padding(.horizontal, d * 0.11)
            .id(pointed ?? -1)
            .transition(.opacity)
        }
        .frame(width: d, height: d)
        .environment(\.colorScheme, .light)
    }
}
