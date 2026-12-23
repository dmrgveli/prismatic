import Foundation

// MARK: - Unified Live Meta Models (100% Powered by OP.GG Public Endpoints — Zero API Key)

public struct OPGGRankedLaneEntry: Identifiable, Codable, Sendable, Hashable {
    public let championId: Int
    public let position: String // TOP, JUNGLE, MID, ADC, SUPPORT
    public let tier: Int        // 0 = OP, 1...5
    public let rank: Int
    public let play: Int
    public let winRate: Double  // 0.0...1.0
    public let pickRate: Double
    public let banRate: Double
    public let kda: Double

    public var id: String { "\(championId)-\(position)" }

    public var tierLabel: String {
        OPGGMetaService.tierLabel(for: tier)
    }
}

public struct OPGGPatchTrend: Identifiable, Sendable, Equatable {
    public let patch: String
    public let winRate: Double
    public let rank: Int
    public var id: String { patch }
}

public struct OPGGGameLengthWR: Identifiable, Sendable, Equatable {
    public let minMinute: Int
    public let winRate: Double
    public var id: Int { minMinute }

    public var bucketLabel: String {
        switch minMinute {
        case 0: return "0–25m"
        case 25: return "25–30m"
        case 30: return "30–35m"
        case 35: return "35–40m"
        default: return "\(minMinute)m+"
        }
    }
}

public struct OPGGRankedChampionDetail: Sendable {
    public let championId: Int
    public let position: String
    public let coreItemBuilds: [(itemIds: [Int], play: Int, winRate: Double, pickRate: Double)]
    public let lastItems: [(itemId: Int, play: Int, winRate: Double, pickRate: Double)]
    public let boots: [(itemId: Int, play: Int, winRate: Double, pickRate: Double)]
    public let summonerSpells: [(spellIds: [Int], play: Int, winRate: Double, pickRate: Double)]
    public let counters: [(championId: Int, play: Int, winRate: Double)]
    public let patchTrends: [OPGGPatchTrend]
    public let gameLengthWinRates: [OPGGGameLengthWR]
}

public struct OPGGArenaChampion: Identifiable, Codable, Sendable, Hashable {
    public let championId: Int
    public let tier: Int
    public let rank: Int
    public let play: Int
    public let wins: Int        // Top 4 finishes
    public let firstPlaces: Int // #1 Crowns
    public let totalPlace: Int
    public let pickRate: Double
    public let banRate: Double
    public let avgKDA: Double

    public var id: Int { championId }
    public var top4Rate: Double { play > 0 ? Double(wins) / Double(play) : 0 }
    public var firstRate: Double { play > 0 ? Double(firstPlaces) / Double(play) : 0 }
    public var avgPlacement: Double { play > 0 ? Double(totalPlace) / Double(play) : 4.5 }
    public var tierLabel: String { OPGGMetaService.tierLabel(for: tier) }
}

public struct OPGGArenaAugmentStat: Identifiable, Sendable {
    public let augmentId: Int
    public let rarity: AugmentRarity
    public let play: Int
    public let wins: Int
    public let firstPlaces: Int
    public let totalPlace: Int
    public let pickRate: Double

    public var id: Int { augmentId }
    public var top4Rate: Double { play > 0 ? Double(wins) / Double(play) : 0 }
    public var firstRate: Double { play > 0 ? Double(firstPlaces) / Double(play) : 0 }
    public var avgPlacement: Double { play > 0 ? Double(totalPlace) / Double(play) : 4.5 }
}

public struct OPGGArenaSynergyStat: Identifiable, Sendable {
    public let partnerChampionId: Int
    public let play: Int
    public let wins: Int
    public let firstPlaces: Int
    public let totalPlace: Int

    public var id: Int { partnerChampionId }
    public var top4Rate: Double { play > 0 ? Double(wins) / Double(play) : 0 }
    public var avgPlacement: Double { play > 0 ? Double(totalPlace) / Double(play) : 4.5 }
}

public struct OPGGArenaChampionDetail: Sendable {
    public let championId: Int
    public let coreItemBuilds: [(itemIds: [Int], play: Int, top4Rate: Double, avgPlace: Double)]
    public let prismItems: [(itemId: Int, play: Int, top4Rate: Double, avgPlace: Double)]
    public let boots: [(itemId: Int, play: Int, top4Rate: Double)]
    public let augmentsByRarity: [AugmentRarity: [OPGGArenaAugmentStat]]
    public let synergies: [OPGGArenaSynergyStat]
}

// MARK: - OP.GG Classic ARAM & ARAM: Mayhem Models

public struct OPGGAramChampion: Identifiable, Codable, Sendable, Hashable {
    public let championId: Int
    public let tier: Int
    public let rank: Int
    public let play: Int
    public let winRate: Double  // 0.0...1.0
    public let pickRate: Double
    public let kda: Double

    public var id: Int { championId }
    public var tierLabel: String { OPGGMetaService.tierLabel(for: tier) }
}

public struct OPGGAramChampionDetail: Sendable {
    public let championId: Int
    public let coreItemBuilds: [(itemIds: [Int], play: Int, winRate: Double, pickRate: Double)]
    public let lastItems: [(itemId: Int, play: Int, winRate: Double, pickRate: Double)]
    public let boots: [(itemId: Int, play: Int, winRate: Double, pickRate: Double)]
    public let summonerSpells: [(spellIds: [Int], play: Int, winRate: Double, pickRate: Double)]
    public let starterItems: [(itemIds: [Int], play: Int, winRate: Double)]
    public let counters: [(championId: Int, play: Int, winRate: Double)]
    public let patchTrends: [OPGGPatchTrend]
    public let gameLengthWinRates: [OPGGGameLengthWR]
}

public struct OPGGAramMayhemChampion: Identifiable, Codable, Sendable, Hashable {
    public let championId: Int
    public let key: String       // OP.GG URL slug e.g. "akali", "aurelionsol"
    public let name: String
    public let tier: Int
    public let rank: Int
    public let patch: String

    public var id: Int { championId }
    public var tierLabel: String { OPGGMetaService.tierLabel(for: tier) }
}

public struct OPGGAramMayhemAugmentPick: Identifiable, Sendable, Hashable {
    public let augmentId: Int
    public let name: String
    public let iconURLString: String?
    public let tierBadge: String // "S", "A", "B"

    public var id: Int { augmentId }
    public var iconURL: URL? { iconURLString.flatMap { URL(string: $0) } }
}

public struct OPGGAramMayhemDetail: Sendable {
    public let championId: Int
    public let key: String
    public let patch: String
    public let augments: [OPGGAramMayhemAugmentPick]
    public let coreItemBuilds: [[Int]]
    public let boots: [Int]
    public let summonerSpells: [Int]
}

public struct TeamCompEvaluation: Sendable {
    public let adSharePct: Double
    public let apSharePct: Double
    public let tankSharePct: Double
    public let lacks: [String]
    public let avgWinRatePct: Double
}

// MARK: - Live Service Fetching Global Ranked, Arena, Classic ARAM & ARAM: Mayhem Meta from OP.GG

public actor OPGGMetaService {
    private let session: URLSession
    private let cacheDir: URL
    private let decoder = JSONDecoder()
    private let encoder = JSONEncoder()

    private struct CachedDetail<Value> {
        let value: Value
        let storedAt: Date
    }
    private var rankedDetailCache: [String: CachedDetail<OPGGRankedChampionDetail>] = [:]
    private var arenaDetailCache: [Int: CachedDetail<OPGGArenaChampionDetail>] = [:]
    private var aramDetailCache: [Int: CachedDetail<OPGGAramChampionDetail>] = [:]
    private var mayhemDetailCache: [String: CachedDetail<OPGGAramMayhemDetail>] = [:]
    private let detailTTL: TimeInterval = 1800

    private static let mayhemTierPatchRegex = try? NSRegularExpression(pattern: #"(?:patch\s+|/lol/)(\d+\.\d+)"#, options: [.caseInsensitive])
    private static let mayhemDetailPatchRegex = try? NSRegularExpression(pattern: #"(?:Patch\s+|/lol/)(\d+\.\d+)"#, options: [])
    private static let mayhemAugmentRegex = try? NSRegularExpression(
        pattern: #"\"metaId\":(\d+),\"metaType\":\"aram-augment\".{0,350}?\"src\":\"([^\"]+)\".{0,120}?\"alt\":\"([^\"]+)\""#,
        options: [.dotMatchesLineSeparators]
    )
    private static let mayhemItemRegex = try? NSRegularExpression(pattern: #"\"metaType\":\"item\",\"metaId\":(\d+)"#)
    private static let mayhemSpellRegex = try? NSRegularExpression(pattern: #"\"spell_[01]\",\{\"metaId\":(\d+),\"metaType\":\"spell\""#)

    public init(session: URLSession = .shared) {
        self.session = session
        let appSupport = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
            ?? FileManager.default.temporaryDirectory
        self.cacheDir = appSupport.appendingPathComponent("MayhemCompanion/OPGGMetaCache", isDirectory: true)
        try? FileManager.default.createDirectory(at: cacheDir, withIntermediateDirectories: true)
    }

    public static func tierLabel(for tier: Int) -> String {
        switch tier {
        case 0: return "OP"
        case 1: return "T1"
        case 2: return "T2"
        case 3: return "T3"
        case 4: return "T4"
        default: return "T5"
        }
    }

    /// Formats Riot's internal 16.x season patch prefix into public 26.x notation (e.g. "16.23.1" -> "26.23").
    public static func displayPatch(_ raw: String) -> String {
        let parts = raw.split(separator: ".")
        guard parts.count >= 2, let major = Int(parts[0]) else { return raw }
        let minor = parts[1]
        if major >= 15 && major <= 19 {
            return "\(major + 10).\(minor)"
        }
        return "\(major).\(minor)"
    }

    // MARK: - 1) Summoner's Rift Ranked

    public func fetchRankedLaneEntries(forceRefresh: Bool = false) async -> [OPGGRankedLaneEntry] {
        let cacheFile = cacheDir.appendingPathComponent("ranked_lanes_v1.json")
        if !forceRefresh, let cached: [OPGGRankedLaneEntry] = readFreshCache(cacheFile), !cached.isEmpty {
            return cached
        }

        guard let url = URL(string: "https://lol-api-champion.op.gg/api/global/champions/ranked") else { return [] }
        do {
            let (data, response) = try await fetchRequest(url)
            guard (response as? HTTPURLResponse)?.statusCode == 200 else { return [] }
            let entries = Self.parseRankedTierListJSON(data)
            if !entries.isEmpty { writeCache(entries, to: cacheFile) }
            return entries
        } catch {
            return readStaleCache(cacheFile) ?? []
        }
    }

    public func fetchRankedChampionDetail(championId: Int, position: String) async -> OPGGRankedChampionDetail? {
        let posLower = position.lowercased()
        let cacheKey = "\(championId)-\(posLower)"
        if let hit = rankedDetailCache[cacheKey], Date().timeIntervalSince(hit.storedAt) < detailTTL {
            return hit.value
        }
        guard let url = URL(string: "https://lol-api-champion.op.gg/api/global/champions/ranked/\(championId)/\(posLower)") else { return nil }
        do {
            let (data, response) = try await fetchRequest(url)
            guard (response as? HTTPURLResponse)?.statusCode == 200 else { return nil }
            if let parsed = Self.parseRankedDetailJSON(data, championId: championId, position: position.uppercased()) {
                rankedDetailCache[cacheKey] = CachedDetail(value: parsed, storedAt: Date())
                return parsed
            }
            return nil
        } catch {
            return nil
        }
    }

    // MARK: - 2) Arena 2v2v2v2

    public func fetchArenaChampions(forceRefresh: Bool = false) async -> [OPGGArenaChampion] {
        let cacheFile = cacheDir.appendingPathComponent("arena_champs_v1.json")
        if !forceRefresh, let cached: [OPGGArenaChampion] = readFreshCache(cacheFile), !cached.isEmpty {
            return cached
        }

        guard let url = URL(string: "https://lol-api-champion.op.gg/api/global/champions/arena") else { return [] }
        do {
            let (data, response) = try await fetchRequest(url)
            guard (response as? HTTPURLResponse)?.statusCode == 200 else { return [] }
            let entries = Self.parseArenaTierListJSON(data)
            if !entries.isEmpty { writeCache(entries, to: cacheFile) }
            return entries
        } catch {
            return readStaleCache(cacheFile) ?? []
        }
    }

    public func fetchArenaChampionDetail(championId: Int) async -> OPGGArenaChampionDetail? {
        if let hit = arenaDetailCache[championId], Date().timeIntervalSince(hit.storedAt) < detailTTL {
            return hit.value
        }
        guard let url = URL(string: "https://lol-api-champion.op.gg/api/global/champions/arena/\(championId)") else { return nil }
        do {
            let (data, response) = try await fetchRequest(url)
            guard (response as? HTTPURLResponse)?.statusCode == 200 else { return nil }
            if let parsed = Self.parseArenaDetailJSON(data, championId: championId) {
                arenaDetailCache[championId] = CachedDetail(value: parsed, storedAt: Date())
                return parsed
            }
            return nil
        } catch {
            return nil
        }
    }

    // MARK: - 3) Classic ARAM (Pure JSON API)

    public func fetchAramChampions(forceRefresh: Bool = false) async -> [OPGGAramChampion] {
        let cacheFile = cacheDir.appendingPathComponent("aram_classic_v1.json")
        if !forceRefresh, let cached: [OPGGAramChampion] = readFreshCache(cacheFile), !cached.isEmpty {
            return cached
        }

        guard let url = URL(string: "https://lol-api-champion.op.gg/api/global/champions/aram") else { return [] }
        do {
            let (data, response) = try await fetchRequest(url)
            guard (response as? HTTPURLResponse)?.statusCode == 200 else { return [] }
            let entries = Self.parseAramTierListJSON(data)
            if !entries.isEmpty { writeCache(entries, to: cacheFile) }
            return entries
        } catch {
            return readStaleCache(cacheFile) ?? []
        }
    }

    public func fetchAramChampionDetail(championId: Int) async -> OPGGAramChampionDetail? {
        if let hit = aramDetailCache[championId], Date().timeIntervalSince(hit.storedAt) < detailTTL {
            return hit.value
        }
        guard let url = URL(string: "https://lol-api-champion.op.gg/api/global/champions/aram/\(championId)/none") else { return nil }
        do {
            let (data, response) = try await fetchRequest(url)
            guard (response as? HTTPURLResponse)?.statusCode == 200 else { return nil }
            if let parsed = Self.parseAramDetailJSON(data, championId: championId) {
                aramDetailCache[championId] = CachedDetail(value: parsed, storedAt: Date())
                return parsed
            }
            return nil
        } catch {
            return nil
        }
    }

    // MARK: - 4) ARAM: Mayhem (Live OP.GG Mode Endpoint — Zero arammeta.com Dependency)

    public func fetchAramMayhemChampions(forceRefresh: Bool = false) async -> [OPGGAramMayhemChampion] {
        let cacheFile = cacheDir.appendingPathComponent("aram_mayhem_v1.json")
        if !forceRefresh, let cached: [OPGGAramMayhemChampion] = readFreshCache(cacheFile), !cached.isEmpty {
            return cached
        }

        guard let url = URL(string: "https://op.gg/lol/modes/aram-mayhem") else { return [] }
        do {
            let (data, response) = try await fetchRequest(url, extraHeaders: ["RSC": "1"])
            guard (response as? HTTPURLResponse)?.statusCode == 200 else { return [] }
            let entries = Self.parseAramMayhemTierListRSC(data)
            if !entries.isEmpty { writeCache(entries, to: cacheFile) }
            return entries
        } catch {
            return readStaleCache(cacheFile) ?? []
        }
    }

    public func fetchAramMayhemChampionDetail(championId: Int, key: String) async -> OPGGAramMayhemDetail? {
        let safeKey = key.lowercased().filter { $0.isLetter || $0.isNumber || $0 == "-" }
        guard !safeKey.isEmpty else { return nil }
        let cacheKey = "\(championId)-\(safeKey)"
        if let hit = mayhemDetailCache[cacheKey], Date().timeIntervalSince(hit.storedAt) < detailTTL {
            return hit.value
        }
        guard let url = URL(string: "https://op.gg/lol/modes/aram-mayhem/\(safeKey)/build") else { return nil }
        do {
            let (data, response) = try await fetchRequest(url, extraHeaders: ["RSC": "1"])
            guard (response as? HTTPURLResponse)?.statusCode == 200 else { return nil }
            if let parsed = Self.parseAramMayhemDetailRSC(data, championId: championId, key: safeKey) {
                mayhemDetailCache[cacheKey] = CachedDetail(value: parsed, storedAt: Date())
                return parsed
            }
            return nil
        } catch {
            return nil
        }
    }

    // MARK: - Internal Helpers

    private func fetchRequest(_ url: URL, extraHeaders: [String: String] = [:]) async throws -> (Data, URLResponse) {
        var req = URLRequest(url: url)
        req.timeoutInterval = 15
        req.setValue("Mozilla/5.0 (Macintosh; Intel Mac OS X 10_15_7)", forHTTPHeaderField: "User-Agent")
        for (k, v) in extraHeaders { req.setValue(v, forHTTPHeaderField: k) }
        return try await session.data(for: req)
    }

    private func readFreshCache<T: Decodable>(_ file: URL, ttlSeconds: TimeInterval = 3600 * 6) -> T? {
        guard let attrs = try? FileManager.default.attributesOfItem(atPath: file.path),
              let mod = attrs[.modificationDate] as? Date,
              Date().timeIntervalSince(mod) < ttlSeconds,
              let data = try? Data(contentsOf: file) else { return nil }
        return try? decoder.decode(T.self, from: data)
    }

    private func readStaleCache<T: Decodable>(_ file: URL) -> T? {
        guard let data = try? Data(contentsOf: file) else { return nil }
        return try? decoder.decode(T.self, from: data)
    }

    private func writeCache<T: Encodable>(_ value: T, to file: URL) {
        if let encoded = try? encoder.encode(value) {
            try? encoded.write(to: file, options: .atomic)
        }
    }

    // MARK: - Unit-Testable Pure Parsers

    public static func parseRankedTierListJSON(_ data: Data) -> [OPGGRankedLaneEntry] {
        guard let root = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let list = root["data"] as? [[String: Any]] else { return [] }

        var results: [OPGGRankedLaneEntry] = []
        for item in list {
            guard let cid = item["id"] as? Int, cid > 0, cid < 10000 else { continue }
            if (item["is_rip"] as? Bool) == true { continue }
            guard let positions = item["positions"] as? [[String: Any]] else { continue }

            for pos in positions {
                guard let posName = pos["name"] as? String,
                      let stats = pos["stats"] as? [String: Any] else { continue }
                let play = (stats["play"] as? Int) ?? 0
                guard play >= 100 else { continue }
                let wr = (stats["win_rate"] as? Double) ?? 0.5
                let pick = (stats["pick_rate"] as? Double) ?? 0.0
                let ban = (stats["ban_rate"] as? Double) ?? 0.0
                let kda = (stats["kda"] as? Double) ?? 0.0
                let tierData = stats["tier_data"] as? [String: Any]
                let tier = (tierData?["tier"] as? Int) ?? 3
                let rank = (tierData?["rank"] as? Int) ?? 999

                results.append(OPGGRankedLaneEntry(
                    championId: cid,
                    position: posName.uppercased(),
                    tier: tier,
                    rank: rank,
                    play: play,
                    winRate: wr,
                    pickRate: pick,
                    banRate: ban,
                    kda: kda
                ))
            }
        }
        return results.sorted { lhs, rhs in
            if lhs.tier != rhs.tier { return lhs.tier < rhs.tier }
            if lhs.rank != rhs.rank { return lhs.rank < rhs.rank }
            return lhs.winRate > rhs.winRate
        }
    }

    public static func parseArenaTierListJSON(_ data: Data) -> [OPGGArenaChampion] {
        guard let root = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let list = root["data"] as? [[String: Any]] else { return [] }

        var results: [OPGGArenaChampion] = []
        for item in list {
            guard let cid = item["id"] as? Int, cid > 0, cid < 10000 else { continue }
            if (item["is_rip"] as? Bool) == true { continue }
            guard let stats = item["average_stats"] as? [String: Any] else { continue }
            let play = (stats["play"] as? Int) ?? 0
            guard play >= 50 else { continue }
            let wins = (stats["win"] as? Int) ?? 0
            let firsts = (stats["first_place"] as? Int) ?? 0
            let totalPlace = (stats["total_place"] as? Int) ?? (play * 4)
            let pick = (stats["pick_rate"] as? Double) ?? 0
            let ban = (stats["ban_rate"] as? Double) ?? 0
            let kills = (stats["kills"] as? Int) ?? 0
            let assists = (stats["assists"] as? Int) ?? 0
            let deaths = max((stats["deaths"] as? Int) ?? 1, 1)
            let kda = Double(kills + assists) / Double(deaths)
            let tierData = stats["tier_data"] as? [String: Any]
            let tier = (stats["tier"] as? Int) ?? (tierData?["tier"] as? Int) ?? 3
            let rank = (stats["rank"] as? Int) ?? (tierData?["rank"] as? Int) ?? 999

            results.append(OPGGArenaChampion(
                championId: cid,
                tier: tier,
                rank: rank,
                play: play,
                wins: wins,
                firstPlaces: firsts,
                totalPlace: totalPlace,
                pickRate: pick,
                banRate: ban,
                avgKDA: kda
            ))
        }
        return results.sorted { lhs, rhs in
            if lhs.tier != rhs.tier { return lhs.tier < rhs.tier }
            if lhs.rank != rhs.rank { return lhs.rank < rhs.rank }
            return lhs.top4Rate > rhs.top4Rate
        }
    }

    public static func parseAramTierListJSON(_ data: Data) -> [OPGGAramChampion] {
        guard let root = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let list = root["data"] as? [[String: Any]] else { return [] }

        var results: [OPGGAramChampion] = []
        for item in list {
            guard let cid = item["id"] as? Int, cid > 0, cid < 10000 else { continue }
            if (item["is_rip"] as? Bool) == true { continue }
            guard let stats = item["average_stats"] as? [String: Any] else { continue }
            let play = (stats["play"] as? Int) ?? 0
            guard play >= 50 else { continue }
            let wr = (stats["win_rate"] as? Double) ?? 0.5
            let pick = (stats["pick_rate"] as? Double) ?? 0
            let kda = (stats["kda"] as? Double) ?? 0
            let tierData = stats["tier_data"] as? [String: Any]
            let tier = (stats["tier"] as? Int) ?? (tierData?["tier"] as? Int) ?? 3
            let rank = (stats["rank"] as? Int) ?? (tierData?["rank"] as? Int) ?? 999

            results.append(OPGGAramChampion(
                championId: cid,
                tier: tier,
                rank: rank,
                play: play,
                winRate: wr,
                pickRate: pick,
                kda: kda
            ))
        }
        return results.sorted { lhs, rhs in
            if lhs.tier != rhs.tier { return lhs.tier < rhs.tier }
            if lhs.rank != rhs.rank { return lhs.rank < rhs.rank }
            return lhs.winRate > rhs.winRate
        }
    }

    public static func parseAramDetailJSON(_ data: Data, championId: Int) -> OPGGAramChampionDetail? {
        guard let root = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let d = root["data"] as? [String: Any] else { return nil }

        let coreBuilds: [(itemIds: [Int], play: Int, winRate: Double, pickRate: Double)] =
            ((d["core_items"] as? [[String: Any]]) ?? []).prefix(4).compactMap { row in
                guard let ids = row["ids"] as? [Int], !ids.isEmpty else { return nil }
                let play = (row["play"] as? Int) ?? 0
                let win = (row["win"] as? Int) ?? 0
                let wr = play > 0 ? Double(win) / Double(play) : 0
                let pick = (row["pick_rate"] as? Double) ?? 0
                return (ids, play, wr, pick)
            }

        let boots: [(itemId: Int, play: Int, winRate: Double, pickRate: Double)] =
            ((d["boots"] as? [[String: Any]]) ?? []).prefix(3).compactMap { row in
                guard let id = (row["ids"] as? [Int])?.first else { return nil }
                let play = (row["play"] as? Int) ?? 0
                let win = (row["win"] as? Int) ?? 0
                let wr = play > 0 ? Double(win) / Double(play) : 0
                let pick = (row["pick_rate"] as? Double) ?? 0
                return (id, play, wr, pick)
            }

        let spells: [(spellIds: [Int], play: Int, winRate: Double, pickRate: Double)] =
            ((d["summoner_spells"] as? [[String: Any]]) ?? []).prefix(2).compactMap { row in
                guard let ids = row["ids"] as? [Int], !ids.isEmpty else { return nil }
                let play = (row["play"] as? Int) ?? 0
                let win = (row["win"] as? Int) ?? 0
                let wr = play > 0 ? Double(win) / Double(play) : 0
                let pick = (row["pick_rate"] as? Double) ?? 0
                return (ids, play, wr, pick)
            }

        let starters: [(itemIds: [Int], play: Int, winRate: Double)] =
            ((d["starter_items"] as? [[String: Any]]) ?? []).prefix(2).compactMap { row in
                guard let ids = row["ids"] as? [Int], !ids.isEmpty else { return nil }
                let play = (row["play"] as? Int) ?? 0
                let win = (row["win"] as? Int) ?? 0
                return (ids, play, play > 0 ? Double(win) / Double(play) : 0)
            }

        let counters: [(championId: Int, play: Int, winRate: Double)] =
            ((d["counters"] as? [[String: Any]]) ?? []).prefix(8).compactMap { row in
                guard let cid = row["champion_id"] as? Int, cid > 0 else { return nil }
                let play = (row["play"] as? Int) ?? 0
                let win = (row["win"] as? Int) ?? 0
                guard play > 0 else { return nil }
                return (cid, play, Double(win) / Double(play))
            }

        let lastItems: [(itemId: Int, play: Int, winRate: Double, pickRate: Double)] =
            ((d["last_items"] as? [[String: Any]]) ?? []).prefix(12).compactMap { row in
                guard let id = (row["ids"] as? [Int])?.first else { return nil }
                let play = (row["play"] as? Int) ?? 0
                let win = (row["win"] as? Int) ?? 0
                let wr = play > 0 ? Double(win) / Double(play) : 0
                let pick = (row["pick_rate"] as? Double) ?? 0
                return (id, play, wr, pick)
            }

        let patchTrends = Self.parsePatchTrends(from: d)
        let gameLengths = Self.parseGameLengthWinRates(from: d)

        return OPGGAramChampionDetail(
            championId: championId,
            coreItemBuilds: coreBuilds,
            lastItems: lastItems,
            boots: boots,
            summonerSpells: spells,
            starterItems: starters,
            counters: counters,
            patchTrends: patchTrends,
            gameLengthWinRates: gameLengths
        )
    }

    private static func parsePatchTrends(from d: [String: Any]) -> [OPGGPatchTrend] {
        guard let trends = d["trends"] as? [String: Any],
              let wins = trends["win"] as? [[String: Any]] else { return [] }
        return Array(wins.prefix(5).compactMap { row in
            guard let rawVer = row["version"] as? String,
                  let rate = row["rate"] as? Double else { return nil }
            let rank = (row["rank"] as? Int) ?? 0
            return OPGGPatchTrend(patch: displayPatch(rawVer), winRate: rate, rank: rank)
        }.reversed())
    }

    private static func parseGameLengthWinRates(from d: [String: Any]) -> [OPGGGameLengthWR] {
        guard let list = d["game_lengths"] as? [[String: Any]] else { return [] }
        return list.compactMap { row in
            guard let mins = row["game_length"] as? Int,
                  let rate = row["rate"] as? Double else { return nil }
            return OPGGGameLengthWR(minMinute: mins, winRate: rate)
        }.sorted { $0.minMinute < $1.minMinute }
    }

    public static func parseRankedDetailJSON(_ data: Data, championId: Int, position: String) -> OPGGRankedChampionDetail? {
        guard let root = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let d = root["data"] as? [String: Any] else { return nil }

        let coreBuilds: [(itemIds: [Int], play: Int, winRate: Double, pickRate: Double)] =
            ((d["core_items"] as? [[String: Any]]) ?? []).prefix(4).compactMap { row in
                guard let ids = row["ids"] as? [Int], !ids.isEmpty else { return nil }
                let play = (row["play"] as? Int) ?? 0
                let win = (row["win"] as? Int) ?? 0
                let wr = play > 0 ? Double(win) / Double(play) : 0
                let pick = (row["pick_rate"] as? Double) ?? 0
                return (ids, play, wr, pick)
            }

        let boots: [(itemId: Int, play: Int, winRate: Double, pickRate: Double)] =
            ((d["boots"] as? [[String: Any]]) ?? []).prefix(3).compactMap { row in
                guard let id = (row["ids"] as? [Int])?.first else { return nil }
                let play = (row["play"] as? Int) ?? 0
                let win = (row["win"] as? Int) ?? 0
                let wr = play > 0 ? Double(win) / Double(play) : 0
                let pick = (row["pick_rate"] as? Double) ?? 0
                return (id, play, wr, pick)
            }

        let spells: [(spellIds: [Int], play: Int, winRate: Double, pickRate: Double)] =
            ((d["summoner_spells"] as? [[String: Any]]) ?? []).prefix(2).compactMap { row in
                guard let ids = row["ids"] as? [Int], !ids.isEmpty else { return nil }
                let play = (row["play"] as? Int) ?? 0
                let win = (row["win"] as? Int) ?? 0
                let wr = play > 0 ? Double(win) / Double(play) : 0
                let pick = (row["pick_rate"] as? Double) ?? 0
                return (ids, play, wr, pick)
            }

        let counters: [(championId: Int, play: Int, winRate: Double)] =
            ((d["counters"] as? [[String: Any]]) ?? []).prefix(8).compactMap { row in
                guard let cid = row["champion_id"] as? Int, cid > 0 else { return nil }
                let play = (row["play"] as? Int) ?? 0
                let win = (row["win"] as? Int) ?? 0
                guard play > 0 else { return nil }
                return (cid, play, Double(win) / Double(play))
            }

        let lastItems: [(itemId: Int, play: Int, winRate: Double, pickRate: Double)] =
            ((d["last_items"] as? [[String: Any]]) ?? []).prefix(12).compactMap { row in
                guard let id = (row["ids"] as? [Int])?.first else { return nil }
                let play = (row["play"] as? Int) ?? 0
                let win = (row["win"] as? Int) ?? 0
                let wr = play > 0 ? Double(win) / Double(play) : 0
                let pick = (row["pick_rate"] as? Double) ?? 0
                return (id, play, wr, pick)
            }

        let patchTrends = Self.parsePatchTrends(from: d)
        let gameLengths = Self.parseGameLengthWinRates(from: d)

        return OPGGRankedChampionDetail(
            championId: championId,
            position: position,
            coreItemBuilds: coreBuilds,
            lastItems: lastItems,
            boots: boots,
            summonerSpells: spells,
            counters: counters,
            patchTrends: patchTrends,
            gameLengthWinRates: gameLengths
        )
    }

    public static func parseArenaDetailJSON(_ data: Data, championId: Int) -> OPGGArenaChampionDetail? {
        guard let root = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let d = root["data"] as? [String: Any] else { return nil }

        let coreBuilds: [(itemIds: [Int], play: Int, top4Rate: Double, avgPlace: Double)] =
            ((d["core_items"] as? [[String: Any]]) ?? []).prefix(4).compactMap { row in
                guard let ids = row["ids"] as? [Int], !ids.isEmpty else { return nil }
                let play = (row["play"] as? Int) ?? 0
                let win = (row["win"] as? Int) ?? 0
                let tp = (row["total_place"] as? Int) ?? (play * 4)
                guard play > 0 else { return nil }
                return (ids, play, Double(win) / Double(play), Double(tp) / Double(play))
            }

        let prismItems: [(itemId: Int, play: Int, top4Rate: Double, avgPlace: Double)] =
            ((d["prism_items"] as? [[String: Any]]) ?? []).prefix(6).compactMap { row in
                guard let id = (row["ids"] as? [Int])?.first else { return nil }
                let play = (row["play"] as? Int) ?? 0
                let win = (row["win"] as? Int) ?? 0
                let tp = (row["total_place"] as? Int) ?? (play * 4)
                guard play > 0 else { return nil }
                return (id, play, Double(win) / Double(play), Double(tp) / Double(play))
            }

        let boots: [(itemId: Int, play: Int, top4Rate: Double)] =
            ((d["boots"] as? [[String: Any]]) ?? []).prefix(3).compactMap { row in
                guard let id = (row["ids"] as? [Int])?.first else { return nil }
                let play = (row["play"] as? Int) ?? 0
                let win = (row["win"] as? Int) ?? 0
                guard play > 0 else { return nil }
                return (id, play, Double(win) / Double(play))
            }

        var augsByRarity: [AugmentRarity: [OPGGArenaAugmentStat]] = [:]
        for group in ((d["augment_group"] as? [[String: Any]]) ?? []) {
            let rInt = (group["rarity"] as? Int) ?? 1
            // OP.GG counts 1, 4 and 8 today and used to count 1, 2 and 3.
            let rarity: AugmentRarity = {
                switch rInt {
                case 3, 8: return .prismatic
                case 2, 4: return .gold
                default: return .silver
                }
            }()
            let items: [OPGGArenaAugmentStat] = ((group["augments"] as? [[String: Any]]) ?? []).compactMap { a in
                guard let aid = a["id"] as? Int, aid > 0 else { return nil }
                let play = (a["play"] as? Int) ?? 0
                let win = (a["win"] as? Int) ?? 0
                let first = (a["first_place"] as? Int) ?? 0
                let tp = (a["total_place"] as? Int) ?? (play * 4)
                let pick = (a["pick_rate"] as? Double) ?? 0
                guard play > 0 else { return nil }
                return OPGGArenaAugmentStat(
                    augmentId: aid,
                    rarity: rarity,
                    play: play,
                    wins: win,
                    firstPlaces: first,
                    totalPlace: tp,
                    pickRate: pick
                )
            }
            if !items.isEmpty {
                augsByRarity[rarity] = ((augsByRarity[rarity] ?? []) + items).sorted { $0.top4Rate > $1.top4Rate }
            }
        }

        let synergies: [OPGGArenaSynergyStat] = ((d["synergies"] as? [[String: Any]]) ?? []).prefix(10).compactMap { s in
            guard let cid = s["champion_id"] as? Int, cid > 0 else { return nil }
            let play = (s["play"] as? Int) ?? 0
            let win = (s["win"] as? Int) ?? 0
            let first = (s["first_place"] as? Int) ?? 0
            let tp = (s["total_place"] as? Int) ?? (play * 4)
            guard play > 0 else { return nil }
            return OPGGArenaSynergyStat(
                partnerChampionId: cid,
                play: play,
                wins: win,
                firstPlaces: first,
                totalPlace: tp
            )
        }

        return OPGGArenaChampionDetail(
            championId: championId,
            coreItemBuilds: coreBuilds,
            prismItems: prismItems,
            boots: boots,
            augmentsByRarity: augsByRarity,
            synergies: synergies
        )
    }

    /// Parses OP.GG's live ARAM: Mayhem tier list embedded JSON (`"champions":[{"key":"aatrox",...}]`).
    public static func parseAramMayhemTierListRSC(_ data: Data) -> [OPGGAramMayhemChampion] {
        guard let text = String(data: data, encoding: .utf8) else { return [] }

        // Extract patch version (e.g. "patch 16.23" or "/lol/16.23.1/")
        let patchStr: String = {
            if let r = mayhemTierPatchRegex,
               let m = r.firstMatch(in: text, range: NSRange(text.startIndex..., in: text)),
               let range = Range(m.range(at: 1), in: text) {
                return displayPatch(String(text[range]))
            }
            return ""
        }()

        // Find `"champions":[{...}]` array containing `"champion_id"`
        guard let markerRange = text.range(of: "\"champions\":[{\"key\":") else { return [] }
        let startIdx = text.index(markerRange.lowerBound, offsetBy: "\"champions\":".count)
        var depth = 0
        var inString = false
        var escaped = false
        var endIdx: String.Index?

        var idx = startIdx
        while idx < text.endIndex {
            let ch = text[idx]
            if inString {
                if escaped { escaped = false }
                else if ch == "\\" { escaped = true }
                else if ch == "\"" { inString = false }
            } else {
                if ch == "\"" { inString = true }
                else if ch == "[" { depth += 1 }
                else if ch == "]" {
                    depth -= 1
                    if depth == 0 {
                        endIdx = text.index(after: idx)
                        break
                    }
                }
            }
            idx = text.index(after: idx)
        }

        guard let endIdx,
              let jsonData = String(text[startIdx..<endIdx]).data(using: .utf8),
              let arr = try? JSONSerialization.jsonObject(with: jsonData) as? [[String: Any]] else {
            return []
        }

        var results: [OPGGAramMayhemChampion] = []
        for item in arr {
            let cid = (item["champion_id"] as? Int) ?? (item["id"] as? Int) ?? 0
            guard cid > 0, cid < 10000 else { continue }
            let key = (item["key"] as? String) ?? ""
            let name = (item["name"] as? String) ?? key.capitalized
            let tier = (item["tier"] as? Int) ?? 3
            let rank = (item["rank"] as? Int) ?? 999
            results.append(OPGGAramMayhemChampion(
                championId: cid,
                key: key,
                name: name,
                tier: tier,
                rank: rank,
                patch: patchStr
            ))
        }

        return results.sorted { lhs, rhs in
            if lhs.tier != rhs.tier { return lhs.tier < rhs.tier }
            if lhs.rank != rhs.rank { return lhs.rank < rhs.rank }
            return lhs.name < rhs.name
        }
    }

    /// Parses OP.GG's live ARAM: Mayhem champion build RSC page (`augments`, `core_items`, `boots`, `spells`).
    public static func parseAramMayhemDetailRSC(_ data: Data, championId: Int, key: String) -> OPGGAramMayhemDetail? {
        guard let text = String(data: data, encoding: .utf8), !text.isEmpty else { return nil }

        let patchStr: String = {
            if let r = mayhemDetailPatchRegex,
               let m = r.firstMatch(in: text, range: NSRange(text.startIndex..., in: text)),
               let range = Range(m.range(at: 1), in: text) {
                return displayPatch(String(text[range]))
            }
            return ""
        }()

        // 1) Parse recommended ARAM: Mayhem augments
        var augments: [OPGGAramMayhemAugmentPick] = []
        var seenAugIds: Set<Int> = []
        if let regex = mayhemAugmentRegex {
            let nsRange = NSRange(text.startIndex..., in: text)
            for match in regex.matches(in: text, range: nsRange) {
                guard let idR = Range(match.range(at: 1), in: text),
                      let srcR = Range(match.range(at: 2), in: text),
                      let altR = Range(match.range(at: 3), in: text),
                      let aid = Int(text[idR]),
                      seenAugIds.insert(aid).inserted else { continue }
                let src = String(text[srcR])
                let alt = String(text[altR])
                // Inspect the 700 chars following the match for tier SVG fill color (#FF9BD2 = S/Prismatic tier, #EB9C00 = A tier)
                let afterStart = match.range.upperBound
                let afterEnd = min(text.utf16.count, afterStart + 700)
                let afterSlice: String = {
                    if let r = Range(NSRange(location: afterStart, length: max(afterEnd - afterStart, 0)), in: text) {
                        return String(text[r])
                    }
                    return ""
                }()
                let badge: String
                if afterSlice.contains("#FF9BD2") || afterSlice.contains("#6B42DC") {
                    badge = "S"
                } else if afterSlice.contains("#EB9C00") {
                    badge = "A"
                } else {
                    badge = "B"
                }
                augments.append(OPGGAramMayhemAugmentPick(
                    augmentId: aid,
                    name: alt,
                    iconURLString: src,
                    tierBadge: badge
                ))
            }
        }

        // 2) Parse Core Item Builds (core_items_0..core_items_3)
        var coreBuilds: [[Int]] = []
        for idx in 0..<4 {
            guard let rowStart = text.range(of: "\"core_items_\(idx)\"") else { continue }
            let sliceEnd = text.index(rowStart.upperBound, offsetBy: 2600, limitedBy: text.endIndex) ?? text.endIndex
            let stopMarkers = ["\"core_items_\(idx + 1)\"", "\"boots_0\"", "\"starter_items_0\"", "\"spell_0\""]
            let nextRowStart = stopMarkers
                .compactMap { text.range(of: $0, range: rowStart.upperBound..<sliceEnd)?.lowerBound }
                .min() ?? sliceEnd
            let slice = String(text[rowStart.upperBound..<nextRowStart])
            var itemIds: [Int] = []
            if let r = mayhemItemRegex {
                for m in r.matches(in: slice, range: NSRange(slice.startIndex..., in: slice)) {
                    if let mr = Range(m.range(at: 1), in: slice), let iid = Int(slice[mr]), !itemIds.contains(iid) {
                        itemIds.append(iid)
                    }
                }
            }
            if !itemIds.isEmpty { coreBuilds.append(Array(itemIds.prefix(4))) }
        }

        // 3) Parse Boots (boots_0..boots_2)
        var boots: [Int] = []
        for idx in 0..<3 {
            guard let rowStart = text.range(of: "\"boots_\(idx)\"") else { continue }
            let sliceEnd = text.index(rowStart.upperBound, offsetBy: 600, limitedBy: text.endIndex) ?? text.endIndex
            let slice = String(text[rowStart.upperBound..<sliceEnd])
            if let r = mayhemItemRegex,
               let m = r.firstMatch(in: slice, range: NSRange(slice.startIndex..., in: slice)),
               let mr = Range(m.range(at: 1), in: slice),
               let iid = Int(slice[mr]), !boots.contains(iid) {
                boots.append(iid)
            }
        }

        // 4) Parse Summoner Spells (spell_0, spell_1)
        var spells: [Int] = []
        if let r = mayhemSpellRegex {
            for m in r.matches(in: text, range: NSRange(text.startIndex..., in: text)) {
                if let mr = Range(m.range(at: 1), in: text), let sid = Int(text[mr]), !spells.contains(sid) {
                    spells.append(sid)
                    if spells.count >= 2 { break }
                }
            }
        }

        if augments.isEmpty && coreBuilds.isEmpty && boots.isEmpty { return nil }
        return OPGGAramMayhemDetail(
            championId: championId,
            key: key,
            patch: patchStr,
            augments: augments,
            coreItemBuilds: coreBuilds,
            boots: boots,
            summonerSpells: spells
        )
    }

    /// Local zero-dependency Team Composition analyzer using CommunityDragon roles + OP.GG ARAM/Rift winrates.
    public static func evaluateTeamComp(
        championIds: [Int],
        championsById: [Int: ChampionSummary],
        opggWinRateById: [Int: Double] = [:]
    ) -> TeamCompEvaluation {
        guard !championIds.isEmpty else {
            return TeamCompEvaluation(adSharePct: 50, apSharePct: 50, tankSharePct: 0, lacks: [], avgWinRatePct: 50)
        }
        var adWeight = 0.0
        var apWeight = 0.0
        var tankCount = 0
        var hasMarksman = false
        var hasMage = false
        var hasSupport = false
        var wrSum = 0.0
        var wrCount = 0

        for cid in championIds {
            let roles = (championsById[cid]?.roles ?? []).map { $0.lowercased() }
            if roles.contains("marksman") { adWeight += 1.2; hasMarksman = true }
            if roles.contains("fighter") || roles.contains("assassin") { adWeight += 0.9 }
            if roles.contains("mage") { apWeight += 1.2; hasMage = true }
            if roles.contains("support") { apWeight += 0.5; hasSupport = true }
            if roles.contains("tank") { tankCount += 1; adWeight += 0.3; apWeight += 0.3 }
            if roles.isEmpty { adWeight += 0.5; apWeight += 0.5 }

            if let wr = opggWinRateById[cid], wr > 0 {
                wrSum += wr * 100.0
                wrCount += 1
            }
        }

        let totalDmg = max(adWeight + apWeight, 0.1)
        let adPct = (adWeight / totalDmg) * 100.0
        let apPct = (apWeight / totalDmg) * 100.0
        let tankPct = Double(tankCount) / Double(championIds.count) * 100.0

        var lacks: [String] = []
        if tankCount == 0 && championIds.count >= 4 { lacks.append("Frontline") }
        if adPct < 24 && !hasMarksman && championIds.count >= 4 { lacks.append("AD Damage") }
        if apPct < 24 && !hasMage && championIds.count >= 4 { lacks.append("AP Damage") }
        if !hasSupport && tankCount == 0 && championIds.count >= 5 { lacks.append("Peel / Utility") }

        return TeamCompEvaluation(
            adSharePct: adPct,
            apSharePct: apPct,
            tankSharePct: tankPct,
            lacks: lacks,
            avgWinRatePct: wrCount > 0 ? (wrSum / Double(wrCount)) : 50.0
        )
    }

    // MARK: - Draft Comp Hole & Bench Fix-It Recommender

    private static let apBruiserOrAssassinAliases: Set<String> = [
        "akali", "amumu", "aurora", "chogath", "diana", "ekko", "elise", "evelynn",
        "fizz", "galio", "gragas", "gwen", "hwei", "katarina", "kayle", "kennen",
        "lillia", "malphite", "maokai", "mel", "mordekaiser", "nidalee", "nunu",
        "rumble", "sejuani", "shyvana", "singed", "swain", "sylas", "vladimir", "zac"
    ]

    private static let adOverrideAliases: Set<String> = [
        "ashe", "corki", "ezreal", "jayce", "pantheon", "pyke", "quinn",
        "senna", "smolder", "tristana", "varus"
    ]

    private static let frontlineFighterAliases: Set<String> = [
        "aatrox", "ambessa", "briar", "camille", "darius", "drmundo", "garen",
        "gnar", "hecarim", "illaoi", "irelia", "jarvaniv", "jax", "kled", "ksante",
        "leesin", "monkeyking", "mordekaiser", "nasus", "olaf", "renekton", "riven",
        "sett", "skarner", "trundle", "udyr", "urgot", "vi", "volibear", "warwick",
        "xinzhao", "yorick"
    ]

    private static let engageAliases: Set<String> = [
        "alistar", "amumu", "blitzcrank", "briar", "camille", "diana", "galio",
        "gnar", "gragas", "hecarim", "jarvaniv", "kennen", "kled", "leona",
        "lissandra", "malphite", "maokai", "monkeyking", "nautilus", "neeko",
        "nocturne", "ornn", "pantheon", "poppy", "pyke", "rakan", "rammus", "rell",
        "sejuani", "sett", "shen", "sion", "skarner", "thresh", "vi", "volibear", "zac"
    ]

    private static let highCCAliases: Set<String> = [
        "alistar", "amumu", "anivia", "annie", "ashe", "bard", "blitzcrank", "braum",
        "briar", "cassiopeia", "chogath", "fiddlesticks", "galio", "gnar", "gragas",
        "hecarim", "hwei", "irelia", "janna", "jarvaniv", "kennen", "leona",
        "lissandra", "lulu", "lux", "malphite", "malzahar", "maokai", "mordekaiser",
        "morgana", "nami", "nautilus", "neeko", "ornn", "pantheon", "poppy", "pyke",
        "qiyana", "rakan", "rammus", "rell", "renata", "riven", "sejuani",
        "seraphine", "sett", "shen", "singed", "sion", "skarner", "sona", "swain",
        "syndra", "tahmkench", "taliyah", "taric", "thresh", "twistedfate", "varus",
        "veigar", "velkoz", "vex", "vi", "warwick", "xayah", "xerath", "zac", "zoe", "zyra"
    ]

    private static let waveclearAliases: Set<String> = [
        "anivia", "aurelionsol", "azir", "brand", "caitlyn", "corki", "gangplank",
        "heimerdinger", "hwei", "irelia", "jinx", "karthus", "lux", "malzahar",
        "mel", "morgana", "orianna", "ryze", "seraphine", "sivir", "smolder",
        "syndra", "taliyah", "tristana", "twistedfate", "velkoz", "viktor",
        "xerath", "yasuo", "yone", "ziggs", "zyra"
    ]

    private static let healerAliases: Set<String> = [
        "aatrox", "alistar", "briar", "darius", "drmundo", "fiddlesticks", "gwen",
        "hecarim", "illaoi", "irelia", "karma", "kayn", "maokai", "milio", "nami",
        "nasus", "nidalee", "nilah", "olaf", "renekton", "samira", "senna",
        "seraphine", "sona", "soraka", "swain", "sylas", "taric", "trundle",
        "vladimir", "volibear", "warwick", "yuumi", "zac"
    ]

    private static let hpStackerAliases: Set<String> = [
        "chogath", "drmundo", "ksante", "maokai", "ornn", "sejuani", "sett",
        "sion", "skarner", "swain", "tahmkench", "vladimir", "volibear", "zac"
    ]

    private struct ChampionProfileTraits {
        let ad: Double
        let ap: Double
        let tank: Double
        let engage: Double
        let cc: Double
        let waveclear: Double
        let isHealer: Bool
        let isHPStacker: Bool
        let isPureAP: Bool
        let isPureTank: Bool
    }

    private static func normalizedKey(_ summary: ChampionSummary?) -> String {
        guard let summary else { return "" }
        let raw = summary.alias.isEmpty ? summary.name : summary.alias
        return raw.lowercased().filter { $0.isLetter || $0.isNumber }
    }

    private static func traits(for championId: Int, championsById: [Int: ChampionSummary]) -> ChampionProfileTraits {
        let summary = championsById[championId]
        let roles = Set((summary?.roles ?? []).map { $0.lowercased() })
        let key = normalizedKey(summary)

        var ad = 0.0
        var ap = 0.0
        if roles.contains("marksman") { ad += 1.25 }
        if roles.contains("fighter") {
            if apBruiserOrAssassinAliases.contains(key) { ap += 0.95; ad += 0.2 } else { ad += 0.95 }
        }
        if roles.contains("assassin") {
            if apBruiserOrAssassinAliases.contains(key) { ap += 1.1 } else { ad += 1.1 }
        }
        if roles.contains("mage") {
            if adOverrideAliases.contains(key) { ad += 1.0 } else { ap += 1.25 }
        }
        if roles.contains("support") {
            if adOverrideAliases.contains(key) { ad += 0.7 } else { ap += 0.65 }
        }
        if roles.contains("tank") {
            if apBruiserOrAssassinAliases.contains(key) { ap += 0.45; ad += 0.15 } else { ad += 0.35; ap += 0.25 }
        }
        if ad == 0 && ap == 0 {
            ad = 0.5; ap = 0.5
        }

        let isPureTank = roles.contains("tank")
        let tank: Double = isPureTank ? 1.0 : (frontlineFighterAliases.contains(key) ? 0.55 : 0.0)
        let engage: Double = engageAliases.contains(key) ? 1.0 : (isPureTank ? 0.7 : (roles.contains("fighter") ? 0.3 : 0.0))
        let cc: Double = highCCAliases.contains(key) ? 1.0 : (isPureTank || roles.contains("support") ? 0.7 : (roles.contains("mage") ? 0.45 : 0.15))
        let waveclear: Double = waveclearAliases.contains(key) ? 1.0 : (roles.contains("mage") || roles.contains("marksman") ? 0.65 : 0.2)

        return ChampionProfileTraits(
            ad: ad,
            ap: ap,
            tank: tank,
            engage: engage,
            cc: cc,
            waveclear: waveclear,
            isHealer: healerAliases.contains(key),
            isHPStacker: hpStackerAliases.contains(key),
            isPureAP: ap > ad * 1.4 && ap >= 0.9,
            isPureTank: isPureTank || tank >= 0.85
        )
    }

    /// Evaluates AD/AP/Tank/Engage/CC/Waveclear coverage for a draft team and surfaces comp holes.
    public static func evaluateDraftCompCoverage(
        championIds: [Int],
        championsById: [Int: ChampionSummary]
    ) -> DraftCompCoverage {
        let validIds = championIds.filter { $0 > 0 }
        guard !validIds.isEmpty else { return .empty }

        var sumAD = 0.0
        var sumAP = 0.0
        var sumTank = 0.0
        var sumEngage = 0.0
        var sumCC = 0.0
        var sumWaveclear = 0.0

        for cid in validIds {
            let t = traits(for: cid, championsById: championsById)
            sumAD += t.ad
            sumAP += t.ap
            sumTank += t.tank
            sumEngage += t.engage
            sumCC += t.cc
            sumWaveclear += t.waveclear
        }

        let count = Double(validIds.count)
        let dmgTotal = max(sumAD + sumAP, 0.01)
        let adShare = (sumAD / dmgTotal) * 100.0
        let apShare = (sumAP / dmgTotal) * 100.0

        let adScore = min(max(sumAD / max(count * 0.55, 1.0), 0.0), 1.0)
        let apScore = min(max(sumAP / max(count * 0.55, 1.0), 0.0), 1.0)
        let tankScore = min(max(sumTank / 1.4, 0.0), 1.0)
        let engageScore = min(max(sumEngage / 1.5, 0.0), 1.0)
        let ccScore = min(max(sumCC / max(count * 0.55, 1.5), 0.0), 1.0)
        let waveclearScore = min(max(sumWaveclear / max(count * 0.55, 1.5), 0.0), 1.0)
        let tankSharePct = min((sumTank / count) * 100.0, 100.0)

        var holes: [CompHoleTag] = []
        if validIds.count >= 3 {
            if sumTank < 0.85 { holes.append(.needsFrontline) }
            if adShare < 22.0 { holes.append(.allAP) }
            if apShare < 22.0 { holes.append(.allAD) }
            if ccScore < 0.36 { holes.append(.lowCC) }
        }
        if validIds.count >= 4 {
            if engageScore < 0.34 { holes.append(.lowEngage) }
            if waveclearScore < 0.36 { holes.append(.lowWaveclear) }
        }

        let summary: String = {
            if holes.isEmpty { return "Balanced Draft" }
            return holes.prefix(2).map(\.rawValue).joined(separator: " · ")
        }()

        return DraftCompCoverage(
            adScore: adScore,
            apScore: apScore,
            tankScore: tankScore,
            engageScore: engageScore,
            ccScore: ccScore,
            waveclearScore: waveclearScore,
            adSharePct: adShare,
            apSharePct: apShare,
            tankSharePct: tankSharePct,
            holes: holes,
            summaryLabel: summary
        )
    }

    /// Scores each bench champion by how effectively swapping into it fixes the team's comp holes.
    public static func recommendBenchFixes(
        myTeamChampionIds: [Int],
        localChampionId: Int,
        benchChampionIds: [Int],
        championsById: [Int: ChampionSummary]
    ) -> [BenchFixRecommendation] {
        let validTeam = myTeamChampionIds.filter { $0 > 0 }
        let baseline = evaluateDraftCompCoverage(championIds: validTeam, championsById: championsById)
        guard !baseline.holes.isEmpty else {
            return benchChampionIds.map { cid in
                BenchFixRecommendation(championId: cid, fixScore: 0, fixesHoles: [], reasonBadge: "", isStrongFix: false)
            }
        }

        let baselineHoles = Set(baseline.holes)
        return benchChampionIds.map { candidateId in
            var simulatedTeam = validTeam
            if let idx = simulatedTeam.firstIndex(of: localChampionId) {
                simulatedTeam[idx] = candidateId
            } else {
                simulatedTeam.append(candidateId)
            }

            let next = evaluateDraftCompCoverage(championIds: simulatedTeam, championsById: championsById)
            let nextHoles = Set(next.holes)
            let resolved = baseline.holes.filter { !nextHoles.contains($0) }

            let candidateTraits = traits(for: candidateId, championsById: championsById)
            var score = Double(resolved.count) * 32.0

            if baselineHoles.contains(.needsFrontline) { score += candidateTraits.tank * 36.0 }
            if baselineHoles.contains(.allAP) { score += max(next.adSharePct - baseline.adSharePct, 0) * 1.1 }
            if baselineHoles.contains(.allAD) { score += max(next.apSharePct - baseline.apSharePct, 0) * 1.1 }
            if baselineHoles.contains(.lowCC) { score += candidateTraits.cc * 24.0 }
            if baselineHoles.contains(.lowEngage) { score += candidateTraits.engage * 20.0 }
            if baselineHoles.contains(.lowWaveclear) { score += candidateTraits.waveclear * 18.0 }

            // Penalize if the swap creates a brand-new major hole
            let introduced = nextHoles.subtracting(baselineHoles)
            score -= Double(introduced.count) * 20.0
            let clamped = min(max(score, 0.0), 100.0)

            var fixes = resolved
            if fixes.isEmpty && clamped >= 35 {
                if baselineHoles.contains(.needsFrontline) && candidateTraits.tank >= 0.55 {
                    fixes.append(.needsFrontline)
                }
                if baselineHoles.contains(.allAP) && candidateTraits.ad > candidateTraits.ap {
                    fixes.append(.allAP)
                }
                if baselineHoles.contains(.allAD) && candidateTraits.ap > candidateTraits.ad {
                    fixes.append(.allAD)
                }
                if baselineHoles.contains(.lowCC) && candidateTraits.cc >= 0.7 {
                    fixes.append(.lowCC)
                }
            }

            let tagLabels: [String] = fixes.prefix(2).map { hole in
                switch hole {
                case .needsFrontline: return "FRONTLINE"
                case .allAP: return "AD DMG"
                case .allAD: return "AP DMG"
                case .lowCC: return "CC"
                case .lowEngage: return "ENGAGE"
                case .lowWaveclear: return "WAVECLEAR"
                }
            }
            let badge = tagLabels.isEmpty ? "" : "FIXES COMP · \(tagLabels.joined(separator: " + "))"
            let strong = clamped >= 50.0 && !fixes.isEmpty

            return BenchFixRecommendation(
                championId: candidateId,
                fixScore: clamped,
                fixesHoles: fixes,
                reasonBadge: badge,
                isStrongFix: strong
            )
        }.sorted { lhs, rhs in
            if abs(lhs.fixScore - rhs.fixScore) > 0.1 { return lhs.fixScore > rhs.fixScore }
            return lhs.championId < rhs.championId
        }
    }

    public static func recommendBenchFixesById(
        myTeamChampionIds: [Int],
        localChampionId: Int,
        benchChampionIds: [Int],
        championsById: [Int: ChampionSummary]
    ) -> [Int: BenchFixRecommendation] {
        let list = recommendBenchFixes(
            myTeamChampionIds: myTeamChampionIds,
            localChampionId: localChampionId,
            benchChampionIds: benchChampionIds,
            championsById: championsById
        )
        return Dictionary(list.map { ($0.championId, $0) }, uniquingKeysWith: { first, _ in first })
    }

    // MARK: - Live Enemy Counter-Item Advisor

    /// Analyzes the enemy squad's classes and traits during live gameplay and emits actionable counter-item reminders.
    public static func adviseEnemyCounters(
        enemyChampionIds: [Int],
        championsById: [Int: ChampionSummary]
    ) -> [LiveCounterAdvice] {
        let validIds = enemyChampionIds.filter { $0 > 0 }
        guard !validIds.isEmpty else { return [] }

        func nameFor(_ cid: Int) -> String {
            championsById[cid]?.name ?? "#\(cid)"
        }

        var healers: [(Int, String)] = []
        var apThreats: [(Int, String)] = []
        var armorTanks: [(Int, String)] = []
        var ccThreats: [(Int, String)] = []
        var hpStackers: [(Int, String)] = []

        for cid in validIds {
            let t = traits(for: cid, championsById: championsById)
            let name = nameFor(cid)
            if t.isHealer { healers.append((cid, name)) }
            if t.isPureAP { apThreats.append((cid, name)) }
            if t.isPureTank { armorTanks.append((cid, name)) }
            if t.cc >= 0.85 { ccThreats.append((cid, name)) }
            if t.isHPStacker || t.isPureTank { hpStackers.append((cid, name)) }
        }

        var advice: [LiveCounterAdvice] = []

        if !healers.isEmpty {
            advice.append(LiveCounterAdvice(
                kind: .grievousWounds,
                title: CounterAdviceKind.grievousWounds.rawValue,
                itemExamples: "Oblivion Orb · Executioner's · Bramble Vest",
                reason: healers.count >= 2 ? "Multiple high-sustain threats" : "Key enemy healing threat",
                triggerChampionIds: healers.map(\.0),
                triggerChampionNames: healers.map(\.1),
                priority: healers.count >= 2 ? 1 : 2
            ))
        }

        if apThreats.count >= 2 {
            advice.append(LiveCounterAdvice(
                kind: .magicResist,
                title: CounterAdviceKind.magicResist.rawValue,
                itemExamples: "Kaenic Rookern · Force of Nature · Maw · Banshee's",
                reason: "\(apThreats.count) heavy AP damage sources",
                triggerChampionIds: apThreats.map(\.0),
                triggerChampionNames: apThreats.map(\.1),
                priority: apThreats.count >= 3 ? 1 : 2
            ))
        }

        if !armorTanks.isEmpty {
            advice.append(LiveCounterAdvice(
                kind: .armorPen,
                title: CounterAdviceKind.armorPen.rawValue,
                itemExamples: "Lord Dominik's · Mortal Reminder · Serylda's · Void Staff",
                reason: armorTanks.count >= 2 ? "Multi-tank frontline stacking armor" : "Primary tank frontline",
                triggerChampionIds: armorTanks.map(\.0),
                triggerChampionNames: armorTanks.map(\.1),
                priority: armorTanks.count >= 2 ? 1 : 2
            ))
        }

        if ccThreats.count >= 2 {
            advice.append(LiveCounterAdvice(
                kind: .tenacityOrQSS,
                title: CounterAdviceKind.tenacityOrQSS.rawValue,
                itemExamples: "Mercury's Treads · Sterak's · QSS / Mercurial",
                reason: "\(ccThreats.count) hard crowd-control lockdown threats",
                triggerChampionIds: ccThreats.map(\.0),
                triggerChampionNames: ccThreats.map(\.1),
                priority: ccThreats.count >= 3 ? 1 : 2
            ))
        }

        if hpStackers.count >= 2 {
            advice.append(LiveCounterAdvice(
                kind: .hpShred,
                title: CounterAdviceKind.hpShred.rawValue,
                itemExamples: "Liandry's Torment · Blade of the Ruined King · Eclipse",
                reason: "\(hpStackers.count) high-HP frontline / bruiser targets",
                triggerChampionIds: hpStackers.map(\.0),
                triggerChampionNames: hpStackers.map(\.1),
                priority: hpStackers.count >= 3 ? 1 : 2
            ))
        }

        return advice.sorted { lhs, rhs in
            if lhs.priority != rhs.priority { return lhs.priority < rhs.priority }
            return lhs.triggerChampionIds.count > rhs.triggerChampionIds.count
        }
    }

    public static func itemIconURL(itemId: Int, ddragonVersion: String = "16.23.1") -> URL? {
        guard itemId > 0 else { return nil }
        return URL(string: "https://opgg-static.akamaized.net/meta/images/lol/\(ddragonVersion)/item/\(itemId).png")
    }

    public static func spellIconURL(spellId: Int, ddragonVersion: String = "16.23.1") -> URL? {
        let name: String
        switch spellId {
        case 1: name = "SummonerBoost"
        case 3: name = "SummonerExhaust"
        case 4: name = "SummonerFlash"
        case 6: name = "SummonerHaste"
        case 7: name = "SummonerHeal"
        case 11: name = "SummonerSmite"
        case 12: name = "SummonerTeleport"
        case 13: name = "SummonerMana"
        case 14: name = "SummonerDot"
        case 21: name = "SummonerBarrier"
        case 32: name = "SummonerSnowball"
        default: return nil
        }
        return URL(string: "https://opgg-static.akamaized.net/meta/images/lol/\(ddragonVersion)/spell/\(name).png")
    }
}
