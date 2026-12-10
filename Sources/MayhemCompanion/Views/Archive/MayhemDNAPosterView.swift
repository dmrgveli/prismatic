import SwiftUI
import AppKit

// MARK: - Rich Hall-of-Fame Recap & DNA Poster Data Builder

public struct RecapRecordCardData: Identifiable, Sendable {
    public let id: String
    public let title: String
    public let value: String
    public let championId: Int
    public let championName: String
    public let subtitle: String
    public let accent: Color
}

public struct RecapTeammateRow: Identifiable, Sendable {
    public let id: String
    public let displayName: String
    public let games: Int
    public let wins: Int
    public let losses: Int
    public let winRate: Double
    public let topChampionIds: [Int]
}

public struct RecapActivityDay: Identifiable, Sendable {
    public let id: Int
    public let date: Date
    public let count: Int
}

public struct RecapActivitySummary: Sendable {
    public let totalActiveDays: Int
    public let spanDays: Int
    public let weeksCount: Int
    public let gridCounts: [[Int]] // [weekIndex][weekday 0=Mon..6=Sun]
    public let gridDates: [[Date]] // [weekIndex][weekday 0=Mon..6=Sun]
    public let monthLabels: [(weekIndex: Int, label: String)]
    public let busiestDayLabel: String
    public let busiestDaySub: String
    public let primeHourLabel: String
    public let favoriteWeekdayLabel: String
    public let longestDayStreak: Int
    public let longestStreakRange: String
}

public struct MayhemRecapPosterData: Sendable {
    public let summonerName: String
    public let summonerTag: String
    public let dateRangeLabel: String
    public let mostPlayedChampion: ChampionArchiveStat?
    public let uniqueChampionsPlayed: Int
    public let topChampions: [ChampionArchiveStat]
    public let topAugments: [AugmentArchiveStat]
    public let topTeammates: [RecapTeammateRow]
    public let records: [RecapRecordCardData]
    public let activity: RecapActivitySummary

    // Aggregate Combat Totals
    public let totalKills: Int
    public let totalDeaths: Int
    public let totalAssists: Int
    public let totalDamageDealt: Int
    public let totalDamageTaken: Int
    public let totalHealingAndShield: Int
    public let totalGoldEarned: Int
    public let hardCarryCount: Int
    public let avgGameSeconds: Int

    public static func build(
        matches: [ArchivedMatch],
        summoner: CurrentSummoner?,
        friends: [LCUFriend],
        championsById: [Int: ChampionSummary],
        dna: PlaystyleDNA,
        overview: ArchiveOverviewMetrics
    ) -> MayhemRecapPosterData {
        let nameOnly: String
        let tagOnly: String
        if let gn = summoner?.gameName, !gn.isEmpty {
            nameOnly = gn
            tagOnly = (summoner?.tagLine).map { $0.isEmpty ? "" : "#\($0)" } ?? ""
        } else {
            let full = summoner?.riotIdDisplay ?? "SUMMONER"
            let parts = full.split(separator: "#", maxSplits: 1).map(String.init)
            nameOnly = parts.first ?? "SUMMONER"
            tagOnly = parts.count > 1 ? "#\(parts[1])" : ""
        }

        let sortedDates = matches.map(\.playedAt).sorted()
        let dfRange = DateFormatter()
        dfRange.dateFormat = "MMM d, yyyy"
        let dfShort = DateFormatter()
        dfShort.dateFormat = "MMM d"
        let dateRangeLabel: String
        if let first = sortedDates.first, let last = sortedDates.last {
            dateRangeLabel = "\(dfShort.string(from: first)) – \(dfRange.string(from: last))"
        } else {
            dateRangeLabel = "ALL TIME"
        }

        let allChampStats = MatchArchiveService.aggregateByChampion(matches)
            .sorted { lhs, rhs in
                if lhs.games != rhs.games { return lhs.games > rhs.games }
                return lhs.winRate > rhs.winRate
            }
        let allAugStats = MatchArchiveService.aggregateByAugment(matches)
            .sorted { lhs, rhs in
                if lhs.games != rhs.games { return lhs.games > rhs.games }
                return lhs.winRate > rhs.winRate
            }

        // Teammates + top 3 champions you played in matches alongside each teammate
        let rawTeammates = MatchArchiveService.aggregateByTeammate(matches, friends: friends)
            .sorted { lhs, rhs in
                if lhs.games != rhs.games { return lhs.games > rhs.games }
                return lhs.winRate > rhs.winRate
            }
        var champCountsByTeammate: [String: [Int: Int]] = [:]
        for m in matches {
            for tm in m.teammates {
                champCountsByTeammate[tm.puuid, default: [:]][m.championId, default: 0] += 1
            }
        }
        let topTeammates: [RecapTeammateRow] = rawTeammates.prefix(5).map { tm in
            let topC = (champCountsByTeammate[tm.puuid] ?? [:])
                .sorted { $0.value > $1.value }
                .prefix(3)
                .map(\.key)
            return RecapTeammateRow(
                id: tm.puuid,
                displayName: tm.displayName,
                games: tm.games,
                wins: tm.wins,
                losses: tm.losses,
                winRate: tm.winRate,
                topChampionIds: topC
            )
        }

        // Single-Game Career Bests (4 cards)
        func cname(_ id: Int) -> String { championsById[id]?.name ?? "#\(id)" }
        let dfRec = DateFormatter()
        dfRec.dateFormat = "MMM d, yyyy"

        var records: [RecapRecordCardData] = []
        if let bestKillsMatch = matches.max(by: { $0.kills < $1.kills }), bestKillsMatch.kills > 0 {
            let wl = bestKillsMatch.win ? "W" : "L"
            records.append(RecapRecordCardData(
                id: "kills",
                title: "MOST KILLS",
                value: "\(bestKillsMatch.kills)",
                championId: bestKillsMatch.championId,
                championName: cname(bestKillsMatch.championId),
                subtitle: "\(wl) · \(bestKillsMatch.kills)/\(bestKillsMatch.deaths)/\(bestKillsMatch.assists) · \(dfRec.string(from: bestKillsMatch.playedAt))",
                accent: AppTheme.inkPrimary
            ))
        }
        if let bestDmgMatch = matches.max(by: { $0.damageToChampions < $1.damageToChampions }), bestDmgMatch.damageToChampions > 0 {
            let wl = bestDmgMatch.win ? "W" : "L"
            records.append(RecapRecordCardData(
                id: "damage",
                title: "MOST DAMAGE DEALT",
                value: bestDmgMatch.damageToChampions.formatted(),
                championId: bestDmgMatch.championId,
                championName: cname(bestDmgMatch.championId),
                subtitle: "\(wl) · \(bestDmgMatch.kills)/\(bestDmgMatch.deaths)/\(bestDmgMatch.assists) · \(dfRec.string(from: bestDmgMatch.playedAt))",
                accent: AppTheme.acidLime
            ))
        }
        if let fastestWin = matches.filter({ $0.win && $0.durationSeconds >= 180 }).min(by: { $0.durationSeconds < $1.durationSeconds }) {
            let fmt = String(format: "%d:%02d", fastestWin.durationSeconds / 60, fastestWin.durationSeconds % 60)
            records.append(RecapRecordCardData(
                id: "fastest",
                title: "FASTEST VICTORY",
                value: fmt,
                championId: fastestWin.championId,
                championName: cname(fastestWin.championId),
                subtitle: "W · \(fastestWin.kills)/\(fastestWin.deaths)/\(fastestWin.assists) · \(dfRec.string(from: fastestWin.playedAt))",
                accent: AppTheme.cyan
            ))
        }
        if let bestSpree = matches.max(by: { $0.largestKillingSpree < $1.largestKillingSpree }), bestSpree.largestKillingSpree > 0 {
            let wl = bestSpree.win ? "W" : "L"
            records.append(RecapRecordCardData(
                id: "spree",
                title: "LONGEST KILLING SPREE",
                value: "\(bestSpree.largestKillingSpree)",
                championId: bestSpree.championId,
                championName: cname(bestSpree.championId),
                subtitle: "\(wl) · \(bestSpree.kills)/\(bestSpree.deaths)/\(bestSpree.assists) · \(dfRec.string(from: bestSpree.playedAt))",
                accent: AppTheme.rarityGold
            ))
        } else if let bestSnow = matches.max(by: { $0.snowballsHit < $1.snowballsHit }), bestSnow.snowballsHit > 0 {
            let wl = bestSnow.win ? "W" : "L"
            records.append(RecapRecordCardData(
                id: "snowball",
                title: "MOST SNOWBALLS HIT",
                value: "\(bestSnow.snowballsHit)",
                championId: bestSnow.championId,
                championName: cname(bestSnow.championId),
                subtitle: "\(wl) · \(bestSnow.kills)/\(bestSnow.deaths)/\(bestSnow.assists) · \(dfRec.string(from: bestSnow.playedAt))",
                accent: AppTheme.cyan
            ))
        }

        let totalKills = matches.reduce(0) { $0 + $1.kills }
        let totalDeaths = matches.reduce(0) { $0 + $1.deaths }
        let totalAssists = matches.reduce(0) { $0 + $1.assists }
        let totalDmg = matches.reduce(0) { $0 + $1.damageToChampions }
        let totalTaken = matches.reduce(0) { $0 + $1.totalDamageTaken }
        let totalHeal = matches.reduce(0) { $0 + $1.totalHeal + $1.totalShieldedOnTeammates }
        let totalGold = matches.reduce(0) { $0 + $1.goldEarned }
        let hardCarries = matches.filter { $0.hasRichTelemetry && $0.teamDamagePercentage >= 0.35 }.count
        let avgSec = matches.isEmpty ? 0 : (overview.totalSecondsPlayed / matches.count)

        let activity = Self.buildActivitySummary(matches: matches)

        return MayhemRecapPosterData(
            summonerName: nameOnly,
            summonerTag: tagOnly,
            dateRangeLabel: dateRangeLabel,
            mostPlayedChampion: allChampStats.first,
            uniqueChampionsPlayed: allChampStats.count,
            topChampions: Array(allChampStats.prefix(6)),
            topAugments: Array(allAugStats.prefix(6)),
            topTeammates: topTeammates,
            records: Array(records.prefix(4)),
            activity: activity,
            totalKills: totalKills,
            totalDeaths: totalDeaths,
            totalAssists: totalAssists,
            totalDamageDealt: totalDmg,
            totalDamageTaken: totalTaken,
            totalHealingAndShield: totalHeal,
            totalGoldEarned: totalGold,
            hardCarryCount: hardCarries,
            avgGameSeconds: avgSec
        )
    }

    private static func buildActivitySummary(matches: [ArchivedMatch]) -> RecapActivitySummary {
        var cal = Calendar(identifier: .gregorian)
        cal.firstWeekday = 2 // Monday = 0 in grid

        var countsByDay: [Date: (games: Int, wins: Int)] = [:]
        var hourCounts: [Int: Int] = [:]
        var weekdayCounts: [Int: Int] = [:]

        for m in matches {
            let day = cal.startOfDay(for: m.playedAt)
            var entry = countsByDay[day] ?? (0, 0)
            entry.games += 1
            if m.win { entry.wins += 1 }
            countsByDay[day] = entry

            let hour = cal.component(.hour, from: m.playedAt)
            hourCounts[hour, default: 0] += 1
            let wd = cal.component(.weekday, from: m.playedAt)
            weekdayCounts[wd, default: 0] += 1
        }

        let activeDays = countsByDay.keys.sorted()
        let endDate = activeDays.last ?? cal.startOfDay(for: Date())
        let spanDays: Int = {
            if let first = activeDays.first {
                let d = cal.dateComponents([.day], from: first, to: endDate).day ?? 0
                return max(d + 1, 1)
            }
            return 1
        }()

        // Build 20-week heatmap ending on the week containing `endDate`
        let weeksCount = 20
        let endWeekday = (cal.component(.weekday, from: endDate) + 5) % 7 // 0=Mon..6=Sun
        let endWeekMonday = cal.date(byAdding: .day, value: -endWeekday, to: endDate) ?? endDate
        let startMonday = cal.date(byAdding: .day, value: -((weeksCount - 1) * 7), to: endWeekMonday) ?? endWeekMonday

        var grid: [[Int]] = Array(repeating: Array(repeating: 0, count: 7), count: weeksCount)
        var gridDates: [[Date]] = Array(repeating: Array(repeating: startMonday, count: 7), count: weeksCount)
        var monthLabels: [(weekIndex: Int, label: String)] = []
        let monthFmt = DateFormatter()
        monthFmt.dateFormat = "MMM"
        var lastMonth = -1

        for w in 0..<weeksCount {
            if let weekStart = cal.date(byAdding: .day, value: w * 7, to: startMonday) {
                let m = cal.component(.month, from: weekStart)
                if m != lastMonth {
                    monthLabels.append((w, monthFmt.string(from: weekStart)))
                    lastMonth = m
                }
                for d in 0..<7 {
                    if let day = cal.date(byAdding: .day, value: d, to: weekStart) {
                        grid[w][d] = countsByDay[day]?.games ?? 0
                        gridDates[w][d] = day
                    }
                }
            }
        }

        // Busiest day
        let dfBusiest = DateFormatter()
        dfBusiest.dateFormat = "EEE, MMM d"
        let busiest = countsByDay.max { $0.value.games < $1.value.games }
        let busiestLabel = busiest.map { dfBusiest.string(from: $0.key) } ?? "—"
        let busiestSub = busiest.map { "\($0.value.games) games · \($0.value.wins)W \($0.value.games - $0.value.wins)L" } ?? "No games"

        // Prime hour
        let primeHour = hourCounts.max { $0.value < $1.value }?.key
        let primeLabel: String = {
            guard let h = primeHour else { return "—" }
            if h == 0 { return "12 AM" }
            if h < 12 { return "\(h) AM" }
            if h == 12 { return "12 PM" }
            return "\(h - 12) PM"
        }()

        // Favorite weekday
        let weekdayNames = ["", "Sunday", "Monday", "Tuesday", "Wednesday", "Thursday", "Friday", "Saturday"]
        let favWd = weekdayCounts.max { $0.value < $1.value }?.key ?? 0
        let favWdLabel = (favWd >= 1 && favWd <= 7) ? weekdayNames[favWd] : "—"

        // Longest active consecutive day streak
        var bestStreak = 0
        var bestStart: Date?
        var bestEnd: Date?
        var curStreak = 0
        var curStart: Date?
        var prevDay: Date?
        for day in activeDays {
            if let prev = prevDay, cal.dateComponents([.day], from: prev, to: day).day == 1 {
                curStreak += 1
            } else {
                curStreak = 1
                curStart = day
            }
            if curStreak > bestStreak {
                bestStreak = curStreak
                bestStart = curStart
                bestEnd = day
            }
            prevDay = day
        }
        let dfShort = DateFormatter()
        dfShort.dateFormat = "MMM d"
        let streakRange: String
        if let s = bestStart, let e = bestEnd {
            streakRange = s == e ? dfShort.string(from: s) : "\(dfShort.string(from: s)) – \(dfShort.string(from: e))"
        } else {
            streakRange = "—"
        }

        return RecapActivitySummary(
            totalActiveDays: activeDays.count,
            spanDays: spanDays,
            weeksCount: weeksCount,
            gridCounts: grid,
            gridDates: gridDates,
            monthLabels: monthLabels,
            busiestDayLabel: busiestLabel,
            busiestDaySub: busiestSub,
            primeHourLabel: primeLabel,
            favoriteWeekdayLabel: favWdLabel,
            longestDayStreak: bestStreak,
            longestStreakRange: streakRange
        )
    }

    // Preload real NSImages concurrently before ImageRenderer captures the poster
    public static func preloadImages(
        data: MayhemRecapPosterData,
        summoner: CurrentSummoner?,
        championsById: [Int: ChampionSummary],
        augmentsById: [Int: MayhemAugment]
    ) async -> (profile: NSImage?, champions: [Int: NSImage], augments: [Int: NSImage]) {
        var champIds: Set<Int> = []
        if let mp = data.mostPlayedChampion { champIds.insert(mp.championId) }
        for c in data.topChampions { champIds.insert(c.championId) }
        for r in data.records { champIds.insert(r.championId) }
        for tm in data.topTeammates { champIds.formUnion(tm.topChampionIds) }

        let augIds = Set(data.topAugments.map(\.augmentId))

        let config = URLSessionConfiguration.default
        config.timeoutIntervalForRequest = 6
        let session = URLSession(configuration: config)

        func fetchImg(_ url: URL?) async -> NSImage? {
            guard let url else { return nil }
            guard let (bytes, resp) = try? await session.data(from: url),
                  let http = resp as? HTTPURLResponse, (200...299).contains(http.statusCode) else {
                return nil
            }
            return NSImage(data: bytes)
        }

        let profileURL: URL? = summoner?.profileIconId.flatMap {
            URL(string: "https://raw.communitydragon.org/latest/plugins/rcp-be-lol-game-data/global/default/v1/profile-icons/\($0).jpg")
        }

        async let profileImg = fetchImg(profileURL)

        var champImages: [Int: NSImage] = [:]
        await withTaskGroup(of: (Int, NSImage?).self) { group in
            for cid in champIds {
                let url = championsById[cid]?.iconURL
                    ?? URL(string: "https://raw.communitydragon.org/latest/plugins/rcp-be-lol-game-data/global/default/v1/champion-icons/\(cid).png")
                group.addTask { (cid, await fetchImg(url)) }
            }
            for await (cid, img) in group {
                if let img { champImages[cid] = img }
            }
        }

        var augImages: [Int: NSImage] = [:]
        await withTaskGroup(of: (Int, NSImage?).self) { group in
            for aid in augIds {
                let url = augmentsById[aid]?.iconURL
                group.addTask { (aid, await fetchImg(url)) }
            }
            for await (aid, img) in group {
                if let img { augImages[aid] = img }
            }
        }

        return (await profileImg, champImages, augImages)
    }
}

// MARK: - Rich Swiss Editorial Recap & DNA PNG Poster View

public struct MayhemDNAPosterView: View {
    let data: MayhemRecapPosterData
    let dna: PlaystyleDNA
    let overview: ArchiveOverviewMetrics
    let championsById: [Int: ChampionSummary]
    let augmentsById: [Int: MayhemAugment]
    let profileImage: NSImage?
    let championImages: [Int: NSImage]
    let augmentImages: [Int: NSImage]

    public var body: some View {
        VStack(spacing: 14) {
            heroHeaderBanner
            topKPIRow
            combatTelemetryPanel
            threeColumnLeaderboards
            if !data.records.isEmpty {
                seasonBestsSection
            }
            bottomSocialAndActivityRow
        }
        .padding(24)
        .frame(width: 1140)
        .background(AppTheme.canvas)
        .overlay(Rectangle().strokeBorder(AppTheme.hairlineStrong, lineWidth: 2))
    }

    // MARK: 1. Hero Header Banner

    private var heroHeaderBanner: some View {
        HStack(alignment: .center, spacing: 18) {
            // Profile Icon / Monogram
            ZStack {
                if let profileImage {
                    Image(nsImage: profileImage)
                        .resizable()
                        .scaledToFill()
                } else {
                    AppTheme.surface
                    Text(String(data.summonerName.prefix(2)).uppercased())
                        .font(.system(size: 24, weight: .black, design: .monospaced))
                        .foregroundStyle(AppTheme.acidLime)
                }
            }
            .frame(width: 68, height: 68)
            .clipped()
            .overlay(Rectangle().strokeBorder(AppTheme.acidLime, lineWidth: 2))

            VStack(alignment: .leading, spacing: 5) {
                HStack(spacing: 8) {
                    Text("ARAM: MAYHEM  •  CAREER RECAP & DNA")
                        .font(.system(size: 11, weight: .black, design: .monospaced))
                        .tracking(1.4)
                        .foregroundStyle(AppTheme.acidLime)
                    EditorialTag(dna.archetypeTitle, color: AppTheme.cyan)
                }

                HStack(alignment: .firstTextBaseline, spacing: 6) {
                    Text(data.summonerName)
                        .font(.system(size: 32, weight: .black))
                        .foregroundStyle(AppTheme.inkPrimary)
                    if !data.summonerTag.isEmpty {
                        Text(data.summonerTag)
                            .font(.system(size: 22, weight: .bold, design: .monospaced))
                            .foregroundStyle(AppTheme.inkSecondary)
                    }
                }

                Text("\(data.dateRangeLabel)  •  \(data.activity.totalActiveDays) ACTIVE DAYS  •  \(dna.sessionTilt.verdictTitle)")
                    .font(.system(size: 11, weight: .semibold, design: .monospaced))
                    .foregroundStyle(AppTheme.inkSecondary)
            }

            Spacer()

            VStack(alignment: .trailing, spacing: 8) {
                HStack(spacing: 4) {
                    Text("PRISMATIC")
                        .font(.system(size: 12, weight: .black))
                        .tracking(1.5)
                        .foregroundStyle(AppTheme.inkPrimary)
                    Text("// MACOS")
                        .font(.system(size: 12, weight: .black, design: .monospaced))
                        .foregroundStyle(AppTheme.acidLime)
                }

                if let mp = data.mostPlayedChampion {
                    HStack(spacing: 10) {
                        VStack(alignment: .trailing, spacing: 2) {
                            Text("MOST PLAYED")
                                .font(.system(size: 9, weight: .bold, design: .monospaced))
                                .foregroundStyle(AppTheme.inkSecondary)
                            Text((championsById[mp.championId]?.name ?? "#\(mp.championId)").uppercased())
                                .font(.system(size: 15, weight: .black))
                                .foregroundStyle(AppTheme.inkPrimary)
                            Text(String(format: "%d games • %.1f%% win rate", mp.games, mp.winRate))
                                .font(.system(size: 10, weight: .semibold, design: .monospaced))
                                .foregroundStyle(mp.winRate >= 50 ? AppTheme.acidLime : AppTheme.inkSecondary)
                        }
                        posterIcon(championImages[mp.championId], size: 46, border: AppTheme.acidLime, fallback: "CH")
                    }
                }
            }
        }
        .padding(20)
        .background(AppTheme.panel)
        .overlay(Rectangle().strokeBorder(AppTheme.hairlineStrong, lineWidth: 1))
        .overlay(Rectangle().fill(AppTheme.acidLime).frame(height: 2), alignment: .bottom)
    }

    // MARK: 2. 5 Career KPI Cards

    private var topKPIRow: some View {
        let hours = overview.totalSecondsPlayed / 3600
        let avgMin = data.avgGameSeconds / 60
        let avgSec = data.avgGameSeconds % 60
        let avgKills = overview.totalGames > 0 ? Double(data.totalKills) / Double(overview.totalGames) : 0
        let avgDeaths = overview.totalGames > 0 ? Double(data.totalDeaths) / Double(overview.totalGames) : 0
        let avgAssists = overview.totalGames > 0 ? Double(data.totalAssists) / Double(overview.totalGames) : 0

        return HStack(spacing: 12) {
            kpiCard(
                label: "GAMES",
                value: "\(overview.totalGames)",
                sub: "\(data.activity.totalActiveDays) days played",
                accent: AppTheme.inkPrimary
            )

            // Record card with W/L ratio bar
            VStack(alignment: .leading, spacing: 6) {
                Text("RECORD")
                    .font(.system(size: 10, weight: .bold, design: .monospaced))
                    .foregroundStyle(AppTheme.inkSecondary)
                HStack(spacing: 6) {
                    Text("\(overview.wins)W")
                        .font(.system(size: 22, weight: .black, design: .monospaced))
                        .foregroundStyle(AppTheme.acidLime)
                    Text("\(overview.losses)L")
                        .font(.system(size: 22, weight: .black, design: .monospaced))
                        .foregroundStyle(AppTheme.crimson)
                }
                HStack(spacing: 8) {
                    GeometryReader { geo in
                        let wRatio = min(max(overview.winRate / 100.0, 0.0), 1.0)
                        ZStack(alignment: .leading) {
                            Rectangle().fill(AppTheme.crimson.opacity(0.6))
                            Rectangle().fill(AppTheme.acidLime).frame(width: geo.size.width * wRatio)
                        }
                    }
                    .frame(height: 5)
                    Text(String(format: "%.1f%%", overview.winRate))
                        .font(.system(size: 11, weight: .black, design: .monospaced))
                        .foregroundStyle(overview.winRate >= 50 ? AppTheme.acidLime : AppTheme.crimson)
                }
            }
            .padding(14)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
            .background(AppTheme.panel)
            .overlay(Rectangle().strokeBorder(AppTheme.hairline, lineWidth: 1))

            kpiCard(
                label: "TIME PLAYED",
                value: "\(hours)h",
                sub: String(format: "%d:%02d avg game length", avgMin, avgSec),
                accent: AppTheme.inkPrimary
            )

            kpiCard(
                label: "BEST WIN STREAK",
                value: "\(overview.bestWinStreak) wins",
                sub: "Longest skid: \(overview.worstLossStreak) losses",
                accent: AppTheme.acidLime
            )

            kpiCard(
                label: "KDA",
                value: String(format: "%.2f", overview.avgKDA),
                sub: String(format: "%.1f / %.1f / %.1f per game", avgKills, avgDeaths, avgAssists),
                accent: AppTheme.cyan
            )
        }
        .fixedSize(horizontal: false, vertical: true)
    }

    private func kpiCard(label: String, value: String, sub: String, accent: Color) -> some View {
        VStack(alignment: .leading, spacing: 5) {
            Text(label)
                .font(.system(size: 10, weight: .bold, design: .monospaced))
                .foregroundStyle(AppTheme.inkSecondary)
            Text(value)
                .font(.system(size: 24, weight: .black, design: .monospaced))
                .foregroundStyle(accent)
                .lineLimit(1)
            Text(sub)
                .font(.system(size: 10.5, weight: .medium, design: .monospaced))
                .foregroundStyle(AppTheme.inkSecondary)
                .lineLimit(1)
        }
        .padding(14)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
        .background(AppTheme.panel)
        .overlay(Rectangle().strokeBorder(AppTheme.hairline, lineWidth: 1))
    }

    // MARK: 3. Full-Width Combat Telemetry Panel

    private var combatTelemetryPanel: some View {
        let g = max(Double(overview.totalGames), 1.0)
        return VStack(alignment: .leading, spacing: 14) {
            HStack(spacing: 8) {
                Text("COMBAT")
                    .font(.system(size: 12, weight: .black, design: .monospaced))
                    .foregroundStyle(AppTheme.inkPrimary)
                Text("ACROSS \(overview.totalGames) GAMES")
                    .font(.system(size: 10.5, weight: .semibold, design: .monospaced))
                    .foregroundStyle(AppTheme.inkSecondary)
                Spacer()
            }

            // Row 1: 8 Volume Metrics
            HStack(spacing: 10) {
                combatCell("KILLS", data.totalKills.formatted(), String(format: "%.1f / game", Double(data.totalKills) / g), AppTheme.inkPrimary)
                combatCell("DEATHS", data.totalDeaths.formatted(), String(format: "%.1f / game", Double(data.totalDeaths) / g), AppTheme.inkPrimary)
                combatCell("ASSISTS", data.totalAssists.formatted(), String(format: "%.1f / game", Double(data.totalAssists) / g), AppTheme.inkPrimary)
                combatCell("KILL SHARE", String(format: "%.1f%%", overview.avgKillParticipation), "kill participation", AppTheme.inkPrimary)
                combatCell("DAMAGE DEALT", formatMillions(data.totalDamageDealt), String(format: "%.1f%% of team", overview.avgTeamDamageShare), AppTheme.inkPrimary)
                combatCell("DAMAGE TAKEN", formatMillions(data.totalDamageTaken), "\(formatThousands(Int(Double(data.totalDamageTaken) / g))) / game", AppTheme.inkPrimary)
                combatCell("HEAL & SHIELD", formatMillions(data.totalHealingAndShield), "\(formatThousands(Int(Double(data.totalHealingAndShield) / g))) / game", AppTheme.inkPrimary)
                combatCell("GOLD EARNED", formatMillions(data.totalGoldEarned), "\(formatThousands(Int(Double(data.totalGoldEarned) / g))) / game", AppTheme.inkPrimary)
            }

            Rectangle().fill(AppTheme.hairline).frame(height: 1)

            // Row 2: 8 Multikill & Efficiency Highlights
            HStack(spacing: 10) {
                combatCell("DOUBLE KILLS", overview.totalDoubles.formatted(), "career total", AppTheme.cyan)
                combatCell("TRIPLE KILLS", overview.totalTriples.formatted(), "career total", AppTheme.rarityGold)
                combatCell("QUADRA KILLS", overview.totalQuadras.formatted(), "career total", AppTheme.rarityPrismatic)
                combatCell("PENTAKILLS", overview.totalPentas.formatted(), "career total", overview.totalPentas > 0 ? AppTheme.crimson : AppTheme.inkSecondary)
                combatCell("1v9 CARRIES", "\(data.hardCarryCount)", String(format: "%.1f%% of games", Double(data.hardCarryCount) / g * 100.0), AppTheme.acidLime)
                combatCell("SNOWBALLS HIT", overview.totalSnowballsHit.formatted(), String(format: "%.1f / game", Double(overview.totalSnowballsHit) / g), AppTheme.cyan)
                combatCell("DMG / 1K GOLD", overview.avgDamagePer1kGold.formatted(), "gold efficiency", AppTheme.acidLime)
                combatCell("DAMAGE / MIN", overview.avgDPM.formatted(), "to champions", AppTheme.inkPrimary)
            }
        }
        .padding(16)
        .background(AppTheme.panel)
        .overlay(Rectangle().strokeBorder(AppTheme.hairline, lineWidth: 1))
    }

    private func combatCell(_ label: String, _ value: String, _ sub: String, _ color: Color) -> some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(label)
                .font(.system(size: 9, weight: .bold, design: .monospaced))
                .foregroundStyle(AppTheme.inkSecondary)
                .lineLimit(1)
            Text(value)
                .font(.system(size: 18, weight: .black, design: .monospaced))
                .foregroundStyle(color)
                .lineLimit(1)
            Text(sub)
                .font(.system(size: 9.5, weight: .medium, design: .monospaced))
                .foregroundStyle(AppTheme.inkMuted)
                .lineLimit(1)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    // MARK: 4. 3-Column Leaderboards (Top Champions | Top Augments | Playstyle DNA Radar)

    private var threeColumnLeaderboards: some View {
        HStack(alignment: .top, spacing: 12) {
            // Column 1: Top Champions
            VStack(alignment: .leading, spacing: 10) {
                HStack {
                    Text("TOP CHAMPIONS")
                        .font(.system(size: 11.5, weight: .black, design: .monospaced))
                        .foregroundStyle(AppTheme.inkPrimary)
                    Text("\(data.uniqueChampionsPlayed) PLAYED")
                        .font(.system(size: 10, weight: .semibold, design: .monospaced))
                        .foregroundStyle(AppTheme.inkSecondary)
                    Spacer()
                }

                VStack(spacing: 8) {
                    ForEach(data.topChampions) { stat in
                        let name = championsById[stat.championId]?.name ?? "#\(stat.championId)"
                        HStack(spacing: 10) {
                            posterIcon(championImages[stat.championId], size: 36, border: AppTheme.hairlineStrong, fallback: String(name.prefix(2)))
                            VStack(alignment: .leading, spacing: 2) {
                                Text(name)
                                    .font(.system(size: 12.5, weight: .bold))
                                    .foregroundStyle(AppTheme.inkPrimary)
                                    .lineLimit(1)
                                Text(String(format: "%.2f KDA · %@ avg DMG", stat.kda, formatThousands(Int(stat.avgDamage))))
                                    .font(.system(size: 10, weight: .medium, design: .monospaced))
                                    .foregroundStyle(AppTheme.inkSecondary)
                            }
                            Spacer()
                            VStack(alignment: .trailing, spacing: 2) {
                                Text(String(format: "%.1f%%", stat.winRate))
                                    .font(.system(size: 12.5, weight: .black, design: .monospaced))
                                    .foregroundStyle(stat.winRate >= 50 ? AppTheme.acidLime : AppTheme.crimson)
                                Text("\(stat.games) games")
                                    .font(.system(size: 9.5, design: .monospaced))
                                    .foregroundStyle(AppTheme.inkSecondary)
                            }
                        }
                    }
                }
                Spacer(minLength: 0)
            }
            .padding(16)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            .background(AppTheme.panel)
            .overlay(Rectangle().strokeBorder(AppTheme.hairline, lineWidth: 1))

            // Column 2: Top Augments
            VStack(alignment: .leading, spacing: 10) {
                HStack {
                    Text("TOP AUGMENTS")
                        .font(.system(size: 11.5, weight: .black, design: .monospaced))
                        .foregroundStyle(AppTheme.inkPrimary)
                    Spacer()
                }

                VStack(spacing: 8) {
                    ForEach(data.topAugments) { stat in
                        let aug = augmentsById[stat.augmentId]
                        let rarityColor = aug.map { AppTheme.color(for: $0.rarity) } ?? AppTheme.inkPrimary
                        let name = aug?.name ?? "Augment #\(stat.augmentId)"
                        HStack(spacing: 10) {
                            posterIcon(augmentImages[stat.augmentId], size: 36, border: rarityColor, fallback: "AU")
                            VStack(alignment: .leading, spacing: 2) {
                                Text(name)
                                    .font(.system(size: 12, weight: .bold))
                                    .foregroundStyle(rarityColor)
                                    .lineLimit(1)
                                Text((aug?.rarity.rawValue ?? "Mayhem").uppercased())
                                    .font(.system(size: 9, weight: .bold, design: .monospaced))
                                    .foregroundStyle(AppTheme.inkSecondary)
                            }
                            Spacer()
                            VStack(alignment: .trailing, spacing: 2) {
                                Text(String(format: "%.1f%%", stat.winRate))
                                    .font(.system(size: 12.5, weight: .black, design: .monospaced))
                                    .foregroundStyle(stat.winRate >= 50 ? AppTheme.acidLime : AppTheme.crimson)
                                Text("\(stat.games) picks")
                                    .font(.system(size: 9.5, design: .monospaced))
                                    .foregroundStyle(AppTheme.inkSecondary)
                            }
                        }
                    }
                }
                Spacer(minLength: 0)
            }
            .padding(16)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            .background(AppTheme.panel)
            .overlay(Rectangle().strokeBorder(AppTheme.hairline, lineWidth: 1))

            // Column 3: Playstyle DNA Radar + Axis Ledger
            VStack(alignment: .leading, spacing: 8) {
                HStack {
                    Text("PLAYSTYLE DNA")
                        .font(.system(size: 11.5, weight: .black, design: .monospaced))
                        .foregroundStyle(AppTheme.acidLime)
                    Spacer()
                }

                HStack {
                    Spacer()
                    DNARadarChart(axes: dna.axes)
                        .frame(width: 215, height: 180)
                    Spacer()
                }

                VStack(spacing: 5) {
                    ForEach(dna.axes) { axis in
                        HStack(spacing: 6) {
                            Text(axis.label)
                                .font(.system(size: 9.5, weight: .bold, design: .monospaced))
                                .foregroundStyle(AppTheme.inkSecondary)
                            Spacer()
                            Text(axis.rawLabel)
                                .font(.system(size: 10, weight: .black, design: .monospaced))
                                .foregroundStyle(axis.score >= 0.65 ? AppTheme.acidLime : AppTheme.inkPrimary)
                        }
                    }
                }
                .padding(8)
                .background(AppTheme.surface)
                .overlay(Rectangle().strokeBorder(AppTheme.hairline, lineWidth: 1))
            }
            .padding(16)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            .background(AppTheme.panel)
            .overlay(Rectangle().strokeBorder(AppTheme.hairline, lineWidth: 1))
        }
        .fixedSize(horizontal: false, vertical: true)
    }

    // MARK: 5. Career Bests (4 Record Cards)

    private var seasonBestsSection: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("CAREER BESTS")
                .font(.system(size: 10.5, weight: .black, design: .monospaced))
                .tracking(1.2)
                .foregroundStyle(AppTheme.rarityGold)

            HStack(spacing: 12) {
                ForEach(data.records) { rec in
                    VStack(alignment: .leading, spacing: 8) {
                        Text(rec.title)
                            .font(.system(size: 9.5, weight: .bold, design: .monospaced))
                            .foregroundStyle(AppTheme.inkSecondary)
                        Text(rec.value)
                            .font(.system(size: 24, weight: .black, design: .monospaced))
                            .foregroundStyle(rec.accent)
                            .lineLimit(1)
                        HStack(spacing: 8) {
                            posterIcon(championImages[rec.championId], size: 28, border: AppTheme.hairlineStrong, fallback: String(rec.championName.prefix(2)))
                            VStack(alignment: .leading, spacing: 1) {
                                Text(rec.championName)
                                    .font(.system(size: 11, weight: .bold))
                                    .foregroundStyle(AppTheme.inkPrimary)
                                Text(rec.subtitle)
                                    .font(.system(size: 9.5, design: .monospaced))
                                    .foregroundStyle(AppTheme.inkSecondary)
                                    .lineLimit(1)
                            }
                        }
                    }
                    .padding(14)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(AppTheme.panel)
                    .overlay(Rectangle().strokeBorder(AppTheme.hairline, lineWidth: 1))
                }
            }
        }
    }

    // MARK: 6. Bottom Row: Played Most With + Activity Heatmap Calendar

    private var bottomSocialAndActivityRow: some View {
        HStack(alignment: .top, spacing: 12) {
            // Left: Played Most With
            VStack(alignment: .leading, spacing: 10) {
                HStack {
                    Text("PLAYED MOST WITH")
                        .font(.system(size: 11.5, weight: .black, design: .monospaced))
                        .foregroundStyle(AppTheme.inkPrimary)
                    Text("GAMES ON YOUR TEAM")
                        .font(.system(size: 9.5, weight: .semibold, design: .monospaced))
                        .foregroundStyle(AppTheme.inkSecondary)
                    Spacer()
                }

                if data.topTeammates.isEmpty {
                    Text("Sync matches with teammates to unlock squad statistics.")
                        .font(.system(size: 11))
                        .foregroundStyle(AppTheme.inkSecondary)
                        .padding(.vertical, 20)
                } else {
                    VStack(spacing: 9) {
                        ForEach(data.topTeammates) { tm in
                            HStack(spacing: 10) {
                                ZStack {
                                    AppTheme.surface
                                    Text(String(tm.displayName.prefix(2)).uppercased())
                                        .font(.system(size: 11, weight: .black, design: .monospaced))
                                        .foregroundStyle(AppTheme.cyan)
                                }
                                .frame(width: 32, height: 32)
                                .overlay(Rectangle().strokeBorder(AppTheme.cyan.opacity(0.6), lineWidth: 1))

                                VStack(alignment: .leading, spacing: 2) {
                                    Text(tm.displayName)
                                        .font(.system(size: 12, weight: .bold))
                                        .foregroundStyle(AppTheme.inkPrimary)
                                        .lineLimit(1)
                                    Text("\(tm.games) games together")
                                        .font(.system(size: 9.5, design: .monospaced))
                                        .foregroundStyle(AppTheme.inkSecondary)
                                }

                                Spacer(minLength: 4)

                                // Up to 3 mini champion portraits played together
                                HStack(spacing: 3) {
                                    ForEach(tm.topChampionIds, id: \.self) { cid in
                                        posterIcon(championImages[cid], size: 22, border: AppTheme.hairlineStrong, fallback: "")
                                    }
                                }

                                VStack(alignment: .trailing, spacing: 1) {
                                    Text(String(format: "%.1f%%", tm.winRate))
                                        .font(.system(size: 12, weight: .black, design: .monospaced))
                                        .foregroundStyle(tm.winRate >= 50 ? AppTheme.acidLime : AppTheme.crimson)
                                    Text("\(tm.wins)W \(tm.losses)L")
                                        .font(.system(size: 9.5, design: .monospaced))
                                        .foregroundStyle(AppTheme.inkSecondary)
                                }
                                .frame(width: 68, alignment: .trailing)
                            }
                        }
                    }
                }
                Spacer(minLength: 0)
            }
            .padding(16)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            .background(AppTheme.panel)
            .overlay(Rectangle().strokeBorder(AppTheme.hairline, lineWidth: 1))

            // Right: Activity Calendar Heatmap
            VStack(alignment: .leading, spacing: 10) {
                HStack {
                    Text("ACTIVITY")
                        .font(.system(size: 11.5, weight: .black, design: .monospaced))
                        .foregroundStyle(AppTheme.inkPrimary)
                    Text("\(data.activity.totalActiveDays) OF \(data.activity.spanDays) DAYS PLAYED")
                        .font(.system(size: 9.5, weight: .semibold, design: .monospaced))
                        .foregroundStyle(AppTheme.inkSecondary)
                    Spacer()
                }

                activityHeatmapGrid

                Rectangle().fill(AppTheme.hairline).frame(height: 1)

                HStack(spacing: 10) {
                    activityFooterStat("BUSIEST DAY", data.activity.busiestDayLabel, data.activity.busiestDaySub)
                    activityFooterStat("PRIME TIME", data.activity.primeHourLabel, "most games started")
                    activityFooterStat("FAVORITE DAY", data.activity.favoriteWeekdayLabel, "most games played")
                    activityFooterStat("LONGEST STREAK", "\(data.activity.longestDayStreak) days", data.activity.longestStreakRange)
                }
            }
            .padding(16)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            .background(AppTheme.panel)
            .overlay(Rectangle().strokeBorder(AppTheme.hairline, lineWidth: 1))
        }
        .fixedSize(horizontal: false, vertical: true)
    }

    private var activityHeatmapGrid: some View {
        let cellSize: CGFloat = 18
        let gap: CGFloat = 4
        let weeks = data.activity.weeksCount
        let monthByWeek = Dictionary(uniqueKeysWithValues: data.activity.monthLabels.map { ($0.weekIndex, $0.label) })

        return VStack(alignment: .leading, spacing: 6) {
            // Month headers
            HStack(spacing: gap) {
                Text("").frame(width: 26)
                ForEach(0..<weeks, id: \.self) { w in
                    Text(monthByWeek[w] ?? "")
                        .font(.system(size: 9, weight: .bold, design: .monospaced))
                        .foregroundStyle(AppTheme.inkSecondary)
                        .frame(width: cellSize, alignment: .leading)
                        .lineLimit(1)
                        .fixedSize(horizontal: true, vertical: false)
                        .frame(width: cellSize, alignment: .leading)
                }
            }

            // 7 day rows x 20 week columns
            HStack(alignment: .top, spacing: gap) {
                VStack(spacing: gap) {
                    ForEach(0..<7, id: \.self) { d in
                        let label = d == 0 ? "Mon" : (d == 2 ? "Wed" : (d == 4 ? "Fri" : ""))
                        Text(label)
                            .font(.system(size: 9, weight: .semibold, design: .monospaced))
                            .foregroundStyle(AppTheme.inkSecondary)
                            .frame(width: 26, height: cellSize, alignment: .leading)
                    }
                }

                ForEach(0..<weeks, id: \.self) { w in
                    VStack(spacing: gap) {
                        ForEach(0..<7, id: \.self) { d in
                            let count = data.activity.gridCounts[w][d]
                            Rectangle()
                                .fill(heatColor(for: count))
                                .frame(width: cellSize, height: cellSize)
                                .overlay(Rectangle().strokeBorder(AppTheme.hairline.opacity(0.6), lineWidth: 0.5))
                        }
                    }
                }
            }

            // Legend
            HStack(spacing: 4) {
                Spacer()
                Text("LESS")
                    .font(.system(size: 8.5, weight: .bold, design: .monospaced))
                    .foregroundStyle(AppTheme.inkSecondary)
                ForEach([0, 1, 3, 6, 10], id: \.self) { level in
                    Rectangle()
                        .fill(heatColor(for: level))
                        .frame(width: 11, height: 11)
                        .overlay(Rectangle().strokeBorder(AppTheme.hairline, lineWidth: 0.5))
                }
                Text("MORE")
                    .font(.system(size: 8.5, weight: .bold, design: .monospaced))
                    .foregroundStyle(AppTheme.inkSecondary)
            }
        }
    }

    private func heatColor(for count: Int) -> Color {
        if count <= 0 { return AppTheme.surface }
        if count <= 2 { return AppTheme.acidLime.opacity(0.24) }
        if count <= 4 { return AppTheme.acidLime.opacity(0.48) }
        if count <= 7 { return AppTheme.acidLime.opacity(0.75) }
        return AppTheme.acidLime
    }

    private func activityFooterStat(_ label: String, _ value: String, _ sub: String) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(label)
                .font(.system(size: 8.5, weight: .bold, design: .monospaced))
                .foregroundStyle(AppTheme.inkSecondary)
                .lineLimit(1)
            Text(value)
                .font(.system(size: 12, weight: .black))
                .foregroundStyle(AppTheme.inkPrimary)
                .lineLimit(1)
            Text(sub)
                .font(.system(size: 9, design: .monospaced))
                .foregroundStyle(AppTheme.inkMuted)
                .lineLimit(1)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    // MARK: - Helpers

    private func posterIcon(_ img: NSImage?, size: CGFloat, border: Color, fallback: String) -> some View {
        Group {
            if let img {
                Image(nsImage: img)
                    .resizable()
                    .scaledToFill()
            } else {
                ZStack {
                    AppTheme.surface
                    Text(fallback.uppercased())
                        .font(.system(size: max(size * 0.3, 8), weight: .black, design: .monospaced))
                        .foregroundStyle(AppTheme.inkMuted)
                }
            }
        }
        .frame(width: size, height: size)
        .clipped()
        .overlay(Rectangle().strokeBorder(border, lineWidth: 1))
    }

    private func formatMillions(_ val: Int) -> String {
        if val >= 1_000_000 {
            return String(format: "%.1fM", Double(val) / 1_000_000.0)
        }
        if val >= 1_000 {
            return String(format: "%.1fK", Double(val) / 1_000.0)
        }
        return "\(val)"
    }

    private func formatThousands(_ val: Int) -> String {
        if val >= 1_000 {
            return String(format: "%.1fK", Double(val) / 1_000.0)
        }
        return "\(val)"
    }
}
