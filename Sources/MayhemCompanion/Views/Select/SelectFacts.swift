import SwiftUI

/// What champ select has to say. Every skin tells it with its own furniture.
struct SelectFacts {
    struct Option: Identifiable {
        let id: Int
        let pick: HubFacts.Pick
        /// One of the cards dealt to you, not yet on the shared bench.
        let isCard: Bool
        /// Set for the two best answers to what the team lacks.
        let fix: String?
        /// "T1 #12" in the current patch.
        let tier: String?
        let metaRate: Double?
        let isTitle: Bool

        /// The number that goes with the champion: your own record, or the patch average until there is one.
        var value: String { pick.games > 0 ? pick.percent : (metaRate.map { String(format: "%.1f%%", $0) } ?? "New") }
        var note: String { pick.games > 0 ? (pick.games == 1 ? "1 game" : "\(pick.games) games") : (metaRate == nil ? "never played" : "on this patch") }
        var isStrong: Bool { (pick.games > 0 ? pick.winRate : (metaRate ?? 50)) >= 50 }
        var color: Color { pick.games == 0 ? AppTheme.inkPrimary : (isStrong ? AppTheme.win : AppTheme.loss) }
        var rate: Double { pick.games > 0 ? pick.winRate : (metaRate ?? 50) }
    }

    var mode: AppGameMode
    var held: Option?
    var options: [Option] = []
    /// Better than what is in hand. Nil means: stay.
    var best: Option?
    var team: [Int] = []
    var coverage: DraftCompCoverage?
    var milliseconds: Int?
    var total: Int?
    var isCardPhase = false
    var isPaused = false
    var isAutoSwapOn = false
    /// Only the bridge has a bench to swap with.
    var canSwap: Bool { mode == .aram }

    /// The champion the page points at.
    var lead: Option? { best ?? options.first }
    var others: [Option] { options.filter { $0.id != lead?.id } }
    /// "The five of you", or fewer of you in the Arena.
    var everybody: String { team.isEmpty ? "You" : "The \(HubFacts.word(team.count + 1).lowercased()) of you" }
    var magic: Double {
        guard let coverage else { return 0.5 }
        let sum = coverage.adSharePct + coverage.apSharePct
        return sum > 0 ? coverage.apSharePct / sum : 0.5
    }
}

@MainActor
extension SelectFacts {
    static func make(_ app: AppState, _ session: ChampSelectSession, order: ChampSelectView.BenchSortMode) -> SelectFacts {
        let mode = app.selectedMode, hub = HubFactsStore.shared.facts(app)
        var facts = SelectFacts(mode: mode)
        let matches = app.activeArchiveMatches.filter { $0.appMode == mode }
        let known = app.analyticsSnapshot(for: matches, filterKey: "select_\(mode.rawValue)").championStatsById
        let fixes = app.benchFixRecommendationsById
        let bench = session.sharedBenchChampions.map(\.championId).filter { $0 > 0 }, cards = session.dealtCardChampionIds, heldId = session.localPlayer?.championId ?? 0
        let calledOut = Set(fixes.values.sorted { ($0.fixScore, $1.championId) > ($1.fixScore, $0.championId) }.prefix(2).map(\.championId))

        func option(_ id: Int, isCard: Bool) -> Option {
            let stat = known[id], mayhem = app.opggMayhemById[id]
            let rate: Double? = mode == .aram ? app.opggAramById[id].map { $0.winRate * 100 } : (mode == .summonersRift ? app.opggRankedEntries.first { $0.championId == id }.map { $0.winRate * 100 } : nil)
            return Option(
                id: id, pick: HubFacts.Pick(id: id, swapRank: mode == .aram ? app.favoriteRank(for: id) : nil, games: stat?.games ?? 0, wins: stat?.wins ?? 0, pentas: stat?.totalPentas ?? 0),
                isCard: isCard, fix: calledOut.contains(id) ? Self.gain(fixes[id]?.fixesHoles ?? []) : nil,
                tier: mode == .aram ? mayhem.map { "\($0.tierLabel) #\($0.rank)" } : nil, metaRate: rate, isTitle: !app.targetTitleChallenges(for: id).isEmpty
            )
        }
        /// Your own order first, then your record with a little doubt about few games, then what the team lacks.
        func worth(_ o: Option) -> Double {
            let own = (Double(o.pick.wins) + (o.metaRate ?? 50) / 100 * 8) / Double(o.pick.games + 8) * 100
            return own + (o.pick.swapRank.map { max(1, 13 - Double($0) * 1.5) } ?? 0) + (o.fix == nil ? 0 : 2.5) + (o.isTitle ? 2 : 0)
        }

        facts.team = session.myTeam.filter { $0.cellId != session.localPlayerCellId }.map(\.championId).filter { $0 > 0 }
        if heldId > 0 { facts.held = option(heldId, isCard: cards.contains(heldId)) }
        var ids: [Int] = []
        if mode == .aram {
            for id in cards + bench where id != heldId && !ids.contains(id) { ids.append(id) }
        } else {
            for pick in hub.picks where pick.id != heldId && !facts.team.contains(pick.id) && ids.count < 7 { ids.append(pick.id) }
        }
        var options = ids.map { option($0, isCard: cards.contains($0)) }
        let challenges: (Int) -> Int = { LCUChallenge.uncompletedEligibleCount(for: $0, in: app.challenges) }
        switch order {
        case .best: options.sort { worth($0) == worth($1) ? $0.id < $1.id : worth($0) > worth($1) }
        case .benchOrder: break
        case .priority: options = options.enumerated().sorted { ($0.element.pick.swapRank ?? 99, $0.offset) < ($1.element.pick.swapRank ?? 99, $1.offset) }.map(\.element)
        case .compFix: options = options.enumerated().sorted { (fixes[$0.element.id]?.fixScore ?? -1, -$0.offset) > (fixes[$1.element.id]?.fixScore ?? -1, -$1.offset) }.map(\.element)
        case .myWinRate: options = options.enumerated().sorted { ($0.element.pick.games > 0 ? $0.element.pick.winRate : -1, -$0.offset) > ($1.element.pick.games > 0 ? $1.element.pick.winRate : -1, -$1.offset) }.map(\.element)
        case .challenges: options = options.enumerated().sorted { (challenges($0.element.id), -$0.offset) > (challenges($1.element.id), -$1.offset) }.map(\.element)
        case .lobbyMeta: options = options.enumerated().sorted { ($0.element.metaRate ?? -1, -$0.offset) > ($1.element.metaRate ?? -1, -$1.offset) }.map(\.element)
        }
        facts.options = options
        if mode == .aram, let top = options.max(by: { worth($0) == worth($1) ? $0.id > $1.id : worth($0) < worth($1) }) {
            let inHand = facts.held.map { worth($0) } ?? -1
            if worth(top) > inHand + 0.5 { facts.best = top }
        }
        facts.coverage = app.champSelectCompCoverage
        facts.milliseconds = session.timer?.adjustedTimeLeftInPhase
        facts.total = session.timer?.totalTimeInPhase
        facts.isCardPhase = session.isInChampionCardPhase
        facts.isPaused = app.isAutoSwapPaused
        facts.isAutoSwapOn = app.autoSwapFavoritesEnabled
        return facts
    }

    // MARK: Words

    /// What a champion adds to a team that lacks it.
    static func gain(_ holes: [CompHoleTag]) -> String {
        let things = holes.prefix(2).map { hole in
            switch hole {
            case .needsFrontline: "a front line"
            case .allAP: "physical damage"
            case .allAD: "magic damage"
            case .lowCC: "crowd control"
            case .lowEngage: "a way to start fights"
            case .lowWaveclear: "wave clear"
            }
        }
        return things.isEmpty ? "Best for your team" : "Brings " + things.joined(separator: " and ")
    }

    func headline(_ app: AppState) -> String {
        guard canSwap else { return held.map { "You have \(app.championName($0.id))" } ?? "Pick your champion" }
        guard let lead else { return "The bench is empty" }
        guard best != nil else { return held.map { "Stay with \(app.championName($0.id))" } ?? "\(app.championName(lead.id)) is yours to take" }
        return lead.isCard ? "\(app.championName(lead.id)) is one of your cards" : "\(app.championName(lead.id)) is on the bench"
    }

    func sentences(_ app: AppState) -> String {
        guard canSwap else {
            return options.isEmpty ? "Your best champions on this map show up here after a few games." : "These are your best champions on this map that nobody has taken."
        }
        guard let lead else { return isCardPhase ? "Your cards are being dealt." : "Cards your team passes over will lie here." }
        let name = app.championName(lead.id)
        var text = ""
        if let held {
            let mine = app.championName(held.id)
            if lead.pick.games > 0, held.pick.games > 0 {
                text = "You win \(lead.value) with \(name) and \(held.value) with \(mine)."
            } else if lead.pick.games > 0 {
                text = "You win \(lead.value) with \(name). You have never played \(mine) here."
            } else if held.pick.games > 0 {
                text = "You win \(held.value) with \(mine). You have never played \(name) here."
            } else {
                text = "You have played neither \(name) nor \(mine) here."
            }
        } else {
            text = lead.pick.games > 0 ? "You win \(lead.value) with \(name)." : "You have never played \(name) here."
        }
        if let fix = lead.fix, best != nil { text += fix.hasPrefix("Brings") ? " \(name) b\(fix.dropFirst())." : " \(name) is best for your team." }
        if isAutoSwapOn {
            text += isPaused ? " Auto-swap is paused because you chose by hand." : (lead.pick.swapRank != nil && best != nil ? " Auto-swap will take it for you." : "")
        }
        return text
    }

    func verb(_ app: AppState) -> String {
        guard let lead else { return "" }
        let name = app.championName(lead.id)
        return canSwap ? (lead.isCard ? "Take \(name)" : "Swap for \(name)") : "Open \(name)"
    }

    /// "Leona, Kai'Sa, Zyra and Garen"
    func teamNames(_ app: AppState) -> String {
        let names = team.map { app.championName($0) }
        guard names.count > 1, let last = names.last else { return names.first ?? "Nobody yet" }
        return names.dropLast().joined(separator: ", ") + " and " + last
    }

    var heldCaption: String { canSwap ? "You are holding" : "Your pick" }

    var damageLine: String { "\(Int((magic * 100).rounded()))% magic, \(100 - Int((magic * 100).rounded()))% physical" }

    /// What the team lacks, as a sentence.
    var advice: String {
        guard let hole = coverage?.holes.first else { return "Your team has a bit of everything" }
        switch hole {
        case .needsFrontline: return "Your team needs somebody in front"
        case .allAP: return "Your team is short on physical damage"
        case .allAD: return "Your team is short on magic damage"
        case .lowCC: return "Your team can hardly stop anybody"
        case .lowEngage: return "Your team has nobody to start a fight"
        case .lowWaveclear: return "Your team is slow at clearing waves"
        }
    }
}

// MARK: - Shared behaviour

/// Takes a champion from the bench, or opens it where there is no bench. The label brings the look.
struct SelectButton<Label: View>: View {
    let option: SelectFacts.Option
    let canSwap: Bool
    @ViewBuilder let label: () -> Label
    @Environment(AppState.self) private var app
    @State private var isHovered = false

    private var isBusy: Bool { app.swapInFlightChampionId != nil }

    var body: some View {
        Button {
            if canSwap { Task { await app.benchSwap(championId: option.id) } } else { app.openMetaChampionDetail(option.id) }
        } label: { label().contentShape(Rectangle()) }
            .buttonStyle(.plain)
            .disabled(canSwap && isBusy)
            .opacity(app.swapInFlightChampionId == option.id ? 0.55 : 1)
            .skinHover(isHovered && !isBusy)
            .onHover { isHovered = $0 }
            .help(tip)
            .accessibilityLabel(tip)
    }

    private var tip: String {
        var parts = ["\(canSwap ? "Take" : "Open") \(app.championName(option.id))", "\(option.value), \(option.note)"]
        if let tier = option.tier { parts.append("\(tier) on this patch") }
        if let rank = option.pick.swapRank { parts.append("Number \(rank) in your auto-swap") }
        if let fix = option.fix { parts.append(fix) }
        if option.isTitle { parts.append("Counts for \(app.targetTitleName)") }
        return parts.joined(separator: "\n")
    }
}

/// The big button and the quiet way out next to it.
struct SelectActions: View {
    let facts: SelectFacts
    @Environment(AppState.self) private var app

    var body: some View {
        if let lead = facts.lead {
            HStack(spacing: 18) {
                let button = Button(app.swapInFlightChampionId != nil && facts.canSwap ? "Swapping" : facts.verb(app)) {
                    if facts.canSwap { Task { await app.benchSwap(championId: lead.id) } } else { app.openMetaChampionDetail(lead.id) }
                }
                .disabled(facts.canSwap && app.swapInFlightChampionId != nil)
                if facts.best != nil || !facts.canSwap {
                    button.buttonStyle(EditorialPrimaryButtonStyle()).controlSize(.large)
                } else {
                    button.buttonStyle(EditorialOutlineButtonStyle()).controlSize(.large)
                }
                KeepButton(facts: facts)
            }
        }
    }
}

struct KeepButton: View {
    let facts: SelectFacts
    var color: Color = AppTheme.inkPrimary
    /// Without the name, where there is hardly any room.
    var isShort = false
    @Environment(AppState.self) private var app
    @State private var isHovered = false

    var body: some View {
        if facts.canSwap, facts.isAutoSwapOn, !facts.isPaused, let held = facts.held {
            Button { withAnimation(AppTheme.skin.select) { app.keepCurrentChampion() } } label: {
                Text(isShort ? "Keep" : "Keep \(app.championName(held.id))").font(AppTheme.font(15, .semibold)).underline().foregroundStyle(isHovered ? AppTheme.accent : color).lineLimit(1).fixedSize()
            }
            .buttonStyle(.plain)
            .onHover { isHovered = $0 }
            .help("Pause auto-swap for the rest of this champ select")
        }
    }
}

/// Counts down between the client's messages. The content gets the reading and the share of time left.
struct SelectCountdown<Content: View>: View {
    let milliseconds: Int?
    let total: Int?
    let content: (String, Double, Bool) -> Content
    @State private var end: Date?

    init(facts: SelectFacts, @ViewBuilder content: @escaping (String, Double, Bool) -> Content) {
        (milliseconds, total) = (facts.milliseconds, facts.total)
        self.content = content
    }

    init(session: ChampSelectSession, @ViewBuilder content: @escaping (String, Double, Bool) -> Content) {
        (milliseconds, total) = (session.timer?.adjustedTimeLeftInPhase, session.timer?.totalTimeInPhase)
        self.content = content
    }

    var body: some View {
        SkinTicker(every: 0.25) { time in
            let left = end.map { max(0, $0.timeIntervalSince(time)) }
            let total = max(1, Double(total ?? 60_000) / 1000), seconds = Int((left ?? 0).rounded(.up))
            content(left == nil ? "Live" : String(format: "%d:%02d", seconds / 60, seconds % 60), left.map { min(1, $0 / total) } ?? 1, left.map { $0 > 0 && $0 <= 10 } ?? false)
        }
        .onChange(of: milliseconds, initial: true) { _, now in end = now.map { Date().addingTimeInterval(Double($0) / 1000) } }
    }
}

/// The team's damage in two colours with its reading.
struct TeamMeter: View {
    let facts: SelectFacts
    var height: CGFloat = 11
    var showsText = true
    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            SkinMeter(parts: [(facts.magic, AppTheme.magicDamage), (1 - facts.magic, AppTheme.physicalDamage)]).frame(height: height)
            if showsText {
                HStack {
                    Text("\(Int((facts.magic * 100).rounded()))% magic")
                    Spacer()
                    Text("\(100 - Int((facts.magic * 100).rounded()))% physical")
                }
                .font(AppTheme.font(13.5))
                .foregroundStyle(AppTheme.inkPrimary)
            }
        }
    }
}

// MARK: - Stage

/// The first screen of champ select, composed the way the skin would compose it.
struct SelectStage: View {
    let facts: SelectFacts
    let room: CGSize

    var body: some View {
        switch AppTheme.skin {
        case .stainedGlass: GlassSelect(facts: facts, room: room)
        case .arcana: ArcanaSelect(facts: facts, room: room)
        case .bountyBoard: BountySelect(facts: facts, room: room)
        case .inGame: HudSelect(facts: facts, room: room)
        case .mayhem: MayhemSelect(facts: facts, room: room)
        case .roster: RosterSelect(facts: facts, room: room)
        case .ionia, .piltover, .shadowIsles, .starGuardian, .freljord: RealmSelect(facts: facts, room: room)
        }
    }
}

/// Champ select: the composed stage with the clock, then the details.
struct SelectPage<Below: View>: View {
    let session: ChampSelectSession
    var order: ChampSelectView.BenchSortMode = .best
    @ViewBuilder let below: () -> Below
    @Environment(AppState.self) private var app

    var body: some View {
        if AppTheme.skin.realm != nil { RealmPage { SelectStage(facts: SelectFacts.make(app, session, order: order), room: $0) } below: { below() } } else { page }
    }

    private var page: some View {
        GeometryReader { geo in
            ScrollView {
                VStack(spacing: 0) {
                    SelectStage(facts: SelectFacts.make(app, session, order: order), room: CGSize(width: geo.size.width, height: min(geo.size.height, HubStage.tallest)))
                    VStack(alignment: .leading, spacing: 22) { below() }
                        .padding(EdgeInsets(top: HubStage.detailsTop, leading: 24, bottom: 28, trailing: 24))
                }
            }
            .scrollIndicators(.never)
        }
    }
}
