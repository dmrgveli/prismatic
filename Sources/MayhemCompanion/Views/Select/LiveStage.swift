import SwiftUI

/// The match that is running: who is with you, who is against you, and how you usually do against them.
struct LiveFacts {
    struct Seat: Identifiable {
        let id: Int
        let isYou: Bool
        let games: Int
        let wins: Int
        /// What to say when there is no record.
        let fallback: String
        var rate: Double { games > 0 ? Double(wins) / Double(games) * 100 : 50 }
        var isKnown: Bool { games > 0 }
        var isStrong: Bool { rate >= 50 }
        var value: String { isKnown ? String(format: "%.0f%%", rate) : "New" }
        var note: String { isKnown ? (games == 1 ? "1 game" : "\(games) games") : fallback }
        var color: Color { isKnown ? (isStrong ? AppTheme.win : AppTheme.loss) : AppTheme.inkSecondary }
    }

    var you: Seat?
    var allies: [Seat] = []
    var foes: [Seat] = []
    /// The enemy you lose to most.
    var threat: Seat?
    var prey: Seat?

    @MainActor private static let foesSeen = ArchiveViewCacheBox<MatchFingerprint, [Int: EnemyChampionStat]>()

    @MainActor
    static func make(_ app: AppState, _ live: LiveGameSession) -> LiveFacts {
        let mode = app.selectedMode, matches = app.activeArchiveMatches.filter { $0.appMode == mode }
        let own = app.analyticsSnapshot(for: matches, filterKey: "select_\(mode.rawValue)").championStatsById
        let met = foesSeen.get(for: MatchFingerprint(matches, extra: mode.index)) {
            Dictionary(MatchArchiveService.aggregateEnemyChampions(matches).map { ($0.championId, $0) }, uniquingKeysWith: { a, _ in a })
        }
        func damage(_ id: Int) -> String {
            let share = app.draftCompCoverage(for: [id]).apSharePct
            return share >= 65 ? "Magic damage" : (share <= 35 ? "Physical damage" : "Mixed damage")
        }
        var facts = LiveFacts()
        let mine = live.localChampionId
        if mine > 0 { facts.you = Seat(id: mine, isYou: true, games: own[mine]?.games ?? 0, wins: own[mine]?.wins ?? 0, fallback: "Your first game here") }
        facts.allies = live.myTeamChampionIds.filter { $0 > 0 && $0 != mine }.map { Seat(id: $0, isYou: false, games: 0, wins: 0, fallback: damage($0)) }
        facts.foes = live.enemyTeamChampionIds.filter { $0 > 0 }.map { Seat(id: $0, isYou: false, games: met[$0]?.games ?? 0, wins: met[$0]?.wins ?? 0, fallback: "Never met") }
        let known = facts.foes.filter { $0.games >= 4 }
        facts.threat = known.filter { $0.rate < 47 }.min { $0.rate < $1.rate }
        facts.prey = known.filter { $0.rate > 55 }.max { $0.rate < $1.rate }
        return facts
    }

    @MainActor func headline(_ app: AppState) -> String {
        if let threat { return "Watch out for \(app.championName(threat.id))" }
        return you.map { "You are playing \(app.championName($0.id))" } ?? "The match is on"
    }

    @MainActor func sentences(_ app: AppState) -> String {
        guard !foes.isEmpty else { return "The other team shows up here once the client knows it." }
        var parts: [String] = []
        if let threat { parts.append("You win \(threat.value) of your games against \(app.championName(threat.id)).") }
        if let prey { parts.append("\(app.championName(prey.id)) is good news: \(prey.value) over \(prey.games) games.") }
        if parts.isEmpty { parts.append("Nobody on the other side has given you trouble before.") }
        if let you, you.isKnown { parts.append("Your own record with \(app.championName(you.id)) is \(you.value) over \(you.note).") }
        return parts.joined(separator: " ")
    }
}

/// The two teams, drawn up the way the skin would draw them up.
struct LiveStage: View {
    let facts: LiveFacts
    let room: CGSize
    @Environment(AppState.self) private var app
    @State private var opened: CGFloat = 1

    private var isWide: Bool { room.width >= HubStage.wideFrom }

    var body: some View {
        Group {
            let skin = AppTheme.skin
            switch skin {
            case .inGame: field
            case .roster: loadingScreen
            default: if skin.realm != nil { RealmLive(facts: facts, room: room) } else if isWide { wide } else { compact }
            }
        }
        .modifier(OpeningClock(progress: $opened, animation: .linear(duration: 1.0)))
    }

    private func champion(_ id: Int) -> ChampionSummary? { app.staticData.championsById[id] }

    // MARK: You on the left, the others in two rows

    private var wide: some View {
        let h = max(620, room.height - 4), w = room.width - 52, side = min(w * 0.255, (h - 60) * 0.56), rest = w - side - 34
        return HStack(alignment: .center, spacing: 34) {
            you.frame(width: side, height: min(h - 40, side / 0.52))
            VStack(alignment: .leading, spacing: 12) {
                words
                row(facts.foes, isFoe: true, CGSize(width: rest, height: (h - 200) * 0.57))
                row(facts.allies, isFoe: false, CGSize(width: rest * 0.84, height: (h - 200) * 0.43))
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
        }
        .padding(EdgeInsets(top: 10, leading: 26, bottom: 12, trailing: 26))
        .frame(height: h)
    }

    private var compact: some View {
        // The same picture, drawn closer: both teams stay in sight in a small window.
        let h = max(HubStage.lowest, room.height), w = room.width - 40, side = min(w * 0.25, (h - 60) * 0.5), rest = w - side - 20
        let rows = h - (AppTheme.skin == .bountyBoard ? 158 : 134)
        return HStack(alignment: .top, spacing: 20) {
            you.frame(width: side, height: min(h - 40, side / 0.52))
            VStack(alignment: .leading, spacing: 8) {
                words
                row(facts.foes, isFoe: true, CGSize(width: rest, height: rows * 0.55))
                row(facts.allies, isFoe: false, CGSize(width: rest * 0.84, height: rows * 0.45))
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding(EdgeInsets(top: 10, leading: 20, bottom: 10, trailing: 20))
        .frame(minHeight: h, alignment: .top)
    }

    private var words: some View {
        let skin = AppTheme.skin
        return HStack(alignment: .top, spacing: 18) {
            VStack(alignment: .leading, spacing: 7) {
                Text(facts.headline(app)).font(AppTheme.title(isWide ? 38 : 25)).foregroundStyle(AppTheme.inkPrimary).lineLimit(2).minimumScaleFactor(0.6)
                Text(facts.sentences(app)).font(AppTheme.font((skin == .mayhem ? 17 : 15.5) - (isWide ? 0 : 1.5))).foregroundStyle(AppTheme.inkPrimary).lineSpacing(2).fixedSize(horizontal: false, vertical: true)
            }
            .frame(maxWidth: 620, alignment: .leading)
            Spacer(minLength: 0)
            refresh
        }
        .padding(skin == .bountyBoard ? EdgeInsets(top: isWide ? 16 : 13, leading: 20, bottom: isWide ? 14 : 10, trailing: 18) : EdgeInsets())
        .background { if skin == .bountyBoard { SkinMaterial(spec: PlateSpec(kind: .panel, seed: 71)) } }
        .environment(\.colorScheme, skin == .bountyBoard ? .light : skin.groundScheme)
        .environment(\.skinDepth, skin == .bountyBoard ? 1 : 0)
    }

    private var refresh: some View {
        Button("Refresh") { Task { await app.refreshLiveGameSession() } }.buttonStyle(EditorialOutlineButtonStyle()).help("Ask the client for the line-up again")
    }

    @ViewBuilder private var you: some View {
        let me = facts.you, name = me.map { app.championName($0.id) } ?? "Nobody yet"
        HubLink(champion: me?.id ?? 0) {
            switch AppTheme.skin {
            case .stainedGlass:
                GlassWindow(champion: champion(me?.id ?? 0), isBroken: false, first: .glassGold, second: .glassBlue) { k in
                    Text("You are playing").font(AppTheme.font(15 * k, .semibold)).foregroundStyle(AppTheme.win)
                    Text(name).font(AppTheme.title(37 * k)).lineLimit(1).minimumScaleFactor(0.5)
                    if let me { Text(me.isKnown ? "\(me.value) won over \(me.note)" : me.note).font(AppTheme.font(15 * k)).lineLimit(1).minimumScaleFactor(0.7) }
                }
            case .arcana:
                VStack(spacing: 14) {
                    TarotCard(top: me?.value ?? "?", name: name, seed: 14) { SkinArt(champion: champion(me?.id ?? 0), framing: .body) }
                        .aspectRatio(0.56, contentMode: .fit)
                        .rotationEffect(.degrees(-3))
                    Text(me.map { $0.isKnown ? "Yours, \($0.wins) of \($0.games) won" : "Yours, for the first time" } ?? "").font(AppTheme.label(17)).foregroundStyle(AppTheme.accent).lineLimit(1).minimumScaleFactor(0.7)
                }
            case .bountyBoard:
                GeometryReader { geo in
                    let k = min(geo.size.width / 290, geo.size.height / 500)
                    Bill(seed: 93, stock: .gold, tears: [1: 22 * k, 3: 18 * k], nails: [CGPoint(x: 0.5, y: 0.026)], folds: true) {
                        VStack(spacing: 0) {
                            PosterLine(text: "NOW SAILING", role: .strong, height: 23 * k)
                            SkinRule(.strong).padding(.vertical, 6)
                            BillPrint(champion: champion(me?.id ?? 0))
                            PosterLine(text: name.uppercased(), height: 36 * k).padding(.top, 9 * k)
                            HStack(alignment: .firstTextBaseline) {
                                Text(me?.value ?? "").font(AppTheme.font(36 * k, .bold)).foregroundStyle(BountyCraft.red)
                                Spacer(minLength: 4)
                                Text(me.map { $0.isKnown ? "\($0.wins) of \($0.games) won" : $0.note } ?? "").font(AppTheme.font(16 * max(0.9, k))).lineLimit(1).minimumScaleFactor(0.7)
                            }
                            .padding(.top, 4 * k)
                        }
                        .padding(EdgeInsets(top: 32 * k, leading: 22 * k, bottom: 12 * k, trailing: 22 * k))
                    }
                }
                .rotationEffect(.degrees(-1))
            default:
                VStack(alignment: .leading, spacing: 4) {
                    MayhemPhoto(champion: champion(me?.id ?? 0), seed: 41, swash: MayhemCraft.yellow)
                        .overlay { Canvas { context, size in MayhemCraft.crown(context, CGPoint(x: size.width * 0.5, y: 34), 78, 7, MayhemCraft.ink, seed: 9, turn: -6) }.padding(-26) }
                        .rotationEffect(.degrees(-2.2))
                        .padding(.top, isWide ? 0 : 18)
                    Text(name).font(AppTheme.title(48)).lineLimit(1).minimumScaleFactor(0.5).rotationEffect(.degrees(-2.5), anchor: .leading)
                    if let me { TapeLabel(text: me.isKnown ? "\(me.value) wins, \(me.note)" : me.note.lowercased(), size: 19, color: MayhemCraft.ink, seed: 34).rotationEffect(.degrees(1.2)) }
                }
                .foregroundStyle(AppTheme.inkPrimary)
            }
        }
        .disabled(me == nil)
        .modifier(StaggerIn(progress: opened, order: 0, offset: CGSize(width: -90, height: 0), degrees: AppTheme.skin == .arcana ? -30 : -5, share: 0.4))
    }

    private func row(_ seats: [LiveFacts.Seat], isFoe: Bool, _ size: CGSize) -> some View {
        let gap: CGFloat = isWide ? 12 : 8, n = CGFloat(max(isFoe ? 5 : 4, seats.count)), w = (size.width - gap * (n - 1)) / n, skin = AppTheme.skin
        return VStack(alignment: .leading, spacing: 6) {
            Text(isFoe ? "Against you" : "With you").font(AppTheme.label(16)).foregroundStyle(skin == .arcana || skin == .stainedGlass ? AppTheme.accent : AppTheme.inkPrimary).zIndex(1)
            if seats.isEmpty {
                Text(isFoe ? "Waiting for the line-up" : "Nobody else on your team yet").font(AppTheme.font(15)).foregroundStyle(AppTheme.inkSecondary).frame(maxHeight: .infinity, alignment: .top)
            }
            HStack(alignment: .top, spacing: gap) {
                ForEach(Array(seats.enumerated()), id: \.offset) { i, seat in
                    HubLink(champion: seat.id, tip: tip(seat, isFoe)) { figure(seat, i, isFoe, CGSize(width: w, height: size.height - 26)) }
                        .frame(width: w, height: size.height - 26)
                        .modifier(StaggerIn(progress: opened, order: (isFoe ? 0.2 : 0.55) + 0.45 * CGFloat(i) / 5, offset: isFoe ? CGSize(width: 140, height: -60) : CGSize(width: 0, height: 120), degrees: skin == .stainedGlass ? 0 : (isFoe ? 14 : -9)))
                }
            }
        }
        .frame(height: size.height, alignment: .topLeading)
    }

    private func tip(_ seat: LiveFacts.Seat, _ isFoe: Bool) -> String {
        let name = app.championName(seat.id)
        return isFoe ? (seat.isKnown ? "\(name): you win \(seat.value) over \(seat.note)" : "\(name): never met") : "\(name): \(seat.note.lowercased())"
    }

    /// One champion of a row. A dangerous enemy is marked in the skin's way.
    @ViewBuilder private func figure(_ seat: LiveFacts.Seat, _ i: Int, _ isFoe: Bool, _ size: CGSize) -> some View {
        let isThreat = seat.id == facts.threat?.id && isFoe, name = app.championName(seat.id)
        switch AppTheme.skin {
        case .stainedGlass:
            VStack(spacing: 4) {
                LightWindow(champion: champion(seat.id), isLit: isThreat, isCard: false, frame: isFoe ? Color(hex: 0xB9252C) : Color(hex: 0x3F86EE))
                Text(name).font(AppTheme.title(16)).foregroundStyle(isThreat ? AppTheme.accent : AppTheme.inkPrimary).lineLimit(1).minimumScaleFactor(0.55)
                line(seat, 12.5)
            }
        case .arcana:
            let n = CGFloat(isFoe ? facts.foes.count : facts.allies.count), t = n > 1 ? (CGFloat(i) - (n - 1) / 2) / ((n - 1) / 2) : 0
            let h = min(size.height * 0.88, size.width / 0.575), w = h * 0.575
            TarotCard(top: isFoe ? seat.value : seat.fallback.replacingOccurrences(of: " damage", with: ""), name: name, seed: 30 + i) { SkinArt(champion: champion(seat.id), framing: .bust) }
                .frame(width: w, height: h)
                .background { if isThreat { Canvas { context, box in
                    let m = box.width * 0.10, card = CGRect(origin: .zero, size: box).insetBy(dx: m, dy: m)
                    ArcanaCraft.rays(context, card, length: m * 0.9, step: 14, seed: 1)
                }.padding(-w * 0.13) } }
                .rotationEffect(.degrees(Double(t) * (isFoe ? -4 : 4)))
                .offset(y: (isFoe ? -1 : 1) * abs(t) * abs(t) * 6 + 6)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
        case .bountyBoard:
            let k = min(size.width / 176, size.height / 270)
            Bill(seed: (isFoe ? 131 : 171) + i * 7, stock: isThreat ? .rose : (isFoe ? [.cream, .grey, .cream, .blue, .cream][i % 5] : .blue), tears: i % 2 == 0 ? [(i / 2 + 1) % 4: 14] : [:], nails: [CGPoint(x: 0.5, y: 0.045)]) {
                VStack(alignment: .leading, spacing: 0) {
                    if isFoe { PosterLine(text: isThreat ? "DANGEROUS" : "WANTED", role: .strong, height: 13 * k, color: isThreat ? BountyCraft.red : BountyCraft.ink).padding(.bottom, 4 * k) }
                    BillPrint(champion: champion(seat.id))
                    PosterLine(text: name.uppercased(), height: 18 * k).padding(.top, 6 * k)
                    HStack(alignment: .firstTextBaseline, spacing: 4) {
                        if isFoe { Text(seat.value).font(AppTheme.font(22 * max(0.8, k), .bold)).foregroundStyle(seat.isKnown && !seat.isStrong ? BountyCraft.red : BountyCraft.ink); Spacer(minLength: 0) }
                        Text(seat.note).font(AppTheme.font(14 * max(0.88, k)))
                    }
                    .lineLimit(1).minimumScaleFactor(0.6)
                }
                .padding(EdgeInsets(top: 24 * k, leading: 14 * k, bottom: 8 * k, trailing: 13 * k))
            }
            .rotationEffect(.degrees([-1.2, 0.9, -0.6, 1.3, -1.0][i % 5]))
        default:
            VStack(alignment: .trailing, spacing: 0) {
                MayhemPhoto(champion: champion(seat.id), seed: (isFoe ? 80 : 90) + i, swash: isFoe ? (isThreat ? MayhemCraft.pink : nil) : MayhemCraft.cyan)
                    .overlay { if isThreat { Canvas { context, box in MayhemCraft.loop(context, CGPoint(x: box.width / 2, y: box.height / 2), box.width * 0.44, box.height * 0.42, 7, MayhemCraft.pink, turns: 2.1, seed: 12) }.padding(-10) } }
                    .overlay(alignment: .bottomLeading) { TapeLabel(text: name, size: size.width > 130 ? 16 : 13.5, color: isFoe ? MayhemCraft.ink : MayhemCraft.yellow, seed: 70 + i).offset(x: -4, y: 5) }
                Text(isFoe ? (seat.isKnown ? seat.value : "new") : seat.fallback.replacingOccurrences(of: " damage", with: "").lowercased()).font(AppTheme.font(18, .semibold)).foregroundStyle(AppTheme.inkPrimary).lineLimit(1).padding(.trailing, 4).padding(.top, 2)
            }
            .rotationEffect(.degrees([-1.6, 1.1, -0.8, 1.5, -1.2][i % 5]))
        }
    }

    private func line(_ seat: LiveFacts.Seat, _ size: CGFloat) -> some View {
        (Text(seat.isKnown ? "\(seat.value), " : "").foregroundColor(seat.color) + Text(seat.note).foregroundColor(AppTheme.inkSecondary)).font(AppTheme.font(size, .semibold)).lineLimit(1).minimumScaleFactor(0.65)
    }

    // MARK: In Game, both teams at the sides of the screen

    private var field: some View {
        let h = max(isWide ? 500 : 460, room.height)
        return ZStack(alignment: .top) {
            HStack(alignment: .top) {
                team([facts.you].compactMap { $0 } + facts.allies, isFoe: false)
                Spacer(minLength: 0)
                team(facts.foes, isFoe: true)
            }
            .padding(.horizontal, isWide ? 22 : 14)
            .padding(.top, isWide ? 20 : 8)
            VStack(spacing: 12) {
                Text(facts.headline(app)).font(AppTheme.title(isWide ? 42 : 27)).foregroundStyle(Color(hex: 0xFFE2A0)).lineLimit(2).hudOutline(2)
                Text(facts.sentences(app)).font(AppTheme.font(isWide ? 16.5 : 14, .semibold)).foregroundStyle(AppTheme.inkPrimary).fixedSize(horizontal: false, vertical: true).hudOutline(0.8)
                refresh
            }
            .multilineTextAlignment(.center)
            .frame(width: isWide ? 430 : room.width * 0.40)
            // A shade behind the words: the splash art can be as bright as it likes.
            .background {
                EllipticalGradient(stops: [.init(color: .black.opacity(0.7), location: 0), .init(color: .black.opacity(0.6), location: 0.35), .init(color: .black.opacity(0.24), location: 0.7), .init(color: .clear, location: 1)], center: .center, startRadiusFraction: 0, endRadiusFraction: 0.5)
                    .padding(.horizontal, -120).padding(.vertical, -90).allowsHitTesting(false)
            }
            .padding(.top, h * (isWide ? 0.40 : (room.height < 390 ? 0.28 : 0.46)))
            .modifier(StaggerIn(progress: opened, order: 0.5, scale: 1.3))
        }
        .frame(height: h, alignment: .top)
        .background {
            HudWorld(champion: champion(facts.you?.id ?? facts.allies.first?.id ?? 0))
                .overlay { LinearGradient(stops: [.init(color: .black.opacity(0.5), location: 0), .init(color: .clear, location: isWide ? 0.24 : 0.36), .init(color: .clear, location: isWide ? 0.70 : 0.62), .init(color: .black.opacity(0.72), location: 1)], startPoint: .leading, endPoint: .trailing).allowsHitTesting(false) }
        }
        .environment(\.colorScheme, .dark)
    }

    private func team(_ seats: [LiveFacts.Seat], isFoe: Bool) -> some View {
        let isLow = !isWide && room.height < 390
        return VStack(alignment: isFoe ? .trailing : .leading, spacing: isWide ? 18 : (isLow ? 5 : 7)) {
            Text(isFoe ? "Enemies" : "Allies").font(AppTheme.label(16)).foregroundStyle(isFoe ? AppTheme.loss : AppTheme.win).hudOutline(1)
            ForEach(Array(seats.enumerated()), id: \.offset) { i, seat in
                let isThreat = isFoe && seat.id == facts.threat?.id
                HubLink(champion: seat.id, tip: tip(seat, isFoe)) {
                    HStack(spacing: 9) {
                        HudRound(champion: champion(seat.id), size: isWide ? 54 : (isLow ? 32 : 40))
                        VStack(alignment: isFoe ? .trailing : .leading, spacing: isWide ? 3 : 1) {
                            Text(app.championName(seat.id)).font(AppTheme.font(isWide ? 16 : 13.5, .bold)).foregroundStyle(seat.isYou || isThreat ? AppTheme.accent : AppTheme.inkPrimary).lineLimit(1)
                            if !isLow {
                                Canvas { context, size in
                                    HudCraft.bar(context, CGRect(origin: .zero, size: size).insetBy(dx: 1, dy: 1), [MeterPart(share: isFoe || seat.isYou ? CGFloat(seat.rate / 100) : 1, color: isFoe ? AppTheme.loss : (seat.isYou ? AppTheme.ally : AppTheme.win))], ticks: 10)
                                }
                                .frame(width: isWide ? 122 : 76, height: 12)
                            }
                            Text(seat.isYou && seat.isKnown ? "\(seat.value) over \(seat.note)" : (isFoe && seat.isKnown ? (isWide ? "You win \(seat.value), \(seat.note)" : "\(seat.value), \(seat.note)") : seat.note)).font(AppTheme.font(13, .semibold)).foregroundStyle(AppTheme.inkPrimary.opacity(0.86)).lineLimit(1)
                        }
                        .hudOutline(0.6)
                    }
                    .environment(\.layoutDirection, isFoe ? .rightToLeft : .leftToRight)
                }
                .modifier(StaggerIn(progress: opened, order: CGFloat(i) / 5, offset: CGSize(width: isFoe ? 90 : -90, height: 0)))
            }
        }
    }

    // MARK: Loading screen, the way the game itself shows it

    private var loadingScreen: some View {
        let h = max(isWide ? 640 : HubStage.lowest, room.height), gap: CGFloat = 5
        let upper = [facts.you].compactMap { $0 } + facts.allies, w = room.width
        return VStack(spacing: 0) {
            HStack(alignment: .top, spacing: 24) {
                VStack(alignment: .leading, spacing: 5) {
                    Text(facts.headline(app)).font(AppTheme.title(isWide ? 44 : 28)).lineLimit(1).minimumScaleFactor(0.6)
                    Text(facts.sentences(app)).font(AppTheme.font(isWide ? 15.5 : 14)).lineLimit(2).fixedSize(horizontal: false, vertical: true)
                }
                .foregroundStyle(AppTheme.inkPrimary)
                Spacer(minLength: 0)
                refresh
            }
            .padding(.horizontal, isWide ? 28 : 22)
            .padding(.top, isWide ? 12 : 6)
            .frame(height: isWide ? 118 : 88, alignment: .top)
            seats(upper, isFoe: false, width: w, gap: gap)
            Rectangle().fill(RosterCraft.navy).frame(height: 8)
            seats(facts.foes, isFoe: true, width: w, gap: gap)
            LoadingBar(share: 1, leading: "In the match", tip: facts.threat.map { "Tip: keep an eye on \(app.championName($0.id))." } ?? "Tip: nobody here has beaten you often.", trailing: "")
        }
        .frame(height: h)
    }

    private func seats(_ list: [LiveFacts.Seat], isFoe: Bool, width: CGFloat, gap: CGFloat) -> some View {
        let n = CGFloat(max(1, max(list.count, 5))), w = (width - gap * (n - 1)) / n, paper = Color(hex: 0xFBF7EC)
        return HStack(spacing: gap) {
            if list.isEmpty { Text("Waiting for the other team").font(AppTheme.title(24)).foregroundStyle(AppTheme.inkSecondary).frame(maxWidth: .infinity, maxHeight: .infinity) }
            ForEach(Array(list.enumerated()), id: \.offset) { i, seat in
                let isThreat = isFoe && seat.id == facts.threat?.id
                HubLink(champion: seat.id, tip: tip(seat, isFoe)) {
                    SkinArt(champion: champion(seat.id), framing: .body)
                        .overlay { LinearGradient(stops: [.init(color: .clear, location: 0.5), .init(color: RosterCraft.navy.opacity(0.92), location: 1)], startPoint: .top, endPoint: .bottom) }
                        .overlay(alignment: .bottomLeading) {
                            VStack(alignment: .leading, spacing: 2) {
                                Text(app.championName(seat.id)).font(AppTheme.title(isWide ? 23 : 18)).lineLimit(1).minimumScaleFactor(0.55)
                                Text(seat.isYou ? (seat.isKnown ? "You, \(seat.value) over \(seat.note)" : "You, for the first time") : (isFoe && seat.isKnown ? "You win \(seat.value) of \(seat.note)" : seat.note)).font(AppTheme.font(13.5)).lineLimit(1).minimumScaleFactor(0.7)
                            }
                            .foregroundStyle(paper)
                            .padding(EdgeInsets(top: 0, leading: 11, bottom: 9, trailing: 8))
                        }
                        .overlay(alignment: .top) { Rectangle().fill(isFoe ? Color(hex: 0xC4362B) : Color(hex: 0x2A63C8)).frame(height: 5) }
                        .overlay { if seat.isYou || isThreat { Rectangle().strokeBorder(seat.isYou ? RosterCraft.gold : Color(hex: 0xC4362B), lineWidth: 4) } }
                }
                .frame(width: w)
                .modifier(StaggerIn(progress: opened, order: CGFloat(i) / 5 + (isFoe ? 0.3 : 0), offset: CGSize(width: 0, height: isFoe ? 220 : -220), share: 0.4))
            }
        }
        .frame(width: width, alignment: .leading)
        .frame(maxHeight: .infinity)
        .clipped()
    }
}

/// The page of a running match: the two teams, then what helps against them.
struct LivePage<Below: View>: View {
    let game: LiveGameSession
    @ViewBuilder let below: () -> Below
    @Environment(AppState.self) private var app

    var body: some View {
        if AppTheme.skin.realm != nil { RealmPage { LiveStage(facts: LiveFacts.make(app, game), room: $0) } below: { below() } } else { page }
    }

    private var page: some View {
        GeometryReader { geo in
            ScrollView {
                VStack(spacing: 0) {
                    LiveStage(facts: LiveFacts.make(app, game), room: CGSize(width: geo.size.width, height: min(geo.size.height, HubStage.tallest)))
                    VStack(alignment: .leading, spacing: 22) { below() }
                        .padding(EdgeInsets(top: HubStage.detailsTop, leading: 24, bottom: 28, trailing: 24))
                }
            }
            .scrollIndicators(.never)
        }
    }
}
