import Foundation
import Observation

private struct ArchivedMatchRecord: Codable, Sendable {
    let gameId: Int64
    let playedAt: Date
    let durationSeconds: Int
    let queueId: Int
    let gameMode: String
    let isMayhem: Bool
    let championId: Int
    let win: Bool
    let kills: Int
    let deaths: Int
    let assists: Int
    let damageToChampions: Int
    let goldEarned: Int
    let augmentIdsRaw: String
    let premadeNamesRaw: String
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
    let hasRichTelemetry: Bool
    let teammatesRaw: String
    let opponentsRaw: String
    let lobbySamplesRaw: String
    let teamPosition: String
    let cs: Int
    let visionScore: Int
    let wardsPlaced: Int
    let placement: Int
    let subteamId: Int

    enum CodingKeys: String, CodingKey {
        case gameId, playedAt, durationSeconds, queueId, gameMode, isMayhem, championId, win
        case kills, deaths, assists, damageToChampions, goldEarned, augmentIdsRaw, premadeNamesRaw
        case doubleKills, tripleKills, quadraKills, pentaKills, largestMultiKill, largestKillingSpree, firstBloodKill
        case totalDamageTaken, damageSelfMitigated, totalHeal, totalHealsOnTeammates, totalShieldedOnTeammates
        case timeCCingOthers, damageToTurrets, longestTimeSpentLiving, snowballsHit, skillshotsHit, skillshotsDodged
        case killParticipation, teamDamagePercentage, hasRichTelemetry, teammatesRaw, opponentsRaw, lobbySamplesRaw
        case teamPosition, cs, visionScore, wardsPlaced, placement, subteamId
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        self.gameId = try c.decode(Int64.self, forKey: .gameId)
        self.playedAt = try c.decode(Date.self, forKey: .playedAt)
        self.durationSeconds = try c.decode(Int.self, forKey: .durationSeconds)
        self.queueId = try c.decode(Int.self, forKey: .queueId)
        self.gameMode = try c.decode(String.self, forKey: .gameMode)
        self.isMayhem = try c.decode(Bool.self, forKey: .isMayhem)
        self.championId = try c.decode(Int.self, forKey: .championId)
        self.win = try c.decode(Bool.self, forKey: .win)
        self.kills = try c.decode(Int.self, forKey: .kills)
        self.deaths = try c.decode(Int.self, forKey: .deaths)
        self.assists = try c.decode(Int.self, forKey: .assists)
        self.damageToChampions = try c.decode(Int.self, forKey: .damageToChampions)
        self.goldEarned = try c.decode(Int.self, forKey: .goldEarned)
        self.augmentIdsRaw = try c.decodeIfPresent(String.self, forKey: .augmentIdsRaw) ?? ""
        self.premadeNamesRaw = try c.decodeIfPresent(String.self, forKey: .premadeNamesRaw) ?? ""
        self.doubleKills = try c.decodeIfPresent(Int.self, forKey: .doubleKills) ?? 0
        self.tripleKills = try c.decodeIfPresent(Int.self, forKey: .tripleKills) ?? 0
        self.quadraKills = try c.decodeIfPresent(Int.self, forKey: .quadraKills) ?? 0
        self.pentaKills = try c.decodeIfPresent(Int.self, forKey: .pentaKills) ?? 0
        self.largestMultiKill = try c.decodeIfPresent(Int.self, forKey: .largestMultiKill) ?? 0
        self.largestKillingSpree = try c.decodeIfPresent(Int.self, forKey: .largestKillingSpree) ?? 0
        self.firstBloodKill = try c.decodeIfPresent(Bool.self, forKey: .firstBloodKill) ?? false
        self.totalDamageTaken = try c.decodeIfPresent(Int.self, forKey: .totalDamageTaken) ?? 0
        self.damageSelfMitigated = try c.decodeIfPresent(Int.self, forKey: .damageSelfMitigated) ?? 0
        self.totalHeal = try c.decodeIfPresent(Int.self, forKey: .totalHeal) ?? 0
        self.totalHealsOnTeammates = try c.decodeIfPresent(Int.self, forKey: .totalHealsOnTeammates) ?? 0
        self.totalShieldedOnTeammates = try c.decodeIfPresent(Int.self, forKey: .totalShieldedOnTeammates) ?? 0
        self.timeCCingOthers = try c.decodeIfPresent(Int.self, forKey: .timeCCingOthers) ?? 0
        self.damageToTurrets = try c.decodeIfPresent(Int.self, forKey: .damageToTurrets) ?? 0
        self.longestTimeSpentLiving = try c.decodeIfPresent(Int.self, forKey: .longestTimeSpentLiving) ?? 0
        self.snowballsHit = try c.decodeIfPresent(Int.self, forKey: .snowballsHit) ?? 0
        self.skillshotsHit = try c.decodeIfPresent(Int.self, forKey: .skillshotsHit) ?? 0
        self.skillshotsDodged = try c.decodeIfPresent(Int.self, forKey: .skillshotsDodged) ?? 0
        self.killParticipation = try c.decodeIfPresent(Double.self, forKey: .killParticipation) ?? 0.0
        self.teamDamagePercentage = try c.decodeIfPresent(Double.self, forKey: .teamDamagePercentage) ?? 0.0
        self.hasRichTelemetry = try c.decodeIfPresent(Bool.self, forKey: .hasRichTelemetry) ?? false
        self.teammatesRaw = try c.decodeIfPresent(String.self, forKey: .teammatesRaw) ?? ""
        self.opponentsRaw = try c.decodeIfPresent(String.self, forKey: .opponentsRaw) ?? ""
        self.lobbySamplesRaw = try c.decodeIfPresent(String.self, forKey: .lobbySamplesRaw) ?? ""
        self.teamPosition = try c.decodeIfPresent(String.self, forKey: .teamPosition) ?? ""
        self.cs = try c.decodeIfPresent(Int.self, forKey: .cs) ?? 0
        self.visionScore = try c.decodeIfPresent(Int.self, forKey: .visionScore) ?? 0
        self.wardsPlaced = try c.decodeIfPresent(Int.self, forKey: .wardsPlaced) ?? 0
        self.placement = try c.decodeIfPresent(Int.self, forKey: .placement) ?? 0
        self.subteamId = try c.decodeIfPresent(Int.self, forKey: .subteamId) ?? 0
    }

    @MainActor
    init(match m: ArchivedMatch) {
        self.gameId = m.gameId
        self.playedAt = m.playedAt
        self.durationSeconds = m.durationSeconds
        self.queueId = m.queueId
        self.gameMode = m.gameMode
        self.isMayhem = m.isMayhem
        self.championId = m.championId
        self.win = m.win
        self.kills = m.kills
        self.deaths = m.deaths
        self.assists = m.assists
        self.damageToChampions = m.damageToChampions
        self.goldEarned = m.goldEarned
        self.augmentIdsRaw = m.augmentIdsRaw
        self.premadeNamesRaw = m.premadeNamesRaw
        self.doubleKills = m.doubleKills
        self.tripleKills = m.tripleKills
        self.quadraKills = m.quadraKills
        self.pentaKills = m.pentaKills
        self.largestMultiKill = m.largestMultiKill
        self.largestKillingSpree = m.largestKillingSpree
        self.firstBloodKill = m.firstBloodKill
        self.totalDamageTaken = m.totalDamageTaken
        self.damageSelfMitigated = m.damageSelfMitigated
        self.totalHeal = m.totalHeal
        self.totalHealsOnTeammates = m.totalHealsOnTeammates
        self.totalShieldedOnTeammates = m.totalShieldedOnTeammates
        self.timeCCingOthers = m.timeCCingOthers
        self.damageToTurrets = m.damageToTurrets
        self.longestTimeSpentLiving = m.longestTimeSpentLiving
        self.snowballsHit = m.snowballsHit
        self.skillshotsHit = m.skillshotsHit
        self.skillshotsDodged = m.skillshotsDodged
        self.killParticipation = m.killParticipation
        self.teamDamagePercentage = m.teamDamagePercentage
        self.hasRichTelemetry = m.hasRichTelemetry
        self.teammatesRaw = m.teammatesRaw
        self.opponentsRaw = m.opponentsRaw
        self.lobbySamplesRaw = m.lobbySamplesRaw
        self.teamPosition = m.teamPosition
        self.cs = m.cs
        self.visionScore = m.visionScore
        self.wardsPlaced = m.wardsPlaced
        self.placement = m.placement
        self.subteamId = m.subteamId
    }

    @MainActor
    func toModel() -> ArchivedMatch {
        let augIds = augmentIdsRaw.split(separator: ",").compactMap { Int($0) }.filter { $0 > 0 }
        let premades = premadeNamesRaw.split(separator: ",").map { String($0).trimmingCharacters(in: .whitespaces) }.filter { !$0.isEmpty }
        return ArchivedMatch(
            gameId: gameId,
            playedAt: playedAt,
            durationSeconds: durationSeconds,
            queueId: queueId,
            gameMode: gameMode,
            isMayhem: isMayhem,
            championId: championId,
            win: win,
            kills: kills,
            deaths: deaths,
            assists: assists,
            damageToChampions: damageToChampions,
            goldEarned: goldEarned,
            augmentIds: augIds,
            premadeNames: premades,
            doubleKills: doubleKills,
            tripleKills: tripleKills,
            quadraKills: quadraKills,
            pentaKills: pentaKills,
            largestMultiKill: largestMultiKill,
            largestKillingSpree: largestKillingSpree,
            firstBloodKill: firstBloodKill,
            totalDamageTaken: totalDamageTaken,
            damageSelfMitigated: damageSelfMitigated,
            totalHeal: totalHeal,
            totalHealsOnTeammates: totalHealsOnTeammates,
            totalShieldedOnTeammates: totalShieldedOnTeammates,
            timeCCingOthers: timeCCingOthers,
            damageToTurrets: damageToTurrets,
            longestTimeSpentLiving: longestTimeSpentLiving,
            snowballsHit: snowballsHit,
            skillshotsHit: skillshotsHit,
            skillshotsDodged: skillshotsDodged,
            killParticipation: killParticipation,
            teamDamagePercentage: teamDamagePercentage,
            hasRichTelemetry: hasRichTelemetry,
            teammatesRaw: teammatesRaw,
            opponentsRaw: opponentsRaw,
            lobbySamplesRaw: lobbySamplesRaw,
            teamPosition: teamPosition,
            cs: cs,
            visionScore: visionScore,
            wardsPlaced: wardsPlaced,
            placement: placement,
            subteamId: subteamId
        )
    }
}

private struct ChallengePresetRecord: Codable, Sendable {
    let id: UUID
    let name: String
    let challengeIdsRaw: String
    let titleId: String
    let titleName: String
    let bannerAccent: String
    let updatedAt: Date

    @MainActor
    init(preset: ChallengePreset) {
        self.id = preset.id
        self.name = preset.name
        self.challengeIdsRaw = preset.challengeIdsRaw
        self.titleId = preset.titleId
        self.titleName = preset.titleName
        self.bannerAccent = preset.bannerAccent
        self.updatedAt = preset.updatedAt
    }

    @MainActor
    func toModel() -> ChallengePreset {
        let ids = challengeIdsRaw.split(separator: ",").compactMap { Int64($0) }.filter { $0 > 0 }
        return ChallengePreset(
            id: id,
            name: name,
            challengeIds: ids,
            titleId: titleId,
            titleName: titleName,
            bannerAccent: bannerAccent,
            updatedAt: updatedAt
        )
    }
}

private struct ArchiveBackupPayload: Codable, Sendable {
    let version: Int
    let exportedAt: Date
    let matches: [ArchivedMatchRecord]
    let presets: [ChallengePresetRecord]
}

private actor ArchivePersistenceActor {
    private let encoder: JSONEncoder = {
        let e = JSONEncoder()
        e.dateEncodingStrategy = .iso8601
        return e
    }()

    private let decoder: JSONDecoder = {
        let d = JSONDecoder()
        d.dateDecodingStrategy = .iso8601
        return d
    }()

    func writeMatches(_ records: [ArchivedMatchRecord], to url: URL) throws {
        let data = try encoder.encode(records)
        try data.write(to: url, options: .atomic)
    }

    func writePresets(_ records: [ChallengePresetRecord], to url: URL) throws {
        let data = try encoder.encode(records)
        try data.write(to: url, options: .atomic)
    }

    func encodeBackup(matches: [ArchivedMatchRecord], presets: [ChallengePresetRecord]) throws -> Data {
        let payload = ArchiveBackupPayload(
            version: 1,
            exportedAt: Date(),
            matches: matches,
            presets: presets
        )
        return try encoder.encode(payload)
    }

    func decodeBackup(_ data: Data) throws -> (matches: [ArchivedMatchRecord], presets: [ChallengePresetRecord]) {
        if let payload = try? decoder.decode(ArchiveBackupPayload.self, from: data) {
            return (payload.matches, payload.presets)
        }
        if let rawMatches = try? decoder.decode([ArchivedMatchRecord].self, from: data) {
            return (rawMatches, [])
        }
        throw NSError(
            domain: "PrismaticArchiveBackup",
            code: 1,
            userInfo: [NSLocalizedDescriptionKey: "Invalid Prismatic archive backup JSON format."]
        )
    }
}

public enum ArchiveBackupError: LocalizedError, Sendable {
    case invalidBackupFormat

    public var errorDescription: String? {
        switch self {
        case .invalidBackupFormat:
            return "Selected file is not a valid Prismatic archive backup."
        }
    }
}

/// Lightweight, zero-Xcode pure Swift local persistence store for ARAM, Summoner's Rift, and Arena matches.
/// Stores records atomically as JSON in `~/Library/Application Support/MayhemCompanion/archive_v1.json`
/// via debounced off-main-thread encoding and automatically migrates any pre-existing SwiftData `default.store`.
@MainActor
@Observable
public final class LocalArchiveStore {
    public private(set) var matches: [ArchivedMatch] = []
    public private(set) var presets: [ChallengePreset] = []
    public private(set) var revision: Int = 0

    private var byGameId: [Int64: ArchivedMatch] = [:]
    private let archiveURL: URL
    private let presetsURL: URL

    @ObservationIgnored
    private let persistence = ArchivePersistenceActor()
    @ObservationIgnored
    private var debouncedSaveTask: Task<Void, Never>?
    @ObservationIgnored
    private var presetsSaveTask: Task<Void, Never>?

    public init(directory: URL? = nil) {
        let baseDir: URL
        if let directory {
            baseDir = directory
        } else {
            let appSupport = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
                ?? URL(fileURLWithPath: NSTemporaryDirectory())
            baseDir = appSupport.appendingPathComponent("MayhemCompanion", isDirectory: true)
        }
        try? FileManager.default.createDirectory(at: baseDir, withIntermediateDirectories: true)
        self.archiveURL = baseDir.appendingPathComponent("archive_v1.json")
        self.presetsURL = baseDir.appendingPathComponent("presets_v1.json")
    }

    public var archiveFileSizeBytes: Int64 {
        guard let attrs = try? FileManager.default.attributesOfItem(atPath: archiveURL.path),
              let size = attrs[.size] as? NSNumber else {
            return 0
        }
        return size.int64Value
    }

    public func load() {
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601

        if let data = try? Data(contentsOf: archiveURL),
           let decoded = try? decoder.decode([ArchivedMatch].self, from: data) {
            setMatches(decoded)
        } else {
            // One-time automatic import from legacy SwiftData SQLite store (`~/Library/Application Support/default.store`)
            let migrated = Self.importLegacySwiftDataSQLite()
            if !migrated.isEmpty {
                setMatches(migrated)
                save()
            }
        }

        if let pData = try? Data(contentsOf: presetsURL),
           let decodedPresets = try? decoder.decode([ChallengePreset].self, from: pData) {
            self.presets = decodedPresets
        }
    }

    public func match(gameId: Int64) -> ArchivedMatch? {
        byGameId[gameId]
    }

    public func upsert(_ match: ArchivedMatch) {
        byGameId[match.gameId] = match
        revision &+= 1
    }

    /// Immediately updates the observable `matches` list and schedules a debounced (350ms) off-main-thread atomic JSON write.
    public func save() {
        let sorted = Self.sortedMatches(Array(byGameId.values))
        self.matches = sorted
        scheduleBackgroundSave(records: sorted.map { ArchivedMatchRecord(match: $0) })
    }

    /// Cancels any pending debounce timer and immediately writes the archive atomically on a background actor.
    public func flushSave() async {
        debouncedSaveTask?.cancel()
        debouncedSaveTask = nil
        let sorted = Self.sortedMatches(Array(byGameId.values))
        self.matches = sorted
        let records = sorted.map { ArchivedMatchRecord(match: $0) }
        let url = archiveURL
        try? await persistence.writeMatches(records, to: url)
    }

    /// Synchronously flushes any pending debounced write on app termination so recent matches are never lost.
    public func flushPendingSaveSync() {
        guard debouncedSaveTask != nil else { return }
        debouncedSaveTask?.cancel()
        debouncedSaveTask = nil
        let sorted = Self.sortedMatches(Array(byGameId.values))
        let records = sorted.map { ArchivedMatchRecord(match: $0) }
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        if let data = try? encoder.encode(records) {
            try? data.write(to: archiveURL, options: .atomic)
        }
    }

    public func savePresets(_ newPresets: [ChallengePreset]) {
        self.presets = newPresets
        let records = newPresets.map { ChallengePresetRecord(preset: $0) }
        let url = presetsURL
        presetsSaveTask?.cancel()
        presetsSaveTask = Task { [persistence] in
            try? await persistence.writePresets(records, to: url)
        }
    }

    // MARK: - Archive Backup Export & Import

    /// Encodes all archived matches and challenge presets into a portable JSON backup payload.
    public func exportBackupData() async throws -> Data {
        let sorted = Self.sortedMatches(Array(byGameId.values))
        let matchRecords = sorted.map { ArchivedMatchRecord(match: $0) }
        let presetRecords = presets.map { ChallengePresetRecord(preset: $0) }
        return try await persistence.encodeBackup(matches: matchRecords, presets: presetRecords)
    }

    public func exportBackup(to url: URL) async throws {
        let data = try await exportBackupData()
        try await Task.detached(priority: .utility) {
            try data.write(to: url, options: .atomic)
        }.value
    }

    /// Non-destructively merges a JSON backup (`ArchiveBackupPayload` or raw `[ArchivedMatch]`) into the local archive.
    /// Existing matches are never deleted; non-rich local records are upgraded if the backup contains rich telemetry.
    public func importBackup(from data: Data) async throws -> ArchiveBackupImportResult {
        let decoded: (matches: [ArchivedMatchRecord], presets: [ChallengePresetRecord])
        do {
            decoded = try await persistence.decodeBackup(data)
        } catch {
            throw ArchiveBackupError.invalidBackupFormat
        }

        var addedMatches = 0
        var upgradedMatches = 0
        for record in decoded.matches where record.gameId > 0 {
            if let existing = byGameId[record.gameId] {
                if !existing.hasRichTelemetry && record.hasRichTelemetry {
                    byGameId[record.gameId] = record.toModel()
                    upgradedMatches += 1
                }
            } else {
                byGameId[record.gameId] = record.toModel()
                addedMatches += 1
            }
        }

        var addedPresets = 0
        if !decoded.presets.isEmpty {
            var existingIds = Set(presets.map(\.id))
            var updatedPresets = presets
            for pRec in decoded.presets {
                if !existingIds.contains(pRec.id) {
                    existingIds.insert(pRec.id)
                    updatedPresets.append(pRec.toModel())
                    addedPresets += 1
                }
            }
            if addedPresets > 0 {
                savePresets(updatedPresets)
                if let task = presetsSaveTask {
                    await task.value
                }
            }
        }

        await flushSave()
        revision &+= 1

        return ArchiveBackupImportResult(
            totalInBackup: decoded.matches.count,
            addedMatches: addedMatches,
            upgradedMatches: upgradedMatches,
            totalMatchesAfter: matches.count,
            addedPresets: addedPresets
        )
    }

    public func importBackup(from url: URL) async throws -> ArchiveBackupImportResult {
        let data = try await Task.detached(priority: .utility) {
            try Data(contentsOf: url)
        }.value
        return try await importBackup(from: data)
    }

    private func scheduleBackgroundSave(records: [ArchivedMatchRecord]) {
        debouncedSaveTask?.cancel()
        let url = archiveURL
        debouncedSaveTask = Task { [persistence] in
            try? await Task.sleep(for: .milliseconds(350))
            guard !Task.isCancelled else { return }
            try? await persistence.writeMatches(records, to: url)
        }
    }

    private func setMatches(_ list: [ArchivedMatch]) {
        var map: [Int64: ArchivedMatch] = [:]
        for item in list {
            map[item.gameId] = item
        }
        self.byGameId = map
        self.matches = Self.sortedMatches(Array(map.values))
        revision &+= 1
    }

    private static func sortedMatches(_ list: [ArchivedMatch]) -> [ArchivedMatch] {
        list.sorted { lhs, rhs in
            if lhs.playedAt != rhs.playedAt { return lhs.playedAt > rhs.playedAt }
            return lhs.gameId > rhs.gameId
        }
    }

    /// Reads any existing legacy SwiftData `default.store` SQLite database via macOS built-in `/usr/bin/sqlite3`
    /// so upgrading from v1.1.x -> v1.2.1 preserves 100% of previously synced matches.
    private static func importLegacySwiftDataSQLite() -> [ArchivedMatch] {
        guard let appSupport = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first else {
            return []
        }
        let legacyURL = appSupport.appendingPathComponent("default.store")
        guard FileManager.default.fileExists(atPath: legacyURL.path) else { return [] }

        let process = Process()
        process.executableURL = URL(fileURLWithPath: "/usr/bin/sqlite3")
        process.arguments = ["-readonly", "-json", legacyURL.path, "SELECT * FROM ZARCHIVEDMATCH;"]
        let pipe = Pipe()
        process.standardOutput = pipe
        process.standardError = FileHandle.nullDevice

        do {
            try process.run()
            let data = pipe.fileHandleForReading.readDataToEndOfFile()
            process.waitUntilExit()
            guard process.terminationStatus == 0,
                  let rows = try? JSONSerialization.jsonObject(with: data) as? [[String: Any]] else {
                return []
            }

            func intVal(_ row: [String: Any], _ key: String) -> Int {
                if let i = row[key] as? Int { return i }
                if let n = row[key] as? NSNumber { return n.intValue }
                return 0
            }
            func int64Val(_ row: [String: Any], _ key: String) -> Int64 {
                if let i = row[key] as? Int64 { return i }
                if let i = row[key] as? Int { return Int64(i) }
                if let n = row[key] as? NSNumber { return n.int64Value }
                return 0
            }
            func dblVal(_ row: [String: Any], _ key: String) -> Double {
                if let d = row[key] as? Double { return d }
                if let n = row[key] as? NSNumber { return n.doubleValue }
                return 0.0
            }
            func strVal(_ row: [String: Any], _ key: String) -> String {
                (row[key] as? String) ?? ""
            }

            return rows.compactMap { row in
                let gid = int64Val(row, "ZGAMEID")
                guard gid > 0 else { return nil }
                let playedRef = dblVal(row, "ZPLAYEDAT")
                let playedAt = playedRef > 0 ? Date(timeIntervalSinceReferenceDate: playedRef) : Date()
                let augRaw = strVal(row, "ZAUGMENTIDSRAW")
                let augIds = augRaw.split(separator: ",").compactMap { Int($0) }.filter { $0 > 0 }
                let premades = strVal(row, "ZPREMADENAMESRAW").split(separator: ",").map(String.init).filter { !$0.isEmpty }
                return ArchivedMatch(
                    gameId: gid,
                    playedAt: playedAt,
                    durationSeconds: intVal(row, "ZDURATIONSECONDS"),
                    queueId: intVal(row, "ZQUEUEID"),
                    gameMode: strVal(row, "ZGAMEMODE"),
                    isMayhem: intVal(row, "ZISMAYHEM") != 0,
                    championId: intVal(row, "ZCHAMPIONID"),
                    win: intVal(row, "ZWIN") != 0,
                    kills: intVal(row, "ZKILLS"),
                    deaths: intVal(row, "ZDEATHS"),
                    assists: intVal(row, "ZASSISTS"),
                    damageToChampions: intVal(row, "ZDAMAGETOCHAMPIONS"),
                    goldEarned: intVal(row, "ZGOLDEARNED"),
                    augmentIds: augIds,
                    premadeNames: premades,
                    doubleKills: intVal(row, "ZDOUBLEKILLS"),
                    tripleKills: intVal(row, "ZTRIPLEKILLS"),
                    quadraKills: intVal(row, "ZQUADRAKILLS"),
                    pentaKills: intVal(row, "ZPENTAKILLS"),
                    largestMultiKill: intVal(row, "ZLARGESTMULTIKILL"),
                    largestKillingSpree: intVal(row, "ZLARGESTKILLINGSPREE"),
                    firstBloodKill: intVal(row, "ZFIRSTBLOODKILL") != 0,
                    totalDamageTaken: intVal(row, "ZTOTALDAMAGETAKEN"),
                    damageSelfMitigated: intVal(row, "ZDAMAGESELFMITIGATED"),
                    totalHeal: intVal(row, "ZTOTALHEAL"),
                    totalHealsOnTeammates: intVal(row, "ZTOTALHEALSONTEAMMATES"),
                    totalShieldedOnTeammates: intVal(row, "ZTOTALSHIELDEDONTEAMMATES"),
                    timeCCingOthers: intVal(row, "ZTIMECCINGOTHERS"),
                    damageToTurrets: intVal(row, "ZDAMAGETOTURRETS"),
                    longestTimeSpentLiving: intVal(row, "ZLONGESTTIMESPENTLIVING"),
                    snowballsHit: intVal(row, "ZSNOWBALLSHIT"),
                    skillshotsHit: intVal(row, "ZSKILLSHOTSHIT"),
                    skillshotsDodged: intVal(row, "ZSKILLSHOTSDODGED"),
                    killParticipation: dblVal(row, "ZKILLPARTICIPATION"),
                    teamDamagePercentage: dblVal(row, "ZTEAMDAMAGEPERCENTAGE"),
                    hasRichTelemetry: intVal(row, "ZHASRICHTELEMETRY") != 0,
                    teammatesRaw: strVal(row, "ZTEAMMATESRAW"),
                    opponentsRaw: strVal(row, "ZOPPONENTSRAW"),
                    lobbySamplesRaw: strVal(row, "ZLOBBYSAMPLESRAW")
                )
            }
        } catch {
            return []
        }
    }
}
