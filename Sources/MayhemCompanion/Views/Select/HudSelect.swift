import SwiftUI

/// The world of the champion in your hands, with the team down the left side. The bench itself sits in the console, where the abilities are.
struct HudSelect: View {
    let facts: SelectFacts
    let room: CGSize
    @Environment(AppState.self) private var app
    @State private var opened: CGFloat = 1
    @State private var events: [Event] = []

    struct Event: Identifiable, Equatable {
        let id: Int
        let champion: Int
        let text: String
        let isGood: Bool
    }

    var body: some View {
        let isWide = room.width >= HubStage.wideFrom, isLow = !isWide && room.height < 390, h = max(isWide ? 500 : (isLow ? 300 : 460), room.height)
        ZStack(alignment: .topLeading) {
            if !isLow { allies(isWide).padding(.leading, isWide ? 22 : 16).padding(.top, isWide ? 20 : 12) }
            Text(facts.headline(app))
                .font(AppTheme.title(isWide ? 45 : (isLow ? 25 : 29)))
                .foregroundStyle(Color(hex: 0xFFE2A0))
                .multilineTextAlignment(.center)
                .lineLimit(isLow ? 1 : 2)
                .hudOutline(2)
                .frame(width: isWide ? 360 : (isLow ? nil : 240))
                .modifier(StaggerIn(progress: opened, order: 0.5, scale: 1.4))
                .padding(.leading, isWide ? room.width * 0.20 : (isLow ? 20 : room.width * 0.30))
                .padding(.top, isLow ? 8 : h * 0.20)
            // The tooltip of the best slot covers the corner where the chat usually is.
            if h > (isWide ? 640 : 600) || facts.options.isEmpty {
                chat(isWide).frame(maxHeight: .infinity, alignment: .bottomLeading).padding(.leading, isWide ? 22 : 14).padding(.bottom, facts.options.isEmpty ? 6 : HudBench.tip + 26)
            }
            VStack(alignment: .trailing, spacing: 14) {
                feed(isLow ? 1 : 5)
                if isLow { allies(isWide).environment(\.layoutDirection, .rightToLeft).padding(.trailing, 14) } else if !isWide { damage(isWide).padding(.trailing, 14) }
            }
            .frame(maxWidth: .infinity, alignment: .trailing)
            .padding(.top, 14)
        }
        .frame(height: h, alignment: .top)
        .background { HudWorld(champion: app.staticData.championsById[facts.held?.id ?? facts.lead?.id ?? 0]) }
        .environment(\.colorScheme, .dark)
        .modifier(OpeningClock(progress: $opened, animation: .linear(duration: 0.8)))
        .onAppear { if events.isEmpty { events = opening } }
        .onChange(of: facts.options.map(\.id)) { old, new in log(old, new) }
        .onChange(of: facts.held?.id) { _, now in if let now { add(now, "You took \(app.championName(now))", true) } }
        .onChange(of: facts.isPaused) { _, paused in if paused { add(facts.held?.id ?? 0, "Auto-swap paused", false) } }
    }

    // MARK: Feed

    private var opening: [Event] {
        var list: [Event] = []
        if let held = facts.held { list.append(Event(id: 0, champion: held.id, text: "You have \(app.championName(held.id))", isGood: true)) }
        if let best = facts.best { list.append(Event(id: 1, champion: best.id, text: "\(app.championName(best.id)) \(best.isCard ? "was dealt to you" : "was benched")", isGood: true)) }
        if facts.canSwap { list.append(Event(id: 2, champion: facts.held?.id ?? 0, text: facts.isAutoSwapOn ? (facts.isPaused ? "Auto-swap paused" : "Auto-swap is on") : "Auto-swap is off", isGood: facts.isAutoSwapOn && !facts.isPaused)) }
        return list
    }

    private func add(_ champion: Int, _ text: String, _ isGood: Bool) {
        withAnimation(AppSkin.inGame.arrive) { events = Array(([Event(id: (events.map(\.id).max() ?? 0) + 1, champion: champion, text: text, isGood: isGood)] + events).prefix(5)) }
    }

    private func log(_ old: [Int], _ new: [Int]) {
        for id in new where !old.contains(id) { add(id, "\(app.championName(id)) was benched", true) }
        for id in old where !new.contains(id) && id != facts.held?.id { add(id, "\(app.championName(id)) was taken", false) }
    }

    private func feed(_ most: Int) -> some View {
        VStack(alignment: .trailing, spacing: 6) {
            ForEach(events.prefix(most)) { event in
                HStack(spacing: 9) {
                    Text(event.text).font(AppTheme.font(15, .semibold)).foregroundStyle(AppTheme.inkPrimary)
                    ChampionAvatarView(champion: app.staticData.championsById[event.champion], size: 33)
                }
                .hudOutline(0.5)
                .padding(.leading, 40)
                .padding(.trailing, 4)
                .frame(height: 37)
                .background { LinearGradient(colors: [.clear, (event.isGood ? Color(hex: 0x1D4D86) : Color(hex: 0x7E1F1A)).opacity(0.72)], startPoint: .leading, endPoint: .trailing) }
                .transition(.move(edge: .trailing).combined(with: .opacity))
            }
        }
        .padding(.trailing, 8)
    }

    // MARK: Team

    /// The tooltip of the first slot reaches up into this corner, so in a low window the team moves closer together.
    private func allies(_ isWide: Bool) -> some View {
        let isLow = !isWide && room.height < 390
        return VStack(alignment: .leading, spacing: isWide ? (room.height < 660 ? 13 : 22) : (isLow ? 4 : 8)) {
            ForEach(Array(facts.team.enumerated()), id: \.element) { i, id in
                let share = app.draftCompCoverage(for: [id]).apSharePct, color = share >= 65 ? AppTheme.magicDamage : (share <= 35 ? AppTheme.physicalDamage : AppTheme.accent)
                HStack(spacing: 9) {
                    HudRound(champion: app.staticData.championsById[id], size: isWide ? 52 : (isLow ? 28 : 36))
                    VStack(alignment: .leading, spacing: isLow ? 0 : 3) {
                        Text(app.championName(id)).font(AppTheme.font(isWide ? 16 : 13.5, .bold)).foregroundStyle(AppTheme.inkPrimary)
                        HStack(spacing: 7) {
                            if !isLow { Canvas { context, size in HudCraft.bar(context, CGRect(origin: .zero, size: size).insetBy(dx: 1, dy: 1), [MeterPart(share: 1, color: color)], ticks: 0) }.frame(width: isWide ? 70 : 54, height: 11) }
                            Text(share >= 65 ? "Magic" : (share <= 35 ? "Physical" : "Mixed")).font(AppTheme.font(isWide ? 13 : 12, .semibold)).foregroundStyle(isLow ? color : AppTheme.inkSecondary)
                        }
                    }
                    .hudOutline(0.6)
                }
                .modifier(StaggerIn(progress: opened, order: CGFloat(i) / 5, offset: CGSize(width: -80, height: 0)))
            }
            if isWide { damage(isWide) }
        }
    }

    @ViewBuilder private func damage(_ isWide: Bool) -> some View {
        if facts.coverage != nil {
            VStack(alignment: .leading, spacing: 5) {
                Text("Your team's damage").font(AppTheme.font(isWide ? 14.5 : 13.5, .bold)).foregroundStyle(AppTheme.inkPrimary)
                TeamMeter(facts: facts, height: isWide ? 14 : 12)
            }
            .hudOutline(0.6)
            .frame(width: isWide ? 190 : 160)
            .modifier(StaggerIn(progress: opened, order: 1, offset: CGSize(width: isWide ? -80 : 80, height: 0)))
        }
    }

    // MARK: Chat

    private func chat(_ isWide: Bool) -> some View {
        var lines: [(name: String, color: Color, text: String)] = []
        if let lead = facts.best { lines.append((app.championName(lead.id), AppTheme.win, lead.fix.map { "\($0)." } ?? (lead.pick.games > 0 ? "We won \(lead.pick.wins) of \(lead.pick.games)." : "Try me."))) }
        if let held = facts.held { lines.append((app.championName(held.id), AppTheme.win, held.pick.games == 0 ? "We have never met." : (held.pick.pentaLine.map { "\($0) together." } ?? "No pentakills with me yet."))) }
        if let worst = facts.options.filter({ $0.pick.games > 2 }).min(by: { $0.rate < $1.rate }), worst.rate < 45 { lines.append((app.championName(worst.id), AppTheme.loss, "Not me. \(worst.pick.wins) wins in \(worst.pick.games).")) }
        lines.append(("Prismatic", AppTheme.accent, "\(facts.advice)."))
        return VStack(alignment: .leading, spacing: 4) {
            ForEach(Array(lines.enumerated()), id: \.offset) { i, line in
                (Text("\(line.name): ").foregroundColor(line.color) + Text(line.text).foregroundColor(AppTheme.inkPrimary))
                    .font(AppTheme.font(isWide ? 15 : 13, .semibold))
                    .lineLimit(1)
                    .hudOutline(0.6)
                    .modifier(StaggerIn(progress: opened, order: 0.5 + CGFloat(i) * 0.12, offset: CGSize(width: -30, height: 0)))
            }
        }
    }
}

// MARK: - World

/// The splash art as the world behind the interface. It is grey after a defeat and ends out of sight below the console.
struct HudWorld: View {
    let champion: ChampionSummary?
    /// Nought is full colour, one the grey of the death screen.
    var grey: CGFloat = 0
    @Environment(\.noticeHeight) private var noticeHeight

    var body: some View {
        // Up to the edge of the window, past the strip on top and whatever is being told below it.
        let up = -70 - noticeHeight
        ZStack {
            SkinArt(champion: champion, framing: .scene)
                .saturation(Double(1 - grey))
                .contrast(1 + 0.08 * Double(grey))
                .brightness(-0.02 - 0.04 * Double(grey))
                .id(champion?.id ?? 0)
                .transition(.opacity)
            LinearGradient(stops: [.init(color: .black.opacity(0.55), location: 0), .init(color: .clear, location: 0.22), .init(color: .clear, location: 0.6), .init(color: .black.opacity(0.75), location: 1)], startPoint: .top, endPoint: .bottom)
            LinearGradient(stops: [.init(color: .black.opacity(0.62), location: 0), .init(color: .clear, location: 0.40), .init(color: .clear, location: 0.74), .init(color: .black.opacity(0.55), location: 1)], startPoint: .leading, endPoint: .trailing)
        }
        .animation(.easeInOut(duration: 0.5), value: champion?.id)
        .padding(.top, up)
        .padding(.bottom, -HudBench.height - 6)
        .mask { LinearGradient(stops: [.init(color: .black, location: 0), .init(color: .black, location: 0.87), .init(color: .clear, location: 1)], startPoint: .top, endPoint: .bottom).padding(.top, up).padding(.bottom, -HudBench.height - 6) }
        .overlay { DaylightVeil().padding(.top, up).padding(.bottom, -HudBench.height - 6) }
        .overlay { SkinAmbience().padding(.top, up).padding(.bottom, -HudBench.height - 6) }
        .allowsHitTesting(false)
    }
}

/// A round portrait in a bronze ring.
struct HudRound: View {
    let champion: ChampionSummary?
    let size: CGFloat
    var body: some View {
        CachedRemoteImage(url: champion?.iconURL) { Circle().fill(Color(hex: 0x0B1114)) }
            .scaleEffect(1.16)
            .frame(width: size, height: size)
            .clipShape(Circle())
            .overlay { Canvas { context, box in
                let r = CGRect(origin: .zero, size: box).insetBy(dx: 3, dy: 3), ring = Path(ellipseIn: r)
                context.stroke(ring, HudCraft.key, 6.5)
                context.stroke(ring, with: HudCraft.bronze(r), lineWidth: 3)
            }.padding(-3) }
            .shadow(color: .black.opacity(0.7), radius: 3, y: 2)
            .help(champion?.name ?? "")
    }
}
