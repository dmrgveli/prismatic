import Foundation

// MARK: - Gameflow Phase

public enum GameflowPhase: String, Codable, Sendable, CaseIterable {
    case none = "None"
    case lobby = "Lobby"
    case matchmaking = "Matchmaking"
    case readyCheck = "ReadyCheck"
    case champSelect = "ChampSelect"
    case gameStart = "GameStart"
    case inProgress = "InProgress"
    case reconnect = "Reconnect"
    case waitingForStats = "WaitingForStats"
    case preEndOfGame = "PreEndOfGame"
    case endOfGame = "EndOfGame"
    case terminatedInError = "TerminatedInError"
    case unknown = "Unknown"

    public init(rawPhase: String) {
        let cleaned = rawPhase.trimmingCharacters(in: CharacterSet(charactersIn: "\" \n\r"))
        self = GameflowPhase(rawValue: cleaned) ?? .unknown
    }

    public var displayName: String {
        switch self {
        case .none: return "Idle"
        case .lobby: return "In Lobby"
        case .matchmaking: return "In Queue"
        case .readyCheck: return "Match Found"
        case .champSelect: return "Champ Select"
        case .gameStart: return "Loading"
        case .inProgress: return "In Game"
        case .reconnect: return "Reconnect"
        case .waitingForStats: return "Waiting for Stats"
        case .preEndOfGame: return "Honor Screen"
        case .endOfGame: return "Post-Game"
        case .terminatedInError: return "Error"
        case .unknown: return "Disconnected"
        }
    }
}

// MARK: - Current Summoner

public struct CurrentSummoner: Codable, Sendable, Equatable {
    public let summonerId: Int64
    public let puuid: String
    public let gameName: String?
    public let tagLine: String?
    public let displayName: String?
    public let profileIconId: Int?
    public let summonerLevel: Int?

    public init(
        summonerId: Int64,
        puuid: String,
        gameName: String?,
        tagLine: String?,
        displayName: String?,
        profileIconId: Int?,
        summonerLevel: Int? = nil
    ) {
        self.summonerId = summonerId
        self.puuid = puuid
        self.gameName = gameName
        self.tagLine = tagLine
        self.displayName = displayName
        self.profileIconId = profileIconId
        self.summonerLevel = summonerLevel
    }

    public var riotIdDisplay: String {
        if let gameName, !gameName.isEmpty {
            if let tagLine, !tagLine.isEmpty {
                return "\(gameName)#\(tagLine)"
            }
            return gameName
        }
        return displayName ?? "Summoner"
    }
}

public struct RankedQueueEntry: Codable, Sendable, Equatable {
    public let queueType: String?
    public let tier: String?
    public let division: String?
    public let leaguePoints: Int?
    public let wins: Int?
    public let losses: Int?

    public var isUnranked: Bool {
        let t = (tier ?? "").uppercased()
        return t.isEmpty || t == "NONE" || t == "NA" || t == "UNRANKED"
    }

    public var winRate: Double {
        let w = wins ?? 0
        let l = losses ?? 0
        let total = w + l
        guard total > 0 else { return 0 }
        return Double(w) / Double(total) * 100.0
    }

    public var recordSummary: String {
        let w = wins ?? 0
        let l = losses ?? 0
        guard w + l > 0 else { return "Unranked" }
        return String(format: "%dW – %dL · %.0f%% WR", w, l, winRate)
    }

    public var displayRank: String {
        guard !isUnranked, let tier else { return "UNRANKED" }
        let upper = tier.uppercased()
        if ["MASTER", "GRANDMASTER", "CHALLENGER"].contains(upper) {
            return "\(upper) \(leaguePoints ?? 0) LP"
        }
        let div = (division ?? "").isEmpty || division == "NA" ? "" : " \(division!)"
        return "\(upper)\(div) • \(leaguePoints ?? 0) LP"
    }
}

public struct RankedStatsResponse: Codable, Sendable, Equatable {
    public let queues: [RankedQueueEntry]?

    public var soloDuo: RankedQueueEntry? {
        queues?.first { ($0.queueType ?? "").uppercased().contains("SOLO") && !$0.isUnranked }
    }

    public var flex: RankedQueueEntry? {
        queues?.first { ($0.queueType ?? "").uppercased().contains("FLEX") && !$0.isUnranked }
    }
}

public struct PlayerLookupReport {
    public let summoner: CurrentSummoner
    public let ranked: RankedStatsResponse?
    public let topMasteries: [LCUChampionMastery]
    public let recentMatches: [ArchivedMatch]
    public let sourceLabel: String
    public let totalScanned: Int
    public let reachedHistoryEnd: Bool

    public init(
        summoner: CurrentSummoner,
        ranked: RankedStatsResponse?,
        topMasteries: [LCUChampionMastery],
        recentMatches: [ArchivedMatch],
        sourceLabel: String,
        totalScanned: Int = 0,
        reachedHistoryEnd: Bool = false
    ) {
        self.summoner = summoner
        self.ranked = ranked
        self.topMasteries = topMasteries
        self.recentMatches = recentMatches
        self.sourceLabel = sourceLabel
        self.totalScanned = totalScanned
        self.reachedHistoryEnd = reachedHistoryEnd
    }
}

// MARK: - Lobby & Premade Tracking

public struct LobbySession: Codable, Sendable {
    public let gameConfig: LobbyGameConfig?
    public let localMember: LobbyMember?
    public let members: [LobbyMember]

    public var queueId: Int { gameConfig?.queueId ?? 0 }
}

public struct LobbyGameConfig: Codable, Sendable {
    public let queueId: Int?
    public let gameMode: String?
    public let mapId: Int?
}

public struct LobbyMember: Codable, Sendable, Identifiable, Equatable {
    public let puuid: String
    public let summonerId: Int64
    public let summonerName: String?
    public let isLeader: Bool?
    public let ready: Bool?

    public var id: String { puuid }
}

// MARK: - Champ Select Session

public struct ChampSelectSession: Codable, Sendable {
    public let localPlayerCellId: Int
    public let myTeam: [ChampSelectPlayer]
    public let benchEnabled: Bool?
    public let benchChampions: [BenchChampion]?
    public let subsetChampionList: [Int]?
    public let timer: ChampSelectTimer?

    public var localPlayer: ChampSelectPlayer? {
        myTeam.first { $0.cellId == localPlayerCellId }
    }

    public var activeBench: [BenchChampion] {
        benchChampions ?? []
    }

    /// Personal ARAM Champion Cards still locked to you before unpicked cards drop to the shared team bench.
    public var priorityBenchChampions: [BenchChampion] {
        activeBench.filter { $0.isPriority == true }
    }

    /// Shared team bench champions (unpicked cards from all teammates).
    public var sharedBenchChampions: [BenchChampion] {
        activeBench.filter { $0.isPriority != true }
    }

    /// True while the player is choosing between their initial 2–3 dealt ARAM Champion Cards.
    public var isInChampionCardPhase: Bool {
        !priorityBenchChampions.isEmpty
    }

    /// All 2–3 dealt Champion Card IDs (your currently held card + your priority dealt cards, deduplicated in order).
    public var dealtCardChampionIds: [Int] {
        guard isInChampionCardPhase else { return [] }
        var ids: [Int] = []
        if let held = localPlayer?.championId, held > 0 {
            ids.append(held)
        }
        for item in priorityBenchChampions where item.championId > 0 && !ids.contains(item.championId) {
            ids.append(item.championId)
        }
        return ids
    }
}

public struct ChampSelectPlayer: Codable, Sendable, Identifiable, Equatable {
    public let cellId: Int
    public let championId: Int
    public let summonerId: Int64
    public let puuid: String?
    public let spell1Id: Int?
    public let spell2Id: Int?
    public let assignedPosition: String?
    public let team: Int?

    public var id: Int { cellId }
}

public struct BenchChampion: Codable, Sendable, Identifiable, Equatable {
    public let championId: Int
    public let isPriority: Bool?

    public var id: Int { championId }
}

public struct ChampSelectTimer: Codable, Sendable {
    public let adjustedTimeLeftInPhase: Int?
    public let phase: String?
    public let totalTimeInPhase: Int?
}

// MARK: - Live In-Game Session (/lol-gameflow/v1/session & Live Client Data API)

public struct LiveGameSession: Sendable, Equatable {
    public let myTeamChampionIds: [Int]
    public let enemyTeamChampionIds: [Int]
    public let localChampionId: Int
    public let queueId: Int
    public let gameMode: String

    public var isValid: Bool {
        !myTeamChampionIds.isEmpty || localChampionId > 0
    }

    /// Parses LCU `/lol-gameflow/v1/session` JSON into your squad vs enemy squad champion IDs.
    /// Resolves missing `championId == 0` entries using `gameData.playerChampionSelections`.
    public static func parse(
        fromGameflowSessionData data: Data,
        localPuuid: String?,
        localSummonerId: Int64?,
        fallbackLocalChampionId: Int = 0
    ) -> LiveGameSession? {
        guard let root = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let gameData = root["gameData"] as? [String: Any] else {
            return nil
        }

        let phaseStr = (root["phase"] as? String) ?? ""
        let activePhases: Set<String> = ["GameStart", "InProgress", "Reconnect"]
        if !phaseStr.isEmpty && !activePhases.contains(phaseStr) {
            return nil
        }

        let queueObj = gameData["queue"] as? [String: Any]
        let queueId = (queueObj?["id"] as? Int) ?? 0
        let gameMode = (queueObj?["gameMode"] as? String) ?? ""

        // Build lookup maps from `gameData.playerChampionSelections` for players whose `teamOne`/`teamTwo` entry has `championId: 0`
        var selectionByPuuid: [String: Int] = [:]
        var selectionBySummonerId: [Int64: Int] = [:]
        var selectionByInternalName: [String: Int] = [:]
        if let selections = gameData["playerChampionSelections"] as? [[String: Any]] {
            for sel in selections {
                let cid = (sel["championId"] as? Int) ?? 0
                guard cid > 0 else { continue }
                if let p = sel["puuid"] as? String, !p.isEmpty {
                    selectionByPuuid[p.lowercased()] = cid
                }
                if let sid = Self.extractInt64(sel["summonerId"]), sid > 0 {
                    selectionBySummonerId[sid] = cid
                }
                if let name = sel["summonerInternalName"] as? String, !name.isEmpty {
                    selectionByInternalName[name.lowercased()] = cid
                }
            }
        }

        func parseTeam(_ raw: Any?) -> [(championId: Int, puuid: String?, summonerId: Int64?)] {
            guard let list = raw as? [[String: Any]] else { return [] }
            return list.compactMap { row in
                let puuid = row["puuid"] as? String
                let sid = Self.extractInt64(row["summonerId"])
                let internalName = (row["summonerInternalName"] as? String)
                    ?? (row["summonerName"] as? String)
                    ?? (row["gameName"] as? String)

                var cid = (row["championId"] as? Int) ?? 0
                if cid <= 0, let p = puuid?.lowercased(), let resolved = selectionByPuuid[p] {
                    cid = resolved
                }
                if cid <= 0, let s = sid, let resolved = selectionBySummonerId[s] {
                    cid = resolved
                }
                if cid <= 0, let n = internalName?.lowercased(), let resolved = selectionByInternalName[n] {
                    cid = resolved
                }
                guard cid > 0 else { return nil }
                return (cid, puuid, sid)
            }
        }

        let teamOne = parseTeam(gameData["teamOne"])
        let teamTwo = parseTeam(gameData["teamTwo"])
        guard !teamOne.isEmpty || !teamTwo.isEmpty else { return nil }

        func matchesLocal(_ entry: (championId: Int, puuid: String?, summonerId: Int64?)) -> Bool {
            if let lp = localPuuid, !lp.isEmpty, let ep = entry.puuid, ep.caseInsensitiveCompare(lp) == .orderedSame {
                return true
            }
            if let ls = localSummonerId, ls > 0, let es = entry.summonerId, es == ls {
                return true
            }
            return false
        }

        if let me = teamOne.first(where: matchesLocal) {
            return LiveGameSession(
                myTeamChampionIds: teamOne.map(\.championId),
                enemyTeamChampionIds: teamTwo.map(\.championId),
                localChampionId: me.championId,
                queueId: queueId,
                gameMode: gameMode
            )
        }
        if let me = teamTwo.first(where: matchesLocal) {
            return LiveGameSession(
                myTeamChampionIds: teamTwo.map(\.championId),
                enemyTeamChampionIds: teamOne.map(\.championId),
                localChampionId: me.championId,
                queueId: queueId,
                gameMode: gameMode
            )
        }

        // Fallback match by last known Champ Select champion ID if puuid/summonerId weren't populated yet
        if fallbackLocalChampionId > 0 {
            if teamOne.contains(where: { $0.championId == fallbackLocalChampionId }) {
                return LiveGameSession(
                    myTeamChampionIds: teamOne.map(\.championId),
                    enemyTeamChampionIds: teamTwo.map(\.championId),
                    localChampionId: fallbackLocalChampionId,
                    queueId: queueId,
                    gameMode: gameMode
                )
            }
            if teamTwo.contains(where: { $0.championId == fallbackLocalChampionId }) {
                return LiveGameSession(
                    myTeamChampionIds: teamTwo.map(\.championId),
                    enemyTeamChampionIds: teamOne.map(\.championId),
                    localChampionId: fallbackLocalChampionId,
                    queueId: queueId,
                    gameMode: gameMode
                )
            }
        }

        return LiveGameSession(
            myTeamChampionIds: teamOne.map(\.championId),
            enemyTeamChampionIds: teamTwo.map(\.championId),
            localChampionId: fallbackLocalChampionId,
            queueId: queueId,
            gameMode: gameMode
        )
    }

    private static func extractInt64(_ any: Any?) -> Int64? {
        if let n = any as? Int64 { return n }
        if let n = any as? Int { return Int64(n) }
        if let n = any as? NSNumber { return n.int64Value }
        return nil
    }

    /// Fallback parser for Riot's official local Live Client Data API (`https://127.0.0.1:2999/liveclientdata/allgamedata`).
    /// Uses both `rawChampionName` (language-independent internal alias) and `championName` so zero champions are missed.
    public static func parse(
        fromLiveClientAllGameData data: Data,
        championsByNameLower: [String: ChampionSummary]
    ) -> LiveGameSession? {
        guard let root = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let players = root["allPlayers"] as? [[String: Any]], !players.isEmpty else {
            return nil
        }

        let activePlayer = root["activePlayer"] as? [String: Any]
        let activeRiotId = ((activePlayer?["riotId"] as? String) ?? (activePlayer?["summonerName"] as? String) ?? "").lowercased()
        let activeGameName = (activePlayer?["riotIdGameName"] as? String ?? "").lowercased()

        let gameData = root["gameData"] as? [String: Any]
        let gameMode = (gameData?["gameMode"] as? String) ?? ""

        func cleanAlpha(_ s: String) -> String {
            s.lowercased().filter { $0.isLetter || $0.isNumber }
        }

        func resolveChampId(rawChampName: String?, displayName: String?) -> Int? {
            var candidates: [String] = []
            if let raw = rawChampName, !raw.isEmpty {
                let stripped = raw
                    .replacingOccurrences(of: "game_character_displayname_", with: "", options: .caseInsensitive)
                    .trimmingCharacters(in: .whitespacesAndNewlines)
                if !stripped.isEmpty { candidates.append(stripped) }
            }
            if let disp = displayName, !disp.isEmpty {
                candidates.append(disp.trimmingCharacters(in: .whitespacesAndNewlines))
            }

            for cand in candidates {
                let lower = cand.lowercased()
                if let exact = championsByNameLower[lower]?.id { return exact }
                let alpha = cleanAlpha(lower)
                for (k, v) in championsByNameLower {
                    if cleanAlpha(k) == alpha || cleanAlpha(v.alias) == alpha || cleanAlpha(v.name) == alpha {
                        return v.id
                    }
                }
            }
            return nil
        }

        var orderIds: [Int] = []
        var chaosIds: [Int] = []
        var localTeam = "ORDER"
        var localChampId = 0

        for p in players {
            let rawName = p["rawChampionName"] as? String
            let dispName = p["championName"] as? String
            guard let cid = resolveChampId(rawChampName: rawName, displayName: dispName) else { continue }
            let team = ((p["team"] as? String) ?? "ORDER").uppercased()
            if team == "CHAOS" { chaosIds.append(cid) } else { orderIds.append(cid) }

            let pRiotId = ((p["riotId"] as? String) ?? (p["summonerName"] as? String) ?? "").lowercased()
            let pGameName = (p["riotIdGameName"] as? String ?? "").lowercased()
            if (!activeRiotId.isEmpty && pRiotId == activeRiotId) || (!activeGameName.isEmpty && pGameName == activeGameName) {
                localTeam = team
                localChampId = cid
            }
        }

        let myTeam = localTeam == "CHAOS" ? chaosIds : orderIds
        let enemyTeam = localTeam == "CHAOS" ? orderIds : chaosIds
        guard !myTeam.isEmpty || localChampId > 0 else { return nil }
        return LiveGameSession(
            myTeamChampionIds: myTeam,
            enemyTeamChampionIds: enemyTeam,
            localChampionId: localChampId,
            queueId: 0,
            gameMode: gameMode
        )
    }
}

// MARK: - Champion Mastery (/lol-champion-mastery/v1/local-player/champion-mastery)

public struct LCUChampionMastery: Codable, Sendable, Equatable {
    public let championId: Int
    public let championLevel: Int?
    public let championPoints: Int?
    public let championPointsUntilNextLevel: Int?
    public let tokensEarned: Int?

    public var level: Int { championLevel ?? 0 }
    public var points: Int { championPoints ?? 0 }
}

// MARK: - Honor Ballot & Submission (Ceremony V3 + Legacy V2 Fallback)

public struct HonorVotePool: Codable, Sendable, Equatable {
    public let votes: Int?
    public let fromGamePlayed: Int?
    public let fromHighHonor: Int?
    public let fromRecentHonors: Int?
    public let fromRollover: Int?
}

public struct HonorPlayerV3Request: Codable, Sendable, Equatable {
    public let recipientPuuid: String
    public let honorType: String

    public init(recipientPuuid: String, honorType: String = HonorCategory.heart.rawValue) {
        self.recipientPuuid = recipientPuuid
        self.honorType = honorType
    }
}

public struct HonorBallot: Codable, Sendable {
    public let gameId: Int64
    public let eligibleAllies: [HonorEligiblePlayer]?
    public let eligiblePlayers: [HonorEligiblePlayer]?
    public let votePool: HonorVotePool?
    public let honoredPlayers: [HonorPlayerV3Request]?

    private enum CodingKeys: String, CodingKey {
        case gameId, eligibleAllies, eligiblePlayers, votePool, honoredPlayers
    }

    public init(
        gameId: Int64,
        eligibleAllies: [HonorEligiblePlayer]?,
        eligiblePlayers: [HonorEligiblePlayer]?,
        votePool: HonorVotePool? = nil,
        honoredPlayers: [HonorPlayerV3Request]? = nil
    ) {
        self.gameId = gameId
        self.eligibleAllies = eligibleAllies
        self.eligiblePlayers = eligiblePlayers
        self.votePool = votePool
        self.honoredPlayers = honoredPlayers
    }

    /// Resilient decoder so unexpected `honoredPlayers` or missing optional fields from LCU never crash ballot decoding.
    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        self.gameId = (try? c.decode(Int64.self, forKey: .gameId)) ?? 0
        self.eligibleAllies = try? c.decodeIfPresent([HonorEligiblePlayer].self, forKey: .eligibleAllies)
        self.eligiblePlayers = try? c.decodeIfPresent([HonorEligiblePlayer].self, forKey: .eligiblePlayers)
        self.votePool = try? c.decodeIfPresent(HonorVotePool.self, forKey: .votePool)

        if let v3 = try? c.decodeIfPresent([HonorPlayerV3Request].self, forKey: .honoredPlayers) {
            self.honoredPlayers = v3
        } else if let puuids = try? c.decodeIfPresent([String].self, forKey: .honoredPlayers) {
            self.honoredPlayers = puuids.map { HonorPlayerV3Request(recipientPuuid: $0, honorType: HonorCategory.heart.rawValue) }
        } else if let loose = try? c.decodeIfPresent([LooseHonoredPlayer].self, forKey: .honoredPlayers) {
            let mapped = loose.compactMap { item -> HonorPlayerV3Request? in
                guard let p = item.recipientPuuid ?? item.puuid, !p.isEmpty else { return nil }
                return HonorPlayerV3Request(recipientPuuid: p, honorType: item.honorType ?? item.honorCategory ?? HonorCategory.heart.rawValue)
            }
            self.honoredPlayers = mapped.isEmpty ? nil : mapped
        } else {
            self.honoredPlayers = nil
        }
    }

    private struct LooseHonoredPlayer: Codable {
        let recipientPuuid: String?
        let puuid: String?
        let honorType: String?
        let honorCategory: String?
    }

    public var allEligible: [HonorEligiblePlayer] {
        eligibleAllies ?? eligiblePlayers ?? []
    }

    public var alreadyHonoredPuuids: Set<String> {
        Set((honoredPlayers ?? []).map { $0.recipientPuuid.lowercased() })
    }

    public var remainingVotes: Int {
        if let votes = votePool?.votes {
            return max(votes, 0)
        }
        return alreadyHonoredPuuids.isEmpty ? 1 : 0
    }
}

public struct HonorEligiblePlayer: Codable, Sendable, Identifiable, Equatable {
    public let summonerId: Int64?
    public let puuid: String?
    public let summonerName: String?
    public let championName: String?
    public let championId: Int?
    public let botPlayer: Bool?

    public var id: String {
        if let puuid, !puuid.isEmpty { return puuid }
        return String(summonerId ?? 0)
    }
}

public enum HonorCategory: String, Codable, Sendable, CaseIterable, Identifiable {
    case heart = "HEART"
    case cool = "COOL"
    case shotcaller = "SHOTCALLER"

    public var id: String { rawValue }

    public var displayName: String {
        switch self {
        case .heart: return "Honor (Single Vote)"
        case .cool: return "Stayed Cool"
        case .shotcaller: return "Great Shotcalling"
        }
    }
}

public struct HonorPlayerRequest: Codable, Sendable {
    public let gameId: Int64
    public let honorCategory: String
    public let honorType: String
    public let summonerId: Int64?
    public let puuid: String?

    public init(gameId: Int64, honorCategory: HonorCategory = .heart, summonerId: Int64?, puuid: String?) {
        self.gameId = gameId
        self.honorCategory = honorCategory.rawValue
        self.honorType = honorCategory.rawValue
        self.summonerId = summonerId
        self.puuid = puuid
    }
}

// MARK: - Challenges (/lol-challenges/v1/challenges/local-player)

public struct LCUChallengeThreshold: Codable, Sendable, Equatable {
    public let value: Double?
    public let rewards: [LCUChallengeReward]?
}

public struct LCUChallengeReward: Codable, Sendable, Equatable {
    public let category: String?
    public let id: String?
    public let quantity: Int?
}

public struct LCUChallenge: Codable, Sendable, Identifiable, Equatable {
    public let id: Int64
    public let name: String
    public let description: String?
    public let descriptionShort: String?
    public let category: String?
    public let currentLevel: String?
    public let nextLevel: String?
    public let currentValue: Double?
    public let nextThreshold: Double?
    public let currentThreshold: Double?
    public let percentile: Double?
    public let idListType: String?
    public let completedIds: [Int]?
    public let availableIds: [Int]?
    public let parentId: Int64?
    public let childrenIds: [Int64]?
    public let thresholds: [String: LCUChallengeThreshold]?
    public let isCapstone: Bool?
    public let gameModes: [String]?

    public static func tierRank(_ level: String?) -> Int {
        switch (level ?? "").uppercased() {
        case "IRON": return 1
        case "BRONZE": return 2
        case "SILVER": return 3
        case "GOLD": return 4
        case "PLATINUM": return 5
        case "DIAMOND": return 6
        case "MASTER": return 7
        case "GRANDMASTER": return 8
        case "CHALLENGER": return 9
        default: return 0
        }
    }

    public func meetsTier(_ requiredLevel: String?) -> Bool {
        let req = Self.tierRank(requiredLevel)
        guard req > 0 else { return false }
        return Self.tierRank(currentLevel) >= req
    }

    public func thresholdValue(for level: String?) -> Double? {
        guard let level = level?.uppercased(), !level.isEmpty else { return nil }
        return thresholds?[level]?.value
    }

    public var isChampionTracked: Bool {
        if let idListType, idListType.uppercased() == "CHAMPION" {
            return true
        }
        return !(completedIds ?? []).isEmpty
    }

    public var completedChampionSet: Set<Int> {
        Set(completedIds ?? [])
    }

    public var eligibleChampionIdSet: Set<Int>? {
        guard let available = availableIds, !available.isEmpty else {
            return nil
        }
        return Set(available).union(completedChampionSet)
    }

    public var hasRestrictedChampionPool: Bool {
        eligibleChampionIdSet != nil
    }

    public func isChampionEligible(_ championId: Int) -> Bool {
        guard isChampionTracked else { return false }
        if let allowed = eligibleChampionIdSet {
            return allowed.contains(championId)
        }
        return true
    }

    public func eligibleChampions(from allChampions: [ChampionSummary]) -> [ChampionSummary] {
        guard let allowed = eligibleChampionIdSet else {
            return allChampions
        }
        return allChampions.filter { allowed.contains($0.id) }
    }

    public static func uncompletedEligibleChallenges(for championId: Int, in challenges: [LCUChallenge]) -> [LCUChallenge] {
        challenges
            .filter { $0.isChampionEligible(championId) && !$0.completedChampionSet.contains(championId) }
            .sorted { lhs, rhs in
                if abs(lhs.progressFraction - rhs.progressFraction) > 0.001 {
                    return lhs.progressFraction > rhs.progressFraction
                }
                return lhs.name < rhs.name
            }
    }

    public static func uncompletedEligibleCount(for championId: Int, in challenges: [LCUChallenge]) -> Int {
        uncompletedEligibleChallenges(for: championId, in: challenges).count
    }

    public var progressFraction: Double {
        guard let current = currentValue else { return 0 }
        let target = nextTierThreshold ?? currentThreshold ?? 0
        guard target > 0 else { return current > 0 ? 1.0 : 0.0 }
        return min(max(current / target, 0.0), 1.0)
    }

    public var nextTierThreshold: Double? {
        if let nt = nextThreshold, nt > 0 { return nt }
        if let nl = nextLevel, !nl.isEmpty, let val = thresholdValue(for: nl), val > 0 { return val }
        return nil
    }

    public var remainingToNextTier: Double? {
        guard let target = nextTierThreshold else { return nil }
        let current = currentValue ?? 0
        return max(target - current, 0)
    }

    public var isMaxTier: Bool {
        let lvl = (currentLevel ?? "").uppercased()
        if lvl == "CHALLENGER" { return true }
        if let nl = nextLevel, !nl.isEmpty, nl.uppercased() != "NONE" { return false }
        return nextTierThreshold == nil && lvl != "NONE" && !lvl.isEmpty
    }

    public var tierTransitionText: String {
        let cur = (currentLevel ?? "NONE").uppercased()
        let curDisplay = cur == "NONE" || cur.isEmpty ? "UNRANKED" : cur
        if isMaxTier {
            return "\(curDisplay) (MAX)"
        }
        if let nl = nextLevel, !nl.isEmpty, nl.uppercased() != "NONE" {
            return "\(curDisplay) → \(nl.uppercased())"
        }
        return curDisplay
    }

    public var shortNextTierName: String {
        guard let nl = nextLevel, !nl.isEmpty, nl.uppercased() != "NONE" else { return "MAX" }
        switch nl.uppercased() {
        case "PLATINUM": return "PLAT"
        case "DIAMOND": return "DIA"
        case "GRANDMASTER": return "GM"
        case "CHALLENGER": return "CHALL"
        default: return nl.uppercased()
        }
    }

    public var normalizedCategory: String {
        guard let category, !category.isEmpty else { return "OTHER" }
        return category.uppercased()
    }

    /// Computes all challenges that advanced between a pre-match snapshot and a post-match snapshot.
    public static func computeProgressDeltas(
        before: [Int64: LCUChallenge],
        after: [LCUChallenge]
    ) -> [ChallengeProgressDelta] {
        var deltas: [ChallengeProgressDelta] = []
        for newCh in after {
            guard let oldCh = before[newCh.id] else { continue }
            let oldVal = oldCh.currentValue ?? 0
            let newVal = newCh.currentValue ?? 0
            let diff = newVal - oldVal
            let oldRank = Self.tierRank(oldCh.currentLevel)
            let newRank = Self.tierRank(newCh.currentLevel)
            let didRankUp = newRank > oldRank
            let newlyDoneChamps = Array(newCh.completedChampionSet.subtracting(oldCh.completedChampionSet)).sorted()

            guard diff > 0.0001 || didRankUp || !newlyDoneChamps.isEmpty else { continue }

            deltas.append(ChallengeProgressDelta(
                challengeId: newCh.id,
                name: newCh.name,
                category: newCh.normalizedCategory,
                oldValue: oldVal,
                newValue: newVal,
                deltaValue: max(diff, 0),
                oldLevel: oldCh.currentLevel ?? "NONE",
                newLevel: newCh.currentLevel ?? "NONE",
                didRankUp: didRankUp,
                nextLevel: newCh.nextLevel,
                nextThreshold: newCh.nextTierThreshold,
                remainingToNextTier: newCh.remainingToNextTier,
                newlyCompletedChampionIds: newlyDoneChamps
            ))
        }
        return deltas.sorted { lhs, rhs in
            if lhs.didRankUp != rhs.didRankUp { return lhs.didRankUp }
            if lhs.deltaValue != rhs.deltaValue { return lhs.deltaValue > rhs.deltaValue }
            return lhs.name < rhs.name
        }
    }
}

public struct ChallengeProgressDelta: Identifiable, Sendable, Equatable {
    public let challengeId: Int64
    public let name: String
    public let category: String
    public let oldValue: Double
    public let newValue: Double
    public let deltaValue: Double
    public let oldLevel: String
    public let newLevel: String
    public let didRankUp: Bool
    public let nextLevel: String?
    public let nextThreshold: Double?
    public let remainingToNextTier: Double?
    public let newlyCompletedChampionIds: [Int]

    public var id: Int64 { challengeId }
}

// MARK: - Challenge Preferences, Summary & Unlocked Titles

public struct ChallengePlayerSummary: Codable, Sendable, Equatable {
    public let topChallenges: [ChallengeTokenRef]?
    public let title: ChallengeTitle?
    public let bannerId: String?
    public let overallChallengeLevel: String?
    public let totalChallengeScore: Int?

    public var equippedTokenIds: [Int64] {
        (topChallenges ?? []).map(\.id)
    }

    public init(
        topChallenges: [ChallengeTokenRef]? = nil,
        title: ChallengeTitle? = nil,
        bannerId: String? = nil,
        overallChallengeLevel: String? = nil,
        totalChallengeScore: Int? = nil
    ) {
        self.topChallenges = topChallenges
        self.title = title
        self.bannerId = bannerId
        self.overallChallengeLevel = overallChallengeLevel
        self.totalChallengeScore = totalChallengeScore
    }
}

public struct ChallengeTokenRef: Codable, Sendable, Identifiable, Equatable {
    public let id: Int64
    public let name: String?
    public let currentLevel: String?
}

public struct ChallengeTitle: Codable, Sendable, Identifiable, Equatable, Hashable {
    public let itemId: Int64?
    public let contentId: String?
    public let name: String
    public let isUnlocked: Bool?
    public let titleAcquisitionName: String?
    public let titleAcquisitionType: String?
    public let challengeTitleData: ChallengeTitleMeta?

    public var id: String {
        if let itemId, itemId > 0 { return String(itemId) }
        if let contentId, !contentId.isEmpty { return contentId }
        return name
    }

    /// Value expected by `POST /lol-challenges/v1/update-player-preferences` (`title` field).
    public var preferenceValue: String {
        if let itemId, itemId > 0 { return String(itemId) }
        return ""
    }

    public init(
        itemId: Int64? = nil,
        contentId: String? = nil,
        name: String,
        isUnlocked: Bool? = nil,
        titleAcquisitionName: String? = nil,
        titleAcquisitionType: String? = nil,
        challengeTitleData: ChallengeTitleMeta? = nil
    ) {
        self.itemId = itemId
        self.contentId = contentId
        self.name = name
        self.isUnlocked = isUnlocked
        self.titleAcquisitionName = titleAcquisitionName
        self.titleAcquisitionType = titleAcquisitionType
        self.challengeTitleData = challengeTitleData
    }
}

public struct ChallengeTitleMeta: Codable, Sendable, Equatable, Hashable {
    public let challengeId: Int64?
    public let challengeName: String?
    public let challengeDescription: String?
    public let level: String?
}

public struct EntitlementsTokenResponse: Codable, Sendable {
    public let accessToken: String?
    public let token: String?
}

public struct UpdateChallengePreferencesRequest: Codable, Sendable, Equatable {
    public let bannerAccent: String
    public let title: String
    public let challengeIds: [Int64]

    public init(bannerAccent: String = "", title: String = "", challengeIds: [Int64] = []) {
        self.bannerAccent = bannerAccent
        self.title = title
        self.challengeIds = Array(challengeIds.prefix(3))
    }
}

// MARK: - Profile Background & Region / SGP

public struct SummonerProfileUpdateRequest: Codable, Sendable {
    public let key: String
    public let value: Int

    public init(backgroundSkinId: Int) {
        self.key = "backgroundSkinId"
        self.value = backgroundSkinId
    }
}

public struct RegionLocaleInfo: Codable, Sendable {
    public let region: String?
    public let webRegion: String?
    public let locale: String?
}

public struct ChampionSkinInfo: Codable, Sendable, Identifiable, Hashable {
    public let id: Int
    public let name: String
    public let splashPath: String?
    public let uncenteredSplashPath: String?

    public var splashURL: URL? {
        let path = uncenteredSplashPath ?? splashPath ?? ""
        guard !path.isEmpty else { return nil }
        if path.hasPrefix("http") { return URL(string: path) }
        let cleaned = path
            .replacingOccurrences(of: "/lol-game-data/assets/", with: "")
            .lowercased()
        return URL(string: "https://raw.communitydragon.org/latest/plugins/rcp-be-lol-game-data/global/default/\(cleaned)")
    }
}

public struct ChallengeTitleCatalogEntry: Codable, Sendable, Identifiable, Hashable {
    public let itemId: Int64
    public let name: String
    public let challengeId: Int64?
    public let requiredLevel: String?
    public let requiredThreshold: Double?

    public var id: Int64 { itemId }
}

// MARK: - Chat Presence / Appear Offline (/lol-chat/v1/me)

public enum ChatAvailability: String, Codable, Sendable, CaseIterable {
    case chat = "chat"
    case away = "away"
    case offline = "offline"
    case mobile = "mobile"
    case dnd = "dnd"
}

public struct ChatMeState: Codable, Sendable, Equatable {
    public let availability: String?
    public let statusMessage: String?
}

public struct UpdateChatMeRequest: Codable, Sendable, Equatable {
    public let availability: String

    public init(availability: ChatAvailability) {
        self.availability = availability.rawValue
    }
}

public struct LCUFriend: Codable, Sendable, Identifiable, Equatable {
    public let puuid: String?
    public let summonerId: Int64?
    public let gameName: String?
    public let gameTag: String?
    public let name: String?
    public let availability: String?

    public var id: String { puuid ?? name ?? UUID().uuidString }

    public var displayRiotId: String {
        if let gameName, !gameName.isEmpty {
            if let gameTag, !gameTag.isEmpty {
                return "\(gameName)#\(gameTag)"
            }
            return gameName
        }
        return name ?? "Friend"
    }
}

// MARK: - Match History & End of Game

public struct LCUMatchHistoryResponse: Codable, Sendable {
    public let games: LCUMatchHistoryGamesWrapper?
}

public struct LCUMatchHistoryGamesWrapper: Codable, Sendable {
    public let games: [LCUMatchSummary]?
}

public struct LCUMatchSummary: Codable, Sendable {
    public let gameId: Int64
    public let gameCreation: Int64?
    public let gameDuration: Int?
    public let gameMode: String?
    public let gameType: String?
    public let mapId: Int?
    public let queueId: Int?
    public let participants: [LCUMatchParticipant]?
    public let participantIdentities: [LCUParticipantIdentity]?
}

public struct LCUParticipantIdentity: Codable, Sendable {
    public let participantId: Int
    public let player: LCUParticipantPlayer?
}

public struct LCUParticipantPlayer: Codable, Sendable {
    public let puuid: String?
    public let summonerId: Int64?
    public let gameName: String?
    public let tagLine: String?
    public let summonerName: String?
}

public struct LCUMatchParticipant: Codable, Sendable {
    public let participantId: Int
    public let teamId: Int?
    public let championId: Int
    public let stats: LCUMatchParticipantStats?
}

public struct LCUMatchParticipantStats: Codable, Sendable {
    public let win: Bool?
    public let kills: Int?
    public let deaths: Int?
    public let assists: Int?
    public let totalDamageDealtToChampions: Int?
    public let goldEarned: Int?
    public let totalMinionsKilled: Int?
    public let playerAugment1: Int?
    public let playerAugment2: Int?
    public let playerAugment3: Int?
    public let playerAugment4: Int?
    public let playerAugment5: Int?
    public let playerAugment6: Int?

    public var augmentIds: [Int] {
        [playerAugment1, playerAugment2, playerAugment3, playerAugment4, playerAugment5, playerAugment6]
            .compactMap { $0 }
            .filter { $0 > 0 }
    }
}

// MARK: - End of Game Stats Block (/lol-end-of-game/v1/eog-stats-block)

public struct EOGStatsBlock: Codable, Sendable {
    public let gameId: Int64
    public let gameLength: Int?
    public let gameMode: String?
    public let gameType: String?
    public let queueType: String?
    public let localPlayer: EOGPlayer?
    public let teams: [EOGTeam]?
}

public struct EOGTeam: Codable, Sendable {
    public let isWinningTeam: Bool?
    public let players: [EOGPlayer]?
}

public struct EOGPlayer: Codable, Sendable {
    public let summonerId: Int64?
    public let puuid: String?
    public let championId: Int?
    public let stats: [String: Int]?
}
