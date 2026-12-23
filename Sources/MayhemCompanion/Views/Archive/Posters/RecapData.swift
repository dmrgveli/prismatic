import SwiftUI

// MARK: - What a player has done so far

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
    public let modeTitle: String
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

    private static func formatter(_ format: String) -> DateFormatter {
        let df = DateFormatter()
        df.locale = InterfaceLocale.current
        df.dateFormat = format
        return df
    }

    private static let fullDateFormatter = formatter("d MMM yyyy")

    private static let shortDateFormatter = formatter("d MMM")
    private static let monthFormatter = formatter("MMM")
    private static let busiestDayFormatter = formatter("EEE d MMM")

    public static func build(
        matches: [ArchivedMatch],
        summoner: CurrentSummoner?,
        friends: [LCUFriend],
        championsById: [Int: ChampionSummary],
        dna: PlaystyleDNA,
        overview: ArchiveOverviewMetrics,
        modeTitle: String = "ARAM: Mayhem"
    ) -> MayhemRecapPosterData {
        let nameOnly: String
        let tagOnly: String
        if let gn = summoner?.gameName, !gn.isEmpty {
            nameOnly = gn
            tagOnly = (summoner?.tagLine).map { $0.isEmpty ? "" : "#\($0)" } ?? ""
        } else {
            let full = summoner?.riotIdDisplay ?? "Summoner"
            let parts = full.split(separator: "#", maxSplits: 1).map(String.init)
            nameOnly = parts.first ?? "Summoner"
            tagOnly = parts.count > 1 ? "#\(parts[1])" : ""
        }

        let sortedDates = matches.map(\.playedAt).sorted()
        let dateRangeLabel: String
        if let first = sortedDates.first, let last = sortedDates.last {
            let isSameYear = Calendar.current.component(.year, from: first) == Calendar.current.component(.year, from: last)
            dateRangeLabel = "\((isSameYear ? shortDateFormatter : fullDateFormatter).string(from: first)) – \(fullDateFormatter.string(from: last))"
        } else {
            dateRangeLabel = "All time"
        }

        let allChampStats = MatchArchiveService.aggregateByChampion(matches)
            .sorted { ($0.games, $0.winRate) > ($1.games, $1.winRate) }
        let allAugStats = MatchArchiveService.aggregateByAugment(matches)
            .sorted { ($0.games, $0.winRate) > ($1.games, $1.winRate) }

        // Teammates + top 3 champions you played in matches alongside each teammate
        let rawTeammates = MatchArchiveService.aggregateByTeammate(matches, friends: friends)
            .sorted { ($0.games, $0.winRate) > ($1.games, $1.winRate) }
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

        // The best single games
        var records: [RecapRecordCardData] = []
        func note(_ id: String, _ title: String, _ value: String, _ match: ArchivedMatch, _ color: Color) {
            records.append(RecapRecordCardData(
                id: id, title: title, value: value, championId: match.championId, championName: championsById[match.championId]?.name ?? "#\(match.championId)",
                subtitle: "\(match.win ? "Won" : "Lost") with \(match.kills)/\(match.deaths)/\(match.assists) on \(fullDateFormatter.string(from: match.playedAt))", accent: color
            ))
        }
        if let best = matches.max(by: { $0.kills < $1.kills }), best.kills > 0 { note("kills", "Most kills", "\(best.kills)", best, AppTheme.inkPrimary) }
        if let best = matches.max(by: { $0.damageToChampions < $1.damageToChampions }), best.damageToChampions > 0 { note("damage", "Most damage dealt", best.damageToChampions.formatted(), best, AppTheme.accent) }
        if let best = matches.filter({ $0.win && $0.durationSeconds >= 180 }).min(by: { $0.durationSeconds < $1.durationSeconds }) {
            note("fastest", "Fastest victory", String(format: "%d:%02d", best.durationSeconds / 60, best.durationSeconds % 60), best, AppTheme.win)
        }
        if let best = matches.max(by: { $0.largestKillingSpree < $1.largestKillingSpree }), best.largestKillingSpree > 0 {
            note("spree", "Longest killing spree", "\(best.largestKillingSpree)", best, AppTheme.gold)
        } else if let best = matches.max(by: { $0.snowballsHit < $1.snowballsHit }), best.snowballsHit > 0 {
            note("snowball", "Most snowballs hit", "\(best.snowballsHit)", best, AppTheme.win)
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
            modeTitle: modeTitle,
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
        var lastMonth = -1

        for w in 0..<weeksCount {
            if let weekStart = cal.date(byAdding: .day, value: w * 7, to: startMonday) {
                let m = cal.component(.month, from: weekStart)
                if m != lastMonth {
                    monthLabels.append((w, monthFormatter.string(from: weekStart)))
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
        let busiest = countsByDay.max { $0.value.games < $1.value.games }
        let busiestLabel = busiest.map { busiestDayFormatter.string(from: $0.key) } ?? "None yet"
        let busiestSub = busiest.map { "\($0.value.games) \($0.value.games == 1 ? "game" : "games"), \($0.value.wins) won" } ?? "No games"

        // Prime hour
        let primeHour = hourCounts.max { $0.value < $1.value }?.key
        let primeLabel = primeHour.map { String(format: "%02d:00", $0) } ?? "None yet"

        // Favourite weekday
        let weekdayNames = ["", "Sunday", "Monday", "Tuesday", "Wednesday", "Thursday", "Friday", "Saturday"]
        let favWd = weekdayCounts.max { $0.value < $1.value }?.key ?? 0
        let favWdLabel = (favWd >= 1 && favWd <= 7) ? weekdayNames[favWd] : "None yet"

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
        let streakRange: String
        if let s = bestStart, let e = bestEnd {
            streakRange = s == e ? shortDateFormatter.string(from: s) : "\(shortDateFormatter.string(from: s)) – \(shortDateFormatter.string(from: e))"
        } else {
            streakRange = "None yet"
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
}
