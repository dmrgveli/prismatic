import Foundation

// MARK: - Champion Summary (CommunityDragon)

public struct ChampionSummary: Codable, Sendable, Identifiable, Hashable {
    public let id: Int
    public let name: String
    public let alias: String
    public let squarePortraitPath: String?
    public let roles: [String]?

    public var iconURL: URL? {
        URL(string: "https://raw.communitydragon.org/latest/plugins/rcp-be-lol-game-data/global/default/v1/champion-icons/\(id).png")
    }

    public var splashURL: URL? {
        if !alias.isEmpty {
            return URL(string: "https://ddragon.leagueoflegends.com/cdn/img/champion/splash/\(alias)_0.jpg")
        }
        guard id > 0 else { return nil }
        return URL(string: "https://raw.communitydragon.org/latest/plugins/rcp-be-lol-game-data/global/default/v1/champion-splashes/\(id)/\(id)000.jpg")
    }
}

// MARK: - ARAM Balance Modifiers

public struct AramBalanceModifier: Codable, Sendable, Equatable {
    public let championName: String
    public let damageDealt: Double      // 1.0 = neutral, 1.05 = +5%
    public let damageTaken: Double      // 1.0 = neutral, 0.95 = -5% taken (buff)
    public let healing: Double?         // 1.0 = neutral
    public let shielding: Double?       // 1.0 = neutral
    public let abilityHaste: Double?    // 0 = neutral, +20 = +20 AH
    public let tenacity: Double?        // 1.0 = neutral, 1.2 = +20%
    public let attackSpeed: Double?     // 1.0 = neutral, 1.025 = +2.5%
    public let energyRegen: Double?     // 1.0 = neutral

    public init(
        championName: String,
        damageDealt: Double = 1.0,
        damageTaken: Double = 1.0,
        healing: Double? = nil,
        shielding: Double? = nil,
        abilityHaste: Double? = nil,
        tenacity: Double? = nil,
        attackSpeed: Double? = nil,
        energyRegen: Double? = nil
    ) {
        self.championName = championName
        self.damageDealt = damageDealt
        self.damageTaken = damageTaken
        self.healing = healing
        self.shielding = shielding
        self.abilityHaste = abilityHaste
        self.tenacity = tenacity
        self.attackSpeed = attackSpeed
        self.energyRegen = energyRegen
    }

    public struct Pill: Identifiable, Sendable, Equatable {
        public let id: String
        public let label: String
        public let valueText: String
        public let isBuff: Bool
    }

    public var pills: [Pill] {
        var result: [Pill] = []
        if abs(damageDealt - 1.0) > 0.001 {
            let pct = Int(round((damageDealt - 1.0) * 100))
            result.append(Pill(
                id: "dmg_dealt",
                label: "DMG Dealt",
                valueText: pct > 0 ? "+\(pct)%" : "\(pct)%",
                isBuff: pct > 0
            ))
        }
        if abs(damageTaken - 1.0) > 0.001 {
            let pct = Int(round((damageTaken - 1.0) * 100))
            result.append(Pill(
                id: "dmg_taken",
                label: "DMG Taken",
                valueText: pct > 0 ? "+\(pct)%" : "\(pct)%",
                isBuff: pct < 0 // taking less damage is a buff
            ))
        }
        if let healing, abs(healing - 1.0) > 0.001 {
            let pct = Int(round((healing - 1.0) * 100))
            result.append(Pill(
                id: "healing",
                label: "Healing",
                valueText: pct > 0 ? "+\(pct)%" : "\(pct)%",
                isBuff: pct > 0
            ))
        }
        if let shielding, abs(shielding - 1.0) > 0.001 {
            let pct = Int(round((shielding - 1.0) * 100))
            result.append(Pill(
                id: "shielding",
                label: "Shielding",
                valueText: pct > 0 ? "+\(pct)%" : "\(pct)%",
                isBuff: pct > 0
            ))
        }
        if let abilityHaste, abs(abilityHaste) > 0.1 {
            let val = Int(round(abilityHaste))
            result.append(Pill(
                id: "ah",
                label: "Ability Haste",
                valueText: val > 0 ? "+\(val)" : "\(val)",
                isBuff: val > 0
            ))
        }
        if let tenacity, abs(tenacity - 1.0) > 0.001 {
            let pct = Int(round((tenacity - 1.0) * 100))
            result.append(Pill(
                id: "tenacity",
                label: "Tenacity",
                valueText: pct > 0 ? "+\(pct)%" : "\(pct)%",
                isBuff: pct > 0
            ))
        }
        if let attackSpeed, abs(attackSpeed - 1.0) > 0.001 {
            let pct = Int(round((attackSpeed - 1.0) * 100))
            result.append(Pill(
                id: "as",
                label: "Attack Speed",
                valueText: pct > 0 ? "+\(pct)%" : "\(pct)%",
                isBuff: pct > 0
            ))
        }
        if let energyRegen, abs(energyRegen - 1.0) > 0.001 {
            let pct = Int(round((energyRegen - 1.0) * 100))
            result.append(Pill(
                id: "energy",
                label: "Energy Regen",
                valueText: pct > 0 ? "+\(pct)%" : "\(pct)%",
                isBuff: pct > 0
            ))
        }
        return result
    }

    public var isBalanced: Bool {
        pills.isEmpty
    }

    public var overallSentiment: Int {
        // >0 net buffed, <0 net nerfed, 0 neutral/mixed
        let buffCount = pills.filter(\.isBuff).count
        let nerfCount = pills.count - buffCount
        return buffCount - nerfCount
    }
}

// MARK: - Mayhem / Arena Augments

public enum AugmentRarity: String, Codable, Sendable, CaseIterable, Identifiable {
    case silver = "Silver"
    case gold = "Gold"
    case prismatic = "Prismatic"

    public var id: String { rawValue }

    public init(cdragonRarity: String) {
        let lower = cdragonRarity.lowercased()
        if lower.contains("prismatic") || lower == "2" || lower == "8" {
            self = .prismatic
        } else if lower.contains("gold") || lower == "1" || lower == "4" {
            self = .gold
        } else {
            self = .silver
        }
    }

    public init(cdragonRarityInt: Int) {
        switch cdragonRarityInt {
        case 2, 8: self = .prismatic
        case 1, 4: self = .gold
        default: self = .silver
        }
    }
}

public struct MayhemAugment: Codable, Sendable, Identifiable, Hashable {
    public let id: Int
    public let name: String
    public let description: String
    public let rarity: AugmentRarity
    public let iconPath: String?

    /// The name without the number that keeps unnamed augments apart.
    public var title: String { name.range(of: #" \(#\d+\)$"#, options: .regularExpression).map { String(name[..<$0.lowerBound]) } ?? name }

    public var iconURL: URL? {
        guard let iconPath, !iconPath.isEmpty else { return nil }
        if iconPath.hasPrefix("http") {
            return URL(string: iconPath)
        }
        let cleaned = iconPath
            .replacingOccurrences(of: "/lol-game-data/assets/", with: "")
            .lowercased()
        return URL(string: "https://raw.communitydragon.org/latest/plugins/rcp-be-lol-game-data/global/default/\(cleaned)")
    }
}

// MARK: - Draft Comp Coverage, Bench Fix-It & Live Counter-Item Advisor

public enum CompHoleTag: String, Sendable, CaseIterable, Identifiable {
    case needsFrontline = "NEEDS FRONTLINE"
    case allAP = "ALL AP"
    case allAD = "ALL AD"
    case lowCC = "LOW CC"
    case lowEngage = "LOW ENGAGE"
    case lowWaveclear = "LOW WAVECLEAR"

    public var id: String { rawValue }
}

public struct DraftCompCoverage: Sendable, Equatable {
    public let adScore: Double
    public let apScore: Double
    public let tankScore: Double
    public let engageScore: Double
    public let ccScore: Double
    public let waveclearScore: Double
    public let adSharePct: Double
    public let apSharePct: Double
    public let tankSharePct: Double
    public let holes: [CompHoleTag]
    public let summaryLabel: String

    public static let empty = DraftCompCoverage(
        adScore: 0, apScore: 0, tankScore: 0,
        engageScore: 0, ccScore: 0, waveclearScore: 0,
        adSharePct: 50, apSharePct: 50, tankSharePct: 0,
        holes: [], summaryLabel: "Balanced"
    )
}

public struct BenchFixRecommendation: Identifiable, Sendable, Equatable {
    public let championId: Int
    public let fixScore: Double
    public let fixesHoles: [CompHoleTag]
    public let reasonBadge: String
    public let isStrongFix: Bool

    public var id: Int { championId }
}

public enum CounterAdviceKind: String, Sendable, CaseIterable, Identifiable {
    case grievousWounds = "GRIEVOUS WOUNDS"
    case magicResist = "MAGIC RESIST"
    case armorPen = "% ARMOR PEN"
    case tenacityOrQSS = "TENACITY / QSS"
    case hpShred = "% HP SHRED"

    public var id: String { rawValue }
}

public struct LiveCounterAdvice: Identifiable, Sendable, Equatable {
    public let kind: CounterAdviceKind
    public let title: String
    public let itemExamples: String
    public let reason: String
    public let triggerChampionIds: [Int]
    public let triggerChampionNames: [String]
    public let priority: Int

    public var id: String { kind.rawValue }
}
