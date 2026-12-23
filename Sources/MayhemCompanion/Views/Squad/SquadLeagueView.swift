import AppKit
import SwiftUI

/// You and your friends: who is ahead, and how two of you compare.
public struct SquadLeagueView: View {
    private enum Tab: String, CaseIterable { case squad = "The squad", duel = "Head to head" }
    private enum Order: String, CaseIterable { case winRate = "Win rate", games = "Games", kda = "KDA", damage = "Damage", pentas = "Pentakills" }
    private struct CacheKey: Equatable { let members: [String]; let mode: AppGameMode; let order: Order; let me: String }

    @Environment(AppState.self) private var appState
    @State private var tab: Tab = .squad
    @State private var order: Order = .winRate
    @State private var newFriend = ""
    @State private var openRow: String?
    @State private var leftId = ""
    @State private var rightId = ""
    @State private var showsPicture = false
    @State private var message: String?
    @State private var savedURL: URL?
    @State private var cache = ArchiveViewCacheBox<CacheKey, [SquadPlayer]>()

    #if DEBUG
    static var startsWithDuel = false
    #endif

    public init() {
        #if DEBUG
        if Self.startsWithDuel { _tab = State(initialValue: .duel) }
        #endif
    }

    private var myId: String { appState.currentSummoner?.riotIdDisplay ?? "" }
    private var modeName: String { appState.selectedMode.displayName }

    private var players: [SquadPlayer] {
        let mode = appState.selectedMode, me = myId
        let key = CacheKey(members: appState.squadMembers.map { "\($0.id):\($0.matches.count):\(Int($0.lastSyncedAt.timeIntervalSince1970))" }, mode: mode, order: order, me: me)
        return cache.get(for: key) {
            appState.squadMembers.map { SquadPlayer($0, mode: mode, isYou: $0.riotId.caseInsensitiveCompare(me) == .orderedSame) }.sorted { a, b in
                if (a.games == 0) != (b.games == 0) { return a.games > 0 }
                let x: Double, y: Double
                switch order {
                case .winRate: (x, y) = (a.winRate, b.winRate)
                case .games: (x, y) = (Double(a.games), Double(b.games))
                case .kda: (x, y) = (a.overview.avgKDA, b.overview.avgKDA)
                case .damage: (x, y) = (Double(a.overview.avgDamage), Double(b.overview.avgDamage))
                case .pentas: (x, y) = (Double(a.overview.totalPentas), Double(b.overview.totalPentas))
                }
                return x != y ? x > y : a.games > b.games
            }
        }
    }

    /// "top 3" in the Arena, empty where games are won or lost.
    private var half: String { appState.selectedMode == .arena ? ArenaFormat.half(players.flatMap { $0.matches.prefix(40) }) : "" }

    /// Friends whose games have not been read yet.
    private var waiting: [String] {
        appState.squadRiotIds.filter { id in id.caseInsensitiveCompare(myId) != .orderedSame && !appState.squadMembers.contains { $0.riotId.caseInsensitiveCompare(id) == .orderedSame } }
    }

    public var body: some View {
        let players = players
        TabPages(scope: "squad", tabs: Tab.allCases, tab: $tab, title: { $0.rawValue }, key: "\(tab.rawValue)-\(players.isEmpty)-\(appState.selectedMode.rawValue)") {
            EmptyView()
        } extra: {
            HStack(spacing: 10) {
                if players.contains(where: { $0.games > 0 }) { Button("Share the table") { showsPicture = true }.buttonStyle(EditorialOutlineButtonStyle()) }
                if appState.isSyncingSquad {
                    Button("Stop") { appState.cancelSquadSync() }.buttonStyle(EditorialOutlineButtonStyle())
                } else {
                    Button(players.isEmpty ? "Read everybody's games" : "Read new games") { Task { await appState.syncSquadLeague(forceRefreshAll: !players.isEmpty && waiting.isEmpty) } }
                        .buttonStyle(EditorialPrimaryButtonStyle())
                        .disabled(!appState.isConnected)
                        .help(appState.isConnected ? "Read the match histories of everybody in the squad" : "Open the League client first")
                }
            }
        } page: {
            if players.isEmpty {
                emptyPage
            } else {
                switch tab {
                case .squad: squadPage(players)
                case .duel: duelPage(players)
                }
            }
        }
        .pageDialog(isPresented: $showsPicture) { picture(players) }
    }

    // MARK: - Notices

    @ViewBuilder private var notices: some View {
        if let status = appState.squadSyncStatus {
            HStack(spacing: 12) {
                SkinSpinner(size: 20)
                Text(status).font(AppTheme.font(15, .semibold)).foregroundStyle(AppTheme.inkPrimary)
                Spacer()
            }
            .padding(12)
            .skinPlate(AppTheme.surface)
            .transition(AppTheme.skin.reveal)
        }
    }

    private var addFriend: some View {
        HStack(spacing: 10) {
            SkinField("Add a friend: name#tag", text: $newFriend, glyph: .addPerson, size: 14) { add() }.frame(minWidth: 180, maxWidth: 260)
            Button("Add") { add() }.buttonStyle(EditorialOutlineButtonStyle()).disabled(newFriend.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
        }
    }

    private func add() {
        let name = newFriend.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !name.isEmpty else { return }
        withAnimation(AppTheme.skin.arrive) { appState.addSquadMember(name) }
        newFriend = ""
    }

    // MARK: - Nobody yet

    private var emptyPage: some View {
        ArchivePage(spacing: 22) {
            notices
            EmptyStage("Who is the best of you?", message: "Add the friends you play with. Prismatic reads their matches through your client and ranks all of you in \(modeName).") {
                VStack(spacing: 16) {
                    addFriend
                    if !waiting.isEmpty { waitingList.frame(maxWidth: 560) }
                }
            }
            .frame(minHeight: 420)
        }
    }

    private var waitingList: some View {
        ListSheet {
            ForEach(waiting, id: \.self) { id in
                ListRow(face: .glyph(.person), title: id, isPerson: true, note: appState.isConnected ? "Games not read yet" : "Open the League client to read the games", isOpen: openRow == id, action: { withAnimation(AppTheme.skin.arrive) { openRow = openRow == id ? nil : id } }) {
                    Button("Remove from the squad") { withAnimation(AppTheme.skin.arrive) { appState.removeSquadMember(id) } }.buttonStyle(EditorialOutlineButtonStyle())
                }
            }
        }
    }

    // MARK: - The squad

    private func squadPage(_ players: [SquadPlayer]) -> some View {
        let active = players.filter { $0.games > 0 }
        return ArchivePage(spacing: 24) {
            notices
            if active.isEmpty {
                NothingFound(title: "No games in this mode", hint: "Nobody of you has played \(modeName) in the matches Prismatic knows.", action: nil)
            } else {
                ChampWall(width: 176) {
                    ForEach(Array(active.prefix(10).enumerated()), id: \.element.id) { i, player in SquadCard(player: player, isFirst: i == 0, half: half) { face(player) } }
                }
                if active.count > 1 { leaders(active) }
            }
            VStack(alignment: .leading, spacing: 12) {
                ViewThatFits(in: .horizontal) {
                    HStack(spacing: 14) {
                        SkinHeading("Everybody", size: 20)
                        SkinTabs(Order.allCases, selection: $order, padding: 10) { $0.rawValue }
                        Spacer(minLength: 8)
                        addFriend
                    }
                    VStack(alignment: .leading, spacing: 10) {
                        HStack {
                            SkinHeading("Everybody", size: 20)
                            Spacer()
                            addFriend
                        }
                        SkinTabs(Order.allCases, selection: $order, padding: 9, folds: true) { $0.rawValue }
                    }
                }
                ListSheet { ForEach(Array(players.enumerated()), id: \.element.id) { i, player in row(player, i + 1) } }
                if !waiting.isEmpty { waitingList }
            }
        }
    }

    /// Opens the head to head between you and a friend.
    private func face(_ player: SquadPlayer) {
        let me = players.first(where: \.isYou)
        leftId = player.isYou ? player.id : (me?.id ?? player.id)
        rightId = player.isYou ? (players.first { !$0.isYou && $0.games > 0 }?.id ?? "") : player.id
        tab = .duel
    }

    private func leaders(_ active: [SquadPlayer]) -> some View {
        let wins = active.filter { $0.games >= 5 }.max { $0.winRate < $1.winRate } ?? active[0], damage = active.max { $0.overview.avgDamage < $1.overview.avgDamage } ?? active[0], kda = active.max { $0.overview.avgKDA < $1.overview.avgKDA } ?? active[0]
        let games = active.max { $0.games < $1.games } ?? active[0], pentas = active.max { $0.overview.totalPentas < $1.overview.totalPentas } ?? active[0]
        return FigureStrip(minimum: 180) {
            FigureCell(label: half.isEmpty ? "Wins the most" : "Places the best", value: wins.name, note: String(format: half.isEmpty ? "%.1f%% of %d games" : "\(half) in %.1f%% of %d games", wins.winRate, wins.games), color: AppTheme.win, size: 22)
            FigureCell(label: "Hits the hardest", value: damage.name, note: "\(damage.overview.avgDamage.formatted()) damage a game", size: 22)
            FigureCell(label: "Dies the least for it", value: kda.name, note: String(format: "%.2f KDA", kda.overview.avgKDA), size: 22)
            FigureCell(label: "Plays the most", value: games.name, note: "\(games.games.formatted()) games", size: 22)
            if pentas.overview.totalPentas > 0 { FigureCell(label: "Most pentakills", value: pentas.name, note: "\(pentas.overview.totalPentas) of them", color: AppTheme.gold, size: 22) }
        }
    }

    private func row(_ player: SquadPlayer, _ place: Int) -> some View {
        let member = player.member, rank = member.soloRank.isEmpty ? "Unranked" : AppTheme.sentenceCase(member.soloRank).replacingOccurrences(of: " • ", with: ", ")
        return ListRow(
            place: place, face: .champion(player.champion.flatMap { appState.staticData.championsById[$0] }, nil), title: member.riotId, isPerson: true, tags: player.isYou ? [("You", AppTheme.accent)] : [],
            note: [rank, member.summonerLevel > 0 ? "level \(member.summonerLevel)" : "", player.archetype.isEmpty ? "no games in this mode" : player.archetype].filter { !$0.isEmpty }.joined(separator: ", "),
            cells: SquadCard.cells(player, half: half), mark: player.games == 0 ? AppTheme.inkMuted : (player.winRate >= 50 ? AppTheme.win : AppTheme.loss), isOpen: openRow == player.id,
            action: { withAnimation(AppTheme.skin.arrive) { openRow = openRow == player.id ? nil : player.id } }
        ) {
            VStack(alignment: .leading, spacing: 14) {
                if !player.champions.isEmpty {
                    EvenGrid(minimum: 190, spacing: 10) {
                        ForEach(player.champions.prefix(5)) { stat in
                            PlainLine(champion: appState.staticData.championsById[stat.championId], title: appState.championName(stat.championId), value: String(format: "%.0f%%", stat.winRate), note: "\(stat.games) \(stat.games == 1 ? "game" : "games")", color: stat.winRate >= 50 ? AppTheme.win : AppTheme.loss)
                        }
                    }
                    SkinRule()
                }
                HStack(spacing: 10) {
                    if player.games > 0 {
                        SmallFigure("Taken and blocked", player.taken.formatted())
                        SmallFigure("Part in the kills", player.partInKills > 0 ? String(format: "%.0f%%", player.partInKills) : "Unknown")
                        SmallFigure("Share of the damage", player.damageShare > 0 ? String(format: "%.0f%%", player.damageShare) : "Unknown")
                    }
                    Spacer(minLength: 0)
                    if players.count > 1 { Button(player.isYou ? "Compare with a friend" : "Compare with you") { face(player) }.buttonStyle(EditorialPrimaryButtonStyle()) }
                    Button("Read again") { Task { await appState.refreshSingleSquadMember(member.riotId) } }.buttonStyle(EditorialOutlineButtonStyle()).disabled(!appState.isConnected || appState.isSyncingSquad).help("Last read \(member.lastSyncedAt.formatted(.relative(presentation: .named).locale(Locale(identifier: "en_US"))))")
                    if !player.isYou { Button("Remove") { withAnimation(AppTheme.skin.arrive) { appState.removeSquadMember(member.riotId) } }.buttonStyle(EditorialOutlineButtonStyle()) }
                }
            }
        }
    }

    // MARK: - Head to head

    @ViewBuilder private func duelPage(_ players: [SquadPlayer]) -> some View {
        if players.count < 2 {
            EmptyStage("A duel takes two", message: "Add a friend to the squad and read their games. Then the two of you can be put side by side.") { addFriend }.frame(maxHeight: .infinity)
        } else {
            let left = players.first { $0.id == leftId } ?? players.first(where: \.isYou) ?? players[0]
            let right = players.first { $0.id == rightId && $0.id != left.id } ?? players.first { $0.id != left.id && $0.games > 0 } ?? players.first { $0.id != left.id } ?? players[1]
            let figures = figures(left, right), score = (left: figures.filter { $0.winner == -1 }.count, right: figures.filter { $0.winner == 1 }.count)
            ArchivePage(spacing: 22) {
                notices
                HStack(spacing: 12) {
                    picker(left, players) { leftId = $0 }
                    Text("against").font(AppTheme.font(15)).foregroundStyle(AppTheme.inkSecondary)
                    picker(right, players) { rightId = $0 }
                    Spacer(minLength: 0)
                    Text("\(figures.count) figures from \(modeName)").font(AppTheme.font(15)).foregroundStyle(AppTheme.inkSecondary).lineLimit(1)
                }
                DuelStage(left: left, right: right, score: score, leftColor: AppTheme.accent, rightColor: AppTheme.info, half: half)
                VStack(spacing: 0) { ForEach(figures) { DuelRow(figure: $0, leftColor: AppTheme.accent, rightColor: AppTheme.info) } }.padding(.vertical, 5).skinPlate(AppTheme.panel, clips: false)
                HStack(alignment: .top, spacing: 18) {
                    favourites(left)
                    favourites(right)
                }
            }
            .animation(AppTheme.skin.arrive, value: "\(left.id)\(right.id)")
        }
    }

    private func picker(_ player: SquadPlayer, _ all: [SquadPlayer], _ pick: @escaping (String) -> Void) -> some View {
        Menu { ForEach(all) { one in Button(one.member.riotId) { pick(one.id) } } } label: { SkinMenuLabel(text: player.member.riotId) }.skinMenu()
    }

    private func favourites(_ player: SquadPlayer) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            SkinHeading("What \(player.isYou ? "you play" : "\(player.name) plays")", size: 17)
            ForEach(player.champions.prefix(5)) { stat in
                PlainLine(champion: appState.staticData.championsById[stat.championId], title: appState.championName(stat.championId), value: String(format: "%.0f%% won", stat.winRate), note: "\(stat.games) \(stat.games == 1 ? "game" : "games")", color: stat.winRate >= 50 ? AppTheme.win : AppTheme.loss)
            }
            if player.champions.isEmpty { Text("No games in this mode yet.").font(AppTheme.font(15)).foregroundStyle(AppTheme.inkSecondary) }
        }
        .padding(18)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .skinPlate(AppTheme.panel)
    }

    private func figures(_ a: SquadPlayer, _ b: SquadPlayer) -> [DuelFigure] {
        let whole: (Double) -> String = { Int($0.rounded()).formatted() }, rate: (Double) -> String = { String(format: "%.1f%%", $0) }, one: (Double) -> String = { String(format: "%.1f", $0) }, two: (Double) -> String = { String(format: "%.2f", $0) }
        let x = a.overview, y = b.overview
        var list = [
            DuelFigure(half.isEmpty ? "Win rate" : "In the \(half)", a.winRate, b.winRate, text: rate), DuelFigure("KDA", x.avgKDA, y.avgKDA, text: two), DuelFigure("Damage a game", Double(x.avgDamage), Double(y.avgDamage), text: whole), DuelFigure("Damage a minute", Double(x.avgDPM), Double(y.avgDPM), text: whole),
            DuelFigure("Damage for 1,000 gold", a.damagePerGold, b.damagePerGold, text: whole), DuelFigure("Taken and blocked", Double(a.taken), Double(b.taken), text: whole), DuelFigure("Part in the kills", a.partInKills, b.partInKills, text: rate), DuelFigure("Share of the damage", a.damageShare, b.damageShare, text: rate),
            DuelFigure("Healed and shielded", Double(a.helped), Double(b.helped), text: whole), DuelFigure("Deaths a game", x.avgDeaths, y.avgDeaths, lowerWins: true, text: one)
        ]
        switch appState.selectedMode {
        case .summonersRift:
            list += [DuelFigure("Minions a minute", a.minionsAMinute, b.minionsAMinute, text: one), DuelFigure("Vision score", a.vision, b.vision, text: one)]
        case .arena:
            list += [DuelFigure("Average place", a.averagePlace, b.averagePlace, lowerWins: true, text: two), DuelFigure("First places", Double(a.firstPlaces), Double(b.firstPlaces), needsData: false, text: whole)]
        default:
            list += [DuelFigure("Pentakills", Double(x.totalPentas), Double(y.totalPentas), needsData: false, text: whole), DuelFigure("Quadrakills", Double(x.totalQuadras), Double(y.totalQuadras), needsData: false, text: whole)]
        }
        return list + [DuelFigure("Games played", Double(a.games), Double(b.games), needsData: false, text: whole)]
    }

    // MARK: - A picture for friends

    private func poster(_ players: [SquadPlayer]) -> some View {
        SquadPoster(players: Array(players.prefix(12)), modeName: modeName, half: half, date: Date()).environment(appState)
            // It has a ground of its own, also inside a window whose ground is painted.
            .environment(\.skinGroundIsPainted, false)
            .environment(\.skinDepth, 0)
            .environment(\.colorScheme, AppTheme.skin.groundScheme)
    }

    private func picture(_ players: [SquadPlayer]) -> some View {
        VStack(spacing: 0) {
            HStack(spacing: 10) {
                SkinHeading("The table as a picture", size: 19)
                Spacer(minLength: 8)
                if let message { Text(message).font(AppTheme.font(14)).foregroundStyle(AppTheme.inkSecondary).lineLimit(1) }
                if let savedURL { Button("Show the file") { NSWorkspace.shared.activateFileViewerSelecting([savedURL]) }.buttonStyle(EditorialOutlineButtonStyle()) }
                Button("Copy") { copy(players) }.buttonStyle(EditorialOutlineButtonStyle())
                Button("Save") { save(players) }.buttonStyle(EditorialPrimaryButtonStyle())
                SkinIconButton(.close, "Close") { showsPicture = false }
            }
            .padding(16)
            ScrollView([.vertical, .horizontal]) { poster(players).padding(.bottom, 14) }
        }
        .frame(maxWidth: SquadPoster.width + 20, maxHeight: 720)
        .skinPlate(AppTheme.panel)
        .onDisappear { message = nil; savedURL = nil }
    }

    /// The preview has loaded every picture by now, so the still image finds them in memory.
    private func render(_ players: [SquadPlayer]) -> Data? {
        let renderer = ImageRenderer(content: poster(players))
        renderer.scale = 2
        guard let image = renderer.cgImage else { return nil }
        return NSBitmapImageRep(cgImage: image).representation(using: .png, properties: [:])
    }

    private func copy(_ players: [SquadPlayer]) {
        guard let data = render(players) else { return message = "The picture could not be drawn." }
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setData(data, forType: .png)
        message = "Copied"
    }

    private func save(_ players: [SquadPlayer]) {
        guard let data = render(players) else { return message = "The picture could not be drawn." }
        let panel = NSSavePanel()
        panel.allowedContentTypes = [.png]
        panel.nameFieldStringValue = "Squad \(appState.selectedMode.shortLabel).png"
        guard panel.runModal() == .OK, let url = panel.url else { return }
        do {
            try data.write(to: url, options: .atomic)
            savedURL = url
            message = "Saved"
        } catch {
            message = "Not saved: \(error.localizedDescription)"
        }
    }
}
