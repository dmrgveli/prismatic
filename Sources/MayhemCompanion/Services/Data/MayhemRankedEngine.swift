import Foundation
import SwiftUI

// MARK: - 11-Tier Competitive Ladder (Wood / Tahta -> Mythic)

public enum MayhemRankTier: Int, CaseIterable, Codable, Sendable, Comparable {
    case wood = 0
    case iron = 1
    case bronze = 2
    case silver = 3
    case gold = 4
    case platinum = 5
    case emerald = 6
    case diamond = 7
    case master = 8
    case grandmaster = 9
    case mythic = 10

    public static func < (lhs: MayhemRankTier, rhs: MayhemRankTier) -> Bool {
        lhs.rawValue < rhs.rawValue
    }

    public var title: String {
        switch self {
        case .wood: return "WOOD"
        case .iron: return "IRON"
        case .bronze: return "BRONZE"
        case .silver: return "SILVER"
        case .gold: return "GOLD"
        case .platinum: return "PLATINUM"
        case .emerald: return "EMERALD"
        case .diamond: return "DIAMOND"
        case .master: return "MASTER"
        case .grandmaster: return "GRANDMASTER"
        case .mythic: return "MYTHIC"
        }
    }

    public var assetName: String {
        title.lowercased()
    }

    public var hasDivisions: Bool {
        rawValue <= MayhemRankTier.diamond.rawValue
    }

    /// Lower MMR bound of this tier on the 350–3200 Mayhem scale.
    public var floorMMR: Double {
        switch self {
        case .wood: return 550
        case .iron: return 750
        case .bronze: return 950
        case .silver: return 1150
        case .gold: return 1350
        case .platinum: return 1550
        case .emerald: return 1750
        case .diamond: return 1950
        case .master: return 2150
        case .grandmaster: return 2350
        case .mythic: return 2600
        }
    }

    public var ceilingMMR: Double {
        switch self {
        case .wood: return 750
        case .iron: return 950
        case .bronze: return 1150
        case .silver: return 1350
        case .gold: return 1550
        case .platinum: return 1750
        case .emerald: return 1950
        case .diamond: return 2150
        case .master: return 2350
        case .grandmaster: return 2600
        case .mythic: return 3000
        }
    }

    /// Readable on the skin's light and dark plates alike.
    public var accentColor: Color {
        switch self {
        case .wood: return Self.pair(0x74512F, 0xB99265)
        case .iron: return Self.pair(0x565A63, 0xA3A8B3)
        case .bronze: return Self.pair(0x93502A, 0xD08C58)
        case .silver: return Self.pair(0x566B80, 0xB4C4D4)
        case .gold: return Self.pair(0x916200, 0xE9BE55)
        case .platinum: return Self.pair(0x0B7468, 0x45D6C4)
        case .emerald: return Self.pair(0x1B7438, 0x47CE76)
        case .diamond: return Self.pair(0x1E5FB4, 0x6DB1FF)
        case .master: return Self.pair(0x7730B8, 0xC68AFF)
        case .grandmaster: return Self.pair(0xBC2030, 0xFF6B75)
        case .mythic: return Self.pair(0xA04400, 0xFFC247)
        }
    }

    private static func pair(_ light: UInt32, _ dark: UInt32) -> Color { Color(nsColor: .skin(light: light, dark: dark)) }

    public static func romanDivision(_ division: Int) -> String {
        switch division {
        case 4: return "IV"
        case 3: return "III"
        case 2: return "II"
        case 1: return "I"
        default: return ""
        }
    }

    public static func formatRank(tier: MayhemRankTier, division: Int) -> String {
        if tier.hasDivisions && (1...4).contains(division) {
            return "\(tier.title) \(romanDivision(division))"
        }
        return tier.title
    }

    public static func tierAndDivision(forMMR mmr: Double) -> (tier: MayhemRankTier, division: Int, lp: Int) {
        if mmr >= MayhemRankTier.mythic.floorMMR {
            return (.mythic, 0, Int(round(mmr - MayhemRankTier.mythic.floorMMR)))
        }
        if mmr >= MayhemRankTier.grandmaster.floorMMR {
            return (.grandmaster, 0, Int(round(mmr - MayhemRankTier.master.floorMMR)))
        }
        if mmr >= MayhemRankTier.master.floorMMR {
            return (.master, 0, Int(round(mmr - MayhemRankTier.master.floorMMR)))
        }

        let matched = MayhemRankTier.allCases.reversed().first { $0.hasDivisions && mmr >= $0.floorMMR } ?? .wood
        if matched == .wood && mmr < matched.floorMMR {
            let progress = max(0.0, (mmr - 350.0) / 400.0)
            let divFloat = min(max(progress * 4.0, 0.0), 3.99)
            let div = 4 - Int(divFloat)
            let lp = Int(round((divFloat - floor(divFloat)) * 99.0))
            return (.wood, div, min(max(lp, 0), 99))
        }

        let span = max(matched.ceilingMMR - matched.floorMMR, 1.0)
        let divSpan = span / 4.0
        let offset = max(0.0, mmr - matched.floorMMR)
        let divIndex = min(Int(offset / divSpan), 3)
        let div = 4 - divIndex
        let withinDiv = offset - Double(divIndex) * divSpan
        let lp = Int(round(min(max((withinDiv / divSpan) * 100.0, 0.0), 99.0)))
        return (matched, div, lp)
    }

    public static func expectedMMR(tier: MayhemRankTier, division: Int, lp: Int) -> Double {
        if !tier.hasDivisions {
            if tier == .mythic {
                return MayhemRankTier.mythic.floorMMR + Double(max(lp, 0))
            }
            return MayhemRankTier.master.floorMMR + Double(max(lp, 0))
        }
        let span = max(tier.ceilingMMR - tier.floorMMR, 1.0)
        let divSpan = span / 4.0
        let divIdx = Double(4 - min(max(division, 1), 4))
        return tier.floorMMR + divIdx * divSpan + (Double(min(max(lp, 0), 99)) / 100.0) * divSpan
    }
}

// MARK: - Per-Match & Aggregate Telemetry Models

public struct MayhemPillarBreakdown: Sendable, Equatable {
    public let combatOutput: Double
    public let goldEfficiency: Double
    public let fightImpact: Double
    public let frontlineUtility: Double
    public let objectiveMechanics: Double
    public let clutchFactor: Double

    public static let zero = MayhemPillarBreakdown(
        combatOutput: 0,
        goldEfficiency: 0,
        fightImpact: 0,
        frontlineUtility: 0,
        objectiveMechanics: 0,
        clutchFactor: 0
    )

    public var namedPillars: [(name: String, score: Double)] {
        [
            ("COMBAT OUTPUT", combatOutput),
            ("GOLD EFFICIENCY", goldEfficiency),
            ("FIGHT IMPACT", fightImpact),
            ("FRONTLINE & UTILITY", frontlineUtility),
            ("OBJECTIVE & MECHANICS", objectiveMechanics),
            ("CLUTCH FACTOR", clutchFactor)
        ]
    }
}

public struct MayhemChampionLPStat: Identifiable, Sendable, Equatable {
    public let championId: Int
    public let games: Int
    public let wins: Int
    public let netLP: Int
    public let avgGradeScore: Double

    public var id: Int { championId }
    public var winRate: Double { games > 0 ? Double(wins) / Double(games) * 100.0 : 0 }
}

public struct MayhemMatchRankEntry: Identifiable, Sendable, Equatable {
    public let id: Int64
    public let playedAt: Date
    public let championId: Int
    public let win: Bool
    public let lpDelta: Int
    public let mmrAfter: Double
    public let visibleLP: Int
    public let tierAfter: MayhemRankTier
    public let divisionAfter: Int
    public let performanceScore: Double
    public let gradeLabel: String
    public let badge: String?
    public let meritReason: String?
    public let kills: Int
    public let deaths: Int
    public let assists: Int
    public let damage: Int
    public let teamDamagePct: Double
    public let pillarScores: MayhemPillarBreakdown
}

public struct MayhemRankedProfile: Sendable {
    public let tier: MayhemRankTier
    public let division: Int
    public let lp: Int
    public let rankDisplayTitle: String

    public let mmr: Int
    public let ratingDeviation: Int
    public let volatility: Double
    public let isCalibrating: Bool
    public let placementGamesPlayed: Int
    public let isMayhemSpecific: Bool

    public let peakTier: MayhemRankTier
    public let peakDivision: Int
    public let peakMMR: Int
    public let peakDisplayTitle: String

    public let mmrGap: Int
    public let mmrStatusLabel: String
    public let demotionShieldActive: Bool

    public let totalMayhemGames: Int
    public let wins: Int
    public let losses: Int
    public let winRate: Double
    public let currentStreak: Int

    public let avgPerformanceScore: Double
    public let mvpCount: Int
    public let aceCount: Int
    public let averagePillars: MayhemPillarBreakdown
    public let winPillars: MayhemPillarBreakdown
    public let lossPillars: MayhemPillarBreakdown

    public let gradeCounts: [String: Int]
    public let aceShieldedLosses: Int
    public let avgLPSavedOnCarryLoss: Int
    public let carryBonusWins: Int
    public let lowImpactWins: Int
    public let topLPGainers: [MayhemChampionLPStat]
    public let topLPDrainers: [MayhemChampionLPStat]

    public let climbPaceLabel: String
    public let nextRankTargetLabel: String
    public let nextWinMotivation: String
    public let strongestPillarName: String
    public let focusPillarName: String
    public let winRateLeverInsight: String

    public let history: [MayhemMatchRankEntry]

    public static let empty = MayhemRankedProfile(
        tier: .silver,
        division: 4,
        lp: 0,
        rankDisplayTitle: "UNRANKED",
        mmr: 1200,
        ratingDeviation: 260,
        volatility: 0.06,
        isCalibrating: true,
        placementGamesPlayed: 0,
        isMayhemSpecific: true,
        peakTier: .silver,
        peakDivision: 4,
        peakMMR: 1200,
        peakDisplayTitle: "UNRANKED",
        mmrGap: 0,
        mmrStatusLabel: "PLAY OR SYNC MAYHEM",
        demotionShieldActive: false,
        totalMayhemGames: 0,
        wins: 0,
        losses: 0,
        winRate: 0,
        currentStreak: 0,
        avgPerformanceScore: 0,
        mvpCount: 0,
        aceCount: 0,
        averagePillars: .zero,
        winPillars: .zero,
        lossPillars: .zero,
        gradeCounts: [:],
        aceShieldedLosses: 0,
        avgLPSavedOnCarryLoss: 0,
        carryBonusWins: 0,
        lowImpactWins: 0,
        topLPGainers: [],
        topLPDrainers: [],
        climbPaceLabel: "CALIBRATING",
        nextRankTargetLabel: "SILVER III",
        nextWinMotivation: "Play or sync ARAM: Mayhem matches to calibrate your starting tier.",
        strongestPillarName: "COMBAT OUTPUT",
        focusPillarName: "FIGHT IMPACT",
        winRateLeverInsight: "Play more matches to unlock pillar win-rate correlation.",
        history: []
    )
}

// MARK: - Fair Meritocratic Glicko-2 + TrueSkill 2 + 6-Pillar Engine

public enum MayhemRankedEngine {
    private static let glickoScale: Double = 173.7178
    private static let systemTau: Double = 0.5
    private static let inactivityTau: Double = 0.018

    public static func evaluate(
        matches: [ArchivedMatch],
        championsById: [Int: ChampionSummary],
        opggAramById: [Int: OPGGAramChampion]
    ) -> MayhemRankedProfile {
        let mayhemOnly = matches.filter { $0.isAramMode && $0.isMayhem }
        let isMayhemSpecific = !mayhemOnly.isEmpty
        let aramPool = isMayhemSpecific ? mayhemOnly : matches.filter(\.isAramMode)
        guard !aramPool.isEmpty else { return .empty }

        let chronological = aramPool.sorted { lhs, rhs in
            if lhs.playedAt != rhs.playedAt { return lhs.playedAt < rhs.playedAt }
            return lhs.gameId < rhs.gameId
        }

        // Glicko-2 Latent State
        var r = 1200.0
        var rd = 260.0
        var sigma = 0.06
        var lastPlayedDate: Date? = nil

        // Visible Ladder State
        var visTier: MayhemRankTier = .silver
        var visDivision: Int = 4
        var visLP: Int = 0
        var shieldActive: Bool = false

        var peakTier: MayhemRankTier = .wood
        var peakDivision: Int = 4
        var peakMMR: Double = 0

        var winStreak = 0
        var currentStreak = 0
        var totalWins = 0
        var mvpCount = 0
        var aceCount = 0
        var aceShieldedLosses = 0
        var totalLPSavedOnCarryLoss = 0
        var carryBonusWins = 0
        var lowImpactWins = 0

        var sumPerf = 0.0
        var sumAll = [0.0, 0.0, 0.0, 0.0, 0.0, 0.0]
        var sumWin = [0.0, 0.0, 0.0, 0.0, 0.0, 0.0]
        var sumLoss = [0.0, 0.0, 0.0, 0.0, 0.0, 0.0]
        var winCountForPillars = 0
        var lossCountForPillars = 0
        var gradeCounts: [String: Int] = ["S+": 0, "S": 0, "A": 0, "B": 0, "C": 0, "D": 0]

        var champAcc: [Int: (games: Int, wins: Int, netLP: Int, sumScore: Double)] = [:]
        var history: [MayhemMatchRankEntry] = []
        history.reserveCapacity(chronological.count)

        for (index, match) in chronological.enumerated() {
            if let prevDate = lastPlayedDate {
                let inactiveDays = max(0.0, match.playedAt.timeIntervalSince(prevDate) / 86400.0 - 3.0)
                if inactiveDays > 0 {
                    let phi = rd / glickoScale
                    let drifted = sqrt(phi * phi + inactiveDays * inactivityTau * inactivityTau)
                    rd = min(drifted * glickoScale, 260.0)
                }
            }
            lastPlayedDate = match.playedAt

            let roles = championsById[match.championId]?.roles ?? []
            let perf = computePerformanceScore(match: match, roles: roles)
            let grade = gradeLabel(for: perf.overall)
            gradeCounts[grade, default: 0] += 1

            let badge: String? = perf.overall >= 7.6 ? (match.win ? "MVP" : "ACE") : nil
            if badge == "MVP" { mvpCount += 1 }
            if badge == "ACE" { aceCount += 1 }

            sumPerf += perf.overall
            let pVals = [
                perf.pillars.combatOutput,
                perf.pillars.goldEfficiency,
                perf.pillars.fightImpact,
                perf.pillars.frontlineUtility,
                perf.pillars.objectiveMechanics,
                perf.pillars.clutchFactor
            ]
            for i in 0..<6 { sumAll[i] += pVals[i] }

            if match.win {
                totalWins += 1
                winStreak += 1
                currentStreak = currentStreak >= 0 ? (currentStreak + 1) : 1
                winCountForPillars += 1
                for i in 0..<6 { sumWin[i] += pVals[i] }
            } else {
                winStreak = 0
                currentStreak = currentStreak <= 0 ? (currentStreak - 1) : -1
                lossCountForPillars += 1
                for i in 0..<6 { sumLoss[i] += pVals[i] }
            }

            let lobbyOffset = computeLobbyDifficultyOffset(match: match, opggAramById: opggAramById)
            let opponentMMR = r + lobbyOffset

            // Meritocratic Glicko-2 effective score: carry wins gain extra MMR; top-damage losses lose noticeably less MMR
            let pi = min(max((perf.overall - 5.2) / 3.0, -1.0), 1.0)
            let effectiveScore: Double = match.win
                ? min(max(1.0 + 0.28 * pi, 0.65), 1.32)
                : min(max(0.0 + 0.30 * pi, -0.25), 0.36)

            let glickoResult = stepGlicko2(
                rating: r,
                rd: rd,
                sigma: sigma,
                opponentRating: opponentMMR,
                opponentRD: 90.0,
                outcomeScore: effectiveScore
            )
            // Strict competitive rule: Wins always move MMR up (+2 min), Losses never raise hidden MMR (-2 min)
            r = match.win ? max(glickoResult.rating, r + 2.0) : min(glickoResult.rating, r - 2.0)
            r = min(max(r, 350.0), 3200.0)
            rd = glickoResult.rd
            sigma = glickoResult.sigma

            let merit = evaluateMerit(match: match, perfScore: perf.overall, pillars: perf.pillars)
            let lpDelta: Int

            if index == 0 {
                let seeded = MayhemRankTier.tierAndDivision(forMMR: r - 25.0)
                visTier = seeded.tier
                visDivision = seeded.division
                visLP = seeded.lp
                shieldActive = false
                lpDelta = 0
            } else {
                let rankMMR = MayhemRankTier.expectedMMR(tier: visTier, division: visDivision, lp: visLP)
                let delta = computeMeritLPDelta(
                    win: match.win,
                    hiddenMMR: r,
                    visibleRankMMR: rankMMR,
                    tier: visTier,
                    pi: pi,
                    winStreak: winStreak,
                    merit: merit
                )
                lpDelta = delta

                if match.win {
                    if merit.isLowImpact { lowImpactWins += 1 }
                    else if merit.isCarry { carryBonusWins += 1 }
                } else if merit.isCarry {
                    aceShieldedLosses += 1
                    totalLPSavedOnCarryLoss += max(0, 20 - abs(delta))
                }

                let applied = applyLPChange(
                    tier: visTier,
                    division: visDivision,
                    lp: visLP,
                    shieldActive: shieldActive,
                    delta: delta
                )
                visTier = applied.tier
                visDivision = applied.division
                visLP = applied.lp
                shieldActive = applied.shieldActive
            }

            if match.championId > 0 {
                var c = champAcc[match.championId] ?? (0, 0, 0, 0.0)
                c.games += 1
                if match.win { c.wins += 1 }
                c.netLP += lpDelta
                c.sumScore += perf.overall
                champAcc[match.championId] = c
            }

            if r > peakMMR { peakMMR = r }
            if index == 0 || visTier > peakTier || (visTier == peakTier && visTier.hasDivisions && visDivision < peakDivision) {
                peakTier = visTier
                peakDivision = visDivision
            }

            history.append(MayhemMatchRankEntry(
                id: match.gameId,
                playedAt: match.playedAt,
                championId: match.championId,
                win: match.win,
                lpDelta: lpDelta,
                mmrAfter: r,
                visibleLP: visLP,
                tierAfter: visTier,
                divisionAfter: visDivision,
                performanceScore: perf.overall,
                gradeLabel: grade,
                badge: badge,
                meritReason: index == 0 ? nil : merit.reason,
                kills: match.kills,
                deaths: match.deaths,
                assists: match.assists,
                damage: match.damageToChampions,
                teamDamagePct: match.teamDamagePercentage * 100.0,
                pillarScores: perf.pillars
            ))
        }

        let countDouble = Double(chronological.count)
        let avgPerf = sumPerf / countDouble

        func makePillars(_ sums: [Double], denom: Int) -> MayhemPillarBreakdown {
            let d = Double(max(denom, 1))
            return MayhemPillarBreakdown(
                combatOutput: sums[0] / d,
                goldEfficiency: sums[1] / d,
                fightImpact: sums[2] / d,
                frontlineUtility: sums[3] / d,
                objectiveMechanics: sums[4] / d,
                clutchFactor: sums[5] / d
            )
        }

        let avgPillars = makePillars(sumAll, denom: chronological.count)
        let winPillars = makePillars(sumWin, denom: winCountForPillars)
        let lossPillars = makePillars(sumLoss, denom: lossCountForPillars)

        let visRankMMR = MayhemRankTier.expectedMMR(tier: visTier, division: visDivision, lp: visLP)
        let mmrGap = Int(round(r - visRankMMR))
        let mmrStatusLabel: String = {
            if chronological.count < 5 { return "CALIBRATING (\(chronological.count)/5)" }
            if mmrGap >= 60 { return "HIGH MMR · +\(mmrGap) ABOVE RANK" }
            if mmrGap <= -60 { return "STABILIZING · \(mmrGap) BELOW RANK" }
            return "CALIBRATED WITH MMR"
        }()

        let climbPaceLabel: String = {
            if shieldActive { return "SHIELDED" }
            if mmrGap >= 90 { return "SURGING" }
            if mmrGap >= 40 || currentStreak >= 3 { return "FAVORABLE" }
            if mmrGap <= -60 { return "GRINDING" }
            return "STEADY"
        }()

        let nextTarget = nextRankTarget(tier: visTier, division: visDivision, lp: visLP)
        let sortedPillars = avgPillars.namedPillars.sorted { $0.score > $1.score }
        let strongestPillar = sortedPillars.first?.name ?? "COMBAT OUTPUT"
        let focusPillar = sortedPillars.last?.name ?? "OBJECTIVE & MECHANICS"
        let focusIndex = avgPillars.namedPillars.firstIndex(where: { $0.name == focusPillar }) ?? 2

        let leverInsight = buildWinRateLeverInsight(
            history: history,
            focusName: focusPillar,
            pillarExtractor: { entry in
                switch focusIndex {
                case 0: return entry.pillarScores.combatOutput
                case 1: return entry.pillarScores.goldEfficiency
                case 2: return entry.pillarScores.fightImpact
                case 3: return entry.pillarScores.frontlineUtility
                case 4: return entry.pillarScores.objectiveMechanics
                default: return entry.pillarScores.clutchFactor
                }
            }
        )

        // Strictly qualitative motivation — NO numeric "+XX LP" or "-XX LP" spoilers!
        let motivation: String = {
            if shieldActive {
                return "Demotion Shield active at 0 LP — win your next match to stabilize \(MayhemRankTier.formatRank(tier: visTier, division: visDivision))."
            }
            if visTier == .mythic {
                return "Pinnacle Mythic unlocked — keep delivering high-impact performances to defend your throne."
            }
            if visTier.hasDivisions && visLP >= 75 {
                return "Promotion within reach — a strong win next game can advance you to \(nextTarget.label)."
            }
            if mmrGap >= 60 {
                return "Hidden MMR exceeds your visible rank — strong momentum climbing toward \(nextTarget.label)."
            }
            return "Progressing toward \(nextTarget.label) — sharpen your \(focusPillar.lowercased()) to climb faster."
        }()

        let champStats: [MayhemChampionLPStat] = champAcc.map { cid, val in
            MayhemChampionLPStat(
                championId: cid,
                games: val.games,
                wins: val.wins,
                netLP: val.netLP,
                avgGradeScore: val.sumScore / Double(max(val.games, 1))
            )
        }
        let topGainers = champStats
            .filter { $0.netLP > 0 }
            .sorted { $0.netLP > $1.netLP }
            .prefix(4)
            .map { $0 }
        let topDrainers = champStats
            .filter { $0.netLP < 0 }
            .sorted { $0.netLP < $1.netLP }
            .prefix(4)
            .map { $0 }

        let avgLPSaved = aceShieldedLosses > 0 ? Int(round(Double(totalLPSavedOnCarryLoss) / Double(aceShieldedLosses))) : 0

        return MayhemRankedProfile(
            tier: visTier,
            division: visDivision,
            lp: visLP,
            rankDisplayTitle: MayhemRankTier.formatRank(tier: visTier, division: visDivision),
            mmr: Int(round(r)),
            ratingDeviation: Int(round(rd)),
            volatility: sigma,
            isCalibrating: chronological.count < 5,
            placementGamesPlayed: min(chronological.count, 5),
            isMayhemSpecific: isMayhemSpecific,
            peakTier: peakTier,
            peakDivision: peakDivision,
            peakMMR: Int(round(peakMMR)),
            peakDisplayTitle: MayhemRankTier.formatRank(tier: peakTier, division: peakDivision),
            mmrGap: mmrGap,
            mmrStatusLabel: mmrStatusLabel,
            demotionShieldActive: shieldActive,
            totalMayhemGames: chronological.count,
            wins: totalWins,
            losses: chronological.count - totalWins,
            winRate: Double(totalWins) / countDouble * 100.0,
            currentStreak: currentStreak,
            avgPerformanceScore: avgPerf,
            mvpCount: mvpCount,
            aceCount: aceCount,
            averagePillars: avgPillars,
            winPillars: winPillars,
            lossPillars: lossPillars,
            gradeCounts: gradeCounts,
            aceShieldedLosses: aceShieldedLosses,
            avgLPSavedOnCarryLoss: avgLPSaved,
            carryBonusWins: carryBonusWins,
            lowImpactWins: lowImpactWins,
            topLPGainers: topGainers,
            topLPDrainers: topDrainers,
            climbPaceLabel: climbPaceLabel,
            nextRankTargetLabel: nextTarget.label,
            nextWinMotivation: motivation,
            strongestPillarName: strongestPillar,
            focusPillarName: focusPillar,
            winRateLeverInsight: leverInsight,
            history: history
        )
    }

    // MARK: - Merit Evaluation & Fair LP Calculation

    private struct MeritEvaluation {
        let perfScore: Double
        let isCarry: Bool
        let isTopDamage: Bool
        let isHardCarry: Bool
        let isFrontline: Bool
        let isLowImpact: Bool
        let reason: String?
    }

    private static func evaluateMerit(
        match: ArchivedMatch,
        perfScore: Double,
        pillars: MayhemPillarBreakdown
    ) -> MeritEvaluation {
        let mins = max(Double(match.durationSeconds) / 60.0, 4.0)
        let deathsPerMin = Double(match.deaths) / mins
        let isTopDmg = match.teamDamagePercentage >= 0.28 || (match.teamDamagePercentage >= 0.24 && perfScore >= 6.8)
        let isHard = match.teamDamagePercentage >= 0.34 || perfScore >= 8.0 || match.pentaKills > 0 || match.quadraKills > 0
        let isFront = pillars.frontlineUtility >= 7.2 && pillars.fightImpact >= 6.4
        let isCarry = (isHard || isTopDmg || isFront || perfScore >= 7.2) && perfScore >= 6.0
        let isLow = perfScore < 4.5 || (deathsPerMin > 0.95 && match.kdaRatio < 1.35 && match.teamDamagePercentage < 0.16)

        let reason: String? = {
            if match.win {
                if isLow { return "LOW IMPACT WIN" }
                if isHard { return "1v9 CARRY BONUS" }
                if isTopDmg { return "TOP DMG CARRY" }
                if isFront { return "FRONTLINE ANCHOR" }
                if perfScore >= 7.2 { return "MVP BONUS" }
                return nil
            } else {
                if isCarry {
                    if isTopDmg { return "TOP DMG · SHIELDED" }
                    if isFront { return "FRONTLINE SHIELD" }
                    return "ACE MITIGATION"
                }
                if perfScore >= 6.0 { return "SOLID EFFORT" }
                if isLow { return "HEAVY DEFICIT" }
                return nil
            }
        }()

        return MeritEvaluation(
            perfScore: perfScore,
            isCarry: isCarry,
            isTopDamage: isTopDmg,
            isHardCarry: isHard,
            isFrontline: isFront,
            isLowImpact: isLow,
            reason: reason
        )
    }

    private static func computeMeritLPDelta(
        win: Bool,
        hiddenMMR: Double,
        visibleRankMMR: Double,
        tier: MayhemRankTier,
        pi: Double,
        winStreak: Int,
        merit: MeritEvaluation
    ) -> Int {
        let convergence = min(max((hiddenMMR - visibleRankMMR) / 24.0, -7.0), 10.0)
        // Merit fairness stays active across ALL ranks (gentle taper only at Apex)
        let meritScale: Double = tier >= .master ? 0.65 : (tier == .diamond ? 0.85 : 1.0)
        let streakBonus = win ? Double(min(max(winStreak - 2, 0) * 2, 5)) : 0.0

        if win {
            if merit.isLowImpact {
                // Bad play on a winning team yields severely reduced LP (6–12 LP)
                let raw = 9.0 + convergence * 0.35 + pi * 2.5
                return Int(round(min(max(raw, 6.0), 12.0)))
            }
            if merit.isCarry {
                // Top damage / 1v9 carry / frontline anchor wins earn boosted LP (26–40 LP)
                let raw = 22.0 + convergence + (pi * 10.0 + 4.0) * meritScale + streakBonus
                return Int(round(min(max(raw, 26.0), 40.0)))
            }
            if merit.perfScore >= 7.2 {
                let raw = 21.0 + convergence + pi * 8.5 * meritScale + streakBonus
                return Int(round(min(max(raw, 23.0), 34.0)))
            }
            let raw = 20.0 + convergence + pi * 6.5 * meritScale + streakBonus
            return Int(round(min(max(raw, 14.0), 28.0)))
        } else {
            if merit.isCarry {
                // Unfairness protection: top-damage / ACE losses shed only -4 to -9 LP!
                let rawPenalty = 7.5 - max(convergence, 0) * 0.25 - (merit.perfScore - 6.8) * 1.1
                return -Int(round(min(max(rawPenalty, 4.0), 9.0)))
            }
            if merit.perfScore >= 6.0 {
                let rawPenalty = 14.0 - convergence * 0.4 - (merit.perfScore - 6.0) * 1.4
                return -Int(round(min(max(rawPenalty, 10.0), 15.0)))
            }
            if merit.isLowImpact {
                let rawPenalty = 25.5 - convergence * 0.5 + max(4.3 - merit.perfScore, 0) * 3.0
                return -Int(round(min(max(rawPenalty, 24.0), 33.0)))
            }
            let rawPenalty = 20.0 - convergence * 0.65 - pi * 4.5 * meritScale
            return -Int(round(min(max(rawPenalty, 17.0), 23.0)))
        }
    }

    private static func buildWinRateLeverInsight(
        history: [MayhemMatchRankEntry],
        focusName: String,
        pillarExtractor: (MayhemMatchRankEntry) -> Double
    ) -> String {
        let high = history.filter { pillarExtractor($0) >= 6.5 }
        let low = history.filter { pillarExtractor($0) < 6.5 }
        guard high.count >= 3, low.count >= 3 else {
            return "Strong \(focusName.lowercased()) consistently correlates with higher LP efficiency."
        }
        let highWR = Double(high.filter(\.win).count) / Double(high.count) * 100.0
        let lowWR = Double(low.filter(\.win).count) / Double(low.count) * 100.0
        let diff = Int(round(highWR - lowWR))
        if diff >= 5 {
            return String(format: "When your %@ reaches 6.5+, your WR jumps from %.0f%% to %.0f%% (+%d%%).", focusName, lowWR, highWR, diff)
        }
        return String(format: "High %@ (6.5+) holds %.0f%% WR across %d games.", focusName, highWR, high.count)
    }

    // MARK: - 6-Pillar Role-Weighted Performance Grading (0.0 ... 10.0)

    private static func computePerformanceScore(
        match: ArchivedMatch,
        roles: [String]
    ) -> (overall: Double, pillars: MayhemPillarBreakdown) {
        let mins = max(Double(match.durationSeconds) / 60.0, 4.0)
        let dpm = Double(match.damageToChampions) / mins
        let gpm = Double(match.goldEarned) / mins
        let deathsPerMin = Double(match.deaths) / mins
        let turretDPM = Double(match.damageToTurrets) / mins
        let mitPerMin = Double(match.totalDamageTaken + match.damageSelfMitigated) / mins
        let supportPerMin = Double(match.totalHealsOnTeammates + match.totalShieldedOnTeammates) / mins
        let ccPerMin = Double(match.timeCCingOthers) / mins
        let snowballsPerMin = Double(match.snowballsHit) / mins
        let dodgedPerMin = Double(match.skillshotsDodged) / mins

        func norm(_ val: Double, target: Double, floorVal: Double = 0) -> Double {
            let scaled = max((val - floorVal) / max(target - floorVal, 0.001), 0.0)
            return min(max(10.0 * (scaled / (scaled + 0.42)), 1.0), 10.0)
        }

        let teamDmgPct = match.teamDamagePercentage > 0 ? match.teamDamagePercentage * 100.0 : 20.0
        let kpPct = match.killParticipation > 0 ? match.killParticipation * 100.0 : 62.0

        let combat = (norm(dpm, target: 2250.0) * 0.65 + norm(teamDmgPct, target: 23.0) * 0.35)
        let goldEff = (norm(match.damagePer1kGold, target: 2050.0) * 0.70 + norm(gpm, target: 980.0) * 0.30)

        let deathPenalty = max(0.0, (deathsPerMin - 0.72) * 3.8)
        let impactRaw = norm(match.kdaRatio, target: 2.9) * 0.62 + norm(kpPct, target: 66.0) * 0.38 - deathPenalty
        let impact = min(max(impactRaw, 0.8), 10.0)

        let tankComponent = norm(mitPerMin, target: 2700.0)
        let suppComponent = norm(supportPerMin, target: 650.0)
        let ccComponent = norm(ccPerMin, target: 2.2)
        let frontline = max(tankComponent, suppComponent) * 0.65 + ccComponent * 0.35

        let mobilityMechanic = max(norm(snowballsPerMin, target: 0.7), norm(dodgedPerMin, target: 1.5))
        let objRaw = 2.8 + norm(turretDPM, target: 220.0) * 0.38 + mobilityMechanic * 0.32 + (match.firstBloodKill ? 0.8 : 0.0)
        let objective = min(max(objRaw, 2.0), 10.0)

        let multiPts = Double(match.doubleKills) * 0.8
            + Double(match.tripleKills) * 1.5
            + Double(match.quadraKills) * 2.5
            + Double(match.pentaKills) * 4.0
            + Double(max(match.largestKillingSpree - 2, 0)) * 0.35
        let tempoBonus = (match.win && mins <= 14.0) ? 1.0 : 0.0
        let clutch = min(max(4.4 + multiPts + tempoBonus, 2.0), 10.0)

        let pillars = MayhemPillarBreakdown(
            combatOutput: combat,
            goldEfficiency: goldEff,
            fightImpact: impact,
            frontlineUtility: frontline,
            objectiveMechanics: objective,
            clutchFactor: clutch
        )

        let lowerRoles = Set(roles.map { $0.lowercased() })
        let w: (c: Double, g: Double, f: Double, u: Double, o: Double, k: Double)
        if lowerRoles.contains("support") {
            w = (0.12, 0.10, 0.30, 0.32, 0.10, 0.06)
        } else if lowerRoles.contains("tank") && !lowerRoles.contains("mage") && !lowerRoles.contains("marksman") {
            w = (0.14, 0.10, 0.24, 0.34, 0.12, 0.06)
        } else if lowerRoles.contains("marksman") || lowerRoles.contains("mage") {
            w = (0.30, 0.22, 0.22, 0.06, 0.10, 0.10)
        } else if lowerRoles.contains("assassin") {
            w = (0.26, 0.18, 0.24, 0.06, 0.10, 0.16)
        } else {
            w = (0.22, 0.16, 0.24, 0.18, 0.10, 0.10)
        }

        let weighted = combat * w.c + goldEff * w.g + impact * w.f + frontline * w.u + objective * w.o + clutch * w.k
        let overall = min(max(weighted, 0.5), 10.0)
        return (overall, pillars)
    }

    private static func gradeLabel(for score: Double) -> String {
        if score >= 8.6 { return "S+" }
        if score >= 7.6 { return "S" }
        if score >= 6.4 { return "A" }
        if score >= 5.0 { return "B" }
        if score >= 3.6 { return "C" }
        return "D"
    }

    // MARK: - Lobby Difficulty Offset

    private static func computeLobbyDifficultyOffset(
        match: ArchivedMatch,
        opggAramById: [Int: OPGGAramChampion]
    ) -> Double {
        let samples = ArchivedMatch.decodeLobbySamples(match.lobbySamplesRaw)
        guard !samples.isEmpty else { return 0 }
        var allyWRs: [Double] = []
        var enemyWRs: [Double] = []
        for s in samples {
            guard let wr = opggAramById[s.championId]?.winRate else { continue }
            if s.win == match.win { allyWRs.append(wr) } else { enemyWRs.append(wr) }
        }
        guard !allyWRs.isEmpty, !enemyWRs.isEmpty else { return 0 }
        let allyAvg = allyWRs.reduce(0, +) / Double(allyWRs.count)
        let enemyAvg = enemyWRs.reduce(0, +) / Double(enemyWRs.count)
        let diffPct = (enemyAvg - allyAvg) * 100.0
        return min(max(diffPct * 18.0, -85.0), 85.0)
    }

    // MARK: - Glicko-2 Math

    private static func stepGlicko2(
        rating: Double,
        rd: Double,
        sigma: Double,
        opponentRating: Double,
        opponentRD: Double,
        outcomeScore: Double
    ) -> (rating: Double, rd: Double, sigma: Double) {
        let mu = (rating - 1500.0) / glickoScale
        let phi = max(rd / glickoScale, 0.20)
        let muJ = (opponentRating - 1500.0) / glickoScale
        let phiJ = max(opponentRD / glickoScale, 0.20)

        let g = 1.0 / sqrt(1.0 + 3.0 * phiJ * phiJ / (Double.pi * Double.pi))
        let e = 1.0 / (1.0 + exp(-g * (mu - muJ)))
        let v = 1.0 / max(g * g * e * (1.0 - e), 1e-6)
        let delta = v * g * (outcomeScore - e)

        let a = log(sigma * sigma)
        let deltaSq = delta * delta
        let phiSq = phi * phi
        func f(_ x: Double) -> Double {
            let ex = exp(x)
            let num = ex * (deltaSq - phiSq - v - ex)
            let den = 2.0 * pow(phiSq + v + ex, 2)
            return (num / den) - ((x - a) / (systemTau * systemTau))
        }

        var A = a
        var B: Double
        if deltaSq > phiSq + v {
            B = log(deltaSq - phiSq - v)
        } else {
            var k = 1.0
            while f(a - k * systemTau) < 0 && k < 25.0 { k += 1.0 }
            B = a - k * systemTau
        }

        var fA = f(A)
        var fB = f(B)
        for _ in 0..<18 {
            if abs(B - A) <= 1e-6 || abs(fB - fA) <= 1e-12 { break }
            let C = A + (A - B) * fA / (fB - fA)
            let fC = f(C)
            if fC * fB <= 0 {
                A = B
                fA = fB
            } else {
                fA *= 0.5
            }
            B = C
            fB = fC
        }

        let newSigma = min(max(exp(A / 2.0), 0.03), 0.12)
        let phiStar = sqrt(phiSq + newSigma * newSigma)
        let newPhi = min(max(1.0 / sqrt((1.0 / (phiStar * phiStar)) + (1.0 / v)), 0.24), 1.45)
        let newMu = mu + (newPhi * newPhi) * g * (outcomeScore - e)

        return (1500.0 + glickoScale * newMu, newPhi * glickoScale, newSigma)
    }

    // MARK: - LP Ladder Progression & Demotion Shield

    private static func applyLPChange(
        tier: MayhemRankTier,
        division: Int,
        lp: Int,
        shieldActive: Bool,
        delta: Int
    ) -> (tier: MayhemRankTier, division: Int, lp: Int, shieldActive: Bool) {
        if !tier.hasDivisions {
            let apexBaseLP: Int = {
                switch tier {
                case .master: return lp
                case .grandmaster: return max(lp, 200)
                case .mythic: return lp + 450
                default: return lp
                }
            }()
            let nextTotal = apexBaseLP + delta
            if nextTotal < 0 {
                if !shieldActive { return (.master, 0, 0, true) }
                return (.diamond, 1, 75, false)
            }
            if nextTotal >= 450 {
                return (.mythic, 0, nextTotal - 450, false)
            } else if nextTotal >= 200 {
                return (.grandmaster, 0, nextTotal, false)
            } else {
                return (.master, 0, nextTotal, false)
            }
        }

        let nextLP = lp + delta
        if nextLP >= 100 {
            let overflow = min(nextLP - 100, 25)
            if division > 1 {
                return (tier, division - 1, overflow, false)
            } else if let nextTier = MayhemRankTier(rawValue: tier.rawValue + 1) {
                return (nextTier, nextTier.hasDivisions ? 4 : 0, overflow, false)
            }
        } else if nextLP < 0 {
            if lp == 0 && shieldActive {
                if division < 4 {
                    return (tier, division + 1, 75, false)
                } else if let prevTier = MayhemRankTier(rawValue: tier.rawValue - 1) {
                    return (prevTier, 1, 75, false)
                } else {
                    return (.wood, 4, 0, false)
                }
            } else if lp > 0 {
                return (tier, division, 0, true)
            } else {
                if tier == .wood && division == 4 {
                    return (.wood, 4, 0, false)
                }
                return (tier, division, 0, true)
            }
        }

        return (tier, division, max(nextLP, 0), false)
    }

    private static func nextRankTarget(
        tier: MayhemRankTier,
        division: Int,
        lp: Int
    ) -> (label: String, lpThreshold: Int) {
        switch tier {
        case .mythic:
            let nextMilestone = ((lp / 100) + 1) * 100
            return ("MYTHIC \(nextMilestone) LP", nextMilestone)
        case .grandmaster:
            return ("MYTHIC", 450)
        case .master:
            return ("GRANDMASTER", 200)
        default:
            if division > 1 {
                return (MayhemRankTier.formatRank(tier: tier, division: division - 1), 100)
            } else if let nextTier = MayhemRankTier(rawValue: tier.rawValue + 1) {
                return (MayhemRankTier.formatRank(tier: nextTier, division: nextTier.hasDivisions ? 4 : 0), 100)
            }
            return ("MYTHIC", 100)
        }
    }
}
