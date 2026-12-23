import Foundation

// MARK: - Bench Decision Log (what you locked in vs. what you left on the bench)

/// One finished ARAM champ select: the champion you played and the bench you walked away from.
public struct BenchDecision: Codable, Sendable, Identifiable, Equatable {
    public let id: UUID
    public let accountPuuid: String
    public let decidedAt: Date
    public let pickedChampionId: Int
    /// Champions still on the bench when the game started (every one of them was swappable).
    public let benchChampionIds: [Int]
    public var queueId: Int
    public var gameMode: String
    /// Filled in from the live gameflow session once the match has been assigned an ID.
    public var gameId: Int64?

    public init(
        id: UUID = UUID(),
        accountPuuid: String,
        decidedAt: Date,
        pickedChampionId: Int,
        benchChampionIds: [Int],
        queueId: Int,
        gameMode: String,
        gameId: Int64? = nil
    ) {
        self.id = id
        self.accountPuuid = accountPuuid
        self.decidedAt = decidedAt
        self.pickedChampionId = pickedChampionId
        self.benchChampionIds = benchChampionIds
        self.queueId = queueId
        self.gameMode = gameMode
        self.gameId = gameId
    }

    public var isMayhem: Bool {
        MatchArchiveService.classifyAramMatch(queueId: queueId, gameMode: gameMode, mapId: 12, augmentIds: []).isMayhem
    }
}

/// Follows a champ select while it is live. Nothing is logged until a game actually starts, so dodges leave no trace.
public struct BenchDecisionDraft: Sendable, Equatable {
    public private(set) var pickedChampionId: Int = 0
    public private(set) var benchChampionIds: [Int] = []

    public init() {}

    public mutating func observe(pickedChampionId: Int, benchChampionIds: [Int]) {
        if pickedChampionId > 0 {
            self.pickedChampionId = pickedChampionId
        }
        // Swaps trade one-for-one, so a bench never legitimately empties: an empty list is session teardown.
        let bench = benchChampionIds.filter { $0 > 0 }
        if !bench.isEmpty {
            self.benchChampionIds = bench
        }
    }

    public func finalize(accountPuuid: String, decidedAt: Date, queueId: Int, gameMode: String) -> BenchDecision? {
        var seen: Set<Int> = [pickedChampionId]
        let left = benchChampionIds.filter { seen.insert($0).inserted }
        guard pickedChampionId > 0, !left.isEmpty, !accountPuuid.isEmpty else { return nil }
        return BenchDecision(
            accountPuuid: accountPuuid,
            decidedAt: decidedAt,
            pickedChampionId: pickedChampionId,
            benchChampionIds: left,
            queueId: queueId,
            gameMode: gameMode
        )
    }
}

/// Where your pick ranked among everything you could have played. Ranking against the whole bench instead of only its
/// strongest champion matters: with 6-10 options, one of them nearly always looks better than any given pick.
public enum BenchVerdict: String, Sendable, CaseIterable {
    /// At most a third of the bench was stronger.
    case strongPick
    case middle
    /// At least two thirds of the bench was stronger.
    case weakPick
}

public struct BenchDecisionOutcome: Identifiable, Sendable {
    public let decision: BenchDecision
    public let verdict: BenchVerdict
    /// Expected win rates (0...1) using only what was known before this game.
    public let pickedStrength: Double
    public let bestBenchChampionId: Int
    public let bestBenchStrength: Double
    /// `nil` until the match shows up in the archive.
    public let win: Bool?

    public var id: UUID { decision.id }
    /// Percentage points between the best bench option and your pick (positive = bench was stronger).
    public var edgePoints: Double { (bestBenchStrength - pickedStrength) * 100 }
}

public struct BenchRecord: Sendable, Equatable {
    public var games: Int = 0
    public var wins: Int = 0

    public init(games: Int = 0, wins: Int = 0) {
        self.games = games
        self.wins = wins
    }

    public var losses: Int { games - wins }
    public var winRate: Double { games > 0 ? Double(wins) / Double(games) * 100 : 0 }

    mutating func add(win: Bool) {
        games += 1
        if win { wins += 1 }
    }
}

public struct BenchLeftBehindStat: Identifiable, Sendable {
    public let championId: Int
    public let timesLeft: Int
    /// Your results in the games you played after leaving this champion.
    public let recordWithoutIt: BenchRecord
    /// Your results when you actually played this champion.
    public let recordPlaying: BenchRecord

    public var id: Int { championId }
}

public enum BenchDecisionInsight: Sendable, Equatable {
    case collecting(strongPicksNeeded: Int, weakPicksNeeded: Int)
    case withinNoise(gapPoints: Double)
    case strongPickWinsMore(gapPoints: Double)
    case weakPickWinsMore(gapPoints: Double)
}

public struct BenchDecisionReport: Sendable {
    /// Newest first.
    public let outcomes: [BenchDecisionOutcome]
    public let overall: BenchRecord
    public let recordByVerdict: [BenchVerdict: BenchRecord]
    public let leftBehind: [BenchLeftBehindStat]
    public let insight: BenchDecisionInsight

    public func record(for verdict: BenchVerdict) -> BenchRecord {
        recordByVerdict[verdict] ?? BenchRecord()
    }
}

public enum BenchDecisionEngine {
    /// Games' worth of weight given to the public win rate before your own record takes over.
    public static let priorWeight = 12.0
    public static let minimumGamesPerSide = 10

    /// - Parameter baselineWinRates: public win rate per champion in 0...1. Missing champions fall back to 50%.
    @MainActor
    public static func evaluate(
        decisions: [BenchDecision],
        matches: [ArchivedMatch],
        baselineWinRates: [Int: Double]
    ) -> BenchDecisionReport {
        let ordered = decisions.sorted { $0.decidedAt < $1.decidedAt }
        let history = matches.sorted { $0.playedAt < $1.playedAt }
        let linked = link(decisions: ordered, matches: history)

        var running: [Int: BenchRecord] = [:]
        var cursor = 0
        func strength(_ championId: Int) -> Double {
            let prior = baselineWinRates[championId] ?? 0.5
            let own = running[championId] ?? BenchRecord()
            return (Double(own.wins) + priorWeight * prior) / (Double(own.games) + priorWeight)
        }

        var outcomes: [BenchDecisionOutcome] = []
        var overall = BenchRecord()
        var byVerdict: [BenchVerdict: BenchRecord] = [:]
        var timesLeft: [Int: Int] = [:]
        var without: [Int: BenchRecord] = [:]

        for decision in ordered {
            // Only games finished before this pick may inform its verdict.
            while cursor < history.count, history[cursor].playedAt < decision.decidedAt {
                running[history[cursor].championId, default: BenchRecord()].add(win: history[cursor].win)
                cursor += 1
            }
            let ranked = decision.benchChampionIds.map { (id: $0, value: strength($0)) }
            guard let best = ranked.max(by: { $0.value < $1.value }) else { continue }
            let picked = strength(decision.pickedChampionId)
            let verdict = verdict(picked: picked, bench: ranked.map(\.value))
            let win = linked[decision.id]?.win

            outcomes.append(BenchDecisionOutcome(
                decision: decision,
                verdict: verdict,
                pickedStrength: picked,
                bestBenchChampionId: best.id,
                bestBenchStrength: best.value,
                win: win
            ))
            for id in decision.benchChampionIds {
                timesLeft[id, default: 0] += 1
                if let win { without[id, default: BenchRecord()].add(win: win) }
            }
            if let win {
                overall.add(win: win)
                byVerdict[verdict, default: BenchRecord()].add(win: win)
            }
        }

        var playing: [Int: BenchRecord] = [:]
        for match in history {
            playing[match.championId, default: BenchRecord()].add(win: match.win)
        }
        let leftBehind = timesLeft.map { id, count in
            BenchLeftBehindStat(
                championId: id,
                timesLeft: count,
                recordWithoutIt: without[id] ?? BenchRecord(),
                recordPlaying: playing[id] ?? BenchRecord()
            )
        }.sorted {
            $0.timesLeft != $1.timesLeft ? $0.timesLeft > $1.timesLeft : $0.championId < $1.championId
        }

        return BenchDecisionReport(
            outcomes: outcomes.reversed(),
            overall: overall,
            recordByVerdict: byVerdict,
            leftBehind: leftBehind,
            insight: insight(
                strongPick: byVerdict[.strongPick] ?? BenchRecord(),
                weakPick: byVerdict[.weakPick] ?? BenchRecord()
            )
        )
    }

    static func verdict(picked: Double, bench: [Double]) -> BenchVerdict {
        guard !bench.isEmpty else { return .middle }
        // Ties count half, so a bench we know nothing about lands in the middle.
        let stronger = bench.reduce(0.0) { $0 + ($1 > picked ? 1 : ($1 == picked ? 0.5 : 0)) }
        let share = stronger / Double(bench.count)
        if share <= 1.0 / 3.0 { return .strongPick }
        return share >= 2.0 / 3.0 ? .weakPick : .middle
    }

    /// Two-proportion z-test (95%), so a lucky streak is not reported as a pattern.
    static func insight(strongPick: BenchRecord, weakPick: BenchRecord) -> BenchDecisionInsight {
        guard strongPick.games >= minimumGamesPerSide, weakPick.games >= minimumGamesPerSide else {
            return .collecting(
                strongPicksNeeded: max(0, minimumGamesPerSide - strongPick.games),
                weakPicksNeeded: max(0, minimumGamesPerSide - weakPick.games)
            )
        }
        let n1 = Double(strongPick.games), n2 = Double(weakPick.games)
        let gap = Double(strongPick.wins) / n1 - Double(weakPick.wins) / n2
        let pooled = Double(strongPick.wins + weakPick.wins) / (n1 + n2)
        let standardError = (pooled * (1 - pooled) * (1 / n1 + 1 / n2)).squareRoot()
        guard standardError > 0, abs(gap) / standardError >= 1.96 else {
            return .withinNoise(gapPoints: gap * 100)
        }
        return gap > 0 ? .strongPickWinsMore(gapPoints: gap * 100) : .weakPickWinsMore(gapPoints: -gap * 100)
    }

    /// Exact game ID first. Otherwise the nearest unclaimed match on the same champion that fits the champ select time.
    @MainActor
    static func link(decisions: [BenchDecision], matches: [ArchivedMatch]) -> [UUID: ArchivedMatch] {
        let byId = Dictionary(matches.map { ($0.gameId, $0) }, uniquingKeysWith: { first, _ in first })
        var result: [UUID: ArchivedMatch] = [:]
        var claimed: Set<Int64> = []
        for decision in decisions {
            if let gameId = decision.gameId, let match = byId[gameId] {
                result[decision.id] = match
                claimed.insert(gameId)
            }
        }
        for decision in decisions where decision.gameId == nil {
            // Synced matches carry their creation time, post-game ones the time the game ended.
            let window = decision.decidedAt.addingTimeInterval(-10 * 60)...decision.decidedAt.addingTimeInterval(60 * 60)
            let candidate = matches
                .filter {
                    $0.championId == decision.pickedChampionId
                        && window.contains($0.playedAt)
                        && !claimed.contains($0.gameId)
                }
                .min {
                    abs($0.playedAt.timeIntervalSince(decision.decidedAt)) < abs($1.playedAt.timeIntervalSince(decision.decidedAt))
                }
            if let candidate {
                result[decision.id] = candidate
                claimed.insert(candidate.gameId)
            }
        }
        return result
    }

    /// Reads the match ID out of an LCU `/lol-gameflow/v1/session` payload while a game is loading or running.
    public static func gameId(fromGameflowSessionData data: Data) -> Int64? {
        guard let root = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let phase = root["phase"] as? String,
              ["GameStart", "InProgress", "Reconnect"].contains(phase),
              let gameData = root["gameData"] as? [String: Any],
              let gameId = (gameData["gameId"] as? NSNumber)?.int64Value,
              gameId > 0 else {
            return nil
        }
        return gameId
    }
}
