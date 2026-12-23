import AppKit
import Foundation
import Testing
@testable import MayhemCompanion

@Suite("MayhemCompanion Core Logic Tests")
struct ParserAndLogicTests {

    @Test("Parses standard LCU lockfile")
    func testParseLockfile() {
        let sample = "LeagueClient:12345:54321:superSecretToken123:https\n"
        let creds = LCUDiscovery.parseLockfile(sample)
        #expect(creds?.port == 54321)
        #expect(creds?.password == "superSecretToken123")
        #expect(creds?.protocolScheme == "https")
    }

    @Test("Parses macOS LeagueClientUx process command line fallback")
    func testParseProcessCommandLine() {
        let cmd = "/Applications/League of Legends.app/Contents/LoL/LeagueClientUx.app/Contents/MacOS/LeagueClientUx --riotclient-auth-token=abc --app-port=61001 --remoting-auth-token=myToken99 --app-pid=400"
        let creds = LCUDiscovery.parseProcessCommandLine(cmd)
        #expect(creds?.port == 61001)
        #expect(creds?.password == "myToken99")
    }

    @Test("Parses WAMP WebSocket JSON API event")
    func testParseWAMPMessage() {
        let raw = #"[8,"OnJsonApiEvent",{"uri":"/lol-gameflow/v1/gameflow-phase","eventType":"Update","data":"ChampSelect"}]"#
        let event = LCUWebSocketClient.parseWAMPMessage(raw)
        #expect(event?.uri == "/lol-gameflow/v1/gameflow-phase")
        #expect(event?.eventType == "Update")
        let phaseRaw = String(data: event?.data ?? Data(), encoding: .utf8) ?? ""
        #expect(GameflowPhase(rawPhase: phaseRaw) == .champSelect)
    }

    @Test("Parses Wiki Lua ARAM balance modifiers")
    func testParseWikiLuaAramBalances() {
        let lua = """
        return {
          ["Akali"] = {
            ["stats"] = {
              ["aram"] = {
                ["dmg_dealt"] = 1.05,
                ["dmg_taken"] = 0.90,
                ["tenacity"] = 1.20,
                ["energy_regen"] = 1.20,
              },
            },
          },
          ["Seraphine"] = {
            ["stats"] = {
              ["aram"] = {
                ["dmg_dealt"] = 0.85,
                ["dmg_taken"] = 1.15,
                ["healing"] = 0.80,
                ["shielding"] = 0.80,
                ["ability_haste"] = -20,
              },
            },
          },
        }
        """
        let map = CommunityDragonService.parseWikiLuaAramBalances(lua)
        let akali = map["akali"]
        #expect(akali != nil)
        #expect(akali?.damageDealt == 1.05)
        #expect(akali?.damageTaken == 0.90)
        #expect(akali?.tenacity == 1.20)
        #expect(akali?.pills.allSatisfy(\.isBuff) == true)

        let sera = map["seraphine"]
        #expect(sera != nil)
        #expect(sera?.damageDealt == 0.85)
        #expect(sera?.damageTaken == 1.15)
        #expect(sera?.abilityHaste == -20)
        #expect(sera?.pills.allSatisfy { !$0.isBuff } == true)
    }

    @Test("Premade-Only Auto Honor skips solo matches and only honors premades")
    func testPremadeOnlyAutoHonor() {
        let randomPlayer = HonorEligiblePlayer(
            summonerId: 101,
            puuid: "puuid-random",
            summonerName: "RandomGuy",
            championName: "Lux",
            championId: 99,
            botPlayer: false
        )
        let friendPlayer = HonorEligiblePlayer(
            summonerId: 202,
            puuid: "puuid-friend",
            summonerName: "BestFriend",
            championName: "Lee Sin",
            championId: 64,
            botPlayer: false
        )
        let ballot = HonorBallot(gameId: 999, eligibleAllies: [randomPlayer, friendPlayer], eligiblePlayers: nil)

        // Solo queue -> must return nil
        let soloPick = AutomationEngine.selectPremadeHonorTarget(ballot: ballot, premades: .empty)
        #expect(soloPick == nil)

        // With premade friend -> must pick friend only
        let premades = PremadeSnapshot(puuids: ["puuid-friend"], summonerIds: [202], names: ["BestFriend"])
        let premadePick = AutomationEngine.selectPremadeHonorTarget(ballot: ballot, premades: premades)
        #expect(premadePick?.puuid == "puuid-friend")
    }

    @Test("Classifies ARAM and ARAM: Mayhem matches accurately")
    func testMatchClassification() {
        let normalAram = MatchArchiveService.classifyAramMatch(queueId: 450, gameMode: "ARAM", mapId: 12, augmentIds: [])
        #expect(normalAram.isAram == true)
        #expect(normalAram.isMayhem == false)

        let mayhemByAugments = MatchArchiveService.classifyAramMatch(queueId: 450, gameMode: "ARAM", mapId: 12, augmentIds: [12, 44, 91])
        #expect(mayhemByAugments.isAram == true)
        #expect(mayhemByAugments.isMayhem == true)

        let summonersRift = MatchArchiveService.classifyAramMatch(queueId: 420, gameMode: "CLASSIC", mapId: 11, augmentIds: [])
        #expect(summonersRift.isAram == false)
        #expect(summonersRift.isMayhem == false)
    }

    @Test("Filters out duplicate, Swarm/Strawberry, Doom Bot, and high-ID non-standard champions")
    func testFilterPlayableChampions() {
        let raw: [ChampionSummary] = [
            ChampionSummary(id: -1, name: "None", alias: "None", squarePortraitPath: nil, roles: nil),
            ChampionSummary(id: 222, name: "Jinx", alias: "Jinx", squarePortraitPath: nil, roles: nil),
            ChampionSummary(id: 3147, name: "Jinx", alias: "Strawberry_Jinx", squarePortraitPath: nil, roles: nil),
            ChampionSummary(id: 887, name: "Gwen", alias: "Gwen", squarePortraitPath: nil, roles: nil),
            ChampionSummary(id: 999, name: "Gwen", alias: "Ruby_Gwen", squarePortraitPath: nil, roles: nil),
            ChampionSummary(id: 998, name: "Jinx", alias: "JinxClassic", squarePortraitPath: nil, roles: nil)
        ]

        let filtered = CommunityDragonService.filterPlayableChampions(raw)
        #expect(filtered.count == 2)
        #expect(filtered.map(\.id) == [222, 887])
    }

    @Test("Encodes Challenge Preferences request with up to 3 tokens or empty clear state")
    func testChallengePreferencesEncoding() throws {
        let fullReq = UpdateChallengePreferencesRequest(
            bannerAccent: "1",
            title: "101101",
            challengeIds: [101, 202, 303, 404] // capped at 3
        )
        #expect(fullReq.challengeIds == [101, 202, 303])

        let clearReq = UpdateChallengePreferencesRequest(bannerAccent: "", title: "", challengeIds: [])
        let data = try JSONEncoder().encode(clearReq)
        let decoded = try JSONDecoder().decode(UpdateChallengePreferencesRequest.self, from: data)
        #expect(decoded.challengeIds.isEmpty)
        #expect(decoded.title == "")
    }

    @Test("Restricts champion-tracked challenges to eligible availableIds pool when present")
    func testChallengeEligibleChampionFiltering() {
        let roster: [ChampionSummary] = [
            ChampionSummary(id: 84, name: "Akali", alias: "Akali", squarePortraitPath: nil, roles: ["assassin"]),
            ChampionSummary(id: 238, name: "Zed", alias: "Zed", squarePortraitPath: nil, roles: ["assassin"]),
            ChampionSummary(id: 99, name: "Lux", alias: "Lux", squarePortraitPath: nil, roles: ["mage"]),
            ChampionSummary(id: 222, name: "Jinx", alias: "Jinx", squarePortraitPath: nil, roles: ["marksman"])
        ]

        // Assassin-only challenge with explicit availableIds
        let assassinChallenge = LCUChallenge(
            id: 401101,
            name: "Assassin Mastery",
            description: "Reach Mastery 7 on Assassins",
            descriptionShort: nil,
            category: "COLLECTION",
            currentLevel: "GOLD",
            nextLevel: "PLATINUM",
            currentValue: 1,
            nextThreshold: 2,
            currentThreshold: 1,
            percentile: 10,
            idListType: "CHAMPION",
            completedIds: [84],
            availableIds: [84, 238],
            parentId: nil,
            childrenIds: nil,
            thresholds: nil,
            isCapstone: false,
            gameModes: nil
        )

        let eligibleAssassins = assassinChallenge.eligibleChampions(from: roster)
        #expect(eligibleAssassins.map(\.id) == [84, 238])
        #expect(assassinChallenge.isChampionEligible(84) == true)
        #expect(assassinChallenge.isChampionEligible(238) == true)
        #expect(assassinChallenge.isChampionEligible(99) == false) // Lux is NOT eligible!
        #expect(assassinChallenge.isChampionEligible(222) == false) // Jinx is NOT eligible!

        // All-champion challenge with empty availableIds falls back to full roster
        let allChampChallenge = LCUChallenge(
            id: 101301,
            name: "All Random All Champions",
            description: "Win ARAM with different champions",
            descriptionShort: nil,
            category: "IMAGINATION",
            currentLevel: "SILVER",
            nextLevel: "GOLD",
            currentValue: 1,
            nextThreshold: 10,
            currentThreshold: 1,
            percentile: 20,
            idListType: "CHAMPION",
            completedIds: [99],
            availableIds: [],
            parentId: nil,
            childrenIds: nil,
            thresholds: nil,
            isCapstone: false,
            gameModes: nil
        )
        #expect(allChampChallenge.eligibleChampions(from: roster).count == 4)
        #expect(allChampChallenge.isChampionEligible(222) == true)
    }

    @Test("Selects highest-priority favorite champion on bench for auto-swap")
    func testPriorityAutoSwapTarget() {
        let favoriteOrder = [222, 84, 103] // #1 Jinx, #2 Akali, #3 Ahri

        // Holding non-favorite (99 Lux), bench has Ahri (#3) and Akali (#2) -> picks Akali (#2)
        #expect(AutomationEngine.selectAutoSwapTarget(
            currentChampionId: 99,
            benchChampionIds: [412, 103, 84],
            favoriteOrder: favoriteOrder
        ) == 84)

        // Holding Akali (#2), bench has Jinx (#1) -> upgrades to Jinx (#1)
        #expect(AutomationEngine.selectAutoSwapTarget(
            currentChampionId: 84,
            benchChampionIds: [222, 103],
            favoriteOrder: favoriteOrder
        ) == 222)

        // Holding Jinx (#1), bench has Akali (#2) -> stays on Jinx (returns nil)
        #expect(AutomationEngine.selectAutoSwapTarget(
            currentChampionId: 222,
            benchChampionIds: [84, 103],
            favoriteOrder: favoriteOrder
        ) == nil)
    }

    @Test("Parses flat aram_dmg_dealt Wiki Lua format and isolates per champion")
    func testFlatWikiAramBalanceFormat() {
        let lua = """
        return {
          ["Aatrox"] = {
            ["stats"] = {
              ["aram_dmg_dealt"] = 1.05,
              ["aram_dmg_taken"] = 0.90,
            },
          },
          ["Ziggs"] = {
            ["stats"] = {
              ["aram_dmg_dealt"] = 0.85,
              ["aram_dmg_taken"] = 1.20,
            },
          },
        }
        """
        let map = CommunityDragonService.parseWikiLuaAramBalances(lua)
        #expect(map["aatrox"]?.damageDealt == 1.05)
        #expect(map["aatrox"]?.damageTaken == 0.90)
        #expect(map["ziggs"]?.damageDealt == 0.85)
        #expect(map["ziggs"]?.damageTaken == 1.20)
    }

    @Test("Links Challenge Titles via threshold rewards and evaluates tier unlock accurately")
    func testTitleRewardLinkingAndTierCheck() throws {
        let json = """
        {
          "challenges": {
            "101000": {
              "id": 101000,
              "thresholds": {
                "MASTER": {
                  "value": 1850,
                  "rewards": [{ "category": "TITLE", "id": "10100001", "quantity": 1 }]
                }
              }
            }
          },
          "titles": {
            "10100001": {
              "itemId": 10100001,
              "name": "ARAM God"
            }
          }
        }
        """
        let entries = CommunityDragonService.parseChallengeTitleCatalogJSON(Data(json.utf8))
        #expect(entries.count == 1)
        #expect(entries[0].name == "ARAM God")
        #expect(entries[0].challengeId == 101000)
        #expect(entries[0].requiredLevel == "MASTER")
        #expect(entries[0].requiredThreshold == 1850)

        let ch = LCUChallenge(
            id: 101000,
            name: "ARAM Authority",
            description: nil,
            descriptionShort: nil,
            category: "IMAGINATION",
            currentLevel: "GRANDMASTER",
            nextLevel: "CHALLENGER",
            currentValue: 2100,
            nextThreshold: 2500,
            currentThreshold: 1850,
            percentile: 1.0,
            idListType: nil,
            completedIds: nil,
            availableIds: nil,
            parentId: nil,
            childrenIds: [101100, 101200],
            thresholds: ["MASTER": LCUChallengeThreshold(value: 1850, rewards: nil)],
            isCapstone: true,
            gameModes: nil
        )
        #expect(ch.meetsTier("MASTER") == true)
        #expect(ch.meetsTier("CHALLENGER") == false)
        #expect(ch.thresholdValue(for: "MASTER") == 1850)
    }

    @Test("Resolves EUW default & live red.lol.sgp.pvp.net hosts and parses rich SGP SUMMARY payloads")
    func testSGPHostsAndPayloadParsing() {
        let euwHosts = MatchArchiveService.sgpBaseURLs(for: "EUW1")
        #expect(euwHosts.first == "https://euw-red.lol.sgp.pvp.net")
        let defaultHosts = MatchArchiveService.sgpBaseURLs(for: "")
        #expect(defaultHosts.first == "https://euw-red.lol.sgp.pvp.net")

        let cherryAugSample = """
        [
          { "id": 1029, "nameTRA": "Jeweled Gauntlet", "rarity": "kPrismatic", "augmentSmallIconPath": "/lol-game-data/assets/v1/augments/jg.png" },
          { "id": 3176, "nameTRA": "Eureka", "rarity": "kPrismatic" }
        ]
        """
        let parsedAugs = CommunityDragonService.parseCherryAugmentsJSON(Data(cherryAugSample.utf8))
        #expect(parsedAugs.count == 2)
        #expect(parsedAugs.first { $0.id == 1029 }?.name == "Jeweled Gauntlet")
        #expect(parsedAugs.first { $0.id == 3176 }?.rarity == .prismatic)

        let sgpSample = """
        {
          "games": [
            {
              "json": {
                "gameId": 777123456,
                "gameCreation": 1730000000000,
                "gameDuration": 1120,
                "queueId": 2400,
                "gameMode": "KIWI",
                "mapId": 12,
                "participants": [
                  {
                    "puuid": "my-puuid-1",
                    "teamId": 100,
                    "championId": 84,
                    "win": true,
                    "kills": 14,
                    "deaths": 5,
                    "assists": 18,
                    "pentaKills": 1,
                    "totalDamageDealtToChampions": 42000,
                    "totalDamageTaken": 28000,
                    "goldEarned": 15000,
                    "playerAugment1": 1029,
                    "playerAugment2": 3176,
                    "challenges": { "snowballsHit": 14, "killParticipation": 0.72 }
                  }
                ]
              }
            }
          ]
        }
        """
        let count = MatchArchiveService.parseSGPResponseForTest(data: Data(sgpSample.utf8), puuid: "my-puuid-1")
        #expect(count == 1)
    }

    @Test("Encodes Appear Offline PUT /lol-chat/v1/me payload and decodes ChatMeState")
    func testAppearOfflineChatPayload() throws {
        let req = UpdateChatMeRequest(availability: .offline)
        let data = try JSONEncoder().encode(req)
        let json = try JSONSerialization.jsonObject(with: data) as? [String: String]
        #expect(json?["availability"] == "offline")

        let responseJSON = #"{"availability":"offline","statusMessage":""}"#
        let decoded = try JSONDecoder().decode(ChatMeState.self, from: Data(responseJSON.utf8))
        #expect(decoded.availability == "offline")
    }

    @Test("Counts uncompleted eligible challenges for a bench champion accurately")
    func testUncompletedEligibleCountForBenchChampion() {
        let assassinChallenge = LCUChallenge(
            id: 401101, name: "Assassin Mastery", description: nil, descriptionShort: nil,
            category: "COLLECTION", currentLevel: "GOLD", nextLevel: "PLATINUM",
            currentValue: 1, nextThreshold: 2, currentThreshold: 1, percentile: 10,
            idListType: "CHAMPION", completedIds: [84], availableIds: [84, 238],
            parentId: nil, childrenIds: nil, thresholds: nil, isCapstone: false, gameModes: nil
        )
        let allAram = LCUChallenge(
            id: 101301, name: "All Random All Champions", description: nil, descriptionShort: nil,
            category: "IMAGINATION", currentLevel: "SILVER", nextLevel: "GOLD",
            currentValue: 1, nextThreshold: 10, currentThreshold: 1, percentile: 20,
            idListType: "CHAMPION", completedIds: [84], availableIds: [],
            parentId: nil, childrenIds: nil, thresholds: nil, isCapstone: false, gameModes: nil
        )
        // Akali (84) completed both -> 0 open
        #expect(LCUChallenge.uncompletedEligibleCount(for: 84, in: [assassinChallenge, allAram]) == 0)
        // Zed (238) eligible for both and completed neither -> 2 open
        #expect(LCUChallenge.uncompletedEligibleCount(for: 238, in: [assassinChallenge, allAram]) == 2)
        // Lux (99) eligible only for allAram -> 1 open
        #expect(LCUChallenge.uncompletedEligibleCount(for: 99, in: [assassinChallenge, allAram]) == 1)

        // Zed (238) list is sorted by highest progressFraction first (assassinChallenge 0.5 > allAram 0.1)
        let zedList = LCUChallenge.uncompletedEligibleChallenges(for: 238, in: [allAram, assassinChallenge])
        #expect(zedList.map(\.name) == ["Assassin Mastery", "All Random All Champions"])
    }

    @Test("Encodes teammates and computes Friend/Duo winrate accurately")
    func testFriendAndDuoWinrateAggregation() {
        let encoded = ArchivedMatch.encodeTeammates([
            TeammateRef(puuid: "p-friend", displayName: "DuoBuddy#EUW"),
            TeammateRef(puuid: "p-random", displayName: "SoloPlayer#EUW")
        ])
        let m1 = ArchivedMatch(
            gameId: 1, playedAt: Date(), durationSeconds: 900, queueId: 2400, gameMode: "KIWI",
            isMayhem: true, championId: 84, win: true, kills: 10, deaths: 2, assists: 12,
            damageToChampions: 30000, goldEarned: 12000, augmentIds: [], teammatesRaw: encoded
        )
        let m2 = ArchivedMatch(
            gameId: 2, playedAt: Date(), durationSeconds: 900, queueId: 2400, gameMode: "KIWI",
            isMayhem: true, championId: 84, win: false, kills: 4, deaths: 8, assists: 10,
            damageToChampions: 18000, goldEarned: 9000, augmentIds: [],
            teammatesRaw: ArchivedMatch.encodeTeammates([TeammateRef(puuid: "p-friend", displayName: "DuoBuddy#EUW")])
        )
        let friends = [LCUFriend(puuid: "p-friend", summonerId: 1, gameName: "DuoBuddy", gameTag: "EUW", name: nil, availability: "chat")]
        let stats = MatchArchiveService.aggregateByTeammate([m1, m2], friends: friends)
        let duo = stats.first { $0.puuid == "p-friend" }
        #expect(duo?.isFriend == true)
        #expect(duo?.games == 2)
        #expect(duo?.wins == 1)
        #expect(duo?.winRate == 50.0)

        let solo = stats.first { $0.puuid == "p-random" }
        #expect(solo?.isFriend == false)
        #expect(solo?.games == 1)
    }

    @Test("Computes 2-augment combo matrix, lobby meta champions, rivals, and Playstyle DNA")
    func testCombosMetaRivalsAndDNA() {
        let samples1 = ArchivedMatch.encodeLobbySamples([
            LobbyPlayerSample(championId: 84, win: true, augmentIds: [1029, 3176, 1238]),
            LobbyPlayerSample(championId: 222, win: false, augmentIds: [1007, 2018])
        ])
        let samples2 = ArchivedMatch.encodeLobbySamples([
            LobbyPlayerSample(championId: 84, win: true, augmentIds: [1029, 3176]),
            LobbyPlayerSample(championId: 222, win: true, augmentIds: [1029, 3176])
        ])
        let oppRaw = ArchivedMatch.encodeTeammates([TeammateRef(puuid: "opp-1", displayName: "Nemesis#EUW")])

        let m1 = ArchivedMatch(
            gameId: 10, playedAt: Date(), durationSeconds: 780, queueId: 2400, gameMode: "KIWI",
            isMayhem: true, championId: 84, win: false, kills: 12, deaths: 4, assists: 15,
            damageToChampions: 42000, goldEarned: 14000, augmentIds: [1029, 3176],
            snowballsHit: 11, killParticipation: 0.78, hasRichTelemetry: true,
            opponentsRaw: oppRaw, lobbySamplesRaw: samples1
        )
        let m2 = ArchivedMatch(
            gameId: 11, playedAt: Date(), durationSeconds: 1300, queueId: 2400, gameMode: "KIWI",
            isMayhem: true, championId: 84, win: false, kills: 9, deaths: 5, assists: 10,
            damageToChampions: 36000, goldEarned: 13000, augmentIds: [1029, 3176],
            snowballsHit: 9, killParticipation: 0.70, hasRichTelemetry: true,
            opponentsRaw: oppRaw, lobbySamplesRaw: samples2
        )

        // 1029 + 3176 appeared 3 times across all lobby players, all 3 wins -> 100% WR
        let combos = MatchArchiveService.aggregateAugmentCombos([m1, m2], minGames: 3)
        let jgEureka = combos.first { $0.augA == 1029 && $0.augB == 3176 }
        #expect(jgEureka?.games == 3)
        #expect(jgEureka?.winRate == 100.0)

        // Lobby meta champions
        let meta = MatchArchiveService.aggregateLobbyMetaChampions([m1, m2], minGames: 2)
        let akaliMeta = meta.first { $0.championId == 84 }
        #expect(akaliMeta?.games == 2)
        #expect(akaliMeta?.winRate == 100.0)

        // Rivals / Nemesis
        let rivals = MatchArchiveService.aggregateRivals([m1, m2])
        let nemesis = rivals.first { $0.puuid == "opp-1" }
        #expect(nemesis?.games == 2)
        #expect(nemesis?.wins == 0)
        #expect(nemesis?.losses == 2)

        // Playstyle DNA
        let dna = MatchArchiveService.computePlaystyleDNA([m1, m2])
        #expect(dna.axes.count == 6)
        #expect(dna.timeBuckets.count == 4)
        #expect(dna.durationBuckets.count == 3)
        #expect(dna.durationBuckets[0].games == 1) // <14m
        #expect(dna.durationBuckets[2].games == 1) // 20m+
    }

    @Test("Computes Kryptonite enemy champion winrates, Gold Efficiency, and Tilt/Session Fatigue")
    func testKryptoniteGoldEfficiencyAndSessionTilt() {
        let t0 = Date(timeIntervalSince1970: 1_730_000_000)

        // Match 1 (Loss): Enemy team (win == true) has Brand (63) & Ezreal (81)
        let s1 = ArchivedMatch.encodeLobbySamples([
            LobbyPlayerSample(championId: 84, win: false, augmentIds: []),
            LobbyPlayerSample(championId: 63, win: true, augmentIds: []),
            LobbyPlayerSample(championId: 81, win: true, augmentIds: [])
        ])
        // Match 2 (Loss, +20m same session): Enemy team has Brand (63)
        let s2 = ArchivedMatch.encodeLobbySamples([
            LobbyPlayerSample(championId: 84, win: false, augmentIds: []),
            LobbyPlayerSample(championId: 63, win: true, augmentIds: [])
        ])
        // Match 3 (Loss, +40m same session — post-2-loss game!): Enemy team has Brand (63)
        let s3 = ArchivedMatch.encodeLobbySamples([
            LobbyPlayerSample(championId: 84, win: false, augmentIds: []),
            LobbyPlayerSample(championId: 63, win: true, augmentIds: [])
        ])
        // Match 4 (Win, +60m same session — Game 4 marathon + post-2-loss!): Enemy team (win == false) has Ezreal (81)
        let s4 = ArchivedMatch.encodeLobbySamples([
            LobbyPlayerSample(championId: 84, win: true, augmentIds: []),
            LobbyPlayerSample(championId: 81, win: false, augmentIds: [])
        ])
        // Match 5 (Win, +3 hours -> Session #2, Warm-Up Game 1): Enemy team has Ezreal (81)
        let s5 = ArchivedMatch.encodeLobbySamples([
            LobbyPlayerSample(championId: 84, win: true, augmentIds: []),
            LobbyPlayerSample(championId: 81, win: false, augmentIds: [])
        ])

        let matches = [
            ArchivedMatch(gameId: 101, playedAt: t0, durationSeconds: 900, queueId: 2400, gameMode: "KIWI", isMayhem: true, championId: 84, win: false, kills: 10, deaths: 5, assists: 10, damageToChampions: 30000, goldEarned: 15000, augmentIds: [], lobbySamplesRaw: s1),
            ArchivedMatch(gameId: 102, playedAt: t0.addingTimeInterval(20 * 60), durationSeconds: 900, queueId: 2400, gameMode: "KIWI", isMayhem: true, championId: 84, win: false, kills: 8, deaths: 4, assists: 8, damageToChampions: 24000, goldEarned: 12000, augmentIds: [], lobbySamplesRaw: s2),
            ArchivedMatch(gameId: 103, playedAt: t0.addingTimeInterval(40 * 60), durationSeconds: 900, queueId: 2400, gameMode: "KIWI", isMayhem: true, championId: 84, win: false, kills: 6, deaths: 6, assists: 6, damageToChampions: 20000, goldEarned: 10000, augmentIds: [], lobbySamplesRaw: s3),
            ArchivedMatch(gameId: 104, playedAt: t0.addingTimeInterval(60 * 60), durationSeconds: 900, queueId: 2400, gameMode: "KIWI", isMayhem: true, championId: 84, win: true, kills: 12, deaths: 4, assists: 12, damageToChampions: 32000, goldEarned: 16000, augmentIds: [], lobbySamplesRaw: s4),
            ArchivedMatch(gameId: 105, playedAt: t0.addingTimeInterval(240 * 60), durationSeconds: 900, queueId: 2400, gameMode: "KIWI", isMayhem: true, championId: 84, win: true, kills: 15, deaths: 3, assists: 15, damageToChampions: 36000, goldEarned: 12000, augmentIds: [], lobbySamplesRaw: s5)
        ]

        // Gold efficiency: 30,000 dmg / 15k gold = 2000.0; 36,000 / 12k = 3000.0
        #expect(matches[0].damagePer1kGold == 2000.0)
        #expect(matches[4].damagePer1kGold == 3000.0)
        #expect(matches[0].kaPerDeath == 4.0)

        // Kryptonite enemy champions
        let enemies = MatchArchiveService.aggregateEnemyChampions(matches)
        let brand = enemies.first { $0.championId == 63 }
        #expect(brand?.games == 3)
        #expect(brand?.wins == 0)
        #expect(brand?.winRate == 0.0)

        let ezreal = enemies.first { $0.championId == 81 }
        #expect(ezreal?.games == 3)
        #expect(ezreal?.wins == 2)

        // Session & Tilt metrics
        let tilt = MatchArchiveService.computeSessionTiltMetrics(matches, sessionGapMinutes: 45)
        #expect(tilt.totalSessions == 2)
        #expect(tilt.warmUpGames == 2)       // Match 1 (L) + Match 5 (W)
        #expect(tilt.warmUpWins == 1)
        #expect(tilt.warmUpWR == 50.0)
        #expect(tilt.lateSessionGames == 1)  // Match 4 (W)
        #expect(tilt.lateSessionWins == 1)
        #expect(tilt.postTwoLossGames == 2)  // Match 3 (L) + Match 4 (W)
        #expect(tilt.postTwoLossWins == 1)
        #expect(tilt.postTwoLossWR == 50.0)
    }

    @Test("Resolves whitespace-only augment names, computes post-game challenge deltas, and encodes single-honor requests")
    func testBlankAugmentFallbackChallengeDeltaAndSingleHonor() throws {
        // 1) Whitespace-only Riot augment name (`"   "` on ID 3176 with Pentakill_small.png)
        let resolved = CommunityDragonService.resolveAugmentName(
            rawName: "   ",
            iconPath: "/lol-game-data/assets/ASSETS/UX/Kiwi/Augments/Icons/Pentakill_small.png",
            id: 3176
        )
        #expect(resolved == "Pentakill (#3176)")

        // 2) Single Honor request encodes both honorCategory and honorType as HEART
        let req = HonorPlayerRequest(gameId: 555, honorCategory: .heart, summonerId: nil, puuid: "friend-puuid")
        let data = try JSONEncoder().encode(req)
        let json = try JSONSerialization.jsonObject(with: data) as? [String: Any]
        #expect(json?["honorCategory"] as? String == "HEART")
        #expect(json?["honorType"] as? String == "HEART")
        #expect(json?["puuid"] as? String == "friend-puuid")

        // 3) Post-game Challenge Progress Delta & Next-Tier remaining math
        let beforeCh = LCUChallenge(
            id: 101301, name: "All Random All Champions", description: nil, descriptionShort: nil,
            category: "IMAGINATION", currentLevel: "SILVER", nextLevel: "GOLD",
            currentValue: 19, nextThreshold: 20, currentThreshold: 10, percentile: 20,
            idListType: "CHAMPION", completedIds: [84], availableIds: [],
            parentId: nil, childrenIds: nil, thresholds: nil, isCapstone: false, gameModes: nil
        )
        let afterCh = LCUChallenge(
            id: 101301, name: "All Random All Champions", description: nil, descriptionShort: nil,
            category: "IMAGINATION", currentLevel: "GOLD", nextLevel: "PLATINUM",
            currentValue: 20, nextThreshold: 35, currentThreshold: 20, percentile: 15,
            idListType: "CHAMPION", completedIds: [84, 222], availableIds: [],
            parentId: nil, childrenIds: nil, thresholds: nil, isCapstone: false, gameModes: nil
        )
        #expect(afterCh.remainingToNextTier == 15)
        #expect(afterCh.tierTransitionText == "GOLD → PLATINUM")

        let deltas = LCUChallenge.computeProgressDeltas(before: [beforeCh.id: beforeCh], after: [afterCh])
        #expect(deltas.count == 1)
        #expect(deltas[0].didRankUp == true)
        #expect(deltas[0].deltaValue == 1)
        #expect(deltas[0].newlyCompletedChampionIds == [222])
        #expect(deltas[0].remainingToNextTier == 15)
    }

    @Test("Excludes already-completed champions and max-tier challenges from bench Target Title highlights")
    @MainActor
    func testTargetTitleExcludesCompletedChampionsAndMaxTier() {
        let state = AppState()
        let openCh = LCUChallenge(
            id: 101301, name: "All Random All Champions", description: nil, descriptionShort: nil,
            category: "IMAGINATION", currentLevel: "GOLD", nextLevel: "PLATINUM",
            currentValue: 30, nextThreshold: 50, currentThreshold: 20, percentile: 10,
            idListType: "CHAMPION", completedIds: [84], availableIds: [84, 222],
            parentId: nil, childrenIds: nil, thresholds: nil, isCapstone: false, gameModes: nil
        )
        let maxCh = LCUChallenge(
            id: 101302, name: "Maxed Out Challenge", description: nil, descriptionShort: nil,
            category: "IMAGINATION", currentLevel: "CHALLENGER", nextLevel: nil,
            currentValue: 100, nextThreshold: nil, currentThreshold: 100, percentile: 1,
            idListType: "CHAMPION", completedIds: [84], availableIds: [84, 222],
            parentId: nil, childrenIds: nil, thresholds: nil, isCapstone: false, gameModes: nil
        )
        state.challenges = [openCh, maxCh]
        state.pinTargetTitle(itemId: 999, name: "ARAM God", feedingChallengeIds: [101301, 101302])

        // Akali (84) is already completed in openCh -> must NOT be highlighted!
        #expect(state.targetTitleChallenges(for: 84).isEmpty)
        // Jinx (222) is NOT completed in openCh -> highlighted for openCh ONLY (maxCh excluded!)
        #expect(state.targetTitleChallenges(for: 222).map(\.id) == [101301])

        // Clean up persisted target title from test UserDefaults
        state.clearTargetTitle()
    }

    @Test("Computes Class Breakdown, 1v9 Carry Index, and Champion Deep-Dive accurately")
    func testClassBreakdownCarryIndexAndChampionDeepDive() {
        let champsById: [Int: ChampionSummary] = [
            84: ChampionSummary(id: 84, name: "Akali", alias: "Akali", squarePortraitPath: nil, roles: ["assassin"]),
            63: ChampionSummary(id: 63, name: "Brand", alias: "Brand", squarePortraitPath: nil, roles: ["mage"])
        ]
        let enemyLuluLoss = ArchivedMatch.encodeLobbySamples([
            LobbyPlayerSample(championId: 84, win: false, augmentIds: [1001]),
            LobbyPlayerSample(championId: 117, win: true, augmentIds: [2001])
        ])
        let enemyBrandWin = ArchivedMatch.encodeLobbySamples([
            LobbyPlayerSample(championId: 84, win: true, augmentIds: [1029]),
            LobbyPlayerSample(championId: 63, win: false, augmentIds: [2002])
        ])

        let matches = [
            ArchivedMatch(gameId: 201, playedAt: Date(), durationSeconds: 900, queueId: 2400, gameMode: "KIWI", isMayhem: true, championId: 84, win: true, kills: 18, deaths: 4, assists: 12, damageToChampions: 55000, goldEarned: 15000, augmentIds: [1029], teamDamagePercentage: 0.41, hasRichTelemetry: true, lobbySamplesRaw: enemyBrandWin),
            ArchivedMatch(gameId: 202, playedAt: Date(), durationSeconds: 900, queueId: 2400, gameMode: "KIWI", isMayhem: true, championId: 84, win: true, kills: 12, deaths: 3, assists: 14, damageToChampions: 42000, goldEarned: 14000, augmentIds: [1029], teamDamagePercentage: 0.36, hasRichTelemetry: true, lobbySamplesRaw: enemyBrandWin),
            ArchivedMatch(gameId: 203, playedAt: Date(), durationSeconds: 900, queueId: 2400, gameMode: "KIWI", isMayhem: true, championId: 84, win: false, kills: 15, deaths: 8, assists: 10, damageToChampions: 62000, goldEarned: 16000, augmentIds: [1001], teamDamagePercentage: 0.44, hasRichTelemetry: true, lobbySamplesRaw: enemyLuluLoss),
            ArchivedMatch(gameId: 204, playedAt: Date(), durationSeconds: 900, queueId: 2400, gameMode: "KIWI", isMayhem: true, championId: 84, win: false, kills: 7, deaths: 9, assists: 8, damageToChampions: 28000, goldEarned: 12000, augmentIds: [1001], teamDamagePercentage: 0.25, hasRichTelemetry: true, lobbySamplesRaw: enemyLuluLoss),
            ArchivedMatch(gameId: 205, playedAt: Date(), durationSeconds: 900, queueId: 2400, gameMode: "KIWI", isMayhem: true, championId: 63, win: true, kills: 10, deaths: 5, assists: 20, damageToChampions: 48000, goldEarned: 14000, augmentIds: [1029], teamDamagePercentage: 0.32, hasRichTelemetry: true)
        ]

        // Class Breakdown
        let classes = MatchArchiveService.computeClassBreakdown(matches, championsById: champsById)
        #expect(classes.first { $0.role == "MAGE" }?.winRate == 100.0)
        #expect(classes.first { $0.role == "ASSASSIN" }?.games == 4)
        #expect(classes.first { $0.role == "ASSASSIN" }?.winRate == 50.0)

        // 1v9 Carry Index (threshold 0.35): games 201 (W), 202 (W), 203 (L) -> 3 games, 2 wins, 1 team diff loss
        let carry = MatchArchiveService.computeCarryIndex(matches, threshold: 0.35)
        #expect(carry.hardCarryGames == 3)
        #expect(carry.hardCarryWins == 2)
        #expect(carry.teamDiffLosses == 1)
        #expect(carry.worstTeamDiffs.first?.gameId == 203)

        // Champion Deep-Dive for Akali (84)
        let dive = MatchArchiveService.computeChampionDeepDive(championId: 84, matches: matches)
        #expect(dive.bestAugments.first?.augmentId == 1029)
        #expect(dive.bestAugments.first?.winRate == 100.0)
        #expect(dive.trapAugments.first?.augmentId == 1001)
        #expect(dive.trapAugments.first?.winRate == 0.0)
        #expect(dive.hardestEnemies.first?.championId == 117)
        #expect(dive.bestDamageGame?.damage == 62000)
    }

    @Test("Separates ARAM Champion Cards (isPriority) from shared team bench accurately")
    func testAramChampionCardsSeparation() throws {
        let json = """
        {
          "localPlayerCellId": 0,
          "myTeam": [
            { "cellId": 0, "championId": 84, "summonerId": 1001 }
          ],
          "benchEnabled": true,
          "benchChampions": [
            { "championId": 222, "isPriority": true },
            { "championId": 63, "isPriority": true },
            { "championId": 99, "isPriority": false }
          ]
        }
        """
        let session = try JSONDecoder().decode(ChampSelectSession.self, from: Data(json.utf8))
        #expect(session.isInChampionCardPhase == true)
        #expect(session.dealtCardChampionIds == [84, 222, 63])
        #expect(session.sharedBenchChampions.map(\.championId) == [99])
    }

    @Test("Parses OP.GG Classic ARAM JSON, ARAM: Mayhem RSC tier list & build/augment payloads, and local TeamComp evaluation")
    func testOPGGAramAndMayhemParsersAndCompEval() {
        let aramJSON = """
        {
          "data": [
            {
              "id": 84,
              "is_rip": false,
              "average_stats": {
                "play": 52693,
                "win_rate": 0.516,
                "pick_rate": 0.057,
                "kda": 2.49,
                "tier": 1,
                "rank": 12
              }
            }
          ]
        }
        """
        let aramList = OPGGMetaService.parseAramTierListJSON(Data(aramJSON.utf8))
        #expect(aramList.count == 1)
        #expect(aramList[0].championId == 84)
        #expect(abs(aramList[0].winRate - 0.516) < 0.001)
        #expect(aramList[0].tierLabel == "T1")

        let aramDetailJSON = """
        {
          "data": {
            "core_items": [{ "ids": [3146, 4645, 3157], "play": 5144, "win": 2800, "pick_rate": 0.13 }],
            "boots": [{ "ids": [3020], "play": 33983, "win": 17500, "pick_rate": 0.74 }],
            "summoner_spells": [{ "ids": [4, 32], "play": 40920, "win": 21000, "pick_rate": 0.82 }],
            "counters": [{ "champion_id": 54, "play": 800, "win": 360 }]
          }
        }
        """
        let aramDetail = OPGGMetaService.parseAramDetailJSON(Data(aramDetailJSON.utf8), championId: 84)
        #expect(aramDetail?.coreItemBuilds.first?.itemIds == [3146, 4645, 3157])
        #expect(aramDetail?.boots.first?.itemId == 3020)
        #expect(aramDetail?.summonerSpells.first?.spellIds == [4, 32])
        #expect(aramDetail?.counters.first?.championId == 54)

        let mayhemTierRSC = """
        "description":"ARAM: Mayhem champion tier list for patch 16.23","champions":[{"key":"aatrox","name":"Aatrox","champion_id":266,"id":266,"tier":3,"rank":140},{"key":"akali","name":"Akali","champion_id":84,"id":84,"tier":0,"rank":4}]
        """
        let mayhemList = OPGGMetaService.parseAramMayhemTierListRSC(Data(mayhemTierRSC.utf8))
        #expect(mayhemList.count == 2)
        #expect(mayhemList[0].championId == 84)
        #expect(mayhemList[0].tierLabel == "OP")
        #expect(mayhemList[0].patch == "26.23")

        let mayhemBuildRSC = """
        "title":"Akali ARAM: Mayhem Build Patch 16.23"
        "metaId":2132,"metaType":"aram-augment","children":["$","$L73",null,{"src":"https://opgg-static.akamaized.net/meta/images/lol/latest/aram-augment/WarlockJuicebox_large.png","alt":"Warlock Juicebox"}] "#FF9BD2"
        "core_items_0",{"metaType":"item","metaId":3146},{"metaType":"item","metaId":4645}
        "boots_0",{"metaType":"item","metaId":3020}
        "spell_0",{"metaId":4,"metaType":"spell"},"spell_1",{"metaId":32,"metaType":"spell"}
        """
        let mayhemDetail = OPGGMetaService.parseAramMayhemDetailRSC(Data(mayhemBuildRSC.utf8), championId: 84, key: "akali")
        #expect(mayhemDetail != nil)
        #expect(mayhemDetail?.augments.first?.augmentId == 2132)
        #expect(mayhemDetail?.augments.first?.name == "Warlock Juicebox")
        #expect(mayhemDetail?.augments.first?.tierBadge == "S")
        #expect(mayhemDetail?.coreItemBuilds.first == [3146, 4645])
        #expect(mayhemDetail?.boots.first == 3020)
        #expect(mayhemDetail?.summonerSpells == [4, 32])

        let comp = OPGGMetaService.evaluateTeamComp(
            championIds: [107, 238, 222, 81],
            championsById: [
                107: ChampionSummary(id: 107, name: "Rengar", alias: "Rengar", squarePortraitPath: nil, roles: ["Assassin"]),
                238: ChampionSummary(id: 238, name: "Zed", alias: "Zed", squarePortraitPath: nil, roles: ["Assassin"]),
                222: ChampionSummary(id: 222, name: "Jinx", alias: "Jinx", squarePortraitPath: nil, roles: ["Marksman"]),
                81: ChampionSummary(id: 81, name: "Ezreal", alias: "Ezreal", squarePortraitPath: nil, roles: ["Marksman"])
            ]
        )
        #expect(comp.adSharePct > 90.0)
        #expect(comp.lacks.contains("Frontline"))
        #expect(comp.lacks.contains("AP Damage"))
    }

    @Test("Formats Riot 16.x internal patches to 26.x public format and parses live 5v5 Gameflow & LiveClient sessions")
    func testPatchDisplayFormattingAndLiveGameSessionParsing() {
        #expect(OPGGMetaService.displayPatch("16.23") == "26.23")
        #expect(OPGGMetaService.displayPatch("16.22") == "26.22")
        #expect(OPGGMetaService.displayPatch("26.23") == "26.23")
        #expect(OPGGMetaService.displayPatch("17.1") == "27.1")
        #expect(OPGGMetaService.displayPatch("16.23.621.9999") == "26.23")

        // LCU /lol-gameflow/v1/session where local player is on teamTwo AND one enemy (Karma 43) has championId: 0 resolved via playerChampionSelections!
        let gameflowJSON = """
        {
          "phase": "InProgress",
          "gameData": {
            "queue": { "id": 2400, "gameMode": "KIWI" },
            "playerChampionSelections": [
              { "championId": 43, "puuid": "enemy-karma", "summonerInternalName": "KarmaMain" }
            ],
            "teamOne": [
              { "championId": 84, "puuid": "enemy-1", "summonerId": 10 },
              { "championId": 99, "puuid": "enemy-2", "summonerId": 11 },
              { "championId": 0, "puuid": "enemy-karma", "summonerId": 13 }
            ],
            "teamTwo": [
              { "championId": 107, "puuid": "my-puuid", "summonerId": 999 },
              { "championId": 54, "puuid": "ally-2", "summonerId": 12 }
            ]
          }
        }
        """
        let liveLCU = LiveGameSession.parse(
            fromGameflowSessionData: Data(gameflowJSON.utf8),
            localPuuid: "my-puuid",
            localSummonerId: 999
        )
        #expect(liveLCU?.localChampionId == 107)
        #expect(liveLCU?.myTeamChampionIds == [107, 54])
        #expect(liveLCU?.enemyTeamChampionIds == [84, 99, 43])
        #expect(liveLCU?.queueId == 2400)

        // Fallback Live Client Data API using rawChampionName (`game_character_displayname_Karma`)
        let liveClientJSON = """
        {
          "activePlayer": { "riotId": "Veli#EUW", "riotIdGameName": "Veli" },
          "gameData": { "gameMode": "KIWI" },
          "allPlayers": [
            { "riotId": "Enemy#EUW", "championName": "Lux", "rawChampionName": "game_character_displayname_Lux", "team": "ORDER" },
            { "riotId": "Enemy2#EUW", "championName": "LocalizedName", "rawChampionName": "game_character_displayname_Karma", "team": "ORDER" },
            { "riotId": "Veli#EUW", "championName": "Rengar", "rawChampionName": "game_character_displayname_Rengar", "team": "CHAOS" },
            { "riotId": "Ally#EUW", "championName": "Malphite", "rawChampionName": "game_character_displayname_Malphite", "team": "CHAOS" }
          ]
        }
        """
        let champsByLower: [String: ChampionSummary] = [
            "lux": ChampionSummary(id: 99, name: "Lux", alias: "Lux", squarePortraitPath: nil, roles: nil),
            "karma": ChampionSummary(id: 43, name: "Karma", alias: "Karma", squarePortraitPath: nil, roles: nil),
            "rengar": ChampionSummary(id: 107, name: "Rengar", alias: "Rengar", squarePortraitPath: nil, roles: nil),
            "malphite": ChampionSummary(id: 54, name: "Malphite", alias: "Malphite", squarePortraitPath: nil, roles: nil)
        ]
        let liveFallback = LiveGameSession.parse(
            fromLiveClientAllGameData: Data(liveClientJSON.utf8),
            championsByNameLower: champsByLower
        )
        #expect(liveFallback?.localChampionId == 107)
        #expect(liveFallback?.myTeamChampionIds == [107, 54])
        #expect(liveFallback?.enemyTeamChampionIds == [99, 43])
    }

    @Test("Builds rich MayhemRecapPosterData with combat totals, records, teammates, and activity heatmap")
    func testRecapPosterDataBuilder() {
        let now = Date()
        let yesterday = Calendar.current.date(byAdding: .day, value: -1, to: now)!
        let tmRaw = ArchivedMatch.encodeTeammates([TeammateRef(puuid: "duo-1", displayName: "Buddy#EUW")])
        let m1 = ArchivedMatch(
            gameId: 501, playedAt: yesterday, durationSeconds: 1000, queueId: 2400, gameMode: "KIWI",
            isMayhem: true, championId: 107, win: true, kills: 20, deaths: 5, assists: 15,
            damageToChampions: 65000, goldEarned: 18000, augmentIds: [1029],
            largestKillingSpree: 9, totalDamageTaken: 30000, totalHeal: 5000,
            teamDamagePercentage: 0.40, hasRichTelemetry: true, teammatesRaw: tmRaw
        )
        let m2 = ArchivedMatch(
            gameId: 502, playedAt: now, durationSeconds: 900, queueId: 2400, gameMode: "KIWI",
            isMayhem: true, championId: 107, win: false, kills: 10, deaths: 8, assists: 12,
            damageToChampions: 40000, goldEarned: 14000, augmentIds: [1029],
            largestKillingSpree: 4, totalDamageTaken: 25000, totalHeal: 3000,
            teamDamagePercentage: 0.28, hasRichTelemetry: true, teammatesRaw: tmRaw
        )
        let matches = [m1, m2]
        let overview = MatchArchiveService.computeOverviewMetrics(matches)
        let dna = MatchArchiveService.computePlaystyleDNA(matches)
        let champs: [Int: ChampionSummary] = [
            107: ChampionSummary(id: 107, name: "Rengar", alias: "Rengar", squarePortraitPath: nil, roles: nil)
        ]
        let recap = MayhemRecapPosterData.build(
            matches: matches,
            summoner: CurrentSummoner(summonerId: 1, puuid: "me", gameName: "Veli", tagLine: "EUW", displayName: "Veli", profileIconId: 1),
            friends: [],
            championsById: champs,
            dna: dna,
            overview: overview
        )
        #expect(recap.summonerName == "Veli")
        #expect(recap.summonerTag == "#EUW")
        #expect(recap.totalKills == 30)
        #expect(recap.totalDamageDealt == 105000)
        #expect(recap.hardCarryCount == 1)
        #expect(recap.activity.totalActiveDays == 2)
        #expect(recap.activity.longestDayStreak == 2)
        #expect(recap.topTeammates.first?.games == 2)
        #expect(recap.records.count >= 3)
    }

    @Test("Encodes Ceremony V3 HonorPlayerV3Request and selects multiple premades up to votePool.votes")
    func testCeremonyV3HonorMultiPremadeSelection() throws {
        let v3Req = HonorPlayerV3Request(recipientPuuid: "puuid-friend-1", honorType: "HEART")
        let data = try JSONEncoder().encode(v3Req)
        let json = try JSONSerialization.jsonObject(with: data) as? [String: String]
        #expect(json?["recipientPuuid"] == "puuid-friend-1")
        #expect(json?["honorType"] == "HEART")

        let ballotJSON = """
        {
          "gameId": 777888,
          "eligibleAllies": [
            { "summonerId": 101, "puuid": "PUUID-FRIEND-1", "summonerName": "FriendOne", "botPlayer": false },
            { "summonerId": 102, "puuid": "puuid-friend-2", "summonerName": "FriendTwo", "botPlayer": false },
            { "summonerId": 103, "puuid": "puuid-random", "summonerName": "Random", "botPlayer": false }
          ],
          "votePool": { "votes": 2, "fromGamePlayed": 1, "fromHighHonor": 1 },
          "honoredPlayers": []
        }
        """
        let ballot = try JSONDecoder().decode(HonorBallot.self, from: Data(ballotJSON.utf8))
        let premades = PremadeSnapshot(puuids: ["puuid-friend-1", "puuid-friend-2"], summonerIds: [101, 102], names: ["FriendOne", "FriendTwo"])
        let targets = AutomationEngine.selectPremadeHonorTargets(ballot: ballot, premades: premades)
        #expect(targets.count == 2)
        #expect(Set(targets.compactMap(\.summonerName)) == ["FriendOne", "FriendTwo"])
    }

    @Test("Decodes RankedStatsResponse for Player Lookup and formats Solo/Flex ranks")
    func testPlayerLookupRankedStatsDecoding() throws {
        let json = """
        {
          "queues": [
            { "queueType": "RANKED_SOLO_5x5", "tier": "DIAMOND", "division": "II", "leaguePoints": 64, "wins": 40, "losses": 32 },
            { "queueType": "RANKED_FLEX_SR", "tier": "MASTER", "division": "NA", "leaguePoints": 120, "wins": 22, "losses": 15 }
          ]
        }
        """
        let ranked = try JSONDecoder().decode(RankedStatsResponse.self, from: Data(json.utf8))
        #expect(ranked.soloDuo?.displayRank == "DIAMOND II • 64 LP")
        #expect(ranked.flex?.displayRank == "MASTER 120 LP")
    }

    @Test("Detects ARAM, Summoner's Rift, and Arena modes and computes Rift & Arena analytics accurately")
    func testMultiModeDetectionAndAnalytics() {
        #expect(AppGameMode.detect(queueId: 420, gameMode: "CLASSIC") == .summonersRift)
        #expect(AppGameMode.detect(queueId: 450, gameMode: "ARAM") == .aram)
        #expect(AppGameMode.detect(queueId: 2400, gameMode: "KIWI") == .aram)
        #expect(AppGameMode.detect(queueId: 1700, gameMode: "CHERRY") == .arena)

        let sr1 = ArchivedMatch(
            gameId: 9001, playedAt: Date(), durationSeconds: 1800, queueId: 420, gameMode: "CLASSIC",
            isMayhem: false, championId: 157, win: true, kills: 10, deaths: 2, assists: 6,
            damageToChampions: 28000, goldEarned: 14000, augmentIds: [],
            teamPosition: "MIDDLE", cs: 240, visionScore: 30
        )
        let srOverview = MatchArchiveService.computeRiftOverviewMetrics([sr1])
        #expect(srOverview.totalGames == 1)
        #expect(srOverview.winRate == 100.0)
        #expect(abs(srOverview.avgCSPerMin - 8.0) < 0.01)
        #expect(srOverview.primaryRole == "MID")

        let duoRaw = ArchivedMatch.encodeTeammates([TeammateRef(puuid: "duo-arena", displayName: "Oberon#976")])
        let ar1 = ArchivedMatch(
            gameId: 9002, playedAt: Date(), durationSeconds: 900, queueId: 1700, gameMode: "CHERRY",
            isMayhem: false, championId: 234, win: true, kills: 12, deaths: 3, assists: 8,
            damageToChampions: 42000, goldEarned: 12000, augmentIds: [1001, 1002],
            teammatesRaw: duoRaw, placement: 1, subteamId: 3
        )
        let ar2 = ArchivedMatch(
            gameId: 9003, playedAt: Date(), durationSeconds: 850, queueId: 1700, gameMode: "CHERRY",
            isMayhem: false, championId: 234, win: false, kills: 6, deaths: 5, assists: 4,
            damageToChampions: 24000, goldEarned: 9000, augmentIds: [1001],
            teammatesRaw: duoRaw, placement: 5, subteamId: 3
        )
        let arenaOverview = MatchArchiveService.computeArenaOverviewMetrics([ar1, ar2])
        #expect(arenaOverview.totalGames == 2)
        #expect(arenaOverview.firstPlaces == 1)
        #expect(arenaOverview.top4Count == 1)
        #expect(abs(arenaOverview.avgPlacement - 3.0) < 0.01)
        #expect(arenaOverview.placementHistogram[0] == 1)
        #expect(arenaOverview.placementHistogram[4] == 1)
        let duos = MatchArchiveService.aggregateArenaDuos([ar1, ar2])
        #expect(duos.first?.displayName == "Oberon#976")
        #expect(duos.first?.firstPlaces == 1)
    }

    @Test("Parses OP.GG public Ranked Rift & Arena tier list and Arena detail JSON accurately")
    func testOPGGMetaParsers() {
        let rankedJSON = """
        {
          "data": [
            {
              "id": 157,
              "positions": [
                {
                  "name": "MID",
                  "stats": {
                    "play": 14500,
                    "win_rate": 0.514,
                    "pick_rate": 0.089,
                    "ban_rate": 0.142,
                    "kda": 2.45,
                    "tier_data": { "tier": 1, "rank": 3 }
                  }
                }
              ]
            }
          ]
        }
        """
        let ranked = OPGGMetaService.parseRankedTierListJSON(Data(rankedJSON.utf8))
        #expect(ranked.count == 1)
        #expect(ranked[0].championId == 157)
        #expect(ranked[0].position == "MID")
        #expect(abs(ranked[0].winRate - 0.514) < 0.001)
        #expect(ranked[0].tier == 1)

        let arenaJSON = """
        {
          "data": [
            {
              "id": 234,
              "average_stats": {
                "play": 1000,
                "win": 570,
                "first_place": 160,
                "total_place": 3720,
                "pick_rate": 0.065,
                "ban_rate": 0.091,
                "tier": 1,
                "rank": 2
              }
            }
          ]
        }
        """
        let arena = OPGGMetaService.parseArenaTierListJSON(Data(arenaJSON.utf8))
        #expect(arena.count == 1)
        #expect(arena[0].championId == 234)
        #expect(abs(arena[0].avgPlacement - 3.72) < 0.01)
        #expect(abs(arena[0].top4Rate - 0.57) < 0.01)
        #expect(abs(arena[0].firstRate - 0.16) < 0.01)

        let arenaDetailJSON = """
        {
          "data": {
            "core_items": [{ "ids": [3153, 6672, 3031], "play": 500, "win": 310, "total_place": 1800 }],
            "prism_items": [{ "ids": [447101], "play": 400, "win": 260, "total_place": 1400 }],
            "boots": [{ "ids": [3006], "play": 700, "win": 410 }],
            "augment_group": [
              { "rarity": 3, "augments": [{ "id": 1029, "play": 300, "win": 210, "first_place": 75, "total_place": 960, "pick_rate": 0.15 }] }
            ],
            "synergies": [
              { "champion_id": 84, "play": 220, "win": 150, "first_place": 40, "total_place": 704 }
            ]
          }
        }
        """
        let detail = OPGGMetaService.parseArenaDetailJSON(Data(arenaDetailJSON.utf8), championId: 234)
        #expect(detail != nil)
        #expect(detail?.coreItemBuilds.first?.itemIds == [3153, 6672, 3031])
        #expect(detail?.prismItems.first?.itemId == 447101)
        #expect(detail?.augmentsByRarity[.prismatic]?.first?.augmentId == 1029)
        #expect(detail?.synergies.first?.partnerChampionId == 84)
    }

    @Test("Filters unnamed and placeholder Arena augments out of namedArenaAugmentsSorted")
    func testNamedArenaAugmentsFiltering() {
        let bundle = StaticDataBundle(
            championsById: [:],
            championsByNameLower: [:],
            aramBalancesByNameLower: [:],
            augmentsById: [
                1029: MayhemAugment(id: 1029, name: "Jeweled Gauntlet", description: "Abilities can crit", rarity: .prismatic, iconPath: nil),
                3176: MayhemAugment(id: 3176, name: "Augment #3176", description: "", rarity: .gold, iconPath: nil),
                4001: MayhemAugment(id: 4001, name: "", description: "", rarity: .silver, iconPath: nil),
                4002: MayhemAugment(id: 4002, name: "genericabilityaugment", description: "", rarity: .silver, iconPath: nil),
                4003: MayhemAugment(id: 4003, name: "Eureka", description: "Gain Ability Haste from AP", rarity: .prismatic, iconPath: nil)
            ],
            titleCatalog: [],
            lastUpdated: Date()
        )
        let named = bundle.namedArenaAugmentsSorted
        #expect(named.map(\.name) == ["Eureka", "Jeweled Gauntlet"])
    }

    @Test("Parses Wiki Mayhem augment descriptions and builds ranked tier crest URLs")
    func testWikiMayhemAugmentParsingAndRankedCrestURL() throws {
        let luaSample = """
        ["Still Here"] = {
            ["tier"] = "Prismatic",
            ["description"] = "Gain {{as|30% bonus health}} and {{tip|unstoppable}} while below {{as|40% health}}.",
        },
        ["Fey Magic"] = {
            ["tier"] = "Prismatic",
            ["description"] = "Your ultimate {{tip|polymorph|polymorphs}} enemies for {{fd|1.5}} seconds.",
        },
        """
        let apiObj: [String: Any] = [
            "query": [
                "pages": [
                    "12345": [
                        "revisions": [
                            ["*": luaSample]
                        ]
                    ]
                ]
            ]
        ]
        let apiData = try JSONSerialization.data(withJSONObject: apiObj)
        let parsed = CommunityDragonService.parseWikiMayhemAugmentDescriptions(apiData)
        #expect(parsed["stillhere"] == "Gain 30% bonus health and unstoppable while below 40% health.")
        #expect(parsed["feymagic"] == "Your ultimate polymorphs enemies for 1.5 seconds.")

        let emeraldURL = CommunityDragonService.rankedTierIconURL(tier: "EMERALD")
        #expect(emeraldURL?.absoluteString.hasSuffix("/images/emerald.png") == true)
        #expect(CommunityDragonService.rankedTierIconURL(tier: "NONE") == nil)
    }

    @Test("Resiliently decodes HonorBallot with loose honoredPlayers shapes")
    func testResilientHonorBallotDecoding() throws {
        let json = """
        {
          "gameId": 777123456,
          "eligibleAllies": [
            { "summonerId": 101, "puuid": "p-ally-1", "summonerName": "Buddy", "botPlayer": false },
            { "summonerId": 102, "puuid": "p-ally-2", "summonerName": "Buddy2", "botPlayer": false }
          ],
          "votePool": { "votes": 2 },
          "honoredPlayers": [
            { "puuid": "p-ally-1" }
          ]
        }
        """
        let ballot = try JSONDecoder().decode(HonorBallot.self, from: Data(json.utf8))
        #expect(ballot.gameId == 777123456)
        #expect(ballot.allEligible.count == 2)
        #expect(ballot.alreadyHonoredPuuids.contains("p-ally-1"))
        let premades = PremadeSnapshot(puuids: ["p-ally-1", "p-ally-2"], summonerIds: [101, 102], names: ["Buddy", "Buddy2"])
        let targets = AutomationEngine.selectPremadeHonorTargets(ballot: ballot, premades: premades)
        #expect(targets.map(\.puuid) == ["p-ally-2"])
    }

    @Test("Builds unfiltered and queue-tagged SGP match history pagination URLs accurately")
    func testBuildSGPPageURLQueueTags() {
        let base = "https://euw-red.lol.sgp.pvp.net/"
        let unfiltered = MatchArchiveService.buildSGPPageURL(
            baseURL: base,
            puuid: "abc-123",
            startIndex: 200,
            count: 100
        )
        #expect(unfiltered?.absoluteString == "https://euw-red.lol.sgp.pvp.net/match-history-query/v1/products/lol/player/abc-123/SUMMARY?startIndex=200&count=100")

        let mayhemTagged = MatchArchiveService.buildSGPPageURL(
            baseURL: base,
            puuid: "abc-123",
            startIndex: 1000,
            count: 100,
            queueTag: "q_2400"
        )
        #expect(mayhemTagged?.absoluteString == "https://euw-red.lol.sgp.pvp.net/match-history-query/v1/products/lol/player/abc-123/SUMMARY?startIndex=1000&count=100&tag=q_2400")
    }

    @Test("Evaluates ARAM: Mayhem Glicko-2 + TrueSkill 2 Ranked MMR, Wood to Mythic tiers, and Fair Meritocratic LP")
    func testMayhemRankedEngineWoodToMythic() {
        let champs: [Int: ChampionSummary] = [
            107: ChampionSummary(id: 107, name: "Rengar", alias: "Rengar", squarePortraitPath: nil, roles: ["Assassin"]),
            54: ChampionSummary(id: 54, name: "Malphite", alias: "Malphite", squarePortraitPath: nil, roles: ["Tank"])
        ]

        #expect(MayhemRankTier.tierAndDivision(forMMR: 620).tier == .wood)
        #expect(MayhemRankTier.tierAndDivision(forMMR: 1420).tier == .gold)
        #expect(MayhemRankTier.tierAndDivision(forMMR: 2680).tier == .mythic)

        // Win streak with strong stats climbs MMR & LP cleanly; carries get high LP
        var winStreakMatches: [ArchivedMatch] = []
        let start = Date().addingTimeInterval(-86400 * 10)
        for idx in 0..<18 {
            winStreakMatches.append(
                ArchivedMatch(
                    gameId: Int64(9000 + idx),
                    playedAt: start.addingTimeInterval(Double(idx) * 3600),
                    durationSeconds: 900,
                    queueId: 2400,
                    gameMode: "KIWI",
                    isMayhem: true,
                    championId: 107,
                    win: true,
                    kills: 18,
                    deaths: 4,
                    assists: 16,
                    damageToChampions: 46000,
                    goldEarned: 16000,
                    augmentIds: [1029],
                    doubleKills: 2,
                    tripleKills: 1,
                    totalDamageTaken: 24000,
                    timeCCingOthers: 20,
                    damageToTurrets: 3500,
                    snowballsHit: 12,
                    skillshotsDodged: 28,
                    killParticipation: 0.72,
                    teamDamagePercentage: 0.34,
                    hasRichTelemetry: true
                )
            )
        }

        let climbed = MayhemRankedEngine.evaluate(matches: winStreakMatches, championsById: champs, opggAramById: [:])
        #expect(climbed.totalMayhemGames == 18)
        #expect(climbed.wins == 18)
        #expect(climbed.mmr > 1650)
        #expect(climbed.tier >= .platinum)
        #expect(climbed.carryBonusWins > 0)
        #expect(!climbed.topLPGainers.isEmpty)
        #expect((climbed.gradeCounts["S+"] ?? 0) + (climbed.gradeCounts["S"] ?? 0) > 0)
        // Motivation must be purely qualitative — never expose "+LP" or "-LP" spoilers
        #expect(!climbed.nextWinMotivation.contains("+"))

        // Low-impact win vs Top-Damage ACE loss fairness check
        let lowImpactWin = ArchivedMatch(
            gameId: 9998,
            playedAt: start.addingTimeInterval(19 * 3600),
            durationSeconds: 1100,
            queueId: 2400,
            gameMode: "KIWI",
            isMayhem: true,
            championId: 54,
            win: true,
            kills: 1,
            deaths: 18,
            assists: 6,
            damageToChampions: 8000,
            goldEarned: 11000,
            augmentIds: [1029],
            killParticipation: 0.25,
            teamDamagePercentage: 0.08,
            hasRichTelemetry: true
        )
        let afterPassiveWin = MayhemRankedEngine.evaluate(
            matches: winStreakMatches + [lowImpactWin],
            championsById: champs,
            opggAramById: [:]
        )
        let passiveLPDelta = afterPassiveWin.history.last?.lpDelta ?? 99
        let carryLPDelta = climbed.history.last?.lpDelta ?? 0
        #expect(passiveLPDelta <= 12)
        #expect(carryLPDelta > passiveLPDelta)

        // Top-damage ACE loss yields gentle shielded penalty (-4..-9) vs heavy deficit loss (-24..-33)
        let topDamageLoss = ArchivedMatch(
            gameId: 9999,
            playedAt: start.addingTimeInterval(20 * 3600),
            durationSeconds: 1000,
            queueId: 2400,
            gameMode: "KIWI",
            isMayhem: true,
            championId: 107,
            win: false,
            kills: 20,
            deaths: 5,
            assists: 14,
            damageToChampions: 58000,
            goldEarned: 17000,
            augmentIds: [1029],
            doubleKills: 2,
            totalDamageTaken: 22000,
            killParticipation: 0.80,
            teamDamagePercentage: 0.38,
            hasRichTelemetry: true
        )
        let heavyFeedLoss = ArchivedMatch(
            gameId: 10000,
            playedAt: start.addingTimeInterval(21 * 3600),
            durationSeconds: 1100,
            queueId: 2400,
            gameMode: "KIWI",
            isMayhem: true,
            championId: 54,
            win: false,
            kills: 1,
            deaths: 16,
            assists: 5,
            damageToChampions: 9000,
            goldEarned: 11000,
            augmentIds: [1029],
            killParticipation: 0.22,
            teamDamagePercentage: 0.09,
            hasRichTelemetry: true
        )

        let afterAceLoss = MayhemRankedEngine.evaluate(
            matches: winStreakMatches + [topDamageLoss],
            championsById: champs,
            opggAramById: [:]
        )
        let aceDelta = afterAceLoss.history.last?.lpDelta ?? -99
        #expect(afterAceLoss.mmr < climbed.mmr)
        #expect(aceDelta >= -9 && aceDelta < 0)
        #expect(afterAceLoss.aceShieldedLosses == 1)

        let afterFeedLoss = MayhemRankedEngine.evaluate(
            matches: winStreakMatches + [heavyFeedLoss],
            championsById: champs,
            opggAramById: [:]
        )
        let feedDelta = afterFeedLoss.history.last?.lpDelta ?? 0
        #expect(feedDelta < aceDelta)
        #expect(feedDelta <= -20)
    }

    @Test("Evaluates Draft Comp Coverage and recommends bench swaps that fix team comp holes")
    func testDraftCompCoverageAndBenchFixRecommender() {
        let champs: [Int: ChampionSummary] = [
            99: ChampionSummary(id: 99, name: "Lux", alias: "Lux", squarePortraitPath: nil, roles: ["mage"]),
            101: ChampionSummary(id: 101, name: "Xerath", alias: "Xerath", squarePortraitPath: nil, roles: ["mage"]),
            115: ChampionSummary(id: 115, name: "Ziggs", alias: "Ziggs", squarePortraitPath: nil, roles: ["mage"]),
            161: ChampionSummary(id: 161, name: "Vel'Koz", alias: "Velkoz", squarePortraitPath: nil, roles: ["mage"]),
            222: ChampionSummary(id: 222, name: "Jinx", alias: "Jinx", squarePortraitPath: nil, roles: ["marksman"]),
            111: ChampionSummary(id: 111, name: "Nautilus", alias: "Nautilus", squarePortraitPath: nil, roles: ["tank", "support"]),
            54: ChampionSummary(id: 54, name: "Malphite", alias: "Malphite", squarePortraitPath: nil, roles: ["tank", "fighter"]),
            157: ChampionSummary(id: 157, name: "Yasuo", alias: "Yasuo", squarePortraitPath: nil, roles: ["fighter", "assassin"])
        ]

        #expect(OPGGMetaService.evaluateDraftCompCoverage(championIds: [], championsById: champs).holes.isEmpty)

        // All-AP squishy team lacks frontline, AD damage, and engage
        let allAPTeam = [99, 101, 115, 161]
        let coverage = OPGGMetaService.evaluateDraftCompCoverage(championIds: allAPTeam, championsById: champs)
        #expect(coverage.holes.contains(.needsFrontline))
        #expect(coverage.holes.contains(.allAP))
        #expect(coverage.holes.contains(.lowEngage))
        #expect(coverage.apSharePct > 78.0)

        // Bench fixes: Nautilus (tank + engage + CC) vs Jinx (AD) vs Lux-like mage (Xerath)
        let fixes = OPGGMetaService.recommendBenchFixes(
            myTeamChampionIds: allAPTeam,
            localChampionId: 161,
            benchChampionIds: [115, 222, 111],
            championsById: champs
        )
        #expect(fixes.first?.championId == 111)
        #expect(fixes.first?.isStrongFix == true)
        #expect(fixes.first?.fixesHoles.contains(.needsFrontline) == true)
        #expect(fixes.first?.reasonBadge.hasPrefix("FIXES COMP") == true)

        let byId = OPGGMetaService.recommendBenchFixesById(
            myTeamChampionIds: allAPTeam,
            localChampionId: 161,
            benchChampionIds: [115, 222, 111],
            championsById: champs
        )
        #expect(byId[111]?.fixScore ?? 0 > byId[115]?.fixScore ?? 100)

        // Balanced team produces zero comp holes and zero bench fix scores
        let balancedTeam = [111, 54, 222, 99, 157]
        let balanced = OPGGMetaService.evaluateDraftCompCoverage(championIds: balancedTeam, championsById: champs)
        #expect(balanced.holes.isEmpty)
        #expect(balanced.summaryLabel == "Balanced Draft")
        let balancedFixes = OPGGMetaService.recommendBenchFixes(
            myTeamChampionIds: balancedTeam,
            localChampionId: 99,
            benchChampionIds: [101],
            championsById: champs
        )
        #expect(balancedFixes.first?.fixScore == 0)
        #expect(balancedFixes.first?.isStrongFix == false)
    }

    @Test("Emits actionable Live Enemy Counter-Item advice with triggering enemy champion names")
    func testLiveEnemyCounterItemAdvisor() {
        let champs: [Int: ChampionSummary] = [
            16: ChampionSummary(id: 16, name: "Soraka", alias: "Soraka", squarePortraitPath: nil, roles: ["support", "mage"]),
            8: ChampionSummary(id: 8, name: "Vladimir", alias: "Vladimir", squarePortraitPath: nil, roles: ["mage"]),
            99: ChampionSummary(id: 99, name: "Lux", alias: "Lux", squarePortraitPath: nil, roles: ["mage"]),
            516: ChampionSummary(id: 516, name: "Ornn", alias: "Ornn", squarePortraitPath: nil, roles: ["tank"]),
            31: ChampionSummary(id: 31, name: "Cho'Gath", alias: "Chogath", squarePortraitPath: nil, roles: ["tank", "mage"])
        ]

        #expect(OPGGMetaService.adviseEnemyCounters(enemyChampionIds: [], championsById: champs).isEmpty)

        let advice = OPGGMetaService.adviseEnemyCounters(
            enemyChampionIds: [16, 8, 99, 516, 31],
            championsById: champs
        )
        let byKind = Dictionary(uniqueKeysWithValues: advice.map { ($0.kind, $0) })

        #expect(byKind[.grievousWounds]?.triggerChampionNames.contains("Soraka") == true)
        #expect(byKind[.grievousWounds]?.triggerChampionNames.contains("Vladimir") == true)
        #expect(byKind[.magicResist]?.triggerChampionIds.count ?? 0 >= 2)
        #expect(byKind[.armorPen]?.triggerChampionNames.contains("Ornn") == true)
        #expect(byKind[.hpShred]?.triggerChampionNames.contains("Cho'Gath") == true)
        #expect(byKind[.tenacityOrQSS]?.triggerChampionNames.contains("Ornn") == true)
    }

    @Test("Groups chronological matches into GamingSessions split by >45m gap")
    func testSessionGroupingEngine() {
        #expect(MatchArchiveService.computeGamingSessions([]).isEmpty)

        let base = Date(timeIntervalSince1970: 1_700_000_000)
        // Session 1: 2 games 20m apart (1W, 1L)
        let m1 = ArchivedMatch(
            gameId: 1001, playedAt: base, durationSeconds: 900, queueId: 2400, gameMode: "KIWI",
            isMayhem: true, championId: 222, win: true, kills: 10, deaths: 4, assists: 12,
            damageToChampions: 30000, goldEarned: 14000, augmentIds: []
        )
        let m2 = ArchivedMatch(
            gameId: 1002, playedAt: base.addingTimeInterval(20 * 60), durationSeconds: 1200, queueId: 2400, gameMode: "KIWI",
            isMayhem: true, championId: 99, win: false, kills: 5, deaths: 6, assists: 15,
            damageToChampions: 24000, goldEarned: 13000, augmentIds: []
        )
        // Session 2: 2 hours later (>45m gap), 1 win
        let m3 = ArchivedMatch(
            gameId: 1003, playedAt: base.addingTimeInterval(140 * 60), durationSeconds: 600, queueId: 2400, gameMode: "KIWI",
            isMayhem: true, championId: 111, win: true, kills: 8, deaths: 2, assists: 18,
            damageToChampions: 18000, goldEarned: 11000, augmentIds: []
        )

        let sessions = MatchArchiveService.computeGamingSessions([m2, m3, m1], sessionGapMinutes: 45)
        #expect(sessions.count == 2)

        // Newest-first order, with sessionIndex 1...N chronological
        let newest = sessions[0]
        let oldest = sessions[1]
        #expect(newest.sessionIndex == 2)
        #expect(newest.games == 1)
        #expect(newest.wins == 1)
        #expect(newest.losses == 0)
        #expect(newest.winRate == 100.0)
        #expect(newest.topChampionId == 111)
        #expect(newest.avgDPM == 1800)

        #expect(oldest.sessionIndex == 1)
        #expect(oldest.games == 2)
        #expect(oldest.wins == 1)
        #expect(oldest.losses == 1)
        #expect(oldest.winRate == 50.0)
        #expect(oldest.playDurationSeconds == 2100)
        #expect(oldest.matches.map { $0.gameId } == [1002, 1001])
    }

    @Test("Exports and non-destructively imports LocalArchiveStore JSON backups with rich telemetry upgrade")
    @MainActor
    func testArchiveBackupExportAndImport() async throws {
        let fm = FileManager.default
        let sourceDir = fm.temporaryDirectory.appendingPathComponent("prismatic-src-\(UUID().uuidString)", isDirectory: true)
        let destDir = fm.temporaryDirectory.appendingPathComponent("prismatic-dst-\(UUID().uuidString)", isDirectory: true)
        defer {
            try? fm.removeItem(at: sourceDir)
            try? fm.removeItem(at: destDir)
        }

        let sourceStore = LocalArchiveStore(directory: sourceDir)
        let rich101 = ArchivedMatch(
            gameId: 101, playedAt: Date(timeIntervalSince1970: 1_700_000_000), durationSeconds: 900,
            queueId: 2400, gameMode: "KIWI", isMayhem: true, championId: 222, win: true,
            kills: 15, deaths: 3, assists: 12, damageToChampions: 42000, goldEarned: 15000,
            augmentIds: [101, 202], snowballsHit: 9, hasRichTelemetry: true
        )
        let new102 = ArchivedMatch(
            gameId: 102, playedAt: Date(timeIntervalSince1970: 1_700_002_000), durationSeconds: 1000,
            queueId: 450, gameMode: "ARAM", isMayhem: false, championId: 99, win: false,
            kills: 6, deaths: 7, assists: 20, damageToChampions: 31000, goldEarned: 13500,
            augmentIds: [], hasRichTelemetry: true
        )
        sourceStore.upsert(rich101)
        sourceStore.upsert(new102)
        await sourceStore.flushSave()
        let preset = ChallengePreset(name: "Test Preset", challengeIds: [101, 202], titleId: "101", bannerAccent: "1")
        sourceStore.savePresets([preset])

        let backupURL = sourceDir.appendingPathComponent("backup.json")
        try await sourceStore.exportBackup(to: backupURL)
        #expect(sourceStore.archiveFileSizeBytes > 0)

        let destStore = LocalArchiveStore(directory: destDir)
        let shallow101 = ArchivedMatch(
            gameId: 101, playedAt: Date(timeIntervalSince1970: 1_700_000_000), durationSeconds: 900,
            queueId: 2400, gameMode: "KIWI", isMayhem: true, championId: 222, win: true,
            kills: 15, deaths: 3, assists: 12, damageToChampions: 42000, goldEarned: 15000,
            augmentIds: [], hasRichTelemetry: false
        )
        let existing999 = ArchivedMatch(
            gameId: 999, playedAt: Date(timeIntervalSince1970: 1_700_005_000), durationSeconds: 800,
            queueId: 2400, gameMode: "KIWI", isMayhem: true, championId: 111, win: true,
            kills: 4, deaths: 2, assists: 22, damageToChampions: 16000, goldEarned: 12000,
            augmentIds: [], hasRichTelemetry: true
        )
        destStore.upsert(shallow101)
        destStore.upsert(existing999)
        await destStore.flushSave()

        let result = try await destStore.importBackup(from: backupURL)
        #expect(result.totalInBackup == 2)
        #expect(result.addedMatches == 1)
        #expect(result.upgradedMatches == 1)
        #expect(result.totalMatchesAfter == 3)
        #expect(result.addedPresets == 1)
        #expect(destStore.match(gameId: 101)?.hasRichTelemetry == true)
        #expect(destStore.match(gameId: 101)?.snowballsHit == 9)
        #expect(destStore.match(gameId: 999) != nil)
        #expect(destStore.presets.count == 1)

        // Second import is idempotent
        let second = try await destStore.importBackup(from: backupURL)
        #expect(second.addedMatches == 0)
        #expect(second.upgradedMatches == 0)
        #expect(second.addedPresets == 0)

        // Invalid backup throws ArchiveBackupError.invalidBackupFormat
        let badData = Data("{\"corrupt\":true}".utf8)
        await #expect(throws: ArchiveBackupError.self) {
            try await destStore.importBackup(from: badData)
        }
    }

    @Test("Stores and retrieves images in RemoteImageMemoryCache and hashes deterministic disk URLs")
    func testRemoteImageCacheAndDiskKey() {
        let testURL = URL(string: "https://example.com/prismatic-test-\(UUID().uuidString).png")!
        let img = NSImage(size: NSSize(width: 64, height: 64))
        RemoteImageMemoryCache.shared.store(img, for: testURL)
        let fetched = RemoteImageMemoryCache.shared.image(for: testURL)
        #expect(fetched != nil)
        #expect(fetched?.size.width == 64)

        let diskA = RemoteImageMemoryCache.shared.diskFileURL(for: testURL)
        let diskB = RemoteImageMemoryCache.shared.diskFileURL(for: testURL)
        #expect(diskA == diskB)
        #expect(diskA.pathExtension == "png")
        #expect(diskA.path.contains("PrismaticImageCache"))
        #expect(!RemoteImageMemoryCache.formattedByteCount(1_048_576).isEmpty)
    }

    @Test("Parses negative Lua ARAM modifiers with comments and maps StaticDataBundle.aramBalanceById")
    func testNegativeLuaModifiersAndBalanceById() {
        let lua = """
        return {
          ["Ziggs"] = {
            ["stats"] = {
              ["aram"] = {
                ["dmg_dealt"] = 0.85 -- nerfed poke
                ["dmg_taken"] = 1.20 -- extra damage taken
                ["ability_haste"] = -20 -- haste nerf
              },
            },
          },
        }
        """
        let map = CommunityDragonService.parseWikiLuaAramBalances(lua)
        let ziggs = map["ziggs"]
        #expect(ziggs?.damageDealt == 0.85)
        #expect(ziggs?.damageTaken == 1.20)
        #expect(ziggs?.abilityHaste == -20)

        let bundle = StaticDataBundle(
            championsById: [115: ChampionSummary(id: 115, name: "Ziggs", alias: "Ziggs", squarePortraitPath: nil, roles: ["mage"])],
            championsByNameLower: ["ziggs": ChampionSummary(id: 115, name: "Ziggs", alias: "Ziggs", squarePortraitPath: nil, roles: ["mage"])],
            aramBalancesByNameLower: map,
            augmentsById: [:],
            titleCatalog: [],
            lastUpdated: Date()
        )
        #expect(bundle.aramBalanceById[115]?.abilityHaste == -20)
        #expect(bundle.balance(for: 115)?.damageDealt == 0.85)
    }

    @Test("Parses WAMP messages with escaped strings and numeric payloads cleanly")
    func testWAMPStringEscapingAndNumbers() {
        let escapedRaw = #"[8,"OnJsonApiEvent",{"uri":"/lol-chat/v1/me","eventType":"Update","data":"hello \"world\""}]"#
        let escapedEvent = LCUWebSocketClient.parseWAMPMessage(escapedRaw)
        #expect(escapedEvent?.uri == "/lol-chat/v1/me")
        let decodedStr = try? JSONDecoder().decode(String.self, from: escapedEvent?.data ?? Data())
        #expect(decodedStr == #"hello "world""#)

        let numRaw = #"[8,"OnJsonApiEvent",{"uri":"/lol-test/num","eventType":"Update","data":42}]"#
        let numEvent = LCUWebSocketClient.parseWAMPMessage(numRaw)
        #expect(String(data: numEvent?.data ?? Data(), encoding: .utf8) == "42")
    }
}
