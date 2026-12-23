import SwiftUI

// MARK: - Reading a match

/// The Arena has been played by eight teams of two and is now played by six teams of three. Riot counts the upper half as a win.
enum ArenaFormat {
    static func places(_ matches: [ArchivedMatch]) -> Int { matches.contains { $0.place > 6 } ? 8 : 6 }
    /// "top 3" with six teams, "top 4" with eight.
    static func half(_ matches: [ArchivedMatch]) -> String { "top \(places(matches) / 2)" }
    /// The same for a tier list, read from its average place.
    static func half(averagePlace: Double) -> String { averagePlace > 4 ? "top 4" : "top 3" }
    /// The same at the beginning of a line.
    static func halfTitle(_ matches: [ArchivedMatch]) -> String { let half = half(matches); return half.prefix(1).uppercased() + half.dropFirst() }
}

extension ArchivedMatch {
    /// The place in an Arena lobby; older records only know whether it was a win.
    var place: Int { (1...8).contains(placement) ? placement : (win ? 2 : 6) }
    /// Won, which in the Arena means the upper half of the lobby.
    var isGood: Bool { win }
    @MainActor var resultColor: Color { isArena && place == 1 ? AppTheme.gold : (isGood ? AppTheme.win : AppTheme.loss) }
    var resultTitle: String { isArena ? HubFacts.ordinal(place) : (win ? "Victory" : "Defeat") }
    var clock: String { String(format: "%d:%02d", durationSeconds / 60, durationSeconds % 60) }
    var ago: String { playedAt.formatted(.relative(presentation: .named)) }
    /// "Tuesday, 22 December 2026 at 00:06"
    var date: String {
        let english = InterfaceLocale.current
        return "\(playedAt.formatted(.dateTime.weekday(.wide).locale(english))), \(playedAt.formatted(.dateTime.day().month(.wide).year().locale(english))) at \(playedAt.formatted(.dateTime.hour().minute()))"
    }

    /// What made the game worth remembering.
    @MainActor var feats: [(text: String, color: Color)] {
        var out: [(text: String, color: Color)] = []
        if pentaKills > 0 { out.append((pentaKills > 1 ? "\(pentaKills) pentakills" : "Pentakill", AppTheme.accent)) } else if quadraKills > 0 { out.append(("Quadra kill", AppTheme.accent)) }
        if hasRichTelemetry && teamDamagePercentage >= 0.35 { out.append(("\(Int(teamDamagePercentage * 100))% of the damage", resultColor)) }
        if snowballsHit >= 10 { out.append(("\(snowballsHit) snowballs", AppTheme.info)) }
        return out
    }
}

// MARK: - A match in a list

/// One match in one line. Opens to show both teams.
struct MatchRow: View {
    let match: ArchivedMatch
    @Binding var opened: Int64?
    @Environment(AppState.self) private var app

    var body: some View {
        let m = match, augments = m.augmentIds.prefix(6).map { app.staticData.augmentsById[$0] }
        ListRow(
            face: .champion(app.staticData.championsById[m.championId], m.resultColor),
            title: app.championName(m.championId),
            tags: Array(([(m.resultTitle, m.resultColor)] + m.feats).prefix(2)),
            note: "\(m.isSummonersRift && !m.normalizedRole.isEmpty ? "\(m.normalizedRole.capitalized), " : "")\(m.clock) minutes, \(m.ago)",
            cells: cells, badges: augments.map { (url: $0?.iconURL, color: SkinBadgeColor.fill($0?.rarity), name: $0?.title ?? "Unknown augment") },
            isOpen: opened == m.gameId,
            action: { withAnimation(AppTheme.skin.arrive) { opened = opened == m.gameId ? nil : m.gameId } }
        ) {
            VStack(alignment: .leading, spacing: 14) {
                if !m.lobbySamples.isEmpty { LobbyTable(match: m) } else {
                    EvenGrid(minimum: 130, spacing: 12) {
                        SmallFigure("Kills taking part in", m.killParticipation > 0 ? "\(Int(m.killParticipation * 100))%" : "Unknown")
                        SmallFigure("Gold", m.goldEarned.formatted())
                        SmallFigure("Damage taken", m.totalDamageTaken.formatted())
                        SmallFigure("Healing and shields", (m.totalHeal + m.totalAllySupport).formatted())
                        SmallFigure("Best streak", "\(m.largestKillingSpree) kills")
                    }
                }
                Button("Open the whole match") { withAnimation(AppTheme.skin.arrive) { app.openedMatch = m } }.buttonStyle(EditorialOutlineButtonStyle())
            }
            .padding(16)
        }
    }

    private var cells: [RowCell] {
        let m = match
        var out = [
            RowCell("\(m.kills) / \(m.deaths) / \(m.assists)", String(format: "%.2f KDA", m.kdaRatio), width: 112),
            RowCell(m.damageToChampions.formatted(), "\(Int(m.damagePerMinute).formatted()) a minute", width: 104)
        ]
        if m.isSummonersRift { out.append(RowCell("\(m.cs)", String(format: "%.1f CS a minute", m.csPerMinute), width: 110)) } else if m.hasRichTelemetry && m.killParticipation > 0 { out.append(RowCell("\(Int(m.killParticipation * 100))%", "of the kills", width: 84)) }
        return out
    }
}

/// Both teams of a match with everybody's augments.
struct LobbyTable: View {
    let match: ArchivedMatch
    @Environment(AppState.self) private var app

    var body: some View {
        // The Arena is recorded as an upper and a lower half, without the teams.
        let lobby = match.lobbySamples, own = lobby.filter { $0.win == match.win }, others = lobby.filter { $0.win != match.win }, half = match.isArena ? ArenaFormat.half([match]) : ""
        ViewThatFits(in: .horizontal) {
            HStack(alignment: .top, spacing: 26) {
                side(own, half, isYours: true).frame(minWidth: 280, maxWidth: .infinity)
                side(others, half, isYours: false).frame(minWidth: 280, maxWidth: .infinity)
            }
            VStack(alignment: .leading, spacing: 18) {
                side(own, half, isYours: true)
                side(others, half, isYours: false)
            }
        }
    }

    private func side(_ players: [LobbyPlayerSample], _ half: String, isYours: Bool) -> some View {
        let isUp = isYours == match.win, color = isUp ? AppTheme.win : AppTheme.loss, you = isYours ? players.firstIndex { $0.championId == match.championId } : nil
        return VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 8) {
                SkinMark(color, height: 18)
                Text(half.isEmpty ? (isYours ? "Your side" : "The other side") : (isUp ? "Finished in the \(half)" : "Finished below")).font(AppTheme.label(15)).foregroundStyle(AppTheme.inkPrimary)
                if half.isEmpty { Text(isUp ? "won" : "lost").font(AppTheme.font(13.5)).foregroundStyle(color) }
            }
            .padding(.bottom, 6)
            if players.isEmpty { Text("Not recorded for this match.").font(AppTheme.font(13.5)).foregroundStyle(AppTheme.inkSecondary) }
            ForEach(Array(players.enumerated()), id: \.offset) { i, player in
                let champion = app.staticData.championsById[player.championId], isYou = i == you
                HStack(spacing: 10) {
                    ChampionAvatarView(champion: champion, size: 34, borderColor: isYou ? AppTheme.accent : nil)
                    Text(champion?.name ?? "Unknown").font(AppTheme.font(14.5, isYou ? .semibold : .regular)).foregroundStyle(isYou ? AppTheme.accent : AppTheme.inkPrimary).lineLimit(1)
                    if isYou { Text(app.isInspectingOtherPlayer ? "this player" : "you").font(AppTheme.font(13)).foregroundStyle(AppTheme.inkSecondary) }
                    Spacer(minLength: 6)
                    ForEach(player.augmentIds.prefix(6), id: \.self) { id in
                        let augment = app.staticData.augmentsById[id]
                        SkinBadge(url: augment?.iconURL, size: 25, color: SkinBadgeColor.fill(augment?.rarity)).help(augment.map { $0.description.isEmpty ? $0.title : "\($0.title): \($0.description)" } ?? "Unknown augment")
                    }
                }
                .padding(.vertical, 4)
                .overlay(alignment: .bottom) { if i < players.count - 1 { SkinRule() } }
            }
        }
    }
}

// MARK: - The whole match

/// Everything the archive knows about one match, over the page it was opened from.
struct MatchSheet: View {
    let match: ArchivedMatch
    let close: () -> Void
    @Environment(AppState.self) private var app

    var body: some View {
        AtMost(width: 960, height: 780) {
            // As tall as what the match has to say, and only longer ones scroll.
            ViewThatFits(in: .vertical) {
                page(match)
                ScrollView { page(match) }.scrollIndicators(.never)
            }
        }
        .skinPlate(AppTheme.panel)
        .overlay(alignment: .topTrailing) { SkinIconButton(.close, "Close", size: 34, action: close).padding(16) }
    }

    private func page(_ m: ArchivedMatch) -> some View {
        let ink = AppTheme.skin == .roster || AppTheme.skin == .inGame ? Color(hex: 0xF4EFE0) : AppTheme.inkPrimary
        return VStack(alignment: .leading, spacing: 22) {
            HeroBanner(champion: app.staticData.championsById[m.championId], title: m.resultTitle, height: 214) {
                Text("\(app.championName(m.championId)), \(m.queueDisplayName)").font(AppTheme.name(23, "\(m.queueDisplayName)")).foregroundStyle(ink).lineLimit(1).minimumScaleFactor(0.6)
                Text("\(m.kills) / \(m.deaths) / \(m.assists) in \(m.clock) minutes, \(m.date)").font(AppTheme.font(15)).foregroundStyle(ink).lineLimit(2)
                if !m.feats.isEmpty { FlowRow(spacing: 7, lineSpacing: 6) { ForEach(Array(m.feats.enumerated()), id: \.offset) { _, feat in EditorialTag(feat.text, color: feat.color, filled: true) } } }
            }
            figures(m)
            if !m.augmentIds.isEmpty { augments(m) }
            if !m.lobbySamples.isEmpty {
                VStack(alignment: .leading, spacing: 12) {
                    SkinHeading(m.isArena ? "Everybody in the lobby" : "The ten of you", size: 17)
                    LobbyTable(match: m)
                }
            }
            people(m)
        }
        .padding(26)
    }

    /// Older records know less about a match. What they do not know is left out.
    private func figures(_ m: ArchivedMatch) -> some View {
        FigureStrip(minimum: 158) {
            FigureCell(label: "Damage to champions", value: m.damageToChampions.formatted(), note: "\(Int(m.damagePerMinute).formatted()) a minute", color: AppTheme.accent)
            if m.teamDamagePercentage > 0 { FigureCell(label: "Share of the damage", value: String(format: "%.1f%%", m.teamDamagePercentage * 100), note: "of your team") }
            if m.killParticipation > 0 { FigureCell(label: "Part in the kills", value: String(format: "%.1f%%", m.killParticipation * 100), note: "kills and assists") }
            if m.goldEarned > 0 { FigureCell(label: "Gold", value: m.goldEarned.formatted(), note: "\(Int(m.damagePer1kGold).formatted()) damage per 1,000") }
            if m.totalTanked > 0 { FigureCell(label: m.damageSelfMitigated > 0 ? "Taken and blocked" : "Damage taken", value: m.totalTanked.formatted(), note: m.damageSelfMitigated > 0 ? "\(m.damageSelfMitigated.formatted()) blocked" : "from everybody") }
            if m.totalHeal + m.totalAllySupport > 0 { FigureCell(label: "Healing and shields", value: (m.totalHeal + m.totalAllySupport).formatted(), note: "\(m.totalAllySupport.formatted()) on allies") }
            if m.isSummonersRift {
                FigureCell(label: "Minions", value: "\(m.cs)", note: String(format: "%.1f a minute", m.csPerMinute))
                if m.visionScore > 0 { FigureCell(label: "Vision score", value: "\(m.visionScore)", note: "\(m.wardsPlaced) wards placed") }
            } else if m.snowballsHit > 0 {
                FigureCell(label: "Snowballs hit", value: "\(m.snowballsHit)", note: "\(m.skillshotsDodged) skillshots dodged")
            }
            if m.timeCCingOthers > 0 { FigureCell(label: "Crowd control", value: "\(m.timeCCingOthers) s", note: "on enemies") }
            if m.longestTimeSpentLiving > 0 { FigureCell(label: "Longest life", value: String(format: "%d:%02d", m.longestTimeSpentLiving / 60, m.longestTimeSpentLiving % 60), note: "streak of \(m.largestKillingSpree)") }
        }
    }

    private func augments(_ m: ArchivedMatch) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            SkinHeading("Your augments", size: 17)
            EvenGrid(minimum: 260, spacing: 12) {
                ForEach(m.augmentIds, id: \.self) { AugmentNote(id: $0) }
            }
        }
    }

    @ViewBuilder private func people(_ m: ArchivedMatch) -> some View {
        let mates = m.teammates, foes = m.opponents
        if !mates.isEmpty || !foes.isEmpty {
            VStack(alignment: .leading, spacing: 12) {
                SkinHeading("Look somebody up", size: 17)
                if !mates.isEmpty { names("With you", mates) }
                if !foes.isEmpty { names("Against you", foes) }
            }
        }
    }

    private func names(_ title: String, _ players: [TeammateRef]) -> some View {
        VStack(alignment: .leading, spacing: 7) {
            Text(title).font(AppTheme.font(13.5)).foregroundStyle(AppTheme.inkSecondary)
            FlowRow(spacing: 8, lineSpacing: 8) {
                ForEach(players.filter { !$0.displayName.trimmingCharacters(in: .whitespaces).isEmpty }, id: \.puuid) { player in
                    Button(player.displayName) {
                        close()
                        app.openGlobalPlayerLookup(player.displayName)
                    }
                    .buttonStyle(EditorialOutlineButtonStyle())
                }
            }
        }
    }
}

/// An augment with its badge and what it does.
struct AugmentNote: View {
    let id: Int
    var value = ""
    var note = ""
    var color: Color = AppTheme.inkPrimary
    @Environment(AppState.self) private var app

    var body: some View {
        let augment = app.staticData.augmentsById[id], isBare = note.isEmpty && (augment?.description ?? "").isEmpty
        HStack(alignment: isBare ? .center : .top, spacing: 13) {
            SkinBadge(url: augment?.iconURL, size: 50, color: SkinBadgeColor.fill(augment?.rarity))
            VStack(alignment: .leading, spacing: 3) {
                HStack(alignment: .firstTextBaseline, spacing: 8) {
                    Text(augment?.title ?? "Unknown augment").font(AppTheme.name(17.5, augment?.title ?? "")).foregroundStyle(AppTheme.inkPrimary).lineLimit(1).minimumScaleFactor(0.7)
                    Spacer(minLength: 0)
                    if !value.isEmpty { Text(value).font(AppTheme.font(16.5, .semibold)).foregroundStyle(color).fixedSize() } else if let augment { Text(augment.rarity.rawValue).font(AppTheme.font(12.5)).foregroundStyle(AppTheme.color(for: augment.rarity)) }
                }
                if !note.isEmpty { Text(note).font(AppTheme.font(13)).foregroundStyle(AppTheme.inkSecondary).lineLimit(1) }
                if let text = augment?.description, !text.isEmpty { Text(text).font(AppTheme.font(13.5)).foregroundStyle(AppTheme.inkSecondary).lineLimit(3).help(text) }
            }
        }
        .padding(14)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: isBare ? .leading : .topLeading)
        .skinPlate(AppTheme.panel)
    }
}

/// An archive: its tabs and filters on top, one page at a time below.
struct ArchivePages<Tab: Hashable, Filters: View, Page: View>: View {
    let tabs: [Tab]
    @Binding var tab: Tab
    let title: (Tab) -> String
    @ViewBuilder let filters: () -> Filters
    @ViewBuilder let page: () -> Page
    @Environment(AppState.self) private var app

    var body: some View {
        let _ = EntranceClock.show("\(tab)", in: "archive")
        VStack(spacing: 0) {
            ViewThatFits(in: .horizontal) {
                HStack(spacing: 14) {
                    strip
                    filters()
                    Spacer(minLength: 8)
                    FetchButton()
                }
                VStack(alignment: .leading, spacing: 8) {
                    strip
                    HStack(spacing: 12) {
                        filters()
                        Spacer(minLength: 0)
                        FetchButton()
                    }
                }
            }
            .padding(.horizontal, 20)
            .padding(.vertical, 12)
            .skinStrip()
            if let progress = app.syncProgressText {
                HStack(spacing: 11) {
                    SkinSpinner(size: 20)
                    Text(AppTheme.cleanLabel(progress)).font(AppTheme.font(14, .semibold)).foregroundStyle(AppTheme.inkPrimary)
                    Spacer()
                    Button("Stop") { app.cancelHistorySync() }.buttonStyle(EditorialOutlineButtonStyle())
                }
                .padding(.horizontal, 14)
                .padding(.vertical, 8)
                .skinPlate(AppTheme.surface)
                .padding(.horizontal, 20)
                .padding(.bottom, 10)
                .transition(AppTheme.skin.reveal)
            }
            ZStack {
                page().frame(maxWidth: .infinity, maxHeight: .infinity).id(tab).transition(AppTheme.skin.turn)
            }
            .animation(AppTheme.skin.turnTiming, value: tab)
            .clipShape(Rectangle())
        }
        .skinGround()
        .onAppear(perform: follow)
        .onChange(of: app.requestedArchiveSubTab) { follow() }
    }

    /// Another part of the app may ask for a page by its title.
    private func follow() {
        guard let wish = app.requestedArchiveSubTab, let match = tabs.first(where: { title($0).caseInsensitiveCompare(wish) == .orderedSame }) else { return }
        tab = match
        app.requestedArchiveSubTab = nil
    }

    private var strip: some View { SkinTabs(tabs, selection: $tab, padding: 11, folds: true) { title($0) } }
}

/// Fetches the whole history from the client.
struct FetchButton: View {
    @Environment(AppState.self) private var app

    var body: some View {
        if !app.isInspectingOtherPlayer {
            Button(app.isSyncingHistory ? "Fetching matches" : "Fetch all matches") { Task { await app.syncHistoryFromClient() } }
                .buttonStyle(EditorialPrimaryButtonStyle())
                .disabled(!app.isConnected || app.isSyncingHistory)
                .help(app.isConnected ? "Fetch your whole match history from the client" : "Open the League client first")
                .fixedSize()
        }
    }
}

/// A page of an archive: scrolls and keeps its distance from the edges.
struct ArchivePage<Content: View>: View {
    var spacing: CGFloat = 26
    @ViewBuilder let content: () -> Content

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: spacing) { content() }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(EdgeInsets(top: 8, leading: 22, bottom: 30, trailing: 22))
        }
        .scrollIndicators(.never)
    }
}

/// Filters on the left and the search field on the right; two lines when there is no room.
struct FilterLine<Filters: View>: View {
    let hint: String
    @Binding var search: String
    var title: String?
    @ViewBuilder let filters: () -> Filters

    var body: some View {
        ViewThatFits(in: .horizontal) {
            HStack(spacing: 12) {
                if let title { SkinHeading(title, size: 18) }
                filters()
                Spacer(minLength: 8)
                SkinField(hint, text: $search).frame(width: 214)
            }
            // Too narrow for one line: everything stays, on as many lines as it takes.
            if let title {
                VStack(alignment: .leading, spacing: 9) {
                    HStack(spacing: 12) {
                        SkinHeading(title, size: 18)
                        Spacer(minLength: 0)
                        SkinField(hint, text: $search).frame(minWidth: 140, maxWidth: 230)
                    }
                    FlowRow(spacing: 10, lineSpacing: 9) { filters() }
                }
            } else {
                FlowRow(spacing: 10, lineSpacing: 9) {
                    filters()
                    SkinField(hint, text: $search).frame(width: 190)
                }
            }
        }
    }
}

/// The list of matches with a button for the rest.
struct MatchLedger: View {
    let matches: [ArchivedMatch]
    @Binding var shown: Int
    let reset: () -> Void
    @State private var opened: Int64?

    var body: some View {
        if matches.isEmpty {
            NothingFound(title: "No such game", hint: "Nothing in your archive fits these filters.", action: ("Show every match", reset))
        } else {
            ListSheet { ForEach(matches.prefix(shown)) { MatchRow(match: $0, opened: $opened) } }
            if matches.count > shown {
                Button("Show \(min(60, matches.count - shown)) more") { shown += 60 }.buttonStyle(EditorialOutlineButtonStyle()).controlSize(.large).frame(maxWidth: .infinity)
            }
        }
    }
}

/// The single best games as pictures.
struct RecordWall: View {
    struct Record {
        let title, value: String
        let champion: Int
        var color: Color = AppTheme.inkPrimary
    }

    let records: [Record]
    var open: ((Int) -> Void)?
    @Environment(AppState.self) private var app

    var body: some View {
        if !records.isEmpty {
            VStack(alignment: .leading, spacing: 12) {
                SkinHeading("Your records", size: 18)
                ChampWall(width: 176) {
                    ForEach(Array(records.enumerated()), id: \.offset) { i, r in
                        ChampCard(champion: app.staticData.championsById[r.champion], top: r.title, name: r.value, note: app.championName(r.champion), color: r.color, isLit: i == 0, seed: i + 1) { open?(r.champion) }
                    }
                }
            }
        }
    }

    /// What every mode can show.
    static func common(_ m: ArchiveOverviewMetrics) -> [Record] {
        var list: [Record] = []
        if let r = m.highestDamageRecord { list.append(Record(title: "Most damage", value: r.value.formatted(), champion: r.championId)) }
        if let r = m.mostKillsRecord { list.append(Record(title: "Most kills", value: "\(r.kills)/\(r.deaths)/\(r.assists)", champion: r.championId)) }
        if let r = m.biggestTankRecord, r.value > 0 { list.append(Record(title: "Took the most", value: r.value.formatted(), champion: r.championId)) }
        if let r = m.highestSupportRecord, r.value > 0 { list.append(Record(title: "Healed the most", value: r.value.formatted(), champion: r.championId)) }
        if let r = m.longestSpreeRecord, r.value > 0 { list.append(Record(title: "Longest streak", value: "\(r.value) kills", champion: r.championId)) }
        return list
    }
}

/// What a champion did for you: augments, opponents and the best games.
struct ChampionNotes: View {
    let championId: Int
    let matches: [ArchivedMatch]
    @Environment(AppState.self) private var app

    var body: some View {
        let report = MatchArchiveService.computeChampionDeepDive(championId: championId, matches: matches)
        EvenGrid(minimum: 270, spacing: 26) {
            if !report.bestAugments.isEmpty { augments("Augments that work", report.bestAugments) }
            if !report.trapAugments.isEmpty { augments("Augments that do not", report.trapAugments) }
            VStack(alignment: .leading, spacing: 9) {
                SkinHeading("Hardest opponents")
                if report.hardestEnemies.isEmpty { Text("Nobody has beaten this pick twice.").font(AppTheme.font(14)).foregroundStyle(AppTheme.inkSecondary) }
                ForEach(report.hardestEnemies) { enemy in
                    PlainLine(champion: app.staticData.championsById[enemy.championId], title: app.championName(enemy.championId), value: String(format: "%.0f%%", enemy.winRate), note: "\(enemy.wins) to \(enemy.losses)", color: AppTheme.loss)
                }
            }
            VStack(alignment: .leading, spacing: 9) {
                SkinHeading("Best games")
                if let r = report.bestDamageGame { PlainLine(title: "Most damage", value: r.damage.formatted(), note: "\(r.kills)/\(r.deaths)/\(r.assists)") }
                if let r = report.bestKDAGame { PlainLine(title: "Cleanest game", value: "\(r.kills)/\(r.deaths)/\(r.assists)") }
                Button("Build and augments") {
                    app.requestedMetaChampionId = championId
                    withAnimation(AppTheme.skin.turnTiming) { app.selectedSection = .meta }
                }
                .buttonStyle(EditorialOutlineButtonStyle())
                .padding(.top, 4)
            }
        }
        .padding(18)
    }

    private func augments(_ title: String, _ list: [AugmentArchiveStat]) -> some View {
        VStack(alignment: .leading, spacing: 9) {
            SkinHeading(title)
            ForEach(list) { stat in
                let augment = app.staticData.augmentsById[stat.augmentId]
                PlainLine(badge: (augment?.iconURL, SkinBadgeColor.fill(augment?.rarity)), title: augment?.title ?? "Unknown augment", value: String(format: "%.0f%%", stat.winRate), note: "\(stat.games) games", color: stat.winRate >= 50 ? AppTheme.win : AppTheme.loss)
            }
        }
    }
}

/// The people you play with.
struct TeammateList: View {
    let teammates: [TeammateArchiveStat]
    let reset: () -> Void

    var body: some View {
        if teammates.isEmpty {
            NothingFound(title: "Nobody here yet", hint: "Fetch all matches to learn who you played with, or ask for fewer games.", action: ("Show everybody", reset))
        } else {
            ListSheet {
                ForEach(teammates) { stat in
                    ListRow(
                        face: .glyph(stat.isFriend ? .heart : .person), title: stat.displayName, isPerson: true,
                        tags: stat.isFriend ? [("Friend", AppTheme.premadeColor)] : [],
                        note: "Last played \(stat.lastPlayedAt.formatted(.relative(presentation: .named)))",
                        cells: [
                            RowCell(String(format: "%.1f%%", stat.winRate), "won together", stat.winRate >= 50 ? AppTheme.win : AppTheme.loss, width: 96),
                            RowCell("\(stat.games)", "\(stat.wins) to \(stat.losses)", width: 84),
                            RowCell(String(format: "%.2f", stat.avgKDA), "your KDA", width: 78),
                            RowCell(Int(stat.avgDamage).formatted(), "your damage", width: 94)
                        ],
                        mark: stat.winRate >= 50 ? AppTheme.win : AppTheme.loss
                    )
                }
            }
        }
    }
}

/// The champions you meet on the other side.
struct OpponentList: View {
    let opponents: [EnemyChampionStat]
    var showsWall = true
    let reset: () -> Void
    @Environment(AppState.self) private var app

    var body: some View {
        if opponents.isEmpty {
            NothingFound(title: "No opponents yet", hint: "Fetch all matches to learn who you played against, or ask for fewer games.", action: ("Show everybody", reset))
        } else {
            let known = opponents.filter { $0.games >= 5 }.sorted { $0.winRate < $1.winRate }, hard = Array(known.prefix(3)), easy = Array(known.reversed().prefix(3).filter { $0.winRate >= 50 })
            if showsWall, !hard.isEmpty {
                ChampWall(width: 170) {
                    ForEach(Array((hard + easy.filter { e in !hard.contains { $0.championId == e.championId } }).enumerated()), id: \.offset) { i, stat in
                        ChampCard(champion: app.staticData.championsById[stat.championId], top: String(format: "%.0f%% won", stat.winRate), name: app.championName(stat.championId), note: "\(stat.wins) to \(stat.losses)", color: stat.winRate >= 50 ? AppTheme.win : AppTheme.loss, isLit: i == 0, seed: i + 3)
                    }
                }
            }
            ListSheet {
                ForEach(opponents) { stat in
                    ListRow(
                        face: .champion(app.staticData.championsById[stat.championId], stat.winRate >= 50 ? nil : AppTheme.loss), title: app.championName(stat.championId),
                        tags: stat.championId == hard.first?.championId ? [("Beats you most", AppTheme.loss)] : [],
                        note: "Against you in \(stat.games) \(stat.games == 1 ? "game" : "games")",
                        cells: [RowCell(String(format: "%.1f%%", stat.winRate), "you win", stat.winRate >= 50 ? AppTheme.win : AppTheme.loss, width: 84), RowCell("\(stat.wins) to \(stat.losses)", "your record", width: 92)]
                    )
                }
            }
        }
    }
}
