import Foundation
import AppKit

public struct PremadeSnapshot: Codable, Sendable, Equatable {
    public let puuids: Set<String>
    public let summonerIds: Set<Int64>
    public let names: [String]

    public static let empty = PremadeSnapshot(puuids: [], summonerIds: [], names: [])

    public var isEmpty: Bool {
        puuids.isEmpty && summonerIds.isEmpty && names.isEmpty
    }

    public func contains(puuid: String?, summonerId: Int64?, name: String? = nil) -> Bool {
        if let puuid, !puuid.isEmpty {
            let lower = puuid.lowercased()
            if puuids.contains(puuid) || puuids.contains(where: { $0.lowercased() == lower }) {
                return true
            }
        }
        if let summonerId, summonerId > 0, summonerIds.contains(summonerId) {
            return true
        }
        if let name, !name.isEmpty {
            let lower = name.lowercased()
            if names.contains(where: { $0.lowercased() == lower }) {
                return true
            }
        }
        return false
    }
}

public enum AutomationEngine {
    /// Builds a PremadeSnapshot from the current LobbySession, excluding the local player.
    public static func extractPremades(from lobby: LobbySession, localPuuid: String, localSummonerId: Int64) -> PremadeSnapshot {
        let others = lobby.members.filter { member in
            member.puuid != localPuuid && member.summonerId != localSummonerId
        }
        let puuids = Set(others.map(\.puuid))
        let summonerIds = Set(others.map(\.summonerId))
        let names = others.compactMap(\.summonerName).filter { !$0.isEmpty }
        return PremadeSnapshot(puuids: puuids, summonerIds: summonerIds, names: names)
    }

    /// Selects up to `ballot.remainingVotes` eligible premade teammates to honor (skipping anyone already honored).
    /// Returns `[]` if the user queued solo or no premade teammate is eligible.
    public static func selectPremadeHonorTargets(
        ballot: HonorBallot,
        premades: PremadeSnapshot,
        lastHonoredPuuid: String? = nil
    ) -> [HonorEligiblePlayer] {
        guard !premades.isEmpty else { return [] }
        let votesAvailable = ballot.remainingVotes
        guard votesAvailable > 0 else { return [] }

        let alreadyHonored = ballot.alreadyHonoredPuuids
        var eligiblePremades = ballot.allEligible.filter { player in
            guard player.botPlayer != true else { return false }
            if let p = player.puuid?.lowercased(), alreadyHonored.contains(p) {
                return false
            }
            return premades.contains(puuid: player.puuid, summonerId: player.summonerId, name: player.summonerName)
        }

        guard !eligiblePremades.isEmpty else { return [] }

        // If we have enough votes for all eligible premades, honor every single one of them!
        if eligiblePremades.count <= votesAvailable {
            return eligiblePremades
        }

        // Otherwise rotate fairly so the same friend doesn't get honored every single game
        if let lastHonoredPuuid {
            let lastLower = lastHonoredPuuid.lowercased()
            eligiblePremades.sort { lhs, rhs in
                let lWasLast = lhs.puuid?.lowercased() == lastLower
                let rWasLast = rhs.puuid?.lowercased() == lastLower
                if lWasLast != rWasLast { return !lWasLast }
                return lhs.id < rhs.id
            }
        }
        return Array(eligiblePremades.prefix(votesAvailable))
    }

    /// Selects a single premade teammate to honor from the HonorBallot.
    /// Returns `nil` if the user queued solo or no premade teammate is eligible.
    public static func selectPremadeHonorTarget(
        ballot: HonorBallot,
        premades: PremadeSnapshot,
        lastHonoredPuuid: String? = nil
    ) -> HonorEligiblePlayer? {
        selectPremadeHonorTargets(ballot: ballot, premades: premades, lastHonoredPuuid: lastHonoredPuuid).first
    }

    /// Selects the highest-priority favorite champion currently on the bench if it outranks
    /// the player's currently held champion (or if the currently held champion is not a favorite).
    public static func selectAutoSwapTarget(
        currentChampionId: Int,
        benchChampionIds: [Int],
        favoriteOrder: [Int]
    ) -> Int? {
        guard !favoriteOrder.isEmpty, !benchChampionIds.isEmpty else { return nil }
        let benchSet = Set(benchChampionIds)
        let currentRank = favoriteOrder.firstIndex(of: currentChampionId)

        for (index, favId) in favoriteOrder.enumerated() {
            guard benchSet.contains(favId) else { continue }
            if let currentRank {
                // Only swap if bench favorite has strictly higher priority (smaller index)
                return index < currentRank ? favId : nil
            } else {
                // Current champion is not a favorite -> grab the highest-priority favorite on bench
                return favId
            }
        }
        return nil
    }

    @MainActor
    public static func playFavoriteBenchAlertSound() {
        NSSound(named: NSSound.Name("Glass"))?.play()
    }
}
