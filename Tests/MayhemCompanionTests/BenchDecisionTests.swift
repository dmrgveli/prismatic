import Foundation
import Testing
@testable import MayhemCompanion

@Suite("Bench Decision Log Tests")
struct BenchDecisionTests {
    private static let base = Date(timeIntervalSince1970: 1_700_000_000)

    private func match(_ id: Int64, champion: Int, win: Bool, minutes: Double) -> ArchivedMatch {
        ArchivedMatch(
            gameId: id, playedAt: Self.base.addingTimeInterval(minutes * 60), durationSeconds: 900,
            queueId: 2400, gameMode: "KIWI", isMayhem: true, championId: champion, win: win,
            kills: 1, deaths: 1, assists: 1, damageToChampions: 1000, goldEarned: 1000, augmentIds: []
        )
    }

    private func decision(_ picked: Int, bench: [Int], minutes: Double, gameId: Int64? = nil) -> BenchDecision {
        BenchDecision(
            accountPuuid: "me", decidedAt: Self.base.addingTimeInterval(minutes * 60), pickedChampionId: picked,
            benchChampionIds: bench, queueId: 2400, gameMode: "KIWI", gameId: gameId
        )
    }

    private func session(picked: Int, bench: [Int]) throws -> ChampSelectSession {
        let benchJSON = bench.map { "{\"championId\":\($0),\"isPriority\":false}" }.joined(separator: ",")
        let json = """
        {"localPlayerCellId":1,"benchEnabled":true,"benchChampions":[\(benchJSON)],
         "myTeam":[{"cellId":1,"championId":\(picked),"summonerId":7}]}
        """
        return try JSONDecoder().decode(ChampSelectSession.self, from: Data(json.utf8))
    }

    @Test("Draft keeps the final pick and bench, and survives session teardown")
    func testDraft() {
        var draft = BenchDecisionDraft()
        draft.observe(pickedChampionId: 10, benchChampionIds: [20, 30])
        draft.observe(pickedChampionId: 20, benchChampionIds: [10, 30, 30, 20])
        draft.observe(pickedChampionId: 0, benchChampionIds: [])
        let result = draft.finalize(accountPuuid: "me", decidedAt: Self.base, queueId: 450, gameMode: "ARAM")
        #expect(result?.pickedChampionId == 20)
        #expect(result?.benchChampionIds == [10, 30])
        #expect(result?.isMayhem == false)

        var noBench = BenchDecisionDraft()
        noBench.observe(pickedChampionId: 10, benchChampionIds: [])
        #expect(noBench.finalize(accountPuuid: "me", decidedAt: Self.base, queueId: 420, gameMode: "CLASSIC") == nil)
    }

    @Test("Verdicts only use results from before the pick")
    @MainActor
    func testVerdictsWithoutHindsight() {
        // Champion 2 wins 20 games, but only AFTER the decision was made.
        let later = (0..<20).map { match(Int64(500 + $0), champion: 2, win: true, minutes: 1000 + Double($0) * 30) }
        let played = match(1, champion: 1, win: false, minutes: 1)
        let early = decision(1, bench: [2], minutes: 0, gameId: 1)
        let late = decision(1, bench: [2], minutes: 5000)
        let report = BenchDecisionEngine.evaluate(
            decisions: [late, early], matches: later + [played], baselineWinRates: [1: 0.5, 2: 0.5]
        )
        #expect(report.outcomes.map(\.id) == [late.id, early.id])
        #expect(report.outcomes[1].verdict == .middle)
        #expect(report.outcomes[1].win == false)
        #expect(report.outcomes[0].verdict == .weakPick)
        #expect(report.outcomes[0].win == nil)
        #expect(report.overall == BenchRecord(games: 1, wins: 0))
        #expect(report.leftBehind.first?.timesLeft == 2)
        #expect(report.leftBehind.first?.recordWithoutIt == BenchRecord(games: 1, wins: 0))
        #expect(report.leftBehind.first?.recordPlaying == BenchRecord(games: 20, wins: 20))
    }

    @Test("Public win rates decide the verdict when there is no personal history")
    @MainActor
    func testBaselineVerdicts() {
        let report = BenchDecisionEngine.evaluate(
            decisions: [decision(1, bench: [2, 3], minutes: 0), decision(2, bench: [1, 3], minutes: 60)],
            matches: [], baselineWinRates: [1: 0.55, 2: 0.48, 3: 0.50]
        )
        #expect(report.outcomes[1].verdict == .strongPick)
        #expect(report.outcomes[0].verdict == .weakPick)
        #expect(report.outcomes[0].bestBenchChampionId == 1)
        #expect(abs(report.outcomes[0].edgePoints - 7) < 0.001)
    }

    @Test("Ranks the pick against the whole bench, not just its strongest champion")
    func testVerdictRanking() {
        let bench = [0.56, 0.50, 0.49, 0.48, 0.47, 0.46]
        #expect(BenchDecisionEngine.verdict(picked: 0.53, bench: bench) == .strongPick)
        #expect(BenchDecisionEngine.verdict(picked: 0.485, bench: bench) == .middle)
        #expect(BenchDecisionEngine.verdict(picked: 0.45, bench: bench) == .weakPick)
        #expect(BenchDecisionEngine.verdict(picked: 0.5, bench: [0.5, 0.5]) == .middle)
    }

    @Test("Links by game ID first, then by champion and time, never reusing a match")
    @MainActor
    func testLinking() {
        let a = decision(1, bench: [9], minutes: 0, gameId: 11)
        let b = decision(1, bench: [9], minutes: 2)
        let c = decision(1, bench: [9], minutes: 200)
        let d = decision(5, bench: [9], minutes: 0)
        let links = BenchDecisionEngine.link(
            decisions: [a, b, c, d],
            matches: [match(11, champion: 1, win: true, minutes: 3), match(12, champion: 1, win: false, minutes: 25)]
        )
        #expect(links[a.id]?.gameId == 11)
        #expect(links[b.id]?.gameId == 12)
        #expect(links[c.id] == nil)
        #expect(links[d.id] == nil)
    }

    @Test("Claims a pattern only with enough games and a significant gap")
    func testInsight() {
        #expect(BenchDecisionEngine.insight(strongPick: .init(games: 4, wins: 4), weakPick: .init(games: 12, wins: 1))
            == .collecting(strongPicksNeeded: 6, weakPicksNeeded: 0))
        if case .withinNoise = BenchDecisionEngine.insight(strongPick: .init(games: 10, wins: 6), weakPick: .init(games: 10, wins: 4)) {} else {
            Issue.record("10 games each at 60/40 must stay within noise")
        }
        if case .strongPickWinsMore = BenchDecisionEngine.insight(strongPick: .init(games: 50, wins: 35), weakPick: .init(games: 50, wins: 20)) {} else {
            Issue.record("70/40 over 50 games each is significant")
        }
        if case .weakPickWinsMore = BenchDecisionEngine.insight(strongPick: .init(games: 50, wins: 20), weakPick: .init(games: 50, wins: 35)) {} else {
            Issue.record("40/70 over 50 games each is significant")
        }
        if case .withinNoise = BenchDecisionEngine.insight(strongPick: .init(games: 10, wins: 10), weakPick: .init(games: 10, wins: 10)) {} else {
            Issue.record("Identical records must not divide by zero")
        }
    }

    @Test("Reads the game ID only from in-game gameflow payloads")
    func testGameIdParsing() {
        func parse(_ json: String) -> Int64? { BenchDecisionEngine.gameId(fromGameflowSessionData: Data(json.utf8)) }
        #expect(parse(#"{"phase":"InProgress","gameData":{"gameId":7123456789}}"#) == 7_123_456_789)
        #expect(parse(#"{"phase":"ChampSelect","gameData":{"gameId":7123456789}}"#) == nil)
        #expect(parse(#"{"phase":"InProgress","gameData":{"gameId":0}}"#) == nil)
        #expect(parse("oops") == nil)
    }

    @Test("Store logs once per game, ignores dodges, and reloads from disk")
    @MainActor
    func testStoreLifecycle() async throws {
        let dir = FileManager.default.temporaryDirectory.appendingPathComponent("prismatic-bench-\(UUID().uuidString)")
        defer { try? FileManager.default.removeItem(at: dir) }
        let store = BenchDecisionStore(directory: dir)

        store.observe(try session(picked: 1, bench: [2, 3]))
        store.discardDraft()
        store.commitDraft(accountPuuid: "me", queueId: 2400, gameMode: "KIWI")
        #expect(store.decisions.isEmpty)

        store.observe(try session(picked: 1, bench: [2, 3]))
        store.commitDraft(accountPuuid: "me", queueId: 0, gameMode: "", at: Self.base)
        store.commitDraft(accountPuuid: "me", queueId: 0, gameMode: "", at: Self.base)
        #expect(store.decisions.count == 1)
        store.attachLiveGame(gameId: 77, queueId: 2400, gameMode: "KIWI")
        store.attachLiveGame(gameId: 88, queueId: 450, gameMode: "ARAM")
        await store.flush()

        let reloaded = BenchDecisionStore(directory: dir)
        reloaded.load()
        #expect(reloaded.decisions == store.decisions)
        #expect(reloaded.decisions.first?.gameId == 77)
        #expect(reloaded.decisions.first?.isMayhem == true)
    }

    @Test("An unreadable log is set aside, not overwritten")
    @MainActor
    func testUnreadableLogIsPreserved() throws {
        let dir = FileManager.default.temporaryDirectory.appendingPathComponent("prismatic-bench-\(UUID().uuidString)")
        defer { try? FileManager.default.removeItem(at: dir) }
        let store = BenchDecisionStore(directory: dir)
        try Data("{broken".utf8).write(to: dir.appendingPathComponent("bench_decisions_v1.json"))
        store.load()
        let files = try FileManager.default.contentsOfDirectory(atPath: dir.path)
        #expect(files.count == 1)
        #expect(files.first?.contains("unreadable") == true)
    }
}
