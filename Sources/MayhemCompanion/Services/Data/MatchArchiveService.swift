import Foundation

public struct MatchArchiveSyncResult: Sendable {
    public let scannedCount: Int
    public let importedCount: Int
    public let enrichedCount: Int
    public let mayhemCount: Int
    public let sourceLabel: String
}

public enum MatchArchiveService {
    /// Resolves Riot's live regional SGP Match History base URLs (`*-red.lol.sgp.pvp.net` + cluster fallbacks).
    /// Defaults to EUW1 first when region cannot be determined.
    public static func sgpBaseURLs(for region: String) -> [String] {
        switch region.uppercased() {
        case "EUW", "EUW1":
            return ["https://euw-red.lol.sgp.pvp.net", "https://euc1-red.pp.sgp.pvp.net"]
        case "EUNE", "EUN1":
            return ["https://eune-red.lol.sgp.pvp.net", "https://euc1-red.pp.sgp.pvp.net"]
        case "TR", "TR1":
            return ["https://tr-red.lol.sgp.pvp.net", "https://euc1-red.pp.sgp.pvp.net"]
        case "NA", "NA1":
            return ["https://na-red.lol.sgp.pvp.net", "https://usw2-red.pp.sgp.pvp.net"]
        case "KR":
            return ["https://kr-red.lol.sgp.pvp.net", "https://apne1-red.pp.sgp.pvp.net"]
        case "OC1", "OCE":
            return ["https://oce-red.lol.sgp.pvp.net"]
        case "BR", "BR1":
            return ["https://br-red.lol.sgp.pvp.net"]
        case "JP", "JP1":
            return ["https://jp-red.lol.sgp.pvp.net"]
        case "RU":
            return ["https://ru-red.lol.sgp.pvp.net"]
        case "LA1", "LAN":
            return ["https://lan-red.lol.sgp.pvp.net"]
        case "LA2", "LAS":
            return ["https://las-red.lol.sgp.pvp.net"]
        default:
            return ["https://euw-red.lol.sgp.pvp.net", "https://euc1-red.pp.sgp.pvp.net"]
        }
    }

    public static func classifyAramMatch(queueId: Int, gameMode: String, mapId: Int, augmentIds: [Int]) -> (isAram: Bool, isMayhem: Bool) {
        let modeUpper = gameMode.uppercased()
        let hasAugments = !augmentIds.isEmpty
        let isAramMap = (mapId == 12) || modeUpper.contains("ARAM") || modeUpper.contains("KIWI") || queueId == 450 || queueId == 2400
        let isMayhem = modeUpper.contains("MAYHEM")
            || modeUpper.contains("KIWI")
            || queueId == 2400
            || (isAramMap && hasAugments)
        return (isAramMap || isMayhem, isMayhem)
    }

    public static let deepScanQueueTags: [(tag: String, label: String)] = [
        ("q_2400", "ARAM: Mayhem"),
        ("q_450", "Classic ARAM"),
        ("q_420", "Ranked Solo"),
        ("q_440", "Ranked Flex"),
        ("q_1700", "Arena"),
        ("q_400", "Normal Draft"),
        ("q_490", "Quickplay")
    ]

    public static func buildSGPPageURL(
        baseURL: String,
        puuid: String,
        startIndex: Int,
        count: Int,
        queueTag: String? = nil
    ) -> URL? {
        let trimmedBase = baseURL.hasSuffix("/") ? String(baseURL.dropLast()) : baseURL
        var query = "startIndex=\(startIndex)&count=\(count)"
        if let queueTag, !queueTag.isEmpty {
            query += "&tag=\(queueTag)"
        }
        return URL(string: "\(trimmedBase)/match-history-query/v1/products/lol/player/\(puuid)/SUMMARY?\(query)")
    }

    private struct SGPContext: Sendable {
        let endpoint: WorkingSGPEndpoint?
        let regionCode: String
    }

    @MainActor
    private static func discoverSGPContext(lcu: LCUService, puuid: String) async -> SGPContext {
        var candidateTokens: [String] = []
        if let sessionToken = try? await lcu.getLeagueSessionToken(), !sessionToken.isEmpty {
            candidateTokens.append(sessionToken)
        }
        if let entitlementsToken = try? await lcu.getEntitlementsAccessToken(),
           !entitlementsToken.isEmpty,
           !candidateTokens.contains(entitlementsToken) {
            candidateTokens.append(entitlementsToken)
        }

        let regionInfo = try? await lcu.getRegionLocale()
        let regionCode = regionInfo?.webRegion ?? regionInfo?.region ?? "EUW1"

        var candidateBaseURLs: [String] = sgpBaseURLs(for: regionCode)
        let configURLs = await lcu.discoverSGPBaseURLsFromPlatformConfig()
        for url in configURLs where !candidateBaseURLs.contains(url) {
            candidateBaseURLs.append(url)
        }

        guard !candidateTokens.isEmpty else {
            return SGPContext(endpoint: nil, regionCode: regionCode)
        }
        let endpoint = await findWorkingSGPEndpoint(baseURLs: candidateBaseURLs, tokens: candidateTokens, puuid: puuid)
        return SGPContext(endpoint: endpoint, regionCode: regionCode)
    }

    private static func makeArchivedMatch(
        from game: ParsedSGPMatch,
        isMayhem: Bool,
        includeSocialAndLobby: Bool
    ) -> ArchivedMatch {
        ArchivedMatch(
            gameId: game.gameId,
            playedAt: game.playedAt,
            durationSeconds: game.durationSeconds,
            queueId: game.queueId,
            gameMode: game.gameMode,
            isMayhem: isMayhem,
            championId: game.championId,
            win: game.win,
            kills: game.kills,
            deaths: game.deaths,
            assists: game.assists,
            damageToChampions: game.damageToChampions,
            goldEarned: game.goldEarned,
            augmentIds: game.augmentIds,
            doubleKills: game.doubleKills,
            tripleKills: game.tripleKills,
            quadraKills: game.quadraKills,
            pentaKills: game.pentaKills,
            largestMultiKill: game.largestMultiKill,
            largestKillingSpree: game.largestKillingSpree,
            firstBloodKill: game.firstBloodKill,
            totalDamageTaken: game.totalDamageTaken,
            damageSelfMitigated: game.damageSelfMitigated,
            totalHeal: game.totalHeal,
            totalHealsOnTeammates: game.totalHealsOnTeammates,
            totalShieldedOnTeammates: game.totalShieldedOnTeammates,
            timeCCingOthers: game.timeCCingOthers,
            damageToTurrets: game.damageToTurrets,
            longestTimeSpentLiving: game.longestTimeSpentLiving,
            snowballsHit: game.snowballsHit,
            skillshotsHit: game.skillshotsHit,
            skillshotsDodged: game.skillshotsDodged,
            killParticipation: game.killParticipation,
            teamDamagePercentage: game.teamDamagePercentage,
            hasRichTelemetry: true,
            teammatesRaw: includeSocialAndLobby ? ArchivedMatch.encodeTeammates(game.teammates) : "",
            opponentsRaw: includeSocialAndLobby ? ArchivedMatch.encodeTeammates(game.opponents) : "",
            lobbySamplesRaw: includeSocialAndLobby ? ArchivedMatch.encodeLobbySamples(game.lobbySamples) : "",
            teamPosition: game.teamPosition,
            cs: game.cs,
            visionScore: game.visionScore,
            wardsPlaced: game.wardsPlaced,
            placement: game.placement,
            subteamId: game.subteamId
        )
    }

    /// Pulls ALL available historical matches directly from Riot's SGP Match History service
    /// (unfiltered pagination + per-queue deep scan across ARAM/Mayhem/Rift/Arena until Riot stops returning games)
    /// and enriches previously imported records with rich telemetry & teammate lists.
    @MainActor
    public static func syncHistoricalMatches(
        lcu: LCUService,
        puuid: String,
        archiveStore: LocalArchiveStore,
        maxGames: Int = .max,
        onProgress: (@MainActor (String) -> Void)? = nil
    ) async throws -> MatchArchiveSyncResult {
        var existingByGameId: [Int64: ArchivedMatch] = Dictionary(uniqueKeysWithValues: archiveStore.matches.map { ($0.gameId, $0) })

        var scanned = 0
        var imported = 0
        var enriched = 0
        var mayhemImported = 0
        var usedSGP = false
        var activeSource = "LCU Match History"

        // 1-3) Discover & probe SGP endpoint
        onProgress?("Asking Riot for your matches")
        let sgp = await discoverSGPContext(lcu: lcu, puuid: puuid)
        let regionCode = sgp.regionCode

        if let endpoint = sgp.endpoint {
            usedSGP = true
                let hostShort = URL(string: endpoint.baseURL)?.host ?? endpoint.baseURL
                activeSource = "SGP (\(hostShort))"

                var startIndex = 0
                var seenInRun: Set<Int64> = []
                let requestBatchSize = 100

                // Phase A: Unfiltered global history pass
                while scanned < maxGames && !Task.isCancelled {
                    onProgress?("\(scanned.formatted()) games read, \(imported.formatted()) of them new")
                    let pageItems = await fetchSGPPage(
                        baseURL: endpoint.baseURL,
                        puuid: puuid,
                        token: endpoint.token,
                        startIndex: startIndex,
                        count: min(requestBatchSize, maxGames - scanned)
                    )
                    if pageItems.isEmpty || Task.isCancelled { break }

                    var newInPage = 0
                    for game in pageItems {
                        if !seenInRun.insert(game.gameId).inserted { continue }
                        newInPage += 1
                        scanned += 1

                        let classification = classifyAramMatch(
                            queueId: game.queueId,
                            gameMode: game.gameMode,
                            mapId: game.mapId,
                            augmentIds: game.augmentIds
                        )
                        let detectedMode = AppGameMode.detect(queueId: game.queueId, gameMode: game.gameMode, mapId: game.mapId)
                        let isSupported = classification.isAram || detectedMode == .summonersRift || detectedMode == .arena
                        guard isSupported else { continue }

                        if let existing = existingByGameId[game.gameId] {
                            if !existing.hasRichTelemetry
                                || existing.teammatesRaw.isEmpty
                                || existing.opponentsRaw.isEmpty
                                || existing.lobbySamplesRaw.isEmpty
                                || (detectedMode == .summonersRift && existing.teamPosition.isEmpty && !game.teamPosition.isEmpty)
                                || (detectedMode == .arena && existing.placement == 0 && game.placement > 0) {
                                applyRichTelemetry(from: game, to: existing)
                                enriched += 1
                            }
                            continue
                        }

                        let record = makeArchivedMatch(from: game, isMayhem: classification.isMayhem, includeSocialAndLobby: true)
                        archiveStore.upsert(record)
                        existingByGameId[game.gameId] = record
                        imported += 1
                        if classification.isMayhem { mayhemImported += 1 }
                    }

                    if newInPage == 0 { break }
                    startIndex += pageItems.count
                    archiveStore.save()
                    if pageItems.count < requestBatchSize { break }
                    try? await Task.sleep(for: .milliseconds(120))
                }

                // Phase B: Per-queue deep scan (`tag=q_<id>`) to pierce the unfiltered ~1,000-game SGP ceiling
                if maxGames > 100 && !Task.isCancelled {
                    for q in deepScanQueueTags where scanned < maxGames && !Task.isCancelled {
                        var tagStartIndex = 0
                        var tagEmptyNewStreak = 0
                        while tagStartIndex < 2000 && scanned < maxGames && !Task.isCancelled {
                            onProgress?("Older \(q.label) games: \(scanned.formatted()) read, \(imported.formatted()) new")
                            let pageItems = await fetchSGPPage(
                                baseURL: endpoint.baseURL,
                                puuid: puuid,
                                token: endpoint.token,
                                startIndex: tagStartIndex,
                                count: requestBatchSize,
                                queueTag: q.tag
                            )
                            if pageItems.isEmpty || Task.isCancelled { break }

                            var newInPage = 0
                            for game in pageItems {
                                if !seenInRun.insert(game.gameId).inserted { continue }
                                newInPage += 1
                                scanned += 1

                                let classification = classifyAramMatch(
                                    queueId: game.queueId,
                                    gameMode: game.gameMode,
                                    mapId: game.mapId,
                                    augmentIds: game.augmentIds
                                )
                                let detectedMode = AppGameMode.detect(queueId: game.queueId, gameMode: game.gameMode, mapId: game.mapId)
                                let isSupported = classification.isAram || detectedMode == .summonersRift || detectedMode == .arena
                                guard isSupported else { continue }

                                if let existing = existingByGameId[game.gameId] {
                                    if !existing.hasRichTelemetry
                                        || existing.teammatesRaw.isEmpty
                                        || existing.opponentsRaw.isEmpty
                                        || existing.lobbySamplesRaw.isEmpty
                                        || (detectedMode == .summonersRift && existing.teamPosition.isEmpty && !game.teamPosition.isEmpty)
                                        || (detectedMode == .arena && existing.placement == 0 && game.placement > 0) {
                                        applyRichTelemetry(from: game, to: existing)
                                        enriched += 1
                                    }
                                    continue
                                }

                                let record = makeArchivedMatch(from: game, isMayhem: classification.isMayhem, includeSocialAndLobby: true)
                                archiveStore.upsert(record)
                                existingByGameId[game.gameId] = record
                                imported += 1
                                if classification.isMayhem { mayhemImported += 1 }
                            }

                            tagStartIndex += pageItems.count
                            if newInPage > 0 {
                                tagEmptyNewStreak = 0
                                archiveStore.save()
                            } else {
                                tagEmptyNewStreak += 1
                            }
                        if pageItems.count < requestBatchSize || tagEmptyNewStreak >= 12 { break }
                        try? await Task.sleep(for: .milliseconds(120))
                    }
                }
            }
        }

        // 4) Fallback to LCU local match history only if SGP could not connect
        if !usedSGP {
            onProgress?("Reading the shorter list the client keeps")
            let pageSize = 40
            for page in 0..<5 {
                let beg = page * pageSize
                let end = beg + pageSize - 1
                let summaries: [LCUMatchSummary]
                do {
                    summaries = try await lcu.getMatchHistory(puuid: puuid, begIndex: beg, endIndex: end)
                } catch {
                    break
                }

                if summaries.isEmpty { break }

                for summary in summaries {
                    scanned += 1
                    guard existingByGameId[summary.gameId] == nil else { continue }

                    let detailed = (try? await lcu.getMatchDetails(gameId: summary.gameId)) ?? summary
                    guard let participant = findLocalParticipant(in: detailed, puuid: puuid) else { continue }

                    let stats = participant.stats
                    let augments = stats?.augmentIds ?? []
                    let qId = detailed.queueId ?? summary.queueId ?? 0
                    let gMode = detailed.gameMode ?? summary.gameMode ?? "ARAM"
                    let mId = detailed.mapId ?? summary.mapId ?? 0

                    let classification = classifyAramMatch(queueId: qId, gameMode: gMode, mapId: mId, augmentIds: augments)
                    guard classification.isAram else { continue }

                    let playedAt: Date
                    if let creationMs = detailed.gameCreation ?? summary.gameCreation {
                        playedAt = Date(timeIntervalSince1970: TimeInterval(creationMs) / 1000.0)
                    } else {
                        playedAt = Date()
                    }

                    let record = ArchivedMatch(
                        gameId: detailed.gameId,
                        playedAt: playedAt,
                        durationSeconds: detailed.gameDuration ?? summary.gameDuration ?? 0,
                        queueId: qId,
                        gameMode: gMode,
                        isMayhem: classification.isMayhem,
                        championId: participant.championId,
                        win: stats?.win ?? false,
                        kills: stats?.kills ?? 0,
                        deaths: stats?.deaths ?? 0,
                        assists: stats?.assists ?? 0,
                        damageToChampions: stats?.totalDamageDealtToChampions ?? 0,
                        goldEarned: stats?.goldEarned ?? 0,
                        augmentIds: augments
                    )

                    archiveStore.upsert(record)
                    existingByGameId[detailed.gameId] = record
                    imported += 1
                    if classification.isMayhem {
                        mayhemImported += 1
                    }
                }

                if summaries.count < pageSize { break }
            }
        }

        await archiveStore.flushSave()
        return MatchArchiveSyncResult(
            scannedCount: scanned,
            importedCount: imported,
            enrichedCount: enriched,
            mayhemCount: mayhemImported,
            sourceLabel: activeSource
        )
    }

    @MainActor
    private static func applyRichTelemetry(from game: ParsedSGPMatch, to record: ArchivedMatch) {
        record.doubleKills = game.doubleKills
        record.tripleKills = game.tripleKills
        record.quadraKills = game.quadraKills
        record.pentaKills = game.pentaKills
        record.largestMultiKill = game.largestMultiKill
        record.largestKillingSpree = game.largestKillingSpree
        record.firstBloodKill = game.firstBloodKill
        record.totalDamageTaken = game.totalDamageTaken
        record.damageSelfMitigated = game.damageSelfMitigated
        record.totalHeal = game.totalHeal
        record.totalHealsOnTeammates = game.totalHealsOnTeammates
        record.totalShieldedOnTeammates = game.totalShieldedOnTeammates
        record.timeCCingOthers = game.timeCCingOthers
        record.damageToTurrets = game.damageToTurrets
        record.longestTimeSpentLiving = game.longestTimeSpentLiving
        record.snowballsHit = game.snowballsHit
        record.skillshotsHit = game.skillshotsHit
        record.skillshotsDodged = game.skillshotsDodged
        record.killParticipation = game.killParticipation
        record.teamDamagePercentage = game.teamDamagePercentage
        record.hasRichTelemetry = true
        if !game.teammates.isEmpty {
            record.teammatesRaw = ArchivedMatch.encodeTeammates(game.teammates)
        }
        if !game.opponents.isEmpty {
            record.opponentsRaw = ArchivedMatch.encodeTeammates(game.opponents)
        }
        if !game.lobbySamples.isEmpty {
            record.lobbySamplesRaw = ArchivedMatch.encodeLobbySamples(game.lobbySamples)
        }
        if !game.teamPosition.isEmpty { record.teamPosition = game.teamPosition }
        if game.cs > 0 { record.cs = game.cs }
        if game.visionScore > 0 { record.visionScore = game.visionScore }
        if game.wardsPlaced > 0 { record.wardsPlaced = game.wardsPlaced }
        if game.placement > 0 { record.placement = game.placement }
        if game.subteamId > 0 { record.subteamId = game.subteamId }
    }

    private struct WorkingSGPEndpoint: Sendable {
        let baseURL: String
        let token: String
    }

    private struct ParsedSGPMatch: Sendable {
        let gameId: Int64
        let playedAt: Date
        let durationSeconds: Int
        let queueId: Int
        let gameMode: String
        let mapId: Int
        let championId: Int
        let win: Bool
        let kills: Int
        let deaths: Int
        let assists: Int
        let damageToChampions: Int
        let goldEarned: Int
        let augmentIds: [Int]
        let doubleKills: Int
        let tripleKills: Int
        let quadraKills: Int
        let pentaKills: Int
        let largestMultiKill: Int
        let largestKillingSpree: Int
        let firstBloodKill: Bool
        let totalDamageTaken: Int
        let damageSelfMitigated: Int
        let totalHeal: Int
        let totalHealsOnTeammates: Int
        let totalShieldedOnTeammates: Int
        let timeCCingOthers: Int
        let damageToTurrets: Int
        let longestTimeSpentLiving: Int
        let snowballsHit: Int
        let skillshotsHit: Int
        let skillshotsDodged: Int
        let killParticipation: Double
        let teamDamagePercentage: Double
        let teammates: [TeammateRef]
        let opponents: [TeammateRef]
        let lobbySamples: [LobbyPlayerSample]
        let teamPosition: String
        let cs: Int
        let visionScore: Int
        let wardsPlaced: Int
        let placement: Int
        let subteamId: Int
    }

    private static func findWorkingSGPEndpoint(
        baseURLs: [String],
        tokens: [String],
        puuid: String
    ) async -> WorkingSGPEndpoint? {
        for baseURL in baseURLs {
            for token in tokens {
                let probe = await fetchSGPPage(baseURL: baseURL, puuid: puuid, token: token, startIndex: 0, count: 5)
                if !probe.isEmpty {
                    return WorkingSGPEndpoint(baseURL: baseURL, token: token)
                }
            }
        }
        return nil
    }

    private static func fetchSGPPage(
        baseURL: String,
        puuid: String,
        token: String,
        startIndex: Int,
        count: Int,
        queueTag: String? = nil,
        retriesRemaining: Int = 3
    ) async -> [ParsedSGPMatch] {
        guard let url = buildSGPPageURL(baseURL: baseURL, puuid: puuid, startIndex: startIndex, count: count, queueTag: queueTag) else {
            return []
        }
        var req = URLRequest(url: url)
        req.timeoutInterval = 12
        req.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
        req.setValue("application/json", forHTTPHeaderField: "Accept")
        req.setValue("LeagueOfLegendsClient", forHTTPHeaderField: "User-Agent")

        do {
            let (data, response) = try await URLSession.shared.data(for: req)
            guard let http = response as? HTTPURLResponse else { return [] }
            if http.statusCode == 429 && retriesRemaining > 0 {
                let delaySeconds = pow(2.0, Double(3 - retriesRemaining))
                try? await Task.sleep(for: .seconds(delaySeconds))
                return await fetchSGPPage(
                    baseURL: baseURL,
                    puuid: puuid,
                    token: token,
                    startIndex: startIndex,
                    count: count,
                    queueTag: queueTag,
                    retriesRemaining: retriesRemaining - 1
                )
            }
            guard (200...299).contains(http.statusCode) else {
                return []
            }
            return parseSGPResponse(data: data, puuid: puuid)
        } catch {
            return []
        }
    }

    public static func parseSGPResponseForTest(data: Data, puuid: String) -> Int {
        parseSGPResponse(data: data, puuid: puuid).count
    }

    /// Fetches ARAM & ARAM: Mayhem matches for any player on the local region (used by Player Lookup).
    /// Supports full SGP pagination (up to `maxGames`) and streams progress callbacks after each 100-game page.
    /// Returns ephemeral `ArchivedMatch` objects without writing to the user's personal archive store.
    @MainActor
    public static func fetchRecentAramMatchesForPlayer(
        lcu: LCUService,
        puuid: String,
        maxGames: Int = 100,
        includeAllModes: Bool = false,
        onProgress: ((_ scanned: Int, _ matches: [ArchivedMatch], _ status: String) -> Void)? = nil
    ) async -> (matches: [ArchivedMatch], sourceLabel: String, totalScanned: Int, reachedEnd: Bool) {
        let sgp = await discoverSGPContext(lcu: lcu, puuid: puuid)
        let regionCode = sgp.regionCode

        if let endpoint = sgp.endpoint {
            var startIndex = 0
            var seenInRun: Set<Int64> = []
            var allResults: [ArchivedMatch] = []
            var totalScanned = 0
            var reachedEnd = false
            let batchLimit = 100

            while totalScanned < maxGames && !Task.isCancelled {
                let requestCount = min(batchLimit, maxGames - totalScanned)
                let page = await fetchSGPPage(
                    baseURL: endpoint.baseURL,
                    puuid: puuid,
                    token: endpoint.token,
                    startIndex: startIndex,
                    count: requestCount
                )
                if page.isEmpty {
                    reachedEnd = true
                    break
                }
                if Task.isCancelled { break }

                var newInPage = 0
                for game in page {
                    if !seenInRun.insert(game.gameId).inserted { continue }
                    newInPage += 1
                    totalScanned += 1

                    let cls = classifyAramMatch(queueId: game.queueId, gameMode: game.gameMode, mapId: game.mapId, augmentIds: game.augmentIds)
                    if !includeAllModes && !cls.isAram { continue }
                    allResults.append(makeArchivedMatch(from: game, isMayhem: cls.isMayhem, includeSocialAndLobby: false))
                }

                if newInPage == 0 {
                    reachedEnd = true
                    break
                }

                startIndex += page.count
                let sortedNow = allResults.sorted { $0.playedAt > $1.playedAt }
                onProgress?(totalScanned, sortedNow, "\(totalScanned.formatted()) games read, \(sortedNow.count.formatted()) kept")

                if page.count < requestCount {
                    reachedEnd = true
                    break
                }

                if totalScanned < maxGames {
                    try? await Task.sleep(for: .milliseconds(110))
                }
            }

            // Phase B: Per-queue deep scan (`tag=q_<id>`) when loading full history
            if maxGames > 100 && !Task.isCancelled {
                let queueTags = includeAllModes
                    ? deepScanQueueTags
                    : [("q_2400", "ARAM: Mayhem"), ("q_450", "Classic ARAM")]
                for q in queueTags where totalScanned < maxGames && !Task.isCancelled {
                    var tagStartIndex = 0
                    var tagEmptyNewStreak = 0
                    while tagStartIndex < 2000 && totalScanned < maxGames && !Task.isCancelled {
                        let page = await fetchSGPPage(
                            baseURL: endpoint.baseURL,
                            puuid: puuid,
                            token: endpoint.token,
                            startIndex: tagStartIndex,
                            count: batchLimit,
                            queueTag: q.tag
                        )
                        if page.isEmpty || Task.isCancelled { break }

                        var newInPage = 0
                        for game in page {
                            if !seenInRun.insert(game.gameId).inserted { continue }
                            newInPage += 1
                            totalScanned += 1

                            let cls = classifyAramMatch(queueId: game.queueId, gameMode: game.gameMode, mapId: game.mapId, augmentIds: game.augmentIds)
                            if !includeAllModes && !cls.isAram { continue }
                            allResults.append(makeArchivedMatch(from: game, isMayhem: cls.isMayhem, includeSocialAndLobby: false))
                        }

                        tagStartIndex += page.count
                        if newInPage > 0 {
                            tagEmptyNewStreak = 0
                            let sortedNow = allResults.sorted { $0.playedAt > $1.playedAt }
                            onProgress?(totalScanned, sortedNow, "Older \(q.label) games: \(totalScanned.formatted()) read, \(sortedNow.count.formatted()) kept")
                        } else {
                            tagEmptyNewStreak += 1
                        }
                        if page.count < batchLimit || tagEmptyNewStreak >= 12 { break }
                        try? await Task.sleep(for: .milliseconds(110))
                    }
                }
                reachedEnd = !Task.isCancelled
            }

            let sorted = allResults.sorted { $0.playedAt > $1.playedAt }
            return (sorted, "SGP (\(regionCode))", totalScanned, reachedEnd)
        }

        // Fallback to LCU Match History
        if let summaries = try? await lcu.getMatchHistory(puuid: puuid, begIndex: 0, endIndex: 39) {
            var results: [ArchivedMatch] = []
            for summary in summaries {
                guard let participant = findLocalParticipant(in: summary, puuid: puuid) else { continue }
                let stats = participant.stats
                let augments = stats?.augmentIds ?? []
                let qId = summary.queueId ?? 0
                let gMode = summary.gameMode ?? "ARAM"
                let mId = summary.mapId ?? 0
                let cls = classifyAramMatch(queueId: qId, gameMode: gMode, mapId: mId, augmentIds: augments)
                if !includeAllModes && !cls.isAram { continue }
                let playedAt = summary.gameCreation.map { Date(timeIntervalSince1970: TimeInterval($0) / 1000.0) } ?? Date()
                results.append(ArchivedMatch(
                    gameId: summary.gameId,
                    playedAt: playedAt,
                    durationSeconds: summary.gameDuration ?? 0,
                    queueId: qId,
                    gameMode: gMode,
                    isMayhem: cls.isMayhem,
                    championId: participant.championId,
                    win: stats?.win ?? false,
                    kills: stats?.kills ?? 0,
                    deaths: stats?.deaths ?? 0,
                    assists: stats?.assists ?? 0,
                    damageToChampions: stats?.totalDamageDealtToChampions ?? 0,
                    goldEarned: stats?.goldEarned ?? 0,
                    augmentIds: augments
                ))
            }
            return (results.sorted { $0.playedAt > $1.playedAt }, "LCU Match History", summaries.count, true)
        }
        return ([], "Unavailable", 0, true)
    }

    private static func parseSGPResponse(data: Data, puuid: String) -> [ParsedSGPMatch] {
        guard let root = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let games = root["games"] as? [[String: Any]] else {
            return []
        }

        var results: [ParsedSGPMatch] = []
        for entry in games {
            let json = (entry["json"] as? [String: Any]) ?? entry
            let gameId = (json["gameId"] as? Int64)
                ?? (json["gameId"] as? Int).map(Int64.init)
                ?? 0
            guard gameId > 0 else { continue }

            let creationMs = (json["gameCreation"] as? Int64)
                ?? (json["gameCreation"] as? Int).map(Int64.init)
                ?? 0
            let playedAt = creationMs > 0
                ? Date(timeIntervalSince1970: TimeInterval(creationMs) / 1000.0)
                : Date()
            let duration = (json["gameDuration"] as? Int) ?? 0
            let queueId = (json["queueId"] as? Int) ?? 0
            let gameMode = (json["gameMode"] as? String) ?? "ARAM"
            let mapId = (json["mapId"] as? Int) ?? 0

            guard let participants = json["participants"] as? [[String: Any]] else { continue }
            guard let me = participants.first(where: { ($0["puuid"] as? String) == puuid }) else { continue }

            let champId = (me["championId"] as? Int) ?? 0
            guard champId > 0 else { continue }

            let augments = (1...6)
                .compactMap { me["playerAugment\($0)"] as? Int }
                .filter { $0 > 0 }

            let ch = me["challenges"] as? [String: Any]
            let myTeamId = me["teamId"] as? Int
            let teamTotalKills = participants
                .filter { ($0["teamId"] as? Int) == myTeamId }
                .reduce(0) { $0 + (($1["kills"] as? Int) ?? 0) }
            let teamTotalDmg = participants
                .filter { ($0["teamId"] as? Int) == myTeamId }
                .reduce(0) { $0 + (($1["totalDamageDealtToChampions"] as? Int) ?? 0) }

            let kills = (me["kills"] as? Int) ?? 0
            let deaths = (me["deaths"] as? Int) ?? 0
            let assists = (me["assists"] as? Int) ?? 0
            let dmg = (me["totalDamageDealtToChampions"] as? Int) ?? 0

            let kp = (ch?["killParticipation"] as? Double)
                ?? (teamTotalKills > 0 ? Double(kills + assists) / Double(teamTotalKills) : 0.0)
            let dmgShare = (ch?["teamDamagePercentage"] as? Double)
                ?? (teamTotalDmg > 0 ? Double(dmg) / Double(teamTotalDmg) : 0.0)

            let mySubteamId = (me["playerSubteamId"] as? Int) ?? 0
            let sameTeamTeammates: [TeammateRef] = participants.compactMap { p in
                guard let pPuuid = p["puuid"] as? String, !pPuuid.isEmpty, pPuuid != puuid else { return nil }
                if mySubteamId > 0 {
                    guard (p["playerSubteamId"] as? Int) == mySubteamId else { return nil }
                } else {
                    guard (p["teamId"] as? Int) == myTeamId else { return nil }
                }
                return TeammateRef(puuid: pPuuid, displayName: Self.extractPlayerDisplayName(p))
            }

            let enemyOpponents: [TeammateRef] = participants.compactMap { p in
                guard let pPuuid = p["puuid"] as? String, !pPuuid.isEmpty, pPuuid != puuid else { return nil }
                if mySubteamId > 0 {
                    guard (p["playerSubteamId"] as? Int) != mySubteamId else { return nil }
                } else {
                    guard (p["teamId"] as? Int) != myTeamId else { return nil }
                }
                return TeammateRef(puuid: pPuuid, displayName: Self.extractPlayerDisplayName(p))
            }

            let teamPos = (me["teamPosition"] as? String).flatMap { $0.isEmpty ? nil : $0 }
                ?? (me["individualPosition"] as? String)
                ?? ""
            let totalCS = ((me["totalMinionsKilled"] as? Int) ?? 0) + ((me["neutralMinionsKilled"] as? Int) ?? 0)
            let vision = (me["visionScore"] as? Int) ?? 0
            let wards = (me["wardsPlaced"] as? Int) ?? 0
            let placement = (me["placement"] as? Int) ?? (me["subteamPlacement"] as? Int) ?? 0

            let allLobbySamples: [LobbyPlayerSample] = participants.compactMap { p in
                guard let cid = p["championId"] as? Int, cid > 0 else { return nil }
                let pWin = (p["win"] as? Bool) ?? false
                let pAugs = (1...6).compactMap { p["playerAugment\($0)"] as? Int }.filter { $0 > 0 }
                return LobbyPlayerSample(championId: cid, win: pWin, augmentIds: pAugs)
            }

            results.append(ParsedSGPMatch(
                gameId: gameId,
                playedAt: playedAt,
                durationSeconds: duration,
                queueId: queueId,
                gameMode: gameMode,
                mapId: mapId,
                championId: champId,
                win: (me["win"] as? Bool) ?? (placement > 0 && placement <= 4),
                kills: kills,
                deaths: deaths,
                assists: assists,
                damageToChampions: dmg,
                goldEarned: (me["goldEarned"] as? Int) ?? 0,
                augmentIds: augments,
                doubleKills: (me["doubleKills"] as? Int) ?? 0,
                tripleKills: (me["tripleKills"] as? Int) ?? 0,
                quadraKills: (me["quadraKills"] as? Int) ?? 0,
                pentaKills: (me["pentaKills"] as? Int) ?? 0,
                largestMultiKill: (me["largestMultiKill"] as? Int) ?? 0,
                largestKillingSpree: (me["largestKillingSpree"] as? Int) ?? 0,
                firstBloodKill: (me["firstBloodKill"] as? Bool) ?? false,
                totalDamageTaken: (me["totalDamageTaken"] as? Int) ?? 0,
                damageSelfMitigated: (me["damageSelfMitigated"] as? Int) ?? 0,
                totalHeal: (me["totalHeal"] as? Int) ?? 0,
                totalHealsOnTeammates: (me["totalHealsOnTeammates"] as? Int) ?? 0,
                totalShieldedOnTeammates: (me["totalDamageShieldedOnTeammates"] as? Int) ?? 0,
                timeCCingOthers: (me["timeCCingOthers"] as? Int) ?? 0,
                damageToTurrets: (me["damageDealtToTurrets"] as? Int) ?? 0,
                longestTimeSpentLiving: (me["longestTimeSpentLiving"] as? Int) ?? 0,
                snowballsHit: (ch?["snowballsHit"] as? Int) ?? 0,
                skillshotsHit: (ch?["skillshotsHit"] as? Int) ?? 0,
                skillshotsDodged: (ch?["skillshotsDodged"] as? Int) ?? 0,
                killParticipation: kp,
                teamDamagePercentage: dmgShare,
                teammates: sameTeamTeammates,
                opponents: enemyOpponents,
                lobbySamples: allLobbySamples,
                teamPosition: teamPos,
                cs: totalCS,
                visionScore: vision,
                wardsPlaced: wards,
                placement: placement,
                subteamId: mySubteamId
            ))
        }
        return results
    }

    /// Ingests a freshly finished match right from End-Of-Game (`eog-stats-block`).
    @MainActor
    public static func ingestEndOfGame(
        lcu: LCUService,
        eog: EOGStatsBlock,
        puuid: String,
        premadeNames: [String],
        archiveStore: LocalArchiveStore
    ) async {
        let gameId = eog.gameId
        if archiveStore.match(gameId: gameId) != nil {
            return
        }

        if let detailed = try? await lcu.getMatchDetails(gameId: gameId),
           let participant = findLocalParticipant(in: detailed, puuid: puuid) {
            let stats = participant.stats
            let augments = stats?.augmentIds ?? []
            let qId = detailed.queueId ?? 0
            let gMode = detailed.gameMode ?? eog.gameMode ?? "ARAM"
            let mId = detailed.mapId ?? 0
        let classification = classifyAramMatch(queueId: qId, gameMode: gMode, mapId: mId, augmentIds: augments)
        let detectedMode = AppGameMode.detect(queueId: qId, gameMode: gMode, mapId: mId)
        guard classification.isAram || detectedMode == .summonersRift || detectedMode == .arena else { return }

        var teammates: [TeammateRef] = []
        var opponents: [TeammateRef] = []
        var lobbySamples: [LobbyPlayerSample] = []
        if let participants = detailed.participants {
            let myTeamId = participant.teamId
            let identityByPid = Dictionary(
                (detailed.participantIdentities ?? []).map { ($0.participantId, $0.player) },
                uniquingKeysWith: { first, _ in first }
            )
            for p in participants {
                let pStats = p.stats
                lobbySamples.append(LobbyPlayerSample(
                    championId: p.championId,
                    win: pStats?.win ?? false,
                    augmentIds: pStats?.augmentIds ?? []
                ))
                if let player = identityByPid[p.participantId],
                   let pPuuid = player?.puuid, !pPuuid.isEmpty, pPuuid != puuid {
                    let name: String = {
                        if let gn = player?.gameName, !gn.isEmpty {
                            let tl = player?.tagLine ?? ""
                            return tl.isEmpty ? gn : "\(gn)#\(tl)"
                        }
                        return player?.summonerName ?? "Player"
                    }()
                    let ref = TeammateRef(puuid: pPuuid, displayName: name)
                    if p.teamId == myTeamId {
                        teammates.append(ref)
                    } else {
                        opponents.append(ref)
                    }
                }
            }
        }

        let record = ArchivedMatch(
            gameId: gameId,
            playedAt: Date(),
            durationSeconds: detailed.gameDuration ?? eog.gameLength ?? 0,
            queueId: qId,
            gameMode: gMode,
            isMayhem: classification.isMayhem,
            championId: participant.championId,
            win: stats?.win ?? false,
            kills: stats?.kills ?? 0,
            deaths: stats?.deaths ?? 0,
            assists: stats?.assists ?? 0,
            damageToChampions: stats?.totalDamageDealtToChampions ?? 0,
            goldEarned: stats?.goldEarned ?? 0,
            augmentIds: augments,
            premadeNames: premadeNames,
            teammatesRaw: ArchivedMatch.encodeTeammates(teammates),
            opponentsRaw: ArchivedMatch.encodeTeammates(opponents),
            lobbySamplesRaw: ArchivedMatch.encodeLobbySamples(lobbySamples),
            cs: stats?.totalMinionsKilled ?? 0
        )
        archiveStore.upsert(record)
        await archiveStore.flushSave()
        return
    }

    guard let local = eog.localPlayer, let champId = local.championId else { return }
    let stats = local.stats ?? [:]
    let augments = [
        stats["PLAYER_AUGMENT_1"],
        stats["PLAYER_AUGMENT_2"],
        stats["PLAYER_AUGMENT_3"],
        stats["PLAYER_AUGMENT_4"],
        stats["PLAYER_AUGMENT_5"],
        stats["PLAYER_AUGMENT_6"]
    ].compactMap { $0 }.filter { $0 > 0 }

    let gMode = eog.gameMode ?? "ARAM"
    let fallbackMapId = gMode.uppercased().contains("CHERRY") ? 30 : (gMode.uppercased().contains("CLASSIC") ? 11 : 12)
    let classification = classifyAramMatch(queueId: 0, gameMode: gMode, mapId: fallbackMapId, augmentIds: augments)
    let detectedMode = AppGameMode.detect(queueId: 0, gameMode: gMode, mapId: fallbackMapId)
    guard classification.isAram || detectedMode == .summonersRift || detectedMode == .arena else { return }

    let didWin = (stats["WIN"] ?? 0) > 0
    let record = ArchivedMatch(
        gameId: gameId,
        playedAt: Date(),
        durationSeconds: eog.gameLength ?? 0,
        queueId: 0,
        gameMode: gMode,
        isMayhem: classification.isMayhem,
        championId: champId,
        win: didWin,
        kills: stats["CHAMPIONS_KILLED"] ?? 0,
        deaths: stats["NUM_DEATHS"] ?? 0,
        assists: stats["ASSISTS"] ?? 0,
        damageToChampions: stats["TOTAL_DAMAGE_DEALT_TO_CHAMPIONS"] ?? 0,
        goldEarned: stats["GOLD_EARNED"] ?? 0,
        augmentIds: augments,
        premadeNames: premadeNames
    )
    archiveStore.upsert(record)
    await archiveStore.flushSave()
    }

    public static func findLocalParticipant(in match: LCUMatchSummary, puuid: String) -> LCUMatchParticipant? {
        guard let participants = match.participants else { return nil }
        if let identities = match.participantIdentities,
           let matchedIdentity = identities.first(where: { $0.player?.puuid == puuid }),
           let found = participants.first(where: { $0.participantId == matchedIdentity.participantId }) {
            return found
        }
        return participants.first
    }

    // MARK: - Rich Analytics & Aggregations

    public static func computeOverviewMetrics(_ matches: [ArchivedMatch]) -> ArchiveOverviewMetrics {
        let sortedChrono = matches.sorted { lhs, rhs in
            if lhs.playedAt != rhs.playedAt { return lhs.playedAt < rhs.playedAt }
            return lhs.gameId < rhs.gameId
        }
        let total = matches.count
        let wins = matches.filter(\.win).count
        let losses = total - wins
        let wr = total > 0 ? (Double(wins) / Double(total)) * 100.0 : 0
        let avgKDA = total > 0 ? matches.reduce(0.0) { $0 + $1.kdaRatio } / Double(total) : 0
        let avgDeaths = total > 0 ? Double(matches.reduce(0) { $0 + $1.deaths }) / Double(total) : 0
        let avgDmg = total > 0 ? matches.reduce(0) { $0 + $1.damageToChampions } / total : 0
        let avgDPM = total > 0 ? Int(matches.reduce(0.0) { $0 + $1.damagePerMinute } / Double(total)) : 0
        let goldMatches = matches.filter { $0.goldEarned > 0 }
        let avgDmgPer1kGold = goldMatches.isEmpty
            ? 0
            : Int(goldMatches.reduce(0.0) { $0 + $1.damagePer1kGold } / Double(goldMatches.count))
        let totalSeconds = matches.reduce(0) { $0 + $1.durationSeconds }

        // Streaks
        var bestWin = 0
        var worstLoss = 0
        var runWin = 0
        var runLoss = 0
        for m in sortedChrono {
            if m.win {
                runWin += 1
                runLoss = 0
                bestWin = max(bestWin, runWin)
            } else {
                runLoss += 1
                runWin = 0
                worstLoss = max(worstLoss, runLoss)
            }
        }
        let currentStreak = runWin > 0 ? runWin : -runLoss

        let richMatches = matches.filter(\.hasRichTelemetry)
        let richDiv = Double(max(richMatches.count, 1))
        let avgKP = richMatches.isEmpty ? 0 : (richMatches.reduce(0.0) { $0 + $1.killParticipation } / richDiv) * 100.0
        let avgShare = richMatches.isEmpty ? 0 : (richMatches.reduce(0.0) { $0 + $1.teamDamagePercentage } / richDiv) * 100.0
        let avgTanked = richMatches.isEmpty ? 0 : richMatches.reduce(0) { $0 + $1.totalTanked } / richMatches.count
        let avgSupport = richMatches.isEmpty ? 0 : richMatches.reduce(0) { $0 + $1.totalAllySupport } / richMatches.count

        let maxDmgMatch = matches.max { $0.damageToChampions < $1.damageToChampions }
        let maxKillsMatch = matches.max { $0.kills < $1.kills }
        let maxTankMatch = richMatches.max { $0.totalTanked < $1.totalTanked }
        let maxSupportMatch = richMatches.filter { $0.totalAllySupport > 0 }.max { $0.totalAllySupport < $1.totalAllySupport }
        let maxSpreeMatch = richMatches.filter { $0.largestKillingSpree > 0 }.max { $0.largestKillingSpree < $1.largestKillingSpree }
        let maxSnowballMatch = richMatches.filter { $0.snowballsHit > 0 }.max { $0.snowballsHit < $1.snowballsHit }
        let fastestWin = matches.filter { $0.win && $0.durationSeconds > 180 }.min { $0.durationSeconds < $1.durationSeconds }
        let longestGame = matches.filter { $0.durationSeconds > 0 }.max { $0.durationSeconds < $1.durationSeconds }

        return ArchiveOverviewMetrics(
            totalGames: total,
            wins: wins,
            losses: losses,
            winRate: wr,
            avgKDA: avgKDA,
            avgDeaths: avgDeaths,
            avgDamage: avgDmg,
            avgDPM: avgDPM,
            avgDamagePer1kGold: avgDmgPer1kGold,
            totalSecondsPlayed: totalSeconds,
            currentStreak: currentStreak,
            bestWinStreak: bestWin,
            worstLossStreak: worstLoss,
            totalPentas: matches.reduce(0) { $0 + $1.pentaKills },
            totalQuadras: matches.reduce(0) { $0 + $1.quadraKills },
            totalTriples: matches.reduce(0) { $0 + $1.tripleKills },
            totalDoubles: matches.reduce(0) { $0 + $1.doubleKills },
            totalFirstBloods: matches.filter(\.firstBloodKill).count,
            totalSnowballsHit: matches.reduce(0) { $0 + $1.snowballsHit },
            totalSkillshotsDodged: matches.reduce(0) { $0 + $1.skillshotsDodged },
            totalCCSeconds: matches.reduce(0) { $0 + $1.timeCCingOthers },
            avgKillParticipation: avgKP,
            avgTeamDamageShare: avgShare,
            avgTanked: avgTanked,
            avgAllySupport: avgSupport,
            highestDamageRecord: maxDmgMatch.map { ($0.damageToChampions, $0.championId, $0.playedAt) },
            mostKillsRecord: maxKillsMatch.map { ($0.kills, $0.deaths, $0.assists, $0.championId) },
            biggestTankRecord: maxTankMatch.map { ($0.totalTanked, $0.championId) },
            highestSupportRecord: maxSupportMatch.map { ($0.totalAllySupport, $0.championId) },
            longestSpreeRecord: maxSpreeMatch.map { ($0.largestKillingSpree, $0.championId) },
            mostSnowballsRecord: maxSnowballMatch.map { ($0.snowballsHit, $0.championId) },
            fastestWinSeconds: fastestWin.map { ($0.durationSeconds, $0.championId) },
            longestGameSeconds: longestGame.map { ($0.durationSeconds, $0.championId) }
        )
    }

    public static func aggregateByChampion(_ matches: [ArchivedMatch]) -> [ChampionArchiveStat] {
        let grouped = Dictionary(grouping: matches, by: \.championId)
        return grouped.sorted { $0.key < $1.key }.map { champId, list in
            let count = list.count
            let wins = list.filter(\.win).count
            let avgK = Double(list.reduce(0) { $0 + $1.kills }) / Double(count)
            let avgD = Double(list.reduce(0) { $0 + $1.deaths }) / Double(count)
            let avgA = Double(list.reduce(0) { $0 + $1.assists }) / Double(count)
            let avgDmg = Double(list.reduce(0) { $0 + $1.damageToChampions }) / Double(count)
            let avgDPM = list.reduce(0.0) { $0 + $1.damagePerMinute } / Double(count)
            let avgGold = Double(list.reduce(0) { $0 + $1.goldEarned }) / Double(count)
            let goldList = list.filter { $0.goldEarned > 0 }
            let avgDmgPer1kGold = goldList.isEmpty
                ? 0
                : goldList.reduce(0.0) { $0 + $1.damagePer1kGold } / Double(goldList.count)
            let avgTaken = Double(list.reduce(0) { $0 + $1.totalDamageTaken }) / Double(count)
            let rich = list.filter(\.hasRichTelemetry)
            let avgKP = rich.isEmpty ? 0 : (rich.reduce(0.0) { $0 + $1.killParticipation } / Double(rich.count)) * 100.0

            return ChampionArchiveStat(
                championId: champId,
                games: count,
                wins: wins,
                avgKills: avgK,
                avgDeaths: avgD,
                avgAssists: avgA,
                avgDamage: avgDmg,
                avgDPM: avgDPM,
                avgGold: avgGold,
                avgDamagePer1kGold: avgDmgPer1kGold,
                avgDamageTaken: avgTaken,
                avgKP: avgKP,
                totalPentas: list.reduce(0) { $0 + $1.pentaKills },
                totalQuadras: list.reduce(0) { $0 + $1.quadraKills },
                totalSnowballs: list.reduce(0) { $0 + $1.snowballsHit }
            )
        }
    }

    public static func aggregateByAugment(_ matches: [ArchivedMatch]) -> [AugmentArchiveStat] {
        var counts: [Int: (games: Int, wins: Int, dmgSum: Int, kdaSum: Double, champs: [Int: Int])] = [:]
        for match in matches {
            for augId in match.augmentIds {
                var entry = counts[augId] ?? (0, 0, 0, 0.0, [:])
                entry.games += 1
                if match.win { entry.wins += 1 }
                entry.dmgSum += match.damageToChampions
                entry.kdaSum += match.kdaRatio
                entry.champs[match.championId, default: 0] += 1
                counts[augId] = entry
            }
        }

        return counts.sorted { $0.key < $1.key }.map { augId, info in
            let topChamps = info.champs
                .sorted { ($0.value, $1.key) > ($1.value, $0.key) }
                .prefix(3)
                .map(\.key)
            return AugmentArchiveStat(
                augmentId: augId,
                games: info.games,
                wins: info.wins,
                avgDamage: Double(info.dmgSum) / Double(max(info.games, 1)),
                avgKDA: info.kdaSum / Double(max(info.games, 1)),
                topChampionIds: topChamps
            )
        }
    }

    public static func aggregateByTeammate(_ matches: [ArchivedMatch], friends: [LCUFriend]) -> [TeammateArchiveStat] {
        let friendByPuuid: [String: LCUFriend] = Dictionary(
            friends.compactMap { f in f.puuid.map { ($0, f) } },
            uniquingKeysWith: { first, _ in first }
        )

        var map: [String: (name: String, games: Int, wins: Int, kdaSum: Double, dmgSum: Int, lastDate: Date)] = [:]
        for match in matches {
            for mate in match.teammates {
                var entry = map[mate.puuid] ?? (mate.displayName, 0, 0, 0.0, 0, .distantPast)
                entry.games += 1
                if match.win { entry.wins += 1 }
                entry.kdaSum += match.kdaRatio
                entry.dmgSum += match.damageToChampions
                if match.playedAt > entry.lastDate {
                    entry.lastDate = match.playedAt
                    if !mate.displayName.isEmpty { entry.name = mate.displayName }
                }
                map[mate.puuid] = entry
            }
        }

        return map.sorted { $0.key < $1.key }.map { puuid, info in
            let friend = friendByPuuid[puuid]
            let displayName = friend?.displayRiotId ?? info.name
            return TeammateArchiveStat(
                puuid: puuid,
                displayName: displayName,
                isFriend: friend != nil,
                games: info.games,
                wins: info.wins,
                avgKDA: info.kdaSum / Double(max(info.games, 1)),
                avgDamage: Double(info.dmgSum) / Double(max(info.games, 1)),
                lastPlayedAt: info.lastDate
            )
        }
    }

    private static func extractPlayerDisplayName(_ p: [String: Any]) -> String {
        let gName = (p["riotIdGameName"] as? String) ?? ""
        let gTag = (p["riotIdTagline"] as? String) ?? ""
        if !gName.isEmpty {
            return gTag.isEmpty ? gName : "\(gName)#\(gTag)"
        }
        return (p["summonerName"] as? String) ?? "Player"
    }

    // MARK: - #1 Broken Augment Combo Matrix & Lobby Meta Radar (All 10 Players per Match)

    public static func aggregateAugmentCombos(_ matches: [ArchivedMatch], minGames: Int = 3) -> [AugmentComboStat] {
        var pairs: [String: (a: Int, b: Int, games: Int, wins: Int, champs: [Int: Int])] = [:]

        func recordSample(championId: Int, win: Bool, augments: [Int]) {
            let unique = Array(Set(augments)).sorted()
            guard unique.count >= 2 else { return }
            for i in 0..<(unique.count - 1) {
                for j in (i + 1)..<unique.count {
                    let a = unique[i]
                    let b = unique[j]
                    let key = "\(a)-\(b)"
                    var entry = pairs[key] ?? (a, b, 0, 0, [:])
                    entry.games += 1
                    if win { entry.wins += 1 }
                    entry.champs[championId, default: 0] += 1
                    pairs[key] = entry
                }
            }
        }

        for match in matches {
            let samples = match.lobbySamples
            if !samples.isEmpty {
                for s in samples {
                    recordSample(championId: s.championId, win: s.win, augments: s.augmentIds)
                }
            } else {
                recordSample(championId: match.championId, win: match.win, augments: match.augmentIds)
            }
        }

        return pairs.sorted { $0.key < $1.key }.map(\.value)
            .filter { $0.games >= minGames }
            .map { info in
                let topChamps = info.champs.sorted { ($0.value, $1.key) > ($1.value, $0.key) }.prefix(3).map(\.key)
                return AugmentComboStat(
                    augA: info.a,
                    augB: info.b,
                    games: info.games,
                    wins: info.wins,
                    topChampionIds: topChamps
                )
            }
            .sorted { lhs, rhs in
                if abs(lhs.winRate - rhs.winRate) > 0.01 { return lhs.winRate > rhs.winRate }
                return lhs.games > rhs.games
            }
    }

    public static func aggregateLobbyMetaChampions(_ matches: [ArchivedMatch], minGames: Int = 5) -> [LobbyMetaChampionStat] {
        var counts: [Int: (games: Int, wins: Int)] = [:]
        for match in matches {
            let samples = match.lobbySamples
            if !samples.isEmpty {
                for s in samples {
                    var entry = counts[s.championId] ?? (0, 0)
                    entry.games += 1
                    if s.win { entry.wins += 1 }
                    counts[s.championId] = entry
                }
            } else {
                var entry = counts[match.championId] ?? (0, 0)
                entry.games += 1
                if match.win { entry.wins += 1 }
                counts[match.championId] = entry
            }
        }

        return counts
            .filter { $0.value.games >= minGames }
            .sorted { $0.key < $1.key }
            .map { cid, info in
                LobbyMetaChampionStat(championId: cid, games: info.games, wins: info.wins)
            }
            .sorted { lhs, rhs in
                if abs(lhs.winRate - rhs.winRate) > 0.01 { return lhs.winRate > rhs.winRate }
                return lhs.games > rhs.games
            }
    }

    // MARK: - #4 Nemesis & Rivalry Tracker (Opponents Faced Across Matches)

    public static func aggregateRivals(_ matches: [ArchivedMatch]) -> [RivalArchiveStat] {
        var map: [String: (name: String, games: Int, wins: Int, lastDate: Date)] = [:]
        for match in matches {
            for opp in match.opponents {
                var entry = map[opp.puuid] ?? (opp.displayName, 0, 0, .distantPast)
                entry.games += 1
                if match.win { entry.wins += 1 }
                if match.playedAt > entry.lastDate {
                    entry.lastDate = match.playedAt
                    if !opp.displayName.isEmpty { entry.name = opp.displayName }
                }
                map[opp.puuid] = entry
            }
        }
        return map.sorted { $0.key < $1.key }.map { puuid, info in
            RivalArchiveStat(
                puuid: puuid,
                displayName: info.name,
                games: info.games,
                wins: info.wins,
                lastPlayedAt: info.lastDate
            )
        }
    }

    // MARK: - Kryptonite Champions (Winrate vs Specific Enemy Champions)

    /// Computes your winrate whenever a specific champion is on the ENEMY team.
    /// In every match, enemy players have `sample.win != match.win`, so this works immediately on all synced matches.
    public static func aggregateEnemyChampions(_ matches: [ArchivedMatch]) -> [EnemyChampionStat] {
        var map: [Int: (games: Int, wins: Int, lastDate: Date)] = [:]
        for match in matches {
            let enemyChampIds = Set(
                match.lobbySamples
                    .filter { $0.win != match.win }
                    .map(\.championId)
            )
            for cid in enemyChampIds {
                var entry = map[cid] ?? (0, 0, .distantPast)
                entry.games += 1
                if match.win { entry.wins += 1 }
                if match.playedAt > entry.lastDate { entry.lastDate = match.playedAt }
                map[cid] = entry
            }
        }
        return map.sorted { $0.key < $1.key }.map { cid, info in
            EnemyChampionStat(
                championId: cid,
                games: info.games,
                wins: info.wins,
                lastPlayedAt: info.lastDate
            )
        }
    }

    // MARK: - Session Grouping & Tilt / Session Fatigue Detector

    private static func splitChronologicalSessions(
        _ matches: [ArchivedMatch],
        sessionGapMinutes: Int = 45
    ) -> [[ArchivedMatch]] {
        let sorted = matches.sorted { lhs, rhs in
            if lhs.playedAt != rhs.playedAt { return lhs.playedAt < rhs.playedAt }
            return lhs.gameId < rhs.gameId
        }
        guard !sorted.isEmpty else { return [] }

        let gapSeconds = TimeInterval(max(sessionGapMinutes, 1) * 60)
        var sessions: [[ArchivedMatch]] = []
        var currentSession: [ArchivedMatch] = []

        for match in sorted {
            if let last = currentSession.last,
               match.playedAt.timeIntervalSince(last.playedAt) > gapSeconds {
                sessions.append(currentSession)
                currentSession = [match]
            } else {
                currentSession.append(match)
            }
        }
        if !currentSession.isEmpty {
            sessions.append(currentSession)
        }
        return sessions
    }

    /// Groups chronological matches into gaming sessions (split by >45m gap by default).
    /// Returns sessions ordered newest-first, while `sessionIndex` numbers them 1...N chronologically.
    public static func computeGamingSessions(
        _ matches: [ArchivedMatch],
        sessionGapMinutes: Int = 45
    ) -> [GamingSession] {
        let rawSessions = splitChronologicalSessions(matches, sessionGapMinutes: sessionGapMinutes)
        guard !rawSessions.isEmpty else { return [] }

        let built: [GamingSession] = rawSessions.enumerated().map { idx, list in
            let first = list[0]
            let last = list[list.count - 1]
            let startedAt = first.playedAt
            let endedAt = last.playedAt.addingTimeInterval(TimeInterval(max(last.durationSeconds, 0)))
            let playDuration = list.reduce(0) { $0 + max($1.durationSeconds, 0) }
            let spanSeconds = max(Int(endedAt.timeIntervalSince(startedAt)), playDuration)
            let wins = list.filter(\.win).count
            let games = list.count
            let wr = games > 0 ? (Double(wins) / Double(games)) * 100.0 : 0.0
            let avgDPM = games > 0 ? Int(round(list.reduce(0.0) { $0 + $1.damagePerMinute } / Double(games))) : 0
            let totalK = list.reduce(0) { $0 + $1.kills }
            let totalD = list.reduce(0) { $0 + $1.deaths }
            let totalA = list.reduce(0) { $0 + $1.assists }
            let avgKDA = Double(totalK + totalA) / Double(max(totalD, 1))

            var champCounts: [Int: (games: Int, wins: Int)] = [:]
            for m in list where m.championId > 0 {
                var c = champCounts[m.championId] ?? (0, 0)
                c.games += 1
                if m.win { c.wins += 1 }
                champCounts[m.championId] = c
            }
            let topChamp = champCounts.max { lhs, rhs in
                if lhs.value.games != rhs.value.games { return lhs.value.games < rhs.value.games }
                return lhs.value.wins < rhs.value.wins
            }?.key

            return GamingSession(
                id: "\(first.gameId)-\(idx + 1)",
                sessionIndex: idx + 1,
                startedAt: startedAt,
                endedAt: endedAt,
                playDurationSeconds: playDuration,
                spanSeconds: spanSeconds,
                matches: list.reversed(),
                games: games,
                wins: wins,
                losses: games - wins,
                winRate: wr,
                avgDPM: avgDPM,
                avgKDA: avgKDA,
                topChampionId: topChamp
            )
        }
        return built.reversed()
    }

    public static func computeSessionTiltMetrics(
        _ matches: [ArchivedMatch],
        sessionGapMinutes: Int = 45
    ) -> SessionTiltMetrics {
        let sessions = splitChronologicalSessions(matches, sessionGapMinutes: sessionGapMinutes)
        guard !sessions.isEmpty else {
            return SessionTiltMetrics(
                totalSessions: 0, avgGamesPerSession: 0,
                warmUpGames: 0, warmUpWins: 0,
                earlySessionGames: 0, earlySessionWins: 0,
                lateSessionGames: 0, lateSessionWins: 0,
                postTwoLossGames: 0, postTwoLossWins: 0,
                verdictTitle: "NO DATA",
                verdictSubtitle: "Sync match history to analyze session fatigue and tilt.",
                isWarning: false
            )
        }

        var warmUpG = 0, warmUpW = 0
        var earlyG = 0, earlyW = 0
        var lateG = 0, lateW = 0
        var post2LossG = 0, post2LossW = 0

        for session in sessions {
            var consecutiveLosses = 0
            for (idx, m) in session.enumerated() {
                let gameNum = idx + 1
                if gameNum == 1 {
                    warmUpG += 1
                    if m.win { warmUpW += 1 }
                }
                if gameNum <= 3 {
                    earlyG += 1
                    if m.win { earlyW += 1 }
                } else {
                    lateG += 1
                    if m.win { lateW += 1 }
                }
                if consecutiveLosses >= 2 {
                    post2LossG += 1
                    if m.win { post2LossW += 1 }
                }
                consecutiveLosses = m.win ? 0 : (consecutiveLosses + 1)
            }
        }

        let avgPerSession = Double(matches.count) / Double(max(sessions.count, 1))
        let warmUpWR = warmUpG > 0 ? (Double(warmUpW) / Double(warmUpG)) * 100.0 : 0
        let earlyWR = earlyG > 0 ? (Double(earlyW) / Double(earlyG)) * 100.0 : 0
        let lateWR = lateG > 0 ? (Double(lateW) / Double(lateG)) * 100.0 : 0
        let post2WR = post2LossG > 0 ? (Double(post2LossW) / Double(post2LossG)) * 100.0 : 0

        let (verdictTitle, verdictSubtitle, isWarning): (String, String, Bool) = {
            if post2LossG >= 5 && post2WR < 42.0 {
                return (
                    "STOP AFTER 2 LOSSES",
                    String(format: "Your WR drops to %.1f%% after 2+ consecutive losses in a session — take a break to reset.", post2WR),
                    true
                )
            } else if lateG >= 8 && (earlyWR - lateWR) >= 7.0 {
                return (
                    "MARATHON FATIGUE",
                    String(format: "Games 1–3 average %.1f%% WR, dropping to %.1f%% WR at Game 4+. Shorter sessions win more.", earlyWR, lateWR),
                    true
                )
            } else if warmUpG >= 5 && warmUpWR < 43.0 && earlyWR >= 49.0 {
                return (
                    "SLOW WARM-UP",
                    String(format: "Game 1 starts cold at %.1f%% WR, then your form stabilizes in Games 2–3.", warmUpWR),
                    false
                )
            } else if lateG >= 8 && lateWR >= earlyWR + 3.0 {
                return (
                    "ENDURANCE GRINDER",
                    String(format: "You heat up in long sessions — Game 4+ WR (%.1f%%) beats your early games (%.1f%%).", lateWR, earlyWR),
                    false
                )
            } else {
                return (
                    "TILT-PROOF MENTAL",
                    "Consistent win rate across session length and loss streaks — strong emotional discipline.",
                    false
                )
            }
        }()

        return SessionTiltMetrics(
            totalSessions: sessions.count,
            avgGamesPerSession: avgPerSession,
            warmUpGames: warmUpG,
            warmUpWins: warmUpW,
            earlySessionGames: earlyG,
            earlySessionWins: earlyW,
            lateSessionGames: lateG,
            lateSessionWins: lateW,
            postTwoLossGames: post2LossG,
            postTwoLossWins: post2LossW,
            verdictTitle: verdictTitle,
            verdictSubtitle: verdictSubtitle,
            isWarning: isWarning
        )
    }

    // MARK: - #5 Playstyle DNA (6-Axis Radar + Time-of-Day + Match Duration Curve)

    public static func computePlaystyleDNA(_ matches: [ArchivedMatch]) -> PlaystyleDNA {
        let count = max(matches.count, 1)
        let rich = matches.filter(\.hasRichTelemetry)
        let richCount = max(rich.count, 1)

        let avgDPM = matches.reduce(0.0) { $0 + $1.damagePerMinute } / Double(count)
        let avgTanked = Double(rich.reduce(0) { $0 + $1.totalTanked }) / Double(richCount)
        let avgSupport = Double(rich.reduce(0) { $0 + $1.totalAllySupport }) / Double(richCount)
        // Every map has its own pace, and one side of its own: snowballs on the bridge, vision on the Rift, crowd control in the Arena.
        let mode = matches.first?.appMode ?? .aram
        let full: (damage: Double, tanked: Double, support: Double, kills: Double, kda: Double)
        switch mode {
        case .aram: full = (2800, 65_000, 12_000, 82, 5)
        case .summonersRift: full = (1100, 60_000, 8_000, 72, 4.5)
        case .arena: full = (2200, 90_000, 14_000, 62, 4)
        }
        let avgSnowballs = Double(rich.reduce(0) { $0 + $1.snowballsHit }) / Double(richCount)
        let avgKP = (rich.reduce(0.0) { $0 + $1.killParticipation } / Double(richCount)) * 100.0
        let avgKDA = matches.reduce(0.0) { $0 + $1.kdaRatio } / Double(count)

        func score(_ value: Double, of full: Double) -> Double { min(max(value / full, 0.08), 1.0) }
        let dmgScore = score(avgDPM, of: full.damage)
        let tankScore = score(avgTanked, of: full.tanked)
        let supScore = score(avgSupport, of: full.support)
        let snowScore = mode == .aram ? score(avgSnowballs, of: 10) : 0
        let kpScore = score(avgKP, of: full.kills)
        let survScore = score(avgKDA, of: full.kda)
        let own: DNAAxis
        switch mode {
        case .aram:
            own = DNAAxis(id: "snow", label: "SNOWBALL", score: snowScore, rawLabel: String(format: "%.1f/g", avgSnowballs))
        case .summonersRift:
            let vision = matches.reduce(0.0) { $0 + Double($1.visionScore) / max(1, Double($1.durationSeconds) / 60) } / Double(count)
            own = DNAAxis(id: "vision", label: "VISION", score: score(vision, of: 1.8), rawLabel: String(format: "%.2f/m", vision))
        case .arena:
            let control = Double(rich.reduce(0) { $0 + $1.timeCCingOthers }) / Double(richCount)
            own = DNAAxis(id: "control", label: "CROWD CONTROL", score: score(control, of: 40), rawLabel: String(format: "%.0f/g", control))
        }

        let axes: [DNAAxis] = [
            DNAAxis(id: "dmg", label: "DAMAGE", score: dmgScore, rawLabel: "\(Int(avgDPM))/m"),
            DNAAxis(id: "tank", label: "FRONTLINE", score: tankScore, rawLabel: "\(Int(avgTanked / 1000))k"),
            DNAAxis(id: "sup", label: "SUPPORT", score: supScore, rawLabel: "\(Int(avgSupport).formatted())"),
            own,
            DNAAxis(id: "kp", label: "KILL PART.", score: kpScore, rawLabel: String(format: "%.0f%%", avgKP)),
            DNAAxis(id: "surv", label: "KDA / SURV", score: survScore, rawLabel: String(format: "%.2f", avgKDA))
        ]

        // Archetype classification
        let (title, subtitle): (String, String) = {
            if snowScore >= 0.72 && dmgScore >= 0.65 {
                return ("Snowball hunter", "You open the fights with your snowball, and most of them land.")
            } else if dmgScore >= 0.72 && tankScore < 0.55 {
                return ("Glass cannon", "You deal a lot of damage, mostly from behind everybody else.")
            } else if tankScore >= 0.68 {
                return ("Front line", "You take the hits that would have killed the others.")
            } else if supScore >= 0.62 {
                return ("Guardian", "You heal and shield a lot, and you are there for nearly every kill.")
            } else if kpScore >= 0.72 && survScore >= 0.65 {
                return ("Careful fighter", "You are in almost every fight and seldom die in it.")
            } else {
                return ("Brawler", "A bit of everything. You take what the game hands you and run with it.")
            }
        }()

        // Time-of-Day Winrate Buckets
        let cal = Calendar.current
        var tMap: [Int: (games: Int, wins: Int)] = [0: (0, 0), 1: (0, 0), 2: (0, 0), 3: (0, 0)]
        for m in matches {
            let hour = cal.component(.hour, from: m.playedAt)
            let bucket: Int
            switch hour {
            case 6..<12: bucket = 0
            case 12..<18: bucket = 1
            case 18..<24: bucket = 2
            default: bucket = 3
            }
            var entry = tMap[bucket] ?? (0, 0)
            entry.games += 1
            if m.win { entry.wins += 1 }
            tMap[bucket] = entry
        }

        let timeBuckets: [TimeBucketStat] = [
            TimeBucketStat(id: "morning", label: "MORNING", hoursLabel: "06:00–12:00", games: tMap[0]?.games ?? 0, wins: tMap[0]?.wins ?? 0),
            TimeBucketStat(id: "afternoon", label: "AFTERNOON", hoursLabel: "12:00–18:00", games: tMap[1]?.games ?? 0, wins: tMap[1]?.wins ?? 0),
            TimeBucketStat(id: "evening", label: "EVENING", hoursLabel: "18:00–00:00", games: tMap[2]?.games ?? 0, wins: tMap[2]?.wins ?? 0),
            TimeBucketStat(id: "night", label: "LATE NIGHT", hoursLabel: "00:00–06:00", games: tMap[3]?.games ?? 0, wins: tMap[3]?.wins ?? 0)
        ]

        // Match Duration Winrate Curve
        var dFast = (games: 0, wins: 0)
        var dMid = (games: 0, wins: 0)
        var dLong = (games: 0, wins: 0)
        for m in matches where m.durationSeconds > 120 {
            if m.durationSeconds < 14 * 60 {
                dFast.games += 1
                if m.win { dFast.wins += 1 }
            } else if m.durationSeconds < 20 * 60 {
                dMid.games += 1
                if m.win { dMid.wins += 1 }
            } else {
                dLong.games += 1
                if m.win { dLong.wins += 1 }
            }
        }

        let durationBuckets: [DurationBucketStat] = [
            DurationBucketStat(id: "fast", label: "STOMP (<14M)", games: dFast.games, wins: dFast.wins),
            DurationBucketStat(id: "mid", label: "STANDARD (14–20M)", games: dMid.games, wins: dMid.wins),
            DurationBucketStat(id: "long", label: "MARATHON (20M+)", games: dLong.games, wins: dLong.wins)
        ]

        let goldMatches = matches.filter { $0.goldEarned > 0 }
        let avgDmgPer1kGold = goldMatches.isEmpty
            ? 0
            : goldMatches.reduce(0.0) { $0 + $1.damagePer1kGold } / Double(goldMatches.count)
        let avgDeaths = Double(matches.reduce(0) { $0 + $1.deaths }) / Double(count)
        let avgKAPerDeath = matches.reduce(0.0) { $0 + $1.kaPerDeath } / Double(count)
        let sessionTilt = computeSessionTiltMetrics(matches)

        return PlaystyleDNA(
            archetypeTitle: title,
            archetypeSubtitle: subtitle,
            axes: axes,
            timeBuckets: timeBuckets,
            durationBuckets: durationBuckets,
            sessionTilt: sessionTilt,
            avgDamagePer1kGold: avgDmgPer1kGold,
            avgDeaths: avgDeaths,
            avgKAPerDeath: avgKAPerDeath
        )
    }

    // MARK: - Class / Role Performance Breakdown

    public static func computeClassBreakdown(
        _ matches: [ArchivedMatch],
        championsById: [Int: ChampionSummary]
    ) -> [ClassBreakdownStat] {
        var map: [String: (games: Int, wins: Int, goldEffSum: Double, goldEffCount: Int, champs: [Int: (g: Int, w: Int)])] = [:]

        for match in matches {
            let primaryRole = championsById[match.championId]?.roles?.first?.uppercased() ?? "OTHER"
            let roleKey = primaryRole.isEmpty ? "OTHER" : primaryRole
            var entry = map[roleKey] ?? (0, 0, 0.0, 0, [:])
            entry.games += 1
            if match.win { entry.wins += 1 }
            if match.goldEarned > 0 {
                entry.goldEffSum += match.damagePer1kGold
                entry.goldEffCount += 1
            }
            var cEntry = entry.champs[match.championId] ?? (0, 0)
            cEntry.g += 1
            if match.win { cEntry.w += 1 }
            entry.champs[match.championId] = cEntry
            map[roleKey] = entry
        }

        return map
            .filter { $0.key != "OTHER" || $0.value.games > 0 }
            .sorted { $0.key < $1.key }
            .map { role, info in
                let qualified = info.champs.filter { $0.value.g >= 2 }
                let pool = qualified.isEmpty ? info.champs : qualified
                let bestChamp = pool.max { lhs, rhs in
                    let lWR = Double(lhs.value.w) / Double(max(lhs.value.g, 1))
                    let rWR = Double(rhs.value.w) / Double(max(rhs.value.g, 1))
                    if abs(lWR - rWR) > 0.001 { return lWR < rWR }
                    return lhs.value.g < rhs.value.g
                }?.key
                let avgGoldEff = info.goldEffCount > 0 ? info.goldEffSum / Double(info.goldEffCount) : 0
                return ClassBreakdownStat(
                    role: role,
                    games: info.games,
                    wins: info.wins,
                    avgDamagePer1kGold: avgGoldEff,
                    bestChampionId: bestChamp
                )
            }
            .sorted { lhs, rhs in
                if abs(lhs.winRate - rhs.winRate) > 0.01 { return lhs.winRate > rhs.winRate }
                return lhs.games > rhs.games
            }
    }

    // MARK: - 1v9 Carry Index & Painful Team Diff Ledger

    public static func computeCarryIndex(
        _ matches: [ArchivedMatch],
        threshold: Double = 0.35
    ) -> CarryIndexMetrics {
        let carryMatches = matches.filter { $0.hasRichTelemetry && $0.teamDamagePercentage >= threshold }
        let wins = carryMatches.filter(\.win).count
        let teamDiffs = carryMatches
            .filter { !$0.win }
            .sorted { lhs, rhs in
                if abs(lhs.teamDamagePercentage - rhs.teamDamagePercentage) > 0.001 {
                    return lhs.teamDamagePercentage > rhs.teamDamagePercentage
                }
                return lhs.damageToChampions > rhs.damageToChampions
            }

        let topDiffs = teamDiffs.prefix(4).map { m in
            TeamDiffMatchSummary(
                gameId: m.gameId,
                championId: m.championId,
                damage: m.damageToChampions,
                teamDamagePct: m.teamDamagePercentage * 100.0,
                kills: m.kills,
                deaths: m.deaths,
                assists: m.assists,
                playedAt: m.playedAt
            )
        }

        return CarryIndexMetrics(
            carryThresholdPct: threshold * 100.0,
            hardCarryGames: carryMatches.count,
            hardCarryWins: wins,
            teamDiffLosses: teamDiffs.count,
            worstTeamDiffs: topDiffs
        )
    }

    // MARK: - Champion Deep-Dive Report

    public static func computeChampionDeepDive(
        championId: Int,
        matches: [ArchivedMatch]
    ) -> ChampionDeepDiveReport {
        let champMatches = matches.filter { $0.championId == championId }
        let allAugs = aggregateByAugment(champMatches)
        let qualifiedAugs = allAugs.filter { $0.games >= 2 }
        let augPool = qualifiedAugs.isEmpty ? allAugs : qualifiedAugs

        let bestAugs = augPool
            .filter { $0.winRate >= 50.0 }
            .sorted { lhs, rhs in
                if abs(lhs.winRate - rhs.winRate) > 0.01 { return lhs.winRate > rhs.winRate }
                return lhs.games > rhs.games
            }
            .prefix(5)

        let bestIds = Set(bestAugs.map(\.augmentId))
        let trapAugs = augPool
            .filter { $0.winRate < 50.0 && !bestIds.contains($0.augmentId) }
            .sorted { lhs, rhs in
                if abs(lhs.winRate - rhs.winRate) > 0.01 { return lhs.winRate < rhs.winRate }
                return lhs.games > rhs.games
            }
            .prefix(3)

        let allEnemies = aggregateEnemyChampions(champMatches)
        let qualifiedEnemies = allEnemies.filter { $0.games >= 2 }
        let enemyPool = qualifiedEnemies.isEmpty ? allEnemies : qualifiedEnemies
        let hardestEnemies = enemyPool
            .filter { $0.winRate < 50.0 }
            .sorted { lhs, rhs in
                if abs(lhs.winRate - rhs.winRate) > 0.01 { return lhs.winRate < rhs.winRate }
                return lhs.losses > rhs.losses
            }
            .prefix(3)

        let bestDmg = champMatches.max { $0.damageToChampions < $1.damageToChampions }
        let bestKDA = champMatches.max { $0.kdaRatio < $1.kdaRatio }

        return ChampionDeepDiveReport(
            championId: championId,
            bestAugments: Array(bestAugs),
            trapAugments: Array(trapAugs),
            hardestEnemies: Array(hardestEnemies),
            bestDamageGame: bestDmg.map { ($0.damageToChampions, $0.kills, $0.deaths, $0.assists, $0.win) },
            bestKDAGame: bestKDA.map { ($0.kills, $0.deaths, $0.assists, $0.damageToChampions, $0.win) }
        )
    }

    // MARK: - Multi-Mode Analytics (Summoner's Rift, Arena & Private Squad League)

    /// Fetches ALL 3 supported modes (ARAM/Mayhem, Summoner's Rift, Arena) across full SGP pagination (up to `maxGames`) for Private Squad League.
    @MainActor
    public static func fetchMultiModeMatchesForPlayer(
        lcu: LCUService,
        puuid: String,
        maxGames: Int = .max,
        onProgress: ((_ scanned: Int, _ found: Int) -> Void)? = nil
    ) async -> (matches: [ArchivedMatch], totalScanned: Int) {
        let sgp = await discoverSGPContext(lcu: lcu, puuid: puuid)

        if let endpoint = sgp.endpoint {
            var startIndex = 0
            var seenIds: Set<Int64> = []
            var allMatches: [ArchivedMatch] = []
            var totalScanned = 0
            let batchSize = 100

            while totalScanned < maxGames && !Task.isCancelled {
                let reqCount = min(batchSize, maxGames - totalScanned)
                let page = await fetchSGPPage(
                    baseURL: endpoint.baseURL,
                    puuid: puuid,
                    token: endpoint.token,
                    startIndex: startIndex,
                    count: reqCount
                )
                if page.isEmpty || Task.isCancelled { break }

                var newInPage = 0
                for game in page {
                    if !seenIds.insert(game.gameId).inserted { continue }
                    newInPage += 1
                    totalScanned += 1

                    let cls = classifyAramMatch(queueId: game.queueId, gameMode: game.gameMode, mapId: game.mapId, augmentIds: game.augmentIds)
                    let mode = AppGameMode.detect(queueId: game.queueId, gameMode: game.gameMode, mapId: game.mapId)
                    guard cls.isAram || mode == .summonersRift || mode == .arena else { continue }
                    allMatches.append(makeArchivedMatch(from: game, isMayhem: cls.isMayhem, includeSocialAndLobby: true))
                }

                onProgress?(totalScanned, allMatches.count)
                if newInPage == 0 || page.count < reqCount { break }
                startIndex += page.count
                if totalScanned < maxGames {
                    try? await Task.sleep(for: .milliseconds(110))
                }
            }

            // Phase B: Per-queue deep scan (`tag=q_<id>`) for Squad members with > 1,000 matches
            if maxGames > 100 && !Task.isCancelled {
                for q in deepScanQueueTags where totalScanned < maxGames && !Task.isCancelled {
                    var tagStartIndex = 0
                    var tagEmptyNewStreak = 0
                    while tagStartIndex < 2000 && totalScanned < maxGames && !Task.isCancelled {
                        let page = await fetchSGPPage(
                            baseURL: endpoint.baseURL,
                            puuid: puuid,
                            token: endpoint.token,
                            startIndex: tagStartIndex,
                            count: batchSize,
                            queueTag: q.tag
                        )
                        if page.isEmpty || Task.isCancelled { break }

                        var newInPage = 0
                        for game in page {
                            if !seenIds.insert(game.gameId).inserted { continue }
                            newInPage += 1
                            totalScanned += 1

                            let cls = classifyAramMatch(queueId: game.queueId, gameMode: game.gameMode, mapId: game.mapId, augmentIds: game.augmentIds)
                            let mode = AppGameMode.detect(queueId: game.queueId, gameMode: game.gameMode, mapId: game.mapId)
                            guard cls.isAram || mode == .summonersRift || mode == .arena else { continue }
                            allMatches.append(makeArchivedMatch(from: game, isMayhem: cls.isMayhem, includeSocialAndLobby: true))
                        }

                        tagStartIndex += page.count
                        if newInPage > 0 {
                            tagEmptyNewStreak = 0
                            onProgress?(totalScanned, allMatches.count)
                        } else {
                            tagEmptyNewStreak += 1
                        }
                        if page.count < batchSize || tagEmptyNewStreak >= 12 { break }
                        try? await Task.sleep(for: .milliseconds(110))
                    }
                }
            }
            return (allMatches.sorted { $0.playedAt > $1.playedAt }, totalScanned)
        }
        return ([], 0)
    }

    public static func aggregateByRiftRole(_ matches: [ArchivedMatch]) -> [RiftRoleStat] {
        let grouped = Dictionary(grouping: matches, by: \.normalizedRole)
        let order = ["TOP", "JUNGLE", "MID", "BOT", "SUP", "FILL"]
        return order.compactMap { role in
            guard let list = grouped[role], !list.isEmpty else { return nil }
            let wins = list.filter(\.win).count
            let totalK = list.reduce(0) { $0 + $1.kills }
            let totalD = list.reduce(0) { $0 + $1.deaths }
            let totalA = list.reduce(0) { $0 + $1.assists }
            let kda = Double(totalK + totalA) / Double(max(totalD, 1))
            let avgCS = list.reduce(0.0) { $0 + $1.csPerMinute } / Double(list.count)
            let avgVis = Double(list.reduce(0) { $0 + $1.visionScore }) / Double(list.count)
            let avgDmg = list.reduce(0) { $0 + $1.damageToChampions } / list.count
            return RiftRoleStat(
                role: role,
                games: list.count,
                wins: wins,
                avgKDA: kda,
                avgCSPerMin: avgCS,
                avgVision: avgVis,
                avgDamage: avgDmg
            )
        }
    }

    public static func computeRiftOverviewMetrics(_ matches: [ArchivedMatch]) -> RiftOverviewMetrics {
        guard !matches.isEmpty else { return .empty }
        let sorted = matches.sorted { lhs, rhs in
            if lhs.playedAt != rhs.playedAt { return lhs.playedAt > rhs.playedAt }
            return lhs.gameId > rhs.gameId
        }
        let wins = sorted.filter(\.win).count
        let totalK = sorted.reduce(0) { $0 + $1.kills }
        let totalD = sorted.reduce(0) { $0 + $1.deaths }
        let totalA = sorted.reduce(0) { $0 + $1.assists }
        let kda = Double(totalK + totalA) / Double(max(totalD, 1))
        let avgCS = sorted.reduce(0.0) { $0 + $1.csPerMinute } / Double(sorted.count)
        let avgVis = sorted.reduce(0.0) { $0 + $1.visionPerMinute } / Double(sorted.count)
        let avgDmg = sorted.reduce(0) { $0 + $1.damageToChampions } / sorted.count

        var streak = 0
        if let firstWin = sorted.first?.win {
            for m in sorted {
                if m.win == firstWin { streak += firstWin ? 1 : -1 } else { break }
            }
        }
        let roles = aggregateByRiftRole(sorted).sorted { $0.games > $1.games }
        return RiftOverviewMetrics(
            totalGames: sorted.count,
            wins: wins,
            losses: sorted.count - wins,
            winRate: Double(wins) / Double(sorted.count) * 100.0,
            avgKDA: kda,
            avgCSPerMin: avgCS,
            avgVisionPerMin: avgVis,
            avgDamage: avgDmg,
            currentStreak: streak,
            primaryRole: roles.first?.role ?? "—"
        )
    }

    public static func computeArenaOverviewMetrics(_ matches: [ArchivedMatch]) -> ArenaOverviewMetrics {
        guard !matches.isEmpty else { return .empty }
        var hist = Array(repeating: 0, count: 8)
        var firsts = 0
        var top4 = 0
        var placementSum = 0
        var placementCount = 0

        for m in matches {
            let p = m.placement > 0 ? min(max(m.placement, 1), 8) : (m.win ? 2 : 6)
            hist[p - 1] += 1
            if p == 1 { firsts += 1 }
            if m.win { top4 += 1 }
            placementSum += p
            placementCount += 1
        }
        let totalK = matches.reduce(0) { $0 + $1.kills }
        let totalD = matches.reduce(0) { $0 + $1.deaths }
        let totalA = matches.reduce(0) { $0 + $1.assists }
        let avgKDA = Double(totalK + totalA) / Double(max(totalD, 1))
        let avgDmg = matches.reduce(0) { $0 + $1.damageToChampions } / matches.count

        return ArenaOverviewMetrics(
            totalGames: matches.count,
            firstPlaces: firsts,
            top4Count: top4,
            avgPlacement: placementCount > 0 ? Double(placementSum) / Double(placementCount) : 0,
            placementHistogram: hist,
            avgDamage: avgDmg,
            avgKDA: avgKDA
        )
    }

    public static func aggregateArenaDuos(_ matches: [ArchivedMatch]) -> [ArenaDuoStat] {
        var acc: [String: (name: String, games: Int, firsts: Int, top4: Int, placeSum: Int)] = [:]
        for m in matches {
            let p = m.placement > 0 ? min(max(m.placement, 1), 8) : (m.win ? 2 : 6)
            for tm in m.teammates {
                let key = tm.puuid.lowercased()
                var cur = acc[key] ?? (tm.displayName, 0, 0, 0, 0)
                if !tm.displayName.isEmpty { cur.name = tm.displayName }
                cur.games += 1
                if p == 1 { cur.firsts += 1 }
                if m.win { cur.top4 += 1 }
                cur.placeSum += p
                acc[key] = cur
            }
        }
        return acc.sorted { $0.key < $1.key }.map { key, v in
            ArenaDuoStat(
                puuid: key,
                displayName: v.name,
                games: v.games,
                firstPlaces: v.firsts,
                top4Count: v.top4,
                avgPlacement: Double(v.placeSum) / Double(max(v.games, 1))
            )
        }.sorted { lhs, rhs in
            if lhs.games != rhs.games { return lhs.games > rhs.games }
            return lhs.avgPlacement < rhs.avgPlacement
        }
    }
}
