import Foundation

public final class ArchivedMatch: Identifiable, Codable {
    public var gameId: Int64
    public var id: Int64 { gameId }
    public var playedAt: Date
    public var durationSeconds: Int
    public var queueId: Int
    public var gameMode: String
    public var isMayhem: Bool
    public var championId: Int
    public var win: Bool
    public var kills: Int
    public var deaths: Int
    public var assists: Int
    public var damageToChampions: Int
    public var goldEarned: Int
    public var augmentIdsRaw: String // comma-separated augment IDs
    public var premadeNamesRaw: String // comma-separated premade summoner names

    // Rich Telemetry (defaults preserve seamless SwiftData lightweight migration)
    public var doubleKills: Int = 0
    public var tripleKills: Int = 0
    public var quadraKills: Int = 0
    public var pentaKills: Int = 0
    public var largestMultiKill: Int = 0
    public var largestKillingSpree: Int = 0
    public var firstBloodKill: Bool = false
    public var totalDamageTaken: Int = 0
    public var damageSelfMitigated: Int = 0
    public var totalHeal: Int = 0
    public var totalHealsOnTeammates: Int = 0
    public var totalShieldedOnTeammates: Int = 0
    public var timeCCingOthers: Int = 0
    public var damageToTurrets: Int = 0
    public var longestTimeSpentLiving: Int = 0
    public var snowballsHit: Int = 0
    public var skillshotsHit: Int = 0
    public var skillshotsDodged: Int = 0
    public var killParticipation: Double = 0.0
    public var teamDamagePercentage: Double = 0.0
    public var hasRichTelemetry: Bool = false
    /// Same-team teammates encoded as `puuid|displayName` separated by `;` (for Friend/Duo winrate analytics)
    public var teammatesRaw: String = ""
    /// Enemy-team opponents encoded as `puuid|displayName` separated by `;` (for Nemesis & Rivalry tracking)
    public var opponentsRaw: String = ""
    /// All 10 players in the lobby encoded as `champId:win(1/0):aug1,aug2,...` separated by `;` (for Lobby Meta & Augment Combo Matrix)
    public var lobbySamplesRaw: String = ""

    // Multi-Mode Telemetry (Summoner's Rift & Arena — defaults keep legacy archive_v1.json 100% compatible)
    public var teamPosition: String = ""
    public var cs: Int = 0
    public var visionScore: Int = 0
    public var wardsPlaced: Int = 0
    public var placement: Int = 0
    public var subteamId: Int = 0

    private enum CodingKeys: String, CodingKey {
        case gameId, playedAt, durationSeconds, queueId, gameMode, isMayhem, championId, win
        case kills, deaths, assists, damageToChampions, goldEarned, augmentIdsRaw, premadeNamesRaw
        case doubleKills, tripleKills, quadraKills, pentaKills, largestMultiKill, largestKillingSpree, firstBloodKill
        case totalDamageTaken, damageSelfMitigated, totalHeal, totalHealsOnTeammates, totalShieldedOnTeammates
        case timeCCingOthers, damageToTurrets, longestTimeSpentLiving, snowballsHit, skillshotsHit, skillshotsDodged
        case killParticipation, teamDamagePercentage, hasRichTelemetry, teammatesRaw, opponentsRaw, lobbySamplesRaw
        case teamPosition, cs, visionScore, wardsPlaced, placement, subteamId
    }

    public required init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        self.gameId = try c.decode(Int64.self, forKey: .gameId)
        self.playedAt = try c.decode(Date.self, forKey: .playedAt)
        self.durationSeconds = try c.decode(Int.self, forKey: .durationSeconds)
        self.queueId = try c.decode(Int.self, forKey: .queueId)
        self.gameMode = try c.decode(String.self, forKey: .gameMode)
        self.isMayhem = try c.decode(Bool.self, forKey: .isMayhem)
        self.championId = try c.decode(Int.self, forKey: .championId)
        self.win = try c.decode(Bool.self, forKey: .win)
        self.kills = try c.decode(Int.self, forKey: .kills)
        self.deaths = try c.decode(Int.self, forKey: .deaths)
        self.assists = try c.decode(Int.self, forKey: .assists)
        self.damageToChampions = try c.decode(Int.self, forKey: .damageToChampions)
        self.goldEarned = try c.decode(Int.self, forKey: .goldEarned)
        self.augmentIdsRaw = try c.decodeIfPresent(String.self, forKey: .augmentIdsRaw) ?? ""
        self.premadeNamesRaw = try c.decodeIfPresent(String.self, forKey: .premadeNamesRaw) ?? ""
        self.doubleKills = try c.decodeIfPresent(Int.self, forKey: .doubleKills) ?? 0
        self.tripleKills = try c.decodeIfPresent(Int.self, forKey: .tripleKills) ?? 0
        self.quadraKills = try c.decodeIfPresent(Int.self, forKey: .quadraKills) ?? 0
        self.pentaKills = try c.decodeIfPresent(Int.self, forKey: .pentaKills) ?? 0
        self.largestMultiKill = try c.decodeIfPresent(Int.self, forKey: .largestMultiKill) ?? 0
        self.largestKillingSpree = try c.decodeIfPresent(Int.self, forKey: .largestKillingSpree) ?? 0
        self.firstBloodKill = try c.decodeIfPresent(Bool.self, forKey: .firstBloodKill) ?? false
        self.totalDamageTaken = try c.decodeIfPresent(Int.self, forKey: .totalDamageTaken) ?? 0
        self.damageSelfMitigated = try c.decodeIfPresent(Int.self, forKey: .damageSelfMitigated) ?? 0
        self.totalHeal = try c.decodeIfPresent(Int.self, forKey: .totalHeal) ?? 0
        self.totalHealsOnTeammates = try c.decodeIfPresent(Int.self, forKey: .totalHealsOnTeammates) ?? 0
        self.totalShieldedOnTeammates = try c.decodeIfPresent(Int.self, forKey: .totalShieldedOnTeammates) ?? 0
        self.timeCCingOthers = try c.decodeIfPresent(Int.self, forKey: .timeCCingOthers) ?? 0
        self.damageToTurrets = try c.decodeIfPresent(Int.self, forKey: .damageToTurrets) ?? 0
        self.longestTimeSpentLiving = try c.decodeIfPresent(Int.self, forKey: .longestTimeSpentLiving) ?? 0
        self.snowballsHit = try c.decodeIfPresent(Int.self, forKey: .snowballsHit) ?? 0
        self.skillshotsHit = try c.decodeIfPresent(Int.self, forKey: .skillshotsHit) ?? 0
        self.skillshotsDodged = try c.decodeIfPresent(Int.self, forKey: .skillshotsDodged) ?? 0
        self.killParticipation = try c.decodeIfPresent(Double.self, forKey: .killParticipation) ?? 0.0
        self.teamDamagePercentage = try c.decodeIfPresent(Double.self, forKey: .teamDamagePercentage) ?? 0.0
        self.hasRichTelemetry = try c.decodeIfPresent(Bool.self, forKey: .hasRichTelemetry) ?? false
        self.teammatesRaw = try c.decodeIfPresent(String.self, forKey: .teammatesRaw) ?? ""
        self.opponentsRaw = try c.decodeIfPresent(String.self, forKey: .opponentsRaw) ?? ""
        self.lobbySamplesRaw = try c.decodeIfPresent(String.self, forKey: .lobbySamplesRaw) ?? ""
        self.teamPosition = try c.decodeIfPresent(String.self, forKey: .teamPosition) ?? ""
        self.cs = try c.decodeIfPresent(Int.self, forKey: .cs) ?? 0
        self.visionScore = try c.decodeIfPresent(Int.self, forKey: .visionScore) ?? 0
        self.wardsPlaced = try c.decodeIfPresent(Int.self, forKey: .wardsPlaced) ?? 0
        self.placement = try c.decodeIfPresent(Int.self, forKey: .placement) ?? 0
        self.subteamId = try c.decodeIfPresent(Int.self, forKey: .subteamId) ?? 0
    }

    public init(
        gameId: Int64,
        playedAt: Date,
        durationSeconds: Int,
        queueId: Int,
        gameMode: String,
        isMayhem: Bool,
        championId: Int,
        win: Bool,
        kills: Int,
        deaths: Int,
        assists: Int,
        damageToChampions: Int,
        goldEarned: Int,
        augmentIds: [Int],
        premadeNames: [String] = [],
        doubleKills: Int = 0,
        tripleKills: Int = 0,
        quadraKills: Int = 0,
        pentaKills: Int = 0,
        largestMultiKill: Int = 0,
        largestKillingSpree: Int = 0,
        firstBloodKill: Bool = false,
        totalDamageTaken: Int = 0,
        damageSelfMitigated: Int = 0,
        totalHeal: Int = 0,
        totalHealsOnTeammates: Int = 0,
        totalShieldedOnTeammates: Int = 0,
        timeCCingOthers: Int = 0,
        damageToTurrets: Int = 0,
        longestTimeSpentLiving: Int = 0,
        snowballsHit: Int = 0,
        skillshotsHit: Int = 0,
        skillshotsDodged: Int = 0,
        killParticipation: Double = 0.0,
        teamDamagePercentage: Double = 0.0,
        hasRichTelemetry: Bool = false,
        teammatesRaw: String = "",
        opponentsRaw: String = "",
        lobbySamplesRaw: String = "",
        teamPosition: String = "",
        cs: Int = 0,
        visionScore: Int = 0,
        wardsPlaced: Int = 0,
        placement: Int = 0,
        subteamId: Int = 0
    ) {
        self.gameId = gameId
        self.playedAt = playedAt
        self.durationSeconds = durationSeconds
        self.queueId = queueId
        self.gameMode = gameMode
        self.isMayhem = isMayhem
        self.championId = championId
        self.win = win
        self.kills = kills
        self.deaths = deaths
        self.assists = assists
        self.damageToChampions = damageToChampions
        self.goldEarned = goldEarned
        self.augmentIdsRaw = augmentIds.map(String.init).joined(separator: ",")
        self.premadeNamesRaw = premadeNames.joined(separator: ",")
        self.doubleKills = doubleKills
        self.tripleKills = tripleKills
        self.quadraKills = quadraKills
        self.pentaKills = pentaKills
        self.largestMultiKill = largestMultiKill
        self.largestKillingSpree = largestKillingSpree
        self.firstBloodKill = firstBloodKill
        self.totalDamageTaken = totalDamageTaken
        self.damageSelfMitigated = damageSelfMitigated
        self.totalHeal = totalHeal
        self.totalHealsOnTeammates = totalHealsOnTeammates
        self.totalShieldedOnTeammates = totalShieldedOnTeammates
        self.timeCCingOthers = timeCCingOthers
        self.damageToTurrets = damageToTurrets
        self.longestTimeSpentLiving = longestTimeSpentLiving
        self.snowballsHit = snowballsHit
        self.skillshotsHit = skillshotsHit
        self.skillshotsDodged = skillshotsDodged
        self.killParticipation = killParticipation
        self.teamDamagePercentage = teamDamagePercentage
        self.hasRichTelemetry = hasRichTelemetry
        self.teammatesRaw = teammatesRaw
        self.opponentsRaw = opponentsRaw
        self.lobbySamplesRaw = lobbySamplesRaw
        self.teamPosition = teamPosition
        self.cs = cs
        self.visionScore = visionScore
        self.wardsPlaced = wardsPlaced
        self.placement = placement
        self.subteamId = subteamId
    }

    public var teammates: [TeammateRef] {
        Self.decodeTeammates(teammatesRaw)
    }

    public var opponents: [TeammateRef] {
        Self.decodeTeammates(opponentsRaw)
    }

    public var lobbySamples: [LobbyPlayerSample] {
        Self.decodeLobbySamples(lobbySamplesRaw)
    }

    public static func encodeLobbySamples(_ samples: [LobbyPlayerSample]) -> String {
        samples.map { s in
            let augStr = s.augmentIds.map(String.init).joined(separator: ",")
            return "\(s.championId):\(s.win ? 1 : 0):\(augStr)"
        }.joined(separator: ";")
    }

    public static func decodeLobbySamples(_ raw: String) -> [LobbyPlayerSample] {
        raw.split(separator: ";").compactMap { token in
            let parts = token.split(separator: ":", omittingEmptySubsequences: false).map(String.init)
            guard parts.count >= 2, let cid = Int(parts[0]), cid > 0 else { return nil }
            let win = parts[1] == "1"
            let augs: [Int] = parts.count >= 3
                ? parts[2].split(separator: ",").compactMap { Int($0) }.filter { $0 > 0 }
                : []
            return LobbyPlayerSample(championId: cid, win: win, augmentIds: augs)
        }
    }

    public static func encodeTeammates(_ list: [TeammateRef]) -> String {
        list.map { item in
            let safeName = item.displayName
                .replacingOccurrences(of: "|", with: " ")
                .replacingOccurrences(of: ";", with: " ")
            return "\(item.puuid)|\(safeName)"
        }.joined(separator: ";")
    }

    public static func decodeTeammates(_ raw: String) -> [TeammateRef] {
        raw.split(separator: ";").compactMap { token in
            let parts = token.split(separator: "|", maxSplits: 1).map(String.init)
            guard parts.count == 2, !parts[0].isEmpty else { return nil }
            return TeammateRef(puuid: parts[0], displayName: parts[1])
        }
    }

    public var augmentIds: [Int] {
        augmentIdsRaw
            .split(separator: ",")
            .compactMap { Int($0) }
            .filter { $0 > 0 }
    }

    public var premadeNames: [String] {
        premadeNamesRaw
            .split(separator: ",")
            .map { String($0).trimmingCharacters(in: .whitespaces) }
            .filter { !$0.isEmpty }
    }

    public var kdaRatio: Double {
        Double(kills + assists) / Double(max(deaths, 1))
    }

    public var damagePerMinute: Double {
        guard durationSeconds > 0 else { return 0 }
        return Double(damageToChampions) / (Double(durationSeconds) / 60.0)
    }

    /// Gold-to-Damage efficiency: champion damage dealt per 1,000 gold earned.
    public var damagePer1kGold: Double {
        guard goldEarned > 0 else { return 0 }
        return Double(damageToChampions) / (Double(goldEarned) / 1000.0)
    }

    /// Death discipline: kills + assists contributed per death (Tactical Reset efficiency).
    public var kaPerDeath: Double {
        Double(kills + assists) / Double(max(deaths, 1))
    }

    public var totalTanked: Int {
        totalDamageTaken + damageSelfMitigated
    }

    public var totalAllySupport: Int {
        totalHealsOnTeammates + totalShieldedOnTeammates
    }

    public var appMode: AppGameMode {
        AppGameMode.detect(queueId: queueId, gameMode: gameMode)
    }

    public var isAramMode: Bool { appMode == .aram }
    public var isSummonersRift: Bool { appMode == .summonersRift }
    public var isArena: Bool { appMode == .arena }

    public var csPerMinute: Double {
        guard durationSeconds > 0 else { return 0 }
        return Double(cs) / (Double(durationSeconds) / 60.0)
    }

    public var visionPerMinute: Double {
        guard durationSeconds > 0 else { return 0 }
        return Double(visionScore) / (Double(durationSeconds) / 60.0)
    }

    public var normalizedRole: String {
        switch teamPosition.uppercased() {
        case "TOP": return "TOP"
        case "JUNGLE": return "JUNGLE"
        case "MIDDLE", "MID": return "MID"
        case "BOTTOM", "BOT", "ADC": return "BOT"
        case "UTILITY", "SUPPORT", "SUP": return "SUP"
        default: return "FILL"
        }
    }

    public var queueDisplayName: String {
        switch queueId {
        case 420: return "Ranked Solo"
        case 440: return "Ranked Flex"
        case 400: return "Normal Draft"
        case 430, 490: return "Quickplay"
        case 700: return "Clash"
        case 450: return "ARAM"
        case 2400, 2401, 2403: return "ARAM: Mayhem"
        case 1700, 1710: return "Arena"
        default:
            if isArena { return "Arena" }
            if isMayhem { return "ARAM: Mayhem" }
            if isAramMode { return "ARAM" }
            return "Summoner's Rift"
        }
    }
}

// MARK: - Summoner's Rift, Arena & Private Squad Analytics Models

public struct RiftRoleStat: Identifiable, Sendable {
    public let role: String
    public let games: Int
    public let wins: Int
    public let avgKDA: Double
    public let avgCSPerMin: Double
    public let avgVision: Double
    public let avgDamage: Int

    public var id: String { role }
    public var winRate: Double { games > 0 ? Double(wins) / Double(games) * 100.0 : 0 }
}

public struct RiftOverviewMetrics: Sendable {
    public let totalGames: Int
    public let wins: Int
    public let losses: Int
    public let winRate: Double
    public let avgKDA: Double
    public let avgCSPerMin: Double
    public let avgVisionPerMin: Double
    public let avgDamage: Int
    public let currentStreak: Int
    public let primaryRole: String

    public static let empty = RiftOverviewMetrics(
        totalGames: 0, wins: 0, losses: 0, winRate: 0, avgKDA: 0,
        avgCSPerMin: 0, avgVisionPerMin: 0, avgDamage: 0, currentStreak: 0, primaryRole: "—"
    )
}

public struct ArenaOverviewMetrics: Sendable {
    public let totalGames: Int
    public let firstPlaces: Int
    /// Games in the upper half of the lobby: the top 3 of six teams, the top 4 of eight.
    public let top4Count: Int
    public let avgPlacement: Double
    public let placementHistogram: [Int] // index 0 = 1st ... index 7 = 8th
    public let avgDamage: Int
    public let avgKDA: Double

    public var top4Rate: Double { totalGames > 0 ? Double(top4Count) / Double(totalGames) * 100.0 : 0 }
    public var firstRate: Double { totalGames > 0 ? Double(firstPlaces) / Double(totalGames) * 100.0 : 0 }

    public static let empty = ArenaOverviewMetrics(
        totalGames: 0, firstPlaces: 0, top4Count: 0, avgPlacement: 0,
        placementHistogram: Array(repeating: 0, count: 8), avgDamage: 0, avgKDA: 0
    )
}

public struct ArenaDuoStat: Identifiable, Sendable {
    public let puuid: String
    public let displayName: String
    public let games: Int
    public let firstPlaces: Int
    public let top4Count: Int
    public let avgPlacement: Double

    public var id: String { puuid }
    public var top4Rate: Double { games > 0 ? Double(top4Count) / Double(games) * 100.0 : 0 }
}

public struct SquadMemberRecord: Identifiable, Codable {
    public let riotId: String
    public let puuid: String
    public let summonerLevel: Int
    public let soloRank: String
    public let flexRank: String
    public let matches: [ArchivedMatch]
    public let lastSyncedAt: Date
    public let totalScanned: Int

    public var id: String { puuid.isEmpty ? riotId.lowercased() : puuid }

    public init(
        riotId: String,
        puuid: String,
        summonerLevel: Int,
        soloRank: String,
        flexRank: String,
        matches: [ArchivedMatch],
        lastSyncedAt: Date,
        totalScanned: Int = 0
    ) {
        self.riotId = riotId
        self.puuid = puuid
        self.summonerLevel = summonerLevel
        self.soloRank = soloRank
        self.flexRank = flexRank
        self.matches = matches
        self.lastSyncedAt = lastSyncedAt
        self.totalScanned = totalScanned
    }

    public func matches(for mode: AppGameMode) -> [ArchivedMatch] {
        matches.filter { $0.appMode == mode }
    }
}

public struct ChampionArchiveStat: Identifiable, Sendable {
    public let championId: Int
    public let games: Int
    public let wins: Int
    public let avgKills: Double
    public let avgDeaths: Double
    public let avgAssists: Double
    public let avgDamage: Double
    public let avgDPM: Double
    public let avgGold: Double
    public let avgDamagePer1kGold: Double
    public let avgDamageTaken: Double
    public let avgKP: Double
    public let totalPentas: Int
    public let totalQuadras: Int
    public let totalSnowballs: Int

    public var id: Int { championId }
    public var winRate: Double { games > 0 ? (Double(wins) / Double(games)) * 100.0 : 0 }
    public var kda: Double { (avgKills + avgAssists) / max(avgDeaths, 1.0) }
    public var multikillsScore: Int { totalPentas * 10 + totalQuadras }
}

public struct AugmentArchiveStat: Identifiable, Sendable {
    public let augmentId: Int
    public let games: Int
    public let wins: Int
    public let avgDamage: Double
    public let avgKDA: Double
    public let topChampionIds: [Int]

    public var id: Int { augmentId }
    public var winRate: Double { games > 0 ? (Double(wins) / Double(games)) * 100.0 : 0 }
}

public struct TeammateRef: Sendable, Hashable {
    public let puuid: String
    public let displayName: String
}

public struct TeammateArchiveStat: Identifiable, Sendable {
    public let puuid: String
    public let displayName: String
    public let isFriend: Bool
    public let games: Int
    public let wins: Int
    public let avgKDA: Double
    public let avgDamage: Double
    public let lastPlayedAt: Date

    public var id: String { puuid }
    public var losses: Int { games - wins }
    public var winRate: Double { games > 0 ? (Double(wins) / Double(games)) * 100.0 : 0 }
}

public struct LobbyPlayerSample: Sendable, Hashable {
    public let championId: Int
    public let win: Bool
    public let augmentIds: [Int]
}

public struct AugmentComboStat: Identifiable, Sendable {
    public let augA: Int
    public let augB: Int
    public let games: Int
    public let wins: Int
    public let topChampionIds: [Int]

    public var id: String { "\(augA)-\(augB)" }
    public var winRate: Double { games > 0 ? (Double(wins) / Double(games)) * 100.0 : 0 }
}

public struct LobbyMetaChampionStat: Identifiable, Sendable {
    public let championId: Int
    public let games: Int
    public let wins: Int

    public var id: Int { championId }
    public var winRate: Double { games > 0 ? (Double(wins) / Double(games)) * 100.0 : 0 }
}

public struct RivalArchiveStat: Identifiable, Sendable {
    public let puuid: String
    public let displayName: String
    public let games: Int
    public let wins: Int       // your wins AGAINST this opponent
    public let lastPlayedAt: Date

    public var id: String { puuid }
    public var losses: Int { games - wins }
    public var winRate: Double { games > 0 ? (Double(wins) / Double(games)) * 100.0 : 0 }
}

public struct EnemyChampionStat: Identifiable, Sendable {
    public let championId: Int
    public let games: Int
    public let wins: Int       // your wins when this champion is on the ENEMY team
    public let lastPlayedAt: Date

    public var id: Int { championId }
    public var losses: Int { games - wins }
    public var winRate: Double { games > 0 ? (Double(wins) / Double(games)) * 100.0 : 0 }
}

public struct SessionTiltMetrics: Sendable {
    public let totalSessions: Int
    public let avgGamesPerSession: Double
    public let warmUpGames: Int
    public let warmUpWins: Int
    public let earlySessionGames: Int
    public let earlySessionWins: Int
    public let lateSessionGames: Int
    public let lateSessionWins: Int
    public let postTwoLossGames: Int
    public let postTwoLossWins: Int
    public let verdictTitle: String
    public let verdictSubtitle: String
    public let isWarning: Bool

    public var warmUpWR: Double { warmUpGames > 0 ? (Double(warmUpWins) / Double(warmUpGames)) * 100.0 : 0 }
    public var earlySessionWR: Double { earlySessionGames > 0 ? (Double(earlySessionWins) / Double(earlySessionGames)) * 100.0 : 0 }
    public var lateSessionWR: Double { lateSessionGames > 0 ? (Double(lateSessionWins) / Double(lateSessionGames)) * 100.0 : 0 }
    public var postTwoLossWR: Double { postTwoLossGames > 0 ? (Double(postTwoLossWins) / Double(postTwoLossGames)) * 100.0 : 0 }
}

public struct DNAAxis: Identifiable, Sendable {
    public let id: String
    public let label: String
    public let score: Double   // 0.0 ... 1.0
    public let rawLabel: String
}

public struct TimeBucketStat: Identifiable, Sendable {
    public let id: String
    public let label: String
    public let hoursLabel: String
    public let games: Int
    public let wins: Int
    public var winRate: Double { games > 0 ? (Double(wins) / Double(games)) * 100.0 : 0 }
}

public struct DurationBucketStat: Identifiable, Sendable {
    public let id: String
    public let label: String
    public let games: Int
    public let wins: Int
    public var winRate: Double { games > 0 ? (Double(wins) / Double(games)) * 100.0 : 0 }
}

public struct PlaystyleDNA: Sendable {
    public let archetypeTitle: String
    public let archetypeSubtitle: String
    public let axes: [DNAAxis]
    public let timeBuckets: [TimeBucketStat]
    public let durationBuckets: [DurationBucketStat]
    public let sessionTilt: SessionTiltMetrics
    public let avgDamagePer1kGold: Double
    public let avgDeaths: Double
    public let avgKAPerDeath: Double
}

public struct ClassBreakdownStat: Identifiable, Sendable {
    public let role: String
    public let games: Int
    public let wins: Int
    public let avgDamagePer1kGold: Double
    public let bestChampionId: Int?

    public var id: String { role }
    public var losses: Int { games - wins }
    public var winRate: Double { games > 0 ? (Double(wins) / Double(games)) * 100.0 : 0 }
}

public struct TeamDiffMatchSummary: Identifiable, Sendable {
    public let gameId: Int64
    public let championId: Int
    public let damage: Int
    public let teamDamagePct: Double
    public let kills: Int
    public let deaths: Int
    public let assists: Int
    public let playedAt: Date

    public var id: Int64 { gameId }
}

// MARK: - Gaming Sessions, Cached Analytics & Backup Import Models

public struct GamingSession: Identifiable {
    public let id: String
    public let sessionIndex: Int
    public let startedAt: Date
    public let endedAt: Date
    public let playDurationSeconds: Int
    public let spanSeconds: Int
    public let matches: [ArchivedMatch]
    public let games: Int
    public let wins: Int
    public let losses: Int
    public let winRate: Double
    public let avgDPM: Int
    public let avgKDA: Double
    public let topChampionId: Int?

    public var durationSeconds: Int { playDurationSeconds }
}

public struct ArchiveAnalyticsSnapshot {
    public let fingerprint: String
    public let overview: ArchiveOverviewMetrics
    public let sessionTilt: SessionTiltMetrics
    public let sessions: [GamingSession]
    public let championStats: [ChampionArchiveStat]
    public let championStatsById: [Int: ChampionArchiveStat]
    public let lobbyMetaChampions: [LobbyMetaChampionStat]
    public let lobbyMetaById: [Int: LobbyMetaChampionStat]

    @MainActor
    public static let empty = ArchiveAnalyticsSnapshot(
        fingerprint: "empty",
        overview: ArchiveOverviewMetrics(
            totalGames: 0, wins: 0, losses: 0, winRate: 0, avgKDA: 0, avgDeaths: 0,
            avgDamage: 0, avgDPM: 0, avgDamagePer1kGold: 0, totalSecondsPlayed: 0,
            currentStreak: 0, bestWinStreak: 0, worstLossStreak: 0,
            totalPentas: 0, totalQuadras: 0, totalTriples: 0, totalDoubles: 0,
            totalFirstBloods: 0, totalSnowballsHit: 0, totalSkillshotsDodged: 0,
            totalCCSeconds: 0, avgKillParticipation: 0, avgTeamDamageShare: 0,
            avgTanked: 0, avgAllySupport: 0,
            highestDamageRecord: nil, mostKillsRecord: nil, biggestTankRecord: nil,
            highestSupportRecord: nil, longestSpreeRecord: nil, mostSnowballsRecord: nil,
            fastestWinSeconds: nil, longestGameSeconds: nil
        ),
        sessionTilt: SessionTiltMetrics(
            totalSessions: 0, avgGamesPerSession: 0,
            warmUpGames: 0, warmUpWins: 0,
            earlySessionGames: 0, earlySessionWins: 0,
            lateSessionGames: 0, lateSessionWins: 0,
            postTwoLossGames: 0, postTwoLossWins: 0,
            verdictTitle: "NO DATA",
            verdictSubtitle: "Sync match history to analyze session fatigue and tilt.",
            isWarning: false
        ),
        sessions: [],
        championStats: [],
        championStatsById: [:],
        lobbyMetaChampions: [],
        lobbyMetaById: [:]
    )
}

public struct ArchiveBackupImportResult: Sendable, Equatable {
    public let totalInBackup: Int
    public let addedMatches: Int
    public let upgradedMatches: Int
    public let totalMatchesAfter: Int
    public let addedPresets: Int
}

public struct CarryIndexMetrics: Sendable {
    public let carryThresholdPct: Double
    public let hardCarryGames: Int
    public let hardCarryWins: Int
    public let teamDiffLosses: Int
    public let worstTeamDiffs: [TeamDiffMatchSummary]

    public var hardCarryWR: Double {
        hardCarryGames > 0 ? (Double(hardCarryWins) / Double(hardCarryGames)) * 100.0 : 0
    }
}

public struct ChampionDeepDiveReport: Sendable {
    public let championId: Int
    public let bestAugments: [AugmentArchiveStat]
    public let trapAugments: [AugmentArchiveStat]
    public let hardestEnemies: [EnemyChampionStat]
    public let bestDamageGame: (damage: Int, kills: Int, deaths: Int, assists: Int, win: Bool)?
    public let bestKDAGame: (kills: Int, deaths: Int, assists: Int, damage: Int, win: Bool)?
}

public struct ArchiveOverviewMetrics: Sendable {
    public let totalGames: Int
    public let wins: Int
    public let losses: Int
    public let winRate: Double
    public let avgKDA: Double
    public let avgDeaths: Double
    public let avgDamage: Int
    public let avgDPM: Int
    public let avgDamagePer1kGold: Int
    public let totalSecondsPlayed: Int
    public let currentStreak: Int      // positive = win streak, negative = loss streak
    public let bestWinStreak: Int
    public let worstLossStreak: Int
    public let totalPentas: Int
    public let totalQuadras: Int
    public let totalTriples: Int
    public let totalDoubles: Int
    public let totalFirstBloods: Int
    public let totalSnowballsHit: Int
    public let totalSkillshotsDodged: Int
    public let totalCCSeconds: Int
    public let avgKillParticipation: Double
    public let avgTeamDamageShare: Double
    public let avgTanked: Int
    public let avgAllySupport: Int

    // Personal Hall of Fame Records
    public let highestDamageRecord: (value: Int, championId: Int, date: Date)?
    public let mostKillsRecord: (kills: Int, deaths: Int, assists: Int, championId: Int)?
    public let biggestTankRecord: (value: Int, championId: Int)?
    public let highestSupportRecord: (value: Int, championId: Int)?
    public let longestSpreeRecord: (value: Int, championId: Int)?
    public let mostSnowballsRecord: (value: Int, championId: Int)?
    public let fastestWinSeconds: (seconds: Int, championId: Int)?
    public let longestGameSeconds: (seconds: Int, championId: Int)?
}

public final class ChallengePreset: Identifiable, Codable {
    public var id: UUID
    public var name: String
    public var challengeIdsRaw: String
    public var titleId: String
    public var titleName: String
    public var bannerAccent: String
    public var updatedAt: Date

    public init(
        id: UUID = UUID(),
        name: String,
        challengeIds: [Int64] = [],
        titleId: String = "",
        titleName: String = "",
        bannerAccent: String = "",
        updatedAt: Date = Date()
    ) {
        self.id = id
        self.name = name
        self.challengeIdsRaw = challengeIds.prefix(3).map(String.init).joined(separator: ",")
        self.titleId = titleId
        self.titleName = titleName
        self.bannerAccent = bannerAccent
        self.updatedAt = updatedAt
    }

    public var challengeIds: [Int64] {
        get {
            challengeIdsRaw
                .split(separator: ",")
                .compactMap { Int64($0) }
                .filter { $0 > 0 }
        }
        set {
            challengeIdsRaw = newValue.prefix(3).map(String.init).joined(separator: ",")
        }
    }
}
