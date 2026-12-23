import Foundation

public struct LCUService: Sendable {
    public let client: LCUClient

    private static let sharedDecoder = JSONDecoder()
    private static let sgpURLRegex = try? NSRegularExpression(pattern: #"https://[a-zA-Z0-9\-\.]+\.sgp\.pvp\.net"#)
    private static let liveClientSession: URLSession = {
        let delegate = LocalhostTrustDelegate()
        let config = URLSessionConfiguration.ephemeral
        config.timeoutIntervalForRequest = 2.5
        config.timeoutIntervalForResource = 4.0
        return URLSession(configuration: config, delegate: delegate, delegateQueue: nil)
    }()

    public init(client: LCUClient) {
        self.client = client
    }

    public func getCurrentSummoner() async throws -> CurrentSummoner {
        try await client.get("/lol-summoner/v1/current-summoner")
    }

    /// Looks up any player on the local client's region by Riot ID (`gameName#tagLine`) or legacy name.
    public func lookupSummoner(query: String) async throws -> CurrentSummoner {
        let trimmed = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { throw LCUError.invalidURL }

        // 1) Primary: `/lol-summoner/v1/summoners?name=GameName%23TagLine` returns full CurrentSummoner (summonerId, puuid, profileIconId, summonerLevel).
        var directComps = URLComponents()
        directComps.path = "/lol-summoner/v1/summoners"
        directComps.queryItems = [URLQueryItem(name: "name", value: trimmed)]
        if let path = directComps.string,
           let found: CurrentSummoner = try? await client.get(path) {
            return found
        }

        // 2) Fallback: `/lol-summoner/v1/alias/lookup` -> returns `{ puuid, alias: { gameName, tagLine } }` -> resolve full summoner by puuid.
        if trimmed.contains("#") {
            let parts = trimmed.split(separator: "#", maxSplits: 1).map(String.init)
            let gn = parts[0].trimmingCharacters(in: .whitespacesAndNewlines)
            let tl = parts.count > 1 ? parts[1].trimmingCharacters(in: .whitespacesAndNewlines) : ""
            var aliasComps = URLComponents()
            aliasComps.path = "/lol-summoner/v1/alias/lookup"
            aliasComps.queryItems = [
                URLQueryItem(name: "gameName", value: gn),
                URLQueryItem(name: "tagLine", value: tl)
            ]
            if let aliasPath = aliasComps.string,
               let data = try? await client.requestData(path: aliasPath),
               let obj = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
               let puuid = obj["puuid"] as? String, !puuid.isEmpty {
                if let byPuuid: CurrentSummoner = try? await client.get("/lol-summoner/v2/summoners/puuid/\(puuid)") {
                    return byPuuid
                }
                return CurrentSummoner(
                    summonerId: 0,
                    puuid: puuid,
                    gameName: gn,
                    tagLine: tl,
                    displayName: gn,
                    profileIconId: nil,
                    summonerLevel: nil
                )
            }
        }

        throw LCUError.httpError(statusCode: 404, body: "Summoner not found")
    }

    public func getRankedStats(puuid: String) async -> RankedStatsResponse? {
        try? await client.get("/lol-ranked/v1/ranked-stats/\(puuid)")
    }

    public func getChampionMastery(puuid: String) async -> [LCUChampionMastery] {
        (try? await client.get("/lol-champion-mastery/v1/\(puuid)/champion-mastery")) ?? []
    }

    public func getGameflowPhase() async throws -> GameflowPhase {
        let data = try await client.requestData(path: "/lol-gameflow/v1/gameflow-phase")
        let raw = String(data: data, encoding: .utf8) ?? ""
        return GameflowPhase(rawPhase: raw)
    }

    public func getGameflowSessionRawData() async throws -> Data {
        try await client.requestData(path: "/lol-gameflow/v1/session")
    }

    public func getGameVersion() async -> String? {
        guard let data = try? await client.requestData(path: "/lol-patch/v1/game-version"),
              let raw = String(data: data, encoding: .utf8) else {
            return nil
        }
        let cleaned = raw.trimmingCharacters(in: CharacterSet(charactersIn: "\" \n\r"))
        return cleaned.isEmpty ? nil : cleaned
    }

    /// Official Riot local Live Client Data API (`127.0.0.1:2999`, zero memory access).
    public func getLiveClientAllGameData() async -> Data? {
        guard let url = URL(string: "https://127.0.0.1:2999/liveclientdata/allgamedata") else { return nil }
        do {
            let (data, response) = try await Self.liveClientSession.data(from: url)
            if let http = response as? HTTPURLResponse, (200...299).contains(http.statusCode), !data.isEmpty {
                return data
            }
        } catch {}
        return nil
    }

    public func getLobby() async throws -> LobbySession {
        try await client.get("/lol-lobby/v2/lobby")
    }

    public func getChampSelectSession() async throws -> ChampSelectSession {
        try await client.get("/lol-champ-select/v1/session")
    }

    public func benchSwap(championId: Int) async throws {
        try await client.postEmpty("/lol-champ-select/v1/session/bench/swap/\(championId)")
    }

    public func acceptReadyCheck() async throws {
        try await client.postEmpty("/lol-matchmaking/v1/ready-check/accept")
    }

    public func declineReadyCheck() async throws {
        try await client.postEmpty("/lol-matchmaking/v1/ready-check/decline")
    }

    /// Restarts the League Client UX process without logging out or leaving your party.
    public func restartClientUX() async throws {
        try await client.postEmpty("/riotclient/kill-and-restart-ux")
    }

    public func getHonorBallot() async throws -> HonorBallot {
        if let v2: HonorBallot = try? await client.get("/lol-honor-v2/v1/ballot"),
           !v2.allEligible.isEmpty {
            return v2
        }
        if let v1: HonorBallot = try? await client.get("/lol-honor/v1/ballot"),
           !v1.allEligible.isEmpty {
            return v1
        }
        return try await client.get("/lol-honor-v2/v1/ballot")
    }

    /// Modern League Ceremony V3 Honor endpoint (`POST /lol-honor/v1/honor`).
    public func honorPlayerV3(_ request: HonorPlayerV3Request) async throws {
        try await client.post("/lol-honor/v1/honor", body: request)
    }

    /// Legacy Honor V2 endpoint fallback (`POST /lol-honor-v2/v1/honor-player`).
    public func honorPlayer(_ request: HonorPlayerRequest) async throws {
        try await client.post("/lol-honor-v2/v1/honor-player", body: request)
    }

    /// Returns dictionary of challengeId -> LCUChallenge for all challenges of local player.
    public func getLocalPlayerChallenges() async throws -> [LCUChallenge] {
        let data = try await client.requestData(path: "/lol-challenges/v1/challenges/local-player")
        let dict = try Self.sharedDecoder.decode([String: LCUChallenge].self, from: data)
        return dict.values.sorted { lhs, rhs in
            if lhs.normalizedCategory != rhs.normalizedCategory {
                return lhs.normalizedCategory < rhs.normalizedCategory
            }
            return lhs.name < rhs.name
        }
    }

    public func getMatchHistory(puuid: String, begIndex: Int = 0, endIndex: Int = 40) async throws -> [LCUMatchSummary] {
        let path = "/lol-match-history/v1/products/lol/\(puuid)/matches?begIndex=\(begIndex)&endIndex=\(endIndex)"
        let response: LCUMatchHistoryResponse = try await client.get(path)
        return response.games?.games ?? []
    }

    public func getMatchDetails(gameId: Int64) async throws -> LCUMatchSummary {
        try await client.get("/lol-match-history/v1/games/\(gameId)")
    }

    public func getEOGStatsBlock() async throws -> EOGStatsBlock {
        try await client.get("/lol-end-of-game/v1/eog-stats-block")
    }

    // MARK: - Challenge Token & Title Preferences

    public func getChallengePlayerSummary() async throws -> ChallengePlayerSummary {
        try await client.get("/lol-challenges/v1/summary-player-data/local-player")
    }

    public func getAllTitles() async throws -> [ChallengeTitle] {
        for path in ["/lol-challenges/v1/titles/all", "/lol-challenges/v2/titles/all"] {
            if let data = try? await client.requestData(path: path) {
                let parsed = Self.decodeTitles(from: data)
                if !parsed.isEmpty { return parsed }
            }
        }
        return []
    }

    public func getUnlockedTitles() async throws -> [ChallengeTitle] {
        for path in ["/lol-challenges/v1/titles/local-player", "/lol-challenges/v2/titles/local-player"] {
            if let data = try? await client.requestData(path: path) {
                let parsed = Self.decodeTitles(from: data)
                if !parsed.isEmpty {
                    // Only keep titles that aren't explicitly marked locked
                    return parsed.filter { $0.isUnlocked != false }
                }
            }
        }
        return []
    }

    private static func decodeTitles(from data: Data) -> [ChallengeTitle] {
        if let array = try? JSONDecoder().decode([ChallengeTitle].self, from: data) {
            return array
                .filter { !$0.name.isEmpty }
                .sorted { $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending }
        }
        if let dict = try? JSONDecoder().decode([String: ChallengeTitle].self, from: data) {
            return dict.values
                .filter { !$0.name.isEmpty }
                .sorted { $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending }
        }
        return []
    }

    public func updateChallengePreferences(_ request: UpdateChallengePreferencesRequest) async throws {
        try await client.post("/lol-challenges/v1/update-player-preferences", body: request)
    }

    // MARK: - Profile Background & SGP Session Tokens

    public func setProfileBackground(skinId: Int) async throws {
        let req = SummonerProfileUpdateRequest(backgroundSkinId: skinId)
        try await client.post("/lol-summoner/v1/current-summoner/summoner-profile", body: req)
    }

    // MARK: - Chat Presence / Appear Offline

    public func getChatMe() async throws -> ChatMeState {
        try await client.get("/lol-chat/v1/me")
    }

    public func setChatAvailability(_ availability: ChatAvailability) async throws {
        let req = UpdateChatMeRequest(availability: availability)
        try await client.put("/lol-chat/v1/me", body: req)
    }

    public func getFriends() async throws -> [LCUFriend] {
        try await client.get("/lol-chat/v1/friends")
    }

    public func getLocalPlayerChampionMastery(summonerId: Int64) async -> [LCUChampionMastery] {
        let paths = [
            "/lol-champion-mastery/v1/local-player/champion-mastery",
            "/lol-collections/v1/inventories/\(summonerId)/champion-mastery"
        ]
        for path in paths {
            if let list: [LCUChampionMastery] = try? await client.get(path), !list.isEmpty {
                return list
            }
        }
        return []
    }

    public func getLeagueSessionToken() async throws -> String {
        let data = try await client.requestData(path: "/lol-league-session/v1/league-session-token")
        let raw = String(data: data, encoding: .utf8) ?? ""
        return raw.trimmingCharacters(in: CharacterSet(charactersIn: "\" \n\r"))
    }

    public func getEntitlementsAccessToken() async throws -> String {
        let res: EntitlementsTokenResponse = try await client.get("/entitlements/v1/token")
        return res.accessToken ?? res.token ?? ""
    }

    public func getRegionLocale() async throws -> RegionLocaleInfo {
        try await client.get("/riotclient/region-locale")
    }

    /// Reads the live client's own unpacked augment table directly from LCU game data
    /// (always 100% up-to-date with the active patch's ARAM: Mayhem / Kiwi & Arena augment IDs).
    public func getClientAugmentsRawData() async -> [Data] {
        var chunks: [Data] = []
        let paths = [
            "/lol-game-data/assets/v1/cherry-augments.json",
            "/lol-game-data/assets/v1/kiwi-augments.json",
            "/lol-game-data/assets/v1/augments.json"
        ]
        for path in paths {
            if let data = try? await client.requestData(path: path), !data.isEmpty {
                chunks.append(data)
            }
        }
        return chunks
    }

    /// Reads Riot's own live SGP server URLs from LCU platform config if exposed.
    public func discoverSGPBaseURLsFromPlatformConfig() async -> [String] {
        guard let data = try? await client.requestData(path: "/lol-platform-config/v1/namespaces"),
              let text = String(data: data, encoding: .utf8) else {
            return []
        }
        guard let regex = Self.sgpURLRegex else { return [] }
        let nsRange = NSRange(text.startIndex..<text.endIndex, in: text)
        var seen: Set<String> = []
        var urls: [String] = []
        for match in regex.matches(in: text, range: nsRange) {
            if let range = Range(match.range, in: text) {
                let found = String(text[range])
                if seen.insert(found).inserted {
                    urls.append(found)
                }
            }
        }
        // Prefer lol.sgp.pvp.net / match-history hosts first
        return urls.sorted { lhs, rhs in
            let lPref = lhs.contains("lol.sgp.pvp.net")
            let rPref = rhs.contains("lol.sgp.pvp.net")
            if lPref != rPref { return lPref }
            return lhs < rhs
        }
    }
}
