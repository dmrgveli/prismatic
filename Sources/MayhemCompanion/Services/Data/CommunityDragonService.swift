import Foundation

public struct StaticDataBundle: Sendable {
    public let championsById: [Int: ChampionSummary]
    public let championsByNameLower: [String: ChampionSummary]
    public let aramBalancesByNameLower: [String: AramBalanceModifier]
    public let aramBalanceById: [Int: AramBalanceModifier]
    public let augmentsById: [Int: MayhemAugment]
    public let titleCatalog: [ChallengeTitleCatalogEntry]
    public let lastUpdated: Date

    public init(
        championsById: [Int: ChampionSummary],
        championsByNameLower: [String: ChampionSummary],
        aramBalancesByNameLower: [String: AramBalanceModifier],
        augmentsById: [Int: MayhemAugment],
        titleCatalog: [ChallengeTitleCatalogEntry],
        lastUpdated: Date
    ) {
        self.championsById = championsById
        self.championsByNameLower = championsByNameLower
        self.aramBalancesByNameLower = aramBalancesByNameLower
        var byId: [Int: AramBalanceModifier] = [:]
        byId.reserveCapacity(championsById.count)
        for (cid, champ) in championsById {
            if let mod = aramBalancesByNameLower[champ.name.lowercased()]
                ?? aramBalancesByNameLower[champ.alias.lowercased()] {
                byId[cid] = mod
            }
        }
        self.aramBalanceById = byId
        self.augmentsById = augmentsById
        self.titleCatalog = titleCatalog
        self.lastUpdated = lastUpdated
    }

    public static let empty = StaticDataBundle(
        championsById: [:],
        championsByNameLower: [:],
        aramBalancesByNameLower: [:],
        augmentsById: [:],
        titleCatalog: [],
        lastUpdated: .distantPast
    )

    public var allChampionsSorted: [ChampionSummary] {
        championsById.values
            .filter { $0.id > 0 }
            .sorted { $0.name < $1.name }
    }

    public var allAugmentsSorted: [MayhemAugment] {
        augmentsById.values.sorted { lhs, rhs in
            if lhs.rarity != rhs.rarity {
                let order: [AugmentRarity] = [.prismatic, .gold, .silver]
                return (order.firstIndex(of: lhs.rarity) ?? 9) < (order.firstIndex(of: rhs.rarity) ?? 9)
            }
            return (lhs.name, lhs.id) < (rhs.name, rhs.id)
        }
    }

    /// Mayhem counts its augments from 1001, the Arena from 1. Most exist in both with other numbers.
    public var mayhemAugmentsSorted: [MayhemAugment] {
        let own = namedArenaAugmentsSorted.filter { $0.id > 1000 }
        return own.isEmpty ? namedArenaAugmentsSorted : own
    }

    /// Augments that came to both modes at once are filed under Mayhem only. The Arena gets those that somebody had there.
    public func arenaAugmentsSorted(seen: Set<Int>) -> [MayhemAugment] {
        let own = namedArenaAugmentsSorted.filter { $0.id < 1000 || seen.contains($0.id) }
        return own.isEmpty ? namedArenaAugmentsSorted : own
    }

    /// Cleanly filtered Arena augments: excludes Riot internal/placeholder dev rows with missing localized names.
    public var namedArenaAugmentsSorted: [MayhemAugment] {
        allAugmentsSorted.filter { aug in
            let n = aug.name.trimmingCharacters(in: .whitespacesAndNewlines)
            guard n.contains(where: \.isLetter) else { return false }
            guard !n.hasPrefix("Augment #"), !n.contains("(#") else { return false }
            guard !n.lowercased().contains("genericabilityaugment") else { return false }
            guard !n.lowercased().hasPrefix("cherry_"), !n.lowercased().hasPrefix("kiwi_") else { return false }
            return true
        }
    }

    public func balance(for championId: Int) -> AramBalanceModifier? {
        if let cached = aramBalanceById[championId] {
            return cached
        }
        guard let champ = championsById[championId] else { return nil }
        return aramBalancesByNameLower[champ.name.lowercased()]
            ?? aramBalancesByNameLower[champ.alias.lowercased()]
    }
}

public actor CommunityDragonService {
    private static let wikiDescRegex = try? NSRegularExpression(
        pattern: #"\["([^"]+)"\]\s*=\s*\{[^}]*?\["description"\]\s*=\s*"((?:\\.|[^"\\])*)"#,
        options: [.dotMatchesLineSeparators]
    )
    private static let wikiTemplateRegex = try? NSRegularExpression(pattern: #"\{\{([^{}|]+)\|([^{}]+)\}\}"#)
    private static let wikiLinkLabelRegex = try? NSRegularExpression(pattern: #"\[\[[^\]]*\|([^\]]+)\]\]"#)
    private static let wikiLinkPlainRegex = try? NSRegularExpression(pattern: #"\[\[([^\]]+)\]\]"#)
    private static let htmlTagRegex = try? NSRegularExpression(pattern: #"<[^>]+>"#)
    private static let templateVarRegex = try? NSRegularExpression(pattern: #"@[^@]+@"#)
    private static let multiSpaceRegex = try? NSRegularExpression(pattern: #"\s+"#)
    private static let valueGaps: [(String, String)] = [
        (#"\bYour • "#, "Your chosen Ability "),
        (#"\b([Ff]or|[Aa]fter|[Ee]very|[Oo]ver|[Ww]ithin) • (second|minute|round)s?\b"#, "$1 a few $2s"),
        (#"\b(equal to|for|by) [-+]?•%? of\b"#, "$1 part of"),
        (#"\s+(?:by|to|for|for an? \w+) [-+]?•%?(?: max [Hh]ealth)?(?=\s*[.,;]|\s+over\b|$)"#, ""),
        (#"[-+]?•%?\s*"#, "")
    ]
    private static let sharedDecoder = JSONDecoder()
    private static let sharedEncoder = JSONEncoder()

    private let session: URLSession
    private let cacheDirectory: URL

    private let championsURL = URL(string: "https://raw.communitydragon.org/latest/plugins/rcp-be-lol-game-data/global/default/v1/champion-summary.json")!
    private let arenaAugmentsURL = URL(string: "https://raw.communitydragon.org/latest/cdragon/arena/en_us.json")!
    private let wikiMayhemAugmentsURL = URL(string: "https://wiki.leagueoflegends.com/en-us/api.php?action=query&titles=Module:MayhemAugmentData/data&prop=revisions&rvprop=content&format=json")!

    public static func rankedTierIconURL(tier: String) -> URL? {
        let lower = tier.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        let valid: Set<String> = ["iron", "bronze", "silver", "gold", "platinum", "emerald", "diamond", "master", "grandmaster", "challenger"]
        guard valid.contains(lower) else { return nil }
        return URL(string: "https://raw.communitydragon.org/latest/plugins/rcp-fe-lol-shared-components/global/default/images/\(lower).png")
    }
    private let cherryAugmentsURL = URL(string: "https://raw.communitydragon.org/latest/plugins/rcp-be-lol-game-data/global/default/v1/cherry-augments.json")!
    private let challengesCatalogURL = URL(string: "https://raw.communitydragon.org/latest/plugins/rcp-be-lol-game-data/global/default/v1/challenges.json")!
    private let wikiAramBalanceURL = URL(string: "https://wiki.leagueoflegends.com/en-us/api.php?action=query&prop=revisions&titles=Module:ChampionData/data&rvslots=main&rvprop=content&format=json")!
    private var skinsCache: [Int: [ChampionSkinInfo]] = [:]
    private var abilityIconCache: [Int: [URL]] = [:]

    public init() {
        let config = URLSessionConfiguration.default
        config.timeoutIntervalForRequest = 15
        config.timeoutIntervalForResource = 30
        self.session = URLSession(configuration: config)

        let appSupport = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
            ?? URL(fileURLWithPath: NSTemporaryDirectory())
        let dir = appSupport.appendingPathComponent("MayhemCompanion/cache", isDirectory: true)
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        self.cacheDirectory = dir
    }

    public func loadCachedOrFetch(forceRefresh: Bool = false) async -> StaticDataBundle {
        async let championsTask = fetchChampions(forceRefresh: forceRefresh)
        async let augmentsTask = fetchAugments(forceRefresh: forceRefresh)
        async let balancesTask = fetchAramBalances(forceRefresh: forceRefresh)
        async let titlesTask = fetchChallengeTitleCatalog(forceRefresh: forceRefresh)

        let rawChampions = await championsTask
        let champions = Self.filterPlayableChampions(rawChampions)
        let augments = await augmentsTask
        let balances = await balancesTask
        let titleCatalog = await titlesTask

        var byId: [Int: ChampionSummary] = [:]
        var byName: [String: ChampionSummary] = [:]
        for champ in champions {
            byId[champ.id] = champ
            byName[champ.name.lowercased()] = champ
            byName[champ.alias.lowercased()] = champ
        }

        var augById: [Int: MayhemAugment] = [:]
        for aug in augments {
            augById[aug.id] = aug
        }

        return StaticDataBundle(
            championsById: byId,
            championsByNameLower: byName,
            aramBalancesByNameLower: balances,
            augmentsById: augById,
            titleCatalog: titleCatalog,
            lastUpdated: Date()
        )
    }

    /// Filters out Swarm/Strawberry, Doom Bot, Tutorial, and Classic/Event duplicate entries
    /// from CommunityDragon's `champion-summary.json`, keeping only unique standard champions.
    public static func filterPlayableChampions(_ raw: [ChampionSummary]) -> [ChampionSummary] {
        let excludedAliasMarkers = ["strawberry", "ruby", "doombot", "practicetool", "tutorial", "bot_"]
        let sorted = raw
            .filter { champ in
                guard champ.id > 0 && champ.id < 1000 else { return false }
                let aliasLower = champ.alias.lowercased()
                let nameLower = champ.name.lowercased()
                guard !nameLower.isEmpty && nameLower != "none" else { return false }
                for marker in excludedAliasMarkers where aliasLower.contains(marker) {
                    return false
                }
                return true
            }
            .sorted { $0.id < $1.id }

        var seenNames: Set<String> = []
        var unique: [ChampionSummary] = []
        for champ in sorted {
            let key = champ.name.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
            if seenNames.insert(key).inserted {
                unique.append(champ)
            }
        }
        return unique
    }

    // MARK: - Champions

    private func fetchChampions(forceRefresh: Bool) async -> [ChampionSummary] {
        let cacheFile = cacheDirectory.appendingPathComponent("champions.json")
        if !forceRefresh, let cached = readCache(cacheFile, maxAge: 86400),
           let decoded = try? JSONDecoder().decode([ChampionSummary].self, from: cached) {
            return decoded
        }

        do {
            let (data, _) = try await session.data(from: championsURL)
            let decoded = try JSONDecoder().decode([ChampionSummary].self, from: data)
            try? data.write(to: cacheFile, options: .atomic)
            return decoded
        } catch {
            if let cached = try? Data(contentsOf: cacheFile),
               let decoded = try? JSONDecoder().decode([ChampionSummary].self, from: cached) {
                return decoded
            }
            return []
        }
    }

    // MARK: - Augments (Merges cherry-augments.json + arena/en_us.json + kiwi-augments.json)

    private func fetchAugments(forceRefresh: Bool) async -> [MayhemAugment] {
        await loadAugments(forceRefresh: forceRefresh).map { augment in
            let text = Self.cleanGameMarkup(augment.description)
            return text == augment.description ? augment : MayhemAugment(id: augment.id, name: augment.name, description: text, rarity: augment.rarity, iconPath: augment.iconPath)
        }
    }

    private func loadAugments(forceRefresh: Bool) async -> [MayhemAugment] {
        let cacheFile = cacheDirectory.appendingPathComponent("augments_v7.json")
        if !forceRefresh, let cached = readCache(cacheFile, maxAge: 43200),
           let decoded = try? JSONDecoder().decode([MayhemAugment].self, from: cached),
           !decoded.isEmpty {
            return decoded
        }

        var mergedById: [Int: MayhemAugment] = [:]
        var descByNormalizedName: [String: String] = [:]

        let kiwiURLs = [
            URL(string: "https://raw.communitydragon.org/latest/plugins/rcp-be-lol-game-data/global/default/v1/kiwi-augments.json")!,
            URL(string: "https://raw.communitydragon.org/latest/cdragon/kiwi/en_us.json")!
        ]

        var wikiReq = URLRequest(url: wikiMayhemAugmentsURL)
        wikiReq.setValue("PrismaticCompanion/2.3 (macOS)", forHTTPHeaderField: "User-Agent")

        async let wikiFetch = try? session.data(for: wikiReq)
        async let arenaFetch = try? session.data(from: arenaAugmentsURL)
        async let cherryFetch = try? session.data(from: cherryAugmentsURL)
        async let kiwi0Fetch = try? session.data(from: kiwiURLs[0])
        async let kiwi1Fetch = try? session.data(from: kiwiURLs[1])

        let (wikiRes, arenaRes, cherryRes, kiwi0Res, kiwi1Res) = await (wikiFetch, arenaFetch, cherryFetch, kiwi0Fetch, kiwi1Fetch)

        // 0) LoL Wiki Module:MayhemAugmentData/data (complete English descriptions with exact values for ARAM: Mayhem)
        if let (wikiData, _) = wikiRes {
            let wikiDescs = Self.parseWikiMayhemAugmentDescriptions(wikiData)
            for (k, v) in wikiDescs {
                descByNormalizedName[k] = v
            }
        }

        // 1) cdragon/arena/en_us.json (rich localized English names + descriptions + dataValues)
        if let (data, _) = arenaRes {
            for aug in Self.parseArenaAugmentsJSON(data) {
                let norm = Self.normalizeAugmentLookupKey(aug.name)
                let bestDesc = !aug.description.isEmpty ? aug.description : (descByNormalizedName[norm] ?? "")
                mergedById[aug.id] = MayhemAugment(id: aug.id, name: aug.name, description: bestDesc, rarity: aug.rarity, iconPath: aug.iconPath)
                if !norm.isEmpty, !bestDesc.isEmpty, descByNormalizedName[norm] == nil {
                    descByNormalizedName[norm] = bestDesc
                }
            }
        }

        // 2) Merge cherry-augments.json WITHOUT overwriting valid localized names with fallback "Augment #" strings,
        //    and cross-fill missing Mayhem/Arena descriptions by normalized augment name!
        if let (data, _) = cherryRes {
            for aug in Self.parseCherryAugmentsJSON(data) {
                let norm = Self.normalizeAugmentLookupKey(aug.name)
                let fallbackDesc = descByNormalizedName[norm] ?? ""
                if let existing = mergedById[aug.id] {
                    let augIsFallback = aug.name.hasPrefix("Augment #") || aug.name.contains("(#") || aug.name.trimmingCharacters(in: .whitespaces).isEmpty
                    let existingIsFallback = existing.name.hasPrefix("Augment #") || existing.name.contains("(#") || existing.name.trimmingCharacters(in: .whitespaces).isEmpty
                    let bestName = (!augIsFallback && existingIsFallback) ? aug.name : (existingIsFallback ? aug.name : existing.name)
                    let desc = !aug.description.isEmpty ? aug.description : (!existing.description.isEmpty ? existing.description : fallbackDesc)
                    let icon = aug.iconPath ?? existing.iconPath
                    mergedById[aug.id] = MayhemAugment(id: aug.id, name: bestName, description: desc, rarity: aug.rarity, iconPath: icon)
                } else {
                    let desc = !aug.description.isEmpty ? aug.description : fallbackDesc
                    mergedById[aug.id] = MayhemAugment(id: aug.id, name: aug.name, description: desc, rarity: aug.rarity, iconPath: aug.iconPath)
                }
            }
        }

        // 3) Also check kiwi-augments.json & cdragon/kiwi/en_us.json
        for res in [kiwi0Res, kiwi1Res] {
            if let (data, resp) = res,
               let http = resp as? HTTPURLResponse, (200...299).contains(http.statusCode) {
                let parsed = Self.parseAnyAugmentsJSON(data)
                for aug in parsed {
                    if let existing = mergedById[aug.id] {
                        let augIsFallback = aug.name.hasPrefix("Augment #") || aug.name.contains("(#")
                        let bestName = augIsFallback ? existing.name : aug.name
                        let bestDesc = aug.description.isEmpty ? existing.description : aug.description
                        mergedById[aug.id] = MayhemAugment(id: aug.id, name: bestName, description: bestDesc, rarity: aug.rarity, iconPath: aug.iconPath ?? existing.iconPath)
                    } else {
                        mergedById[aug.id] = aug
                    }
                }
            }
        }

        let all = Array(mergedById.values)
        if !all.isEmpty {
            if let encoded = try? JSONEncoder().encode(all) {
                try? encoded.write(to: cacheFile, options: .atomic)
            }
            return all
        }

        if let cached = try? Data(contentsOf: cacheFile),
           let decoded = try? JSONDecoder().decode([MayhemAugment].self, from: cached) {
            return decoded
        }
        return []
    }

    public static func parseAnyAugmentsJSON(_ data: Data) -> [MayhemAugment] {
        let fromCherry = parseCherryAugmentsJSON(data)
        if !fromCherry.isEmpty { return fromCherry }
        return parseArenaAugmentsJSON(data)
    }

    public static func parseArenaAugmentsJSON(_ data: Data) -> [MayhemAugment] {
        guard let root = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let list = root["augments"] as? [[String: Any]] else {
            return []
        }

        var results: [MayhemAugment] = []
        for item in list {
            guard let id = item["id"] as? Int else { continue }
            let iconPath = (item["iconLarge"] as? String) ?? (item["iconSmall"] as? String)
            let rawName = (item["name"] as? String) ?? ""
            let name = Self.resolveAugmentName(rawName: rawName, iconPath: iconPath, id: id)

            let rawDesc = (item["desc"] as? String) ?? (item["tooltip"] as? String) ?? ""
            let interpolated = interpolateDataValues(rawDesc, dataValues: item["dataValues"] as? [String: Any])
            let cleanedDesc = cleanGameMarkup(interpolated)
            let rarity: AugmentRarity
            if let rarityInt = item["rarity"] as? Int {
                rarity = AugmentRarity(cdragonRarityInt: rarityInt)
            } else if let rarityStr = item["rarity"] as? String {
                rarity = AugmentRarity(cdragonRarity: rarityStr)
            } else {
                rarity = .silver
            }

            results.append(MayhemAugment(
                id: id,
                name: name,
                description: cleanedDesc,
                rarity: rarity,
                iconPath: iconPath
            ))
        }
        return results
    }

    public static func parseCherryAugmentsJSON(_ data: Data) -> [MayhemAugment] {
        guard let list = try? JSONSerialization.jsonObject(with: data) as? [[String: Any]] else {
            return []
        }
        var results: [MayhemAugment] = []
        for item in list {
            guard let id = item["id"] as? Int else { continue }
            let iconPath = (item["augmentSmallIconPath"] as? String)
                ?? (item["augmentLargeIconPath"] as? String)
                ?? (item["iconPath"] as? String)
            let rawName = (item["nameTRA"] as? String) ?? (item["name"] as? String) ?? ""
            let name = Self.resolveAugmentName(rawName: rawName, iconPath: iconPath, id: id)

            let rarity: AugmentRarity
            if let rarityStr = item["rarity"] as? String {
                rarity = AugmentRarity(cdragonRarity: rarityStr)
            } else if let rarityInt = item["rarity"] as? Int {
                rarity = AugmentRarity(cdragonRarityInt: rarityInt)
            } else {
                rarity = .silver
            }
            let desc = (item["desc"] as? String)
                ?? (item["tooltip"] as? String)
                ?? (item["summaryDescription"] as? String)
                ?? ""
            results.append(MayhemAugment(
                id: id,
                name: name,
                description: cleanGameMarkup(desc),
                rarity: rarity,
                iconPath: iconPath
            ))
        }
        return results
    }

    public static func normalizeAugmentLookupKey(_ name: String) -> String {
        name.lowercased()
            .filter { $0.isLetter || $0.isNumber }
    }

    public static func parseWikiMayhemAugmentDescriptions(_ data: Data) -> [String: String] {
        guard let root = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let query = root["query"] as? [String: Any],
              let pages = query["pages"] as? [String: Any] else {
            return [:]
        }
        var luaText = ""
        for (_, value) in pages {
            if let page = value as? [String: Any],
               let revs = page["revisions"] as? [[String: Any]],
               let content = revs.first?["*"] as? String {
                luaText = content
                break
            }
        }
        guard !luaText.isEmpty else { return [:] }

        var results: [String: String] = [:]
        guard let regex = wikiDescRegex else {
            return [:]
        }
        let ns = luaText as NSString
        let matches = regex.matches(in: luaText, range: NSRange(location: 0, length: ns.length))
        for m in matches where m.numberOfRanges >= 3 {
            let name = ns.substring(with: m.range(at: 1))
            let rawDesc = ns.substring(with: m.range(at: 2))
                .replacingOccurrences(of: "\\\"", with: "\"")
                .replacingOccurrences(of: "\\n", with: " ")
            let cleaned = cleanWikiAugmentMarkup(rawDesc)
            let key = normalizeAugmentLookupKey(name)
            if !key.isEmpty && !cleaned.isEmpty {
                results[key] = cleaned
            }
        }
        return results
    }

    public static func cleanWikiAugmentMarkup(_ text: String) -> String {
        var s = text
        // Remove bold/italic wiki quotes
        s = s.replacingOccurrences(of: "'''", with: "")
        s = s.replacingOccurrences(of: "''", with: "")
        // Resolve nested simple templates iteratively (e.g. {{fd|1.5}} -> 1.5, {{as|20%|AD}} -> 20%, {{tip|shield}} -> shield)
        let templateRegex = wikiTemplateRegex
        for _ in 0..<4 {
            guard let regex = templateRegex else { break }
            let ns = s as NSString
            let matches = regex.matches(in: s, range: NSRange(location: 0, length: ns.length))
            if matches.isEmpty { break }
            var next = s
            for m in matches.reversed() where m.numberOfRanges >= 3 {
                let tplName = ns.substring(with: m.range(at: 1)).trimmingCharacters(in: .whitespaces).lowercased()
                let argsRaw = ns.substring(with: m.range(at: 2))
                let parts = argsRaw.components(separatedBy: "|").map { $0.trimmingCharacters(in: .whitespaces) }
                let replacement: String
                if tplName == "pp" || tplName == "ap" {
                    let cleanParts = parts.filter { !$0.contains("=") }
                    replacement = cleanParts.first ?? ""
                } else if tplName == "tip" {
                    let cleanParts = parts.filter { !$0.contains("=") }
                    replacement = cleanParts.count >= 2 ? cleanParts[1] : (cleanParts.first ?? "")
                } else if tplName == "ii" || tplName == "ai" || tplName == "si" || tplName == "ci" || tplName == "bi" {
                    replacement = parts.first ?? ""
                } else if tplName == "g" {
                    // These draw an icon on the wiki that stands for a word.
                    replacement = "\(parts.first ?? "") gold"
                } else if tplName == "adaptive" {
                    replacement = "\(parts.first ?? "") adaptive force"
                } else if tplName == "critical damage" {
                    replacement = "\(parts.first ?? "")%"
                } else if tplName == "rutngt" {
                    replacement = "\(parts.first ?? "") seconds"
                } else if tplName == "rd", parts.count >= 2 {
                    replacement = "\(parts[0]) (\(parts[1]) if ranged)"
                } else {
                    replacement = parts.first ?? ""
                }
                if let range = Range(m.range, in: next) {
                    next.replaceSubrange(range, with: replacement)
                }
            }
            if next == s { break }
            s = next
        }
        // Strip remaining [[Target|Label]] or [[Link]]
        if let regex = wikiLinkLabelRegex {
            s = regex.stringByReplacingMatches(in: s, range: NSRange(location: 0, length: (s as NSString).length), withTemplate: "$1")
        }
        if let regex = wikiLinkPlainRegex {
            s = regex.stringByReplacingMatches(in: s, range: NSRange(location: 0, length: (s as NSString).length), withTemplate: "$1")
        }
        return cleanGameMarkup(s)
    }

    public static func interpolateDataValues(_ text: String, dataValues: [String: Any]?) -> String {
        guard let dataValues, !dataValues.isEmpty, text.contains("@") else { return text }
        var output = text
        for (key, val) in dataValues {
            let num: Double? = {
                if let d = val as? Double { return d }
                if let i = val as? Int { return Double(i) }
                if let arr = val as? [Double], let first = arr.first { return first }
                if let arr = val as? [Any], let first = arr.first as? Double { return first }
                return nil
            }()
            // A nought stands for a value the file does not know: "Gain 0 additional Revives".
            guard let num, num != 0 else { continue }
            let formatted: String = {
                if abs(num.rounded() - num) < 0.001 {
                    return "\(Int(num.rounded()))"
                } else if num > 0 && num < 1.0 {
                    return "\(Int((num * 100.0).rounded()))%"
                } else {
                    return String(format: "%.1f", num)
                }
            }()
            output = output.replacingOccurrences(of: "@\(key)@", with: formatted, options: .caseInsensitive)
            output = output.replacingOccurrences(of: "@\(key)*100@", with: "\(Int((num * 100.0).rounded()))", options: .caseInsensitive)
        }
        return output
    }

    /// Trims whitespace from Riot augment names (e.g. `"   "` on ID 3176) and derives a clean
    /// readable fallback from the icon filename if Riot shipped a blank string.
    public static func resolveAugmentName(rawName: String, iconPath: String?, id: Int) -> String {
        let trimmed = rawName.trimmingCharacters(in: .whitespacesAndNewlines)
        if !trimmed.isEmpty {
            return trimmed
        }
        if let iconPath, !iconPath.isEmpty {
            let file = (iconPath as NSString).lastPathComponent
            let base = file
                .replacingOccurrences(of: "_small.png", with: "", options: .caseInsensitive)
                .replacingOccurrences(of: "_large.png", with: "", options: .caseInsensitive)
                .replacingOccurrences(of: ".png", with: "", options: .caseInsensitive)
                .replacingOccurrences(of: "_", with: " ")
                .trimmingCharacters(in: .whitespacesAndNewlines)
            if !base.isEmpty && !base.lowercased().contains("genericabilityaugmenticon") {
                return "\(base) (#\(id))"
            }
        }
        return "Augment #\(id)"
    }

    public static func cleanGameMarkup(_ text: String) -> String {
        var result = text
        // Replace <br> with spaces
        result = result.replacingOccurrences(of: "<br>", with: " ")
        result = result.replacingOccurrences(of: "<br/>", with: " ")
        // Strip XML/HTML tags like <scaleAP>, </status>, etc.
        if let regex = htmlTagRegex {
            result = regex.stringByReplacingMatches(in: result, range: NSRange(location: 0, length: (result as NSString).length), withTemplate: "")
        }
        result = result.replacingOccurrences(of: #"\blink=\S*"#, with: "", options: .regularExpression)
        // Strip unresolved template variables like @Damage@ cleanly
        if let regex = templateVarRegex {
            result = regex.stringByReplacingMatches(in: result, range: NSRange(location: 0, length: (result as NSString).length), withTemplate: "•")
        }
        // The client puts icons and shared phrases here: "%i:scaleCrit% 25% Crit chance", "{{ Item_Keyword_OnHit }} effects"
        result = result.replacingOccurrences(of: #"%i:\w+%"#, with: "", options: .regularExpression)
        result = result.replacingOccurrences(of: #"\{\{\s*\w*OnHit\w*\s*\}\}"#, with: "on-hit", options: .regularExpression)
        result = result.replacingOccurrences(of: #"\s*\{\{[^}]*\}\}"#, with: "", options: .regularExpression)
        // A value nobody knows leaves a gap. The sentence closes over it: "gain • Move Speed for • seconds" becomes "gain Move Speed for a few seconds".
        if result.contains("•") {
            for (gap, words) in valueGaps { result = result.replacingOccurrences(of: gap, with: words, options: .regularExpression) }
        }
        // Collapse extra spaces
        if let regex = multiSpaceRegex {
            result = regex.stringByReplacingMatches(in: result, range: NSRange(location: 0, length: (result as NSString).length), withTemplate: " ")
        }
        result = result.replacingOccurrences(of: #"\s+([.,;:])"#, with: "$1", options: .regularExpression)
        // "Gain + 2500 gold", where an icon stood between the sign and the number
        result = result.replacingOccurrences(of: #"\+ (?=\d)"#, with: "+", options: .regularExpression)
        result = result.replacingOccurrences(of: #"([.!?]\s+)on-hit"#, with: "$1On-hit", options: .regularExpression).trimmingCharacters(in: .whitespacesAndNewlines)
        return result.hasPrefix("on-hit") ? "On-hit" + result.dropFirst(6) : result
    }

    // MARK: - Champion Skins (for Profile Background Picker)

    public func fetchChampionSkins(championId: Int) async -> [ChampionSkinInfo] {
        if let cached = skinsCache[championId] {
            return cached
        }
        guard let url = URL(string: "https://raw.communitydragon.org/latest/plugins/rcp-be-lol-game-data/global/default/v1/champions/\(championId).json") else {
            return []
        }
        do {
            let (data, _) = try await session.data(from: url)
            if let root = try JSONSerialization.jsonObject(with: data) as? [String: Any],
               let skinsArray = root["skins"] as? [[String: Any]] {
                let parsed: [ChampionSkinInfo] = skinsArray.compactMap { item in
                    guard let id = item["id"] as? Int,
                          let name = item["name"] as? String else { return nil }
                    return ChampionSkinInfo(
                        id: id,
                        name: name,
                        splashPath: item["splashPath"] as? String,
                        uncenteredSplashPath: item["uncenteredSplashPath"] as? String
                    )
                }
                skinsCache[championId] = parsed
                return parsed
            }
        } catch {
            return []
        }
        return []
    }

    // MARK: - Ability Icons (for the In Game console)

    /// The icons of Q, W, E and R, in that order. Empty when the champion or the network is missing.
    public func fetchAbilityIcons(championId: Int) async -> [URL] {
        if let cached = abilityIconCache[championId] { return cached }
        let file = cacheDirectory.appendingPathComponent("ability_icons_\(championId).json")
        if let cached = readCache(file, maxAge: 14 * 86400), let known = try? JSONDecoder().decode([URL].self, from: cached), known.count == 4 {
            abilityIconCache[championId] = known
            return known
        }
        let base = "https://raw.communitydragon.org/latest/plugins/rcp-be-lol-game-data/global/default/"
        guard championId > 0, let url = URL(string: "\(base)v1/champions/\(championId).json"),
              let (data, _) = try? await session.data(from: url),
              let root = try? JSONSerialization.jsonObject(with: data) as? [String: Any], let spells = root["spells"] as? [[String: Any]] else { return [] }
        let icons = ["q", "w", "e", "r"].compactMap { key -> URL? in
            guard let spell = spells.first(where: { ($0["spellKey"] as? String)?.lowercased() == key }), let path = spell["abilityIconPath"] as? String else { return nil }
            return URL(string: base + path.replacingOccurrences(of: "/lol-game-data/assets/", with: "").lowercased())
        }
        guard icons.count == 4 else { return [] }
        abilityIconCache[championId] = icons
        if let encoded = try? JSONEncoder().encode(icons) { try? encoded.write(to: file, options: .atomic) }
        return icons
    }

    // MARK: - Challenge Title Catalog (CommunityDragon challenges.json)

    private func fetchChallengeTitleCatalog(forceRefresh: Bool) async -> [ChallengeTitleCatalogEntry] {
        let cacheFile = cacheDirectory.appendingPathComponent("challenge_titles_v2.json")
        if !forceRefresh, let cached = readCache(cacheFile, maxAge: 86400),
           let decoded = try? JSONDecoder().decode([ChallengeTitleCatalogEntry].self, from: cached),
           !decoded.isEmpty {
            return decoded
        }

        do {
            let (data, _) = try await session.data(from: challengesCatalogURL)
            let parsed = Self.parseChallengeTitleCatalogJSON(data)
            if !parsed.isEmpty {
                if let encoded = try? JSONEncoder().encode(parsed) {
                    try? encoded.write(to: cacheFile, options: .atomic)
                }
                return parsed
            }
        } catch {
            // Fall through to cache
        }

        if let cached = try? Data(contentsOf: cacheFile),
           let decoded = try? JSONDecoder().decode([ChallengeTitleCatalogEntry].self, from: cached) {
            return decoded
        }
        return []
    }

    public static func parseChallengeTitleCatalogJSON(_ data: Data) -> [ChallengeTitleCatalogEntry] {
        guard let root = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else {
            return []
        }
        let challengesMap = root["challenges"] as? [String: [String: Any]] ?? [:]

        // Build reverse map from titleId -> (challengeId, level, threshold) by scanning challenge threshold rewards
        var rewardLookup: [Int64: (challengeId: Int64, level: String, threshold: Double?)] = [:]
        for (cidStr, chObj) in challengesMap {
            let cid = Int64(cidStr) ?? (chObj["id"] as? Int64) ?? (chObj["id"] as? Int).map(Int64.init) ?? 0
            guard cid > 0, let thresholds = chObj["thresholds"] as? [String: [String: Any]] else { continue }
            for (levelKey, levelObj) in thresholds {
                let thresholdVal = (levelObj["value"] as? Double) ?? (levelObj["value"] as? Int).map(Double.init)
                if let rewards = levelObj["rewards"] as? [[String: Any]] {
                    for reward in rewards {
                        let category = (reward["category"] as? String ?? "").uppercased()
                        guard category == "TITLE" else { continue }
                        let rid: Int64
                        if let idStr = reward["id"] as? String, let parsed = Int64(idStr) {
                            rid = parsed
                        } else if let idInt = reward["id"] as? Int64 {
                            rid = idInt
                        } else if let idInt = reward["id"] as? Int {
                            rid = Int64(idInt)
                        } else {
                            continue
                        }
                        rewardLookup[rid] = (cid, levelKey.uppercased(), thresholdVal)
                    }
                }
            }
        }

        // Normalize `titles` whether it is a dictionary or array
        var titleObjects: [(keyId: Int64, obj: [String: Any])] = []
        if let titlesDict = root["titles"] as? [String: [String: Any]] {
            for (k, v) in titlesDict {
                titleObjects.append((Int64(k) ?? 0, v))
            }
        } else if let titlesArr = root["titles"] as? [[String: Any]] {
            for v in titlesArr {
                let k = (v["itemId"] as? Int64) ?? (v["itemId"] as? Int).map(Int64.init) ?? 0
                titleObjects.append((k, v))
            }
        }

        var entries: [ChallengeTitleCatalogEntry] = []
        for (keyId, obj) in titleObjects {
            let itemId = (obj["itemId"] as? Int64) ?? (obj["itemId"] as? Int).map(Int64.init) ?? keyId
            guard itemId > 0,
                  let name = obj["name"] as? String,
                  !name.isEmpty else { continue }

            let titleData = obj["challengeTitleData"] as? [String: Any]
            var challengeId: Int64? = (titleData?["challengeId"] as? Int64)
                ?? (titleData?["challengeId"] as? Int).map(Int64.init)
            var requiredLevel = (titleData?["level"] as? String)?.uppercased()
            var requiredThreshold: Double?

            if let rewardMatch = rewardLookup[itemId] {
                if challengeId == nil { challengeId = rewardMatch.challengeId }
                if requiredLevel == nil || requiredLevel?.isEmpty == true { requiredLevel = rewardMatch.level }
                requiredThreshold = rewardMatch.threshold
            }

            if requiredThreshold == nil, let challengeId, let requiredLevel,
               let chObj = challengesMap[String(challengeId)],
               let thresholds = chObj["thresholds"] as? [String: [String: Any]],
               let levelObj = thresholds[requiredLevel] {
                requiredThreshold = (levelObj["value"] as? Double)
                    ?? (levelObj["value"] as? Int).map(Double.init)
            }

            entries.append(ChallengeTitleCatalogEntry(
                itemId: itemId,
                name: name,
                challengeId: challengeId,
                requiredLevel: requiredLevel,
                requiredThreshold: requiredThreshold
            ))
        }
        return entries.sorted { $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending }
    }

    // MARK: - ARAM & ARAM: Mayhem Balance Modifiers (LoL Wiki Module:ChampionData/data)

    private func fetchAramBalances(forceRefresh: Bool) async -> [String: AramBalanceModifier] {
        let cacheFile = cacheDirectory.appendingPathComponent("aram_balances_v2.json")
        if !forceRefresh, let cached = readCache(cacheFile, maxAge: 43200),
           let decoded = try? JSONDecoder().decode([String: AramBalanceModifier].self, from: cached),
           !decoded.isEmpty {
            return decoded
        }

        do {
            var request = URLRequest(url: wikiAramBalanceURL)
            request.setValue("MayhemCompanion/1.0 (macOS SwiftUI)", forHTTPHeaderField: "User-Agent")
            let (data, _) = try await session.data(for: request)
            if let luaContent = Self.extractWikiLuaContent(from: data) {
                let parsed = Self.parseWikiLuaAramBalances(luaContent)
                if !parsed.isEmpty {
                    if let encoded = try? JSONEncoder().encode(parsed) {
                        try? encoded.write(to: cacheFile, options: .atomic)
                    }
                    return parsed
                }
            }
        } catch {
            // Fall through to cache
        }

        if let cached = try? Data(contentsOf: cacheFile),
           let decoded = try? JSONDecoder().decode([String: AramBalanceModifier].self, from: cached) {
            return decoded
        }
        return [:]
    }

    private static func extractWikiLuaContent(from data: Data) -> String? {
        guard let root = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let query = root["query"] as? [String: Any],
              let pages = query["pages"] as? [String: Any],
              let firstPage = pages.values.first as? [String: Any],
              let revisions = firstPage["revisions"] as? [[String: Any]],
              let slots = revisions.first?["slots"] as? [String: Any],
              let main = slots["main"] as? [String: Any],
              let content = main["*"] as? String else {
            return nil
        }
        return content
    }

    /// Parses League of Legends Wiki `Module:ChampionData/data` Lua table.
    /// Supports both nested `["aram"] = { ... }` / `["aram_mayhem"] = { ... }` sub-tables
    /// AND flat `["aram_dmg_dealt"]` / `aram_dmg_dealt` keys, with strict per-champion state isolation.
    public static func parseWikiLuaAramBalances(_ lua: String) -> [String: AramBalanceModifier] {
        var result: [String: AramBalanceModifier] = [:]
        let lines = lua.components(separatedBy: .newlines)

        var currentChampion: String?
        var braceDepth = 0
        var championBlockDepth = 0
        var insideAramBlock = false
        var aramBlockDepth = 0

        var dmgDealt = 1.0
        var dmgTaken = 1.0
        var healing: Double?
        var shielding: Double?
        var abilityHaste: Double?
        var tenacity: Double?
        var attackSpeed: Double?
        var energyRegen: Double?
        var hasAnyAramKey = false

        func resetCurrentStats() {
            dmgDealt = 1.0
            dmgTaken = 1.0
            healing = nil
            shielding = nil
            abilityHaste = nil
            tenacity = nil
            attackSpeed = nil
            energyRegen = nil
            hasAnyAramKey = false
        }

        func commitCurrentChampion() {
            guard let champ = currentChampion else { return }
            if hasAnyAramKey || result[champ.lowercased()] == nil {
                result[champ.lowercased()] = AramBalanceModifier(
                    championName: champ,
                    damageDealt: dmgDealt,
                    damageTaken: dmgTaken,
                    healing: healing,
                    shielding: shielding,
                    abilityHaste: abilityHaste,
                    tenacity: tenacity,
                    attackSpeed: attackSpeed,
                    energyRegen: energyRegen
                )
            }
        }

        for line in lines {
            let trimmed = line.trimmingCharacters(in: .whitespaces)
            if trimmed.isEmpty || trimmed.hasPrefix("--") { continue }

            let opens = trimmed.filter { $0 == "{" }.count
            let closes = trimmed.filter { $0 == "}" }.count

            // Top-level champion header sits at braceDepth == 1 (inside outer `return { ... }`)
            if braceDepth == 1, trimmed.hasPrefix("[\""), trimmed.contains("= {") {
                if currentChampion != nil {
                    commitCurrentChampion()
                }
                currentChampion = extractQuotedKey(trimmed)
                championBlockDepth = 2
                insideAramBlock = false
                resetCurrentStats()
                braceDepth += opens - closes
                continue
            }

            if currentChampion != nil {
                // Detect nested ["aram"] = { or ["aram_mayhem"] = {
                if !insideAramBlock && (trimmed.hasPrefix("[\"aram\"]") || trimmed.hasPrefix("[\"aram_mayhem\"]")) && trimmed.contains("{") {
                    if trimmed.contains("}") {
                        // Single-line empty table: ["aram"] = {},
                        hasAnyAramKey = true
                    } else {
                        insideAramBlock = true
                        aramBlockDepth = braceDepth + 1
                    }
                    braceDepth += opens - closes
                    continue
                }

                // Parse flat `aram_*` keys anywhere inside the champion block
                if let val = extractLuaDouble(from: trimmed, keys: ["aram_dmg_dealt"]) { dmgDealt = val; hasAnyAramKey = true }
                if let val = extractLuaDouble(from: trimmed, keys: ["aram_dmg_taken"]) { dmgTaken = val; hasAnyAramKey = true }
                if let val = extractLuaDouble(from: trimmed, keys: ["aram_healing"]) { healing = val; hasAnyAramKey = true }
                if let val = extractLuaDouble(from: trimmed, keys: ["aram_shielding"]) { shielding = val; hasAnyAramKey = true }
                if let val = extractLuaDouble(from: trimmed, keys: ["aram_ability_haste"]) { abilityHaste = val; hasAnyAramKey = true }
                if let val = extractLuaDouble(from: trimmed, keys: ["aram_tenacity"]) { tenacity = val; hasAnyAramKey = true }
                if let val = extractLuaDouble(from: trimmed, keys: ["aram_attack_speed"]) { attackSpeed = val; hasAnyAramKey = true }
                if let val = extractLuaDouble(from: trimmed, keys: ["aram_energy_regen"]) { energyRegen = val; hasAnyAramKey = true }

                // Parse nested keys inside ["aram"] = { ... }
                if insideAramBlock {
                    if let val = extractLuaDouble(from: trimmed, keys: ["dmg_dealt"]) { dmgDealt = val; hasAnyAramKey = true }
                    if let val = extractLuaDouble(from: trimmed, keys: ["dmg_taken"]) { dmgTaken = val; hasAnyAramKey = true }
                    if let val = extractLuaDouble(from: trimmed, keys: ["healing"]) { healing = val; hasAnyAramKey = true }
                    if let val = extractLuaDouble(from: trimmed, keys: ["shielding"]) { shielding = val; hasAnyAramKey = true }
                    if let val = extractLuaDouble(from: trimmed, keys: ["ability_haste"]) { abilityHaste = val; hasAnyAramKey = true }
                    if let val = extractLuaDouble(from: trimmed, keys: ["tenacity"]) { tenacity = val; hasAnyAramKey = true }
                    if let val = extractLuaDouble(from: trimmed, keys: ["attack_speed"]) { attackSpeed = val; hasAnyAramKey = true }
                    if let val = extractLuaDouble(from: trimmed, keys: ["energy_regen"]) { energyRegen = val; hasAnyAramKey = true }
                }
            }

            braceDepth += opens - closes

            if insideAramBlock && braceDepth < aramBlockDepth {
                insideAramBlock = false
            }
            if currentChampion != nil && braceDepth < championBlockDepth {
                commitCurrentChampion()
                currentChampion = nil
                resetCurrentStats()
            }
        }

        if currentChampion != nil {
            commitCurrentChampion()
        }

        return result
    }

    private static func extractQuotedKey(_ text: String) -> String? {
        guard let start = text.range(of: "[\"")?.upperBound,
              let end = text[start...].range(of: "\"]")?.lowerBound else {
            return nil
        }
        return String(text[start..<end])
    }

    private static func extractLuaDouble(from line: String, keys: [String]) -> Double? {
        for key in keys {
            if line.contains("[\"\(key)\"]") || line.hasPrefix("\(key) ") || line.hasPrefix("\(key)=") {
                guard let eqIdx = line.firstIndex(of: "=") else { continue }
                let rawRhs = String(line[line.index(after: eqIdx)...])
                    .components(separatedBy: "--").first ?? ""
                let cleaned = rawRhs.trimmingCharacters(in: CharacterSet(charactersIn: " ,\t"))
                if let num = Double(cleaned) {
                    return num
                }
            }
        }
        return nil
    }

    private func readCache(_ url: URL, maxAge: TimeInterval) -> Data? {
        guard let attrs = try? FileManager.default.attributesOfItem(atPath: url.path),
              let modified = attrs[.modificationDate] as? Date,
              Date().timeIntervalSince(modified) < maxAge else {
            return nil
        }
        return try? Data(contentsOf: url)
    }
}
