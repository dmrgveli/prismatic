import SwiftUI

/// What the hub has to say, worked out once per change of the archive. Every skin tells the same facts its own way.
struct HubFacts {
    struct Game: Identifiable {
        let id: Int64
        let championId: Int
        let win: Bool
        let kills, deaths, assists: Int
        let placement: Int
        var line: String { "\(kills)/\(deaths)/\(assists)" }
    }

    /// The latest match and how that champion usually goes.
    struct Last {
        let game: Game
        let damage: Int
        let minutes: Int
        let winRate: Double
        let games: Int
        var result: String { game.placement > 0 ? HubFacts.ordinal(game.placement) : (game.win ? "Victory" : "Defeat") }
        var score: String { "\(game.kills) / \(game.deaths) / \(game.assists)" }
        var time: String { minutes == 1 ? "1 minute" : "\(minutes) minutes" }
        var habit: String { games == 1 ? "Your first game with this one" : String(format: "%.1f%% wins over %d games", winRate, games) }
    }

    struct Pick: Identifiable {
        let id: Int
        /// Position in the auto-swap list, if it is on it.
        let swapRank: Int?
        let games: Int
        let wins: Int
        let pentas: Int
        var winRate: Double { games > 0 ? Double(wins) / Double(games) * 100 : 0 }
        var percent: String { games > 0 ? String(format: "%.1f%%", winRate) : "New" }
        /// Why this champion and not another one.
        var reason: String {
            if let swapRank {
                let words = ["First", "Second", "Third", "Fourth", "Fifth", "Sixth"]
                return words.indices.contains(swapRank - 1) ? "\(words[swapRank - 1]) in your auto-swap" : "Number \(swapRank) in your auto-swap"
            }
            return games > 0 ? "Your best record \(games >= 10 ? "" : "so far")".trimmingCharacters(in: .whitespaces) : "Not played yet"
        }
        var record: String { games == 0 ? "No games yet" : (games == 1 ? "\(wins) of 1 game" : "\(wins) of \(games) games") }
        var pentaLine: String? { pentas == 0 ? nil : (pentas == 1 ? "1 pentakill" : "\(pentas) pentakills") }
    }

    /// Where you stand: a rank with points, or places taken in the Arena.
    struct Standing {
        let name: String
        let points: String
        let next: String
        let goal: String
        let fraction: Double
        /// From nought to one across the whole ladder, for the crest.
        let height: Double
        let color: Color
        var tier: MayhemRankTier?
    }

    struct Reward: Identifiable {
        let id: String
        let name: String
        let icon: URL?
        let championId: Int?
        let color: Color
        let value: String
        let isGood: Bool
    }

    var mode: AppGameMode
    var last: Last?
    /// Best next choice first.
    var picks: [Pick] = []
    /// Champions with enough games to compare, best win rate first.
    var seats: [Pick] = []
    /// Newest first, at most 24.
    var recent: [Game] = []
    var todayWins = 0
    var todayLosses = 0
    /// Games left before a break is due; nought means now.
    var gamesLeft: Int?
    var standing: Standing?
    var rewardsTitle = "Your best augments"
    var rewards: [Reward] = []
    var games = 0
    var wins = 0
    var pentas = 0
    var hours = 0
    var averages = (kills: 0.0, deaths: 0.0, assists: 0.0)

    /// How many games in a row went the same way: above nought won, below nought lost.
    var streak: Int { Self.streak(recent.map(\.win)) }

    /// Newest first.
    static func streak(_ results: [Bool]) -> Int {
        guard let first = results.first else { return 0 }
        let length = results.prefix { $0 == first }.count
        return first ? length : -length
    }

    var next: Pick? { picks.first }
    var recentWins: Int { recent.filter(\.win).count }
    var recentLosses: Int { recent.count - recentWins }
    var todayGames: Int { todayWins + todayLosses }
    var isEmpty: Bool { games == 0 }

    /// Where the game was, for a sentence.
    var place: String {
        switch mode {
        case .aram: return "on the bridge"
        case .summonersRift: return "on the Rift"
        case .arena: return "in the Arena"
        }
    }

    /// "Four more games, then take a break"
    var advice: String {
        guard let gamesLeft else { return "No games yet today" }
        if gamesLeft == 0 { return "Time for a break" }
        let number = Self.word(gamesLeft)
        if todayGames == 0 { return "\(number) \(gamesLeft == 1 ? "game" : "games") is a good day" }
        return "\(number) more \(gamesLeft == 1 ? "game" : "games"), then take a break"
    }

    static func word(_ n: Int) -> String {
        let words = ["No", "One", "Two", "Three", "Four", "Five", "Six", "Seven", "Eight", "Nine", "Ten", "Eleven", "Twelve"]
        return words.indices.contains(n) ? words[n] : "\(n)"
    }

    static func ordinal(_ n: Int) -> String {
        let end = (11...13).contains(n % 100) ? "th" : (["", "st", "nd", "rd"].indices.contains(n % 10) && n % 10 > 0 ? ["", "st", "nd", "rd"][n % 10] : "th")
        return "\(n)\(end) place"
    }

    static func roman(_ n: Int) -> String {
        var left = max(1, min(n, 39)), out = ""
        for (value, sign) in [(10, "X"), (9, "IX"), (5, "V"), (4, "IV"), (1, "I")] { while left >= value { out += sign; left -= value } }
        return out
    }
}

// MARK: - Working them out

@MainActor
final class HubFactsStore {
    static let shared = HubFactsStore()
    private var known: [String: HubFacts] = [:]

    func facts(_ app: AppState, _ mode: AppGameMode? = nil) -> HubFacts {
        let mode = mode ?? app.selectedMode, all = app.activeArchiveMatches
        let solo = app.localRankedStats?.soloDuo
        let day = Int(Calendar.current.startOfDay(for: .now).timeIntervalSinceReferenceDate)
        // The facts carry colours, so every skin has its own.
        let key = "\(AppTheme.skin.rawValue)\(ThemeState.shared.shownTint ?? 0)|\(mode.rawValue)|\(app.archiveStore.revision)|\(app.isInspectingOtherPlayer)|\(all.count)|\(all.first?.gameId ?? 0)|\(all.last?.gameId ?? 0)|\(app.favoriteChampionOrder)|\(app.staticData.championsById.count)|\(app.staticData.augmentsById.count)|\(app.opggAramById.count)|\(solo?.leaguePoints ?? -1)\(solo?.tier ?? "")|\(day)"
        if let hit = known[key] { return hit }
        let facts = make(app, mode, all)
        if known.count > 20 { known.removeAll() }
        known[key] = facts
        return facts
    }

    private func make(_ app: AppState, _ mode: AppGameMode, _ all: [ArchivedMatch]) -> HubFacts {
        var facts = HubFacts(mode: mode)
        var matches = all.filter { $0.appMode == mode }
        if mode == .aram {
            let mayhem = matches.filter(\.isMayhem)
            if !mayhem.isEmpty { matches = mayhem }
        }
        let snapshot = app.analyticsSnapshot(for: matches, filterKey: "hub_facts_\(mode.rawValue)")
        let stats = snapshot.championStats
        facts.games = snapshot.overview.totalGames
        facts.wins = snapshot.overview.wins
        facts.pentas = snapshot.overview.totalPentas
        facts.hours = snapshot.overview.totalSecondsPlayed / 3600
        if !matches.isEmpty {
            let n = Double(matches.count)
            facts.averages = (Double(matches.reduce(0) { $0 + $1.kills }) / n, Double(matches.reduce(0) { $0 + $1.deaths }) / n, Double(matches.reduce(0) { $0 + $1.assists }) / n)
        }

        let games = matches.prefix(24).map {
            HubFacts.Game(id: $0.gameId, championId: $0.championId, win: $0.win, kills: $0.kills, deaths: $0.deaths, assists: $0.assists, placement: mode == .arena ? $0.placement : 0)
        }
        facts.recent = Array(games)
        if let first = matches.first, let game = facts.recent.first {
            let stat = snapshot.championStatsById[first.championId]
            facts.last = HubFacts.Last(game: game, damage: first.damageToChampions, minutes: max(1, first.durationSeconds / 60), winRate: stat?.winRate ?? 0, games: stat?.games ?? 0)
        }

        // Today, and how much more of it is a good idea.
        let start = Calendar.current.startOfDay(for: .now)
        let today = matches.filter { $0.playedAt >= start }
        facts.todayWins = today.filter(\.win).count
        facts.todayLosses = today.count - facts.todayWins
        let tilt = snapshot.sessionTilt
        if tilt.totalSessions > 0 || !matches.isEmpty {
            let verdict = tilt.verdictTitle.uppercased()
            let limit = verdict.contains("STOP") || verdict.contains("BREAK") ? 0 : (verdict.contains("3") ? 3 : max(1, Int(tilt.avgGamesPerSession.rounded())))
            facts.gamesLeft = max(0, limit - (limit == 0 ? 0 : today.count))
        }

        // Champions.
        func pick(_ stat: ChampionArchiveStat) -> HubFacts.Pick {
            HubFacts.Pick(id: stat.championId, swapRank: mode == .aram ? app.favoriteRank(for: stat.championId) : nil, games: stat.games, wins: stat.wins, pentas: stat.totalPentas)
        }
        func score(_ stat: ChampionArchiveStat) -> Double { (Double(stat.wins) + 4) / Double(stat.games + 8) }
        let ranked = stats.filter { $0.championId > 0 }.sorted { score($0) == score($1) ? $0.games > $1.games : score($0) > score($1) }
        var picks: [HubFacts.Pick] = []
        if mode == .aram {
            for id in app.favoriteChampionOrder where id > 0 {
                picks.append(snapshot.championStatsById[id].map(pick) ?? HubFacts.Pick(id: id, swapRank: app.favoriteRank(for: id), games: 0, wins: 0, pentas: 0))
            }
        }
        for stat in ranked where picks.count < 8 && !picks.contains(where: { $0.id == stat.championId }) { picks.append(pick(stat)) }
        if picks.isEmpty {
            let fallback = app.championMasteryById.values.sorted { $0.points > $1.points }.map(\.championId) + app.opggMayhemChampions.map(\.championId)
            for id in fallback where picks.count < 6 && !picks.contains(where: { $0.id == id }) { picks.append(HubFacts.Pick(id: id, swapRank: nil, games: 0, wins: 0, pentas: 0)) }
        }
        facts.picks = picks
        let needed = max(1, min(10, (stats.map(\.games).max() ?? 1) / 3))
        facts.seats = stats.filter { $0.games >= needed && $0.championId > 0 }.sorted { $0.games > $1.games }.prefix(9).map(pick).sorted { $0.winRate > $1.winRate }

        facts.standing = standing(app, mode, all, matches)
        rewards(app, mode, matches, &facts)
        return facts
    }

    private func standing(_ app: AppState, _ mode: AppGameMode, _ all: [ArchivedMatch], _ matches: [ArchivedMatch]) -> HubFacts.Standing? {
        switch mode {
        case .aram:
            guard !matches.isEmpty else { return nil }
            let p = app.mayhemRankedProfile(for: all)
            guard p.totalMayhemGames > 0 else { return nil }
            let step = 100, inStep = ((p.lp % step) + step) % step, goal = (p.lp / step + 1) * step
            return HubFacts.Standing(
                name: AppTheme.sentenceCase(p.rankDisplayTitle).replacingOccurrences(of: " Iv", with: " IV").replacingOccurrences(of: " Iii", with: " III").replacingOccurrences(of: " Ii", with: " II"),
                points: "\(p.lp.formatted()) LP", next: "\(goal - p.lp) LP to go", goal: goal.formatted(),
                fraction: Double(inStep) / Double(step), height: Double(p.tier.rawValue) / 10, color: p.tier.accentColor, tier: p.tier
            )
        case .summonersRift:
            guard let solo = app.localRankedStats?.soloDuo, !solo.isUnranked else { return nil }
            let order = ["IRON", "BRONZE", "SILVER", "GOLD", "PLATINUM", "EMERALD", "DIAMOND", "MASTER", "GRANDMASTER", "CHALLENGER"]
            let index = order.firstIndex(of: (solo.tier ?? "").uppercased()) ?? 0
            let tier = MayhemRankTier(rawValue: min(index + 1, 10)) ?? .iron
            let lp = solo.leaguePoints ?? 0, goal = (lp / 100 + 1) * 100
            return HubFacts.Standing(name: rankName(solo), points: "\(lp.formatted()) LP", next: "\(goal - lp) LP to go", goal: goal.formatted(), fraction: Double(lp % 100) / 100, height: Double(index) / 9, color: tier.accentColor, tier: tier)
        case .arena:
            guard !matches.isEmpty else { return nil }
            let m = MatchArchiveService.computeArenaOverviewMetrics(matches)
            let goal = (m.firstPlaces / 5 + 1) * 5
            return HubFacts.Standing(
                name: String(format: "Average place %.1f", m.avgPlacement), points: m.firstPlaces == 1 ? "1 crown" : "\(m.firstPlaces) crowns",
                next: "\(goal - m.firstPlaces) more to \(goal)", goal: "\(goal)", fraction: Double(m.firstPlaces % 5) / 5,
                height: min(1, m.firstRate / 40), color: AppTheme.rarityPrismatic, tier: nil
            )
        }
    }

    /// "Emerald II", "Grandmaster"
    private func rankName(_ entry: RankedQueueEntry) -> String {
        let tier = AppTheme.sentenceCase((entry.tier ?? "").uppercased())
        guard let division = entry.division, ["I", "II", "III", "IV"].contains(division), !["MASTER", "GRANDMASTER", "CHALLENGER"].contains((entry.tier ?? "").uppercased()) else { return tier }
        return "\(tier) \(division)"
    }

    private func rewards(_ app: AppState, _ mode: AppGameMode, _ matches: [ArchivedMatch], _ facts: inout HubFacts) {
        if mode == .summonersRift {
            facts.rewardsTitle = "Your best roles"
            let names = ["TOP": "Top lane", "JUNGLE": "Jungle", "MID": "Mid lane", "MIDDLE": "Mid lane", "BOT": "Bot lane", "BOTTOM": "Bot lane", "SUP": "Support", "UTILITY": "Support"]
            facts.rewards = MatchArchiveService.aggregateByRiftRole(matches).filter { $0.games >= 3 }.sorted { $0.winRate > $1.winRate }.prefix(3).map { role in
                let best = matches.filter { $0.normalizedRole == role.role }.map(\.championId).reduce(into: [Int: Int]()) { $0[$1, default: 0] += 1 }.max { $0.value < $1.value }?.key
                return HubFacts.Reward(id: role.role, name: names[role.role.uppercased()] ?? AppTheme.sentenceCase(role.role), icon: nil, championId: best, color: AppTheme.accent, value: String(format: "%.1f%%", role.winRate), isGood: role.winRate >= 50)
            }
            return
        }
        let stats = MatchArchiveService.aggregateByAugment(matches)
        let most = stats.map(\.games).max() ?? 0
        let needed = max(1, min(8, most / 4))
        facts.rewards = stats.filter { $0.games >= needed && app.staticData.augmentsById[$0.augmentId] != nil }
            .sorted { $0.winRate == $1.winRate ? $0.games > $1.games : $0.winRate > $1.winRate }.prefix(3).map { stat in
                let augment = app.staticData.augmentsById[stat.augmentId]!
                return HubFacts.Reward(id: "\(stat.augmentId)", name: augment.name, icon: augment.iconURL, championId: nil, color: SkinBadgeColor.fill(augment.rarity), value: String(format: "%.1f%%", stat.winRate), isGood: stat.winRate >= 50)
            }
    }
}
