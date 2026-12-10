import Foundation
import Observation

/// Lightweight, zero-Xcode pure Swift local persistence store for ARAM & ARAM: Mayhem matches.
/// Stores records atomically as JSON in `~/Library/Application Support/MayhemCompanion/archive_v1.json`
/// and automatically migrates any pre-existing SwiftData `default.store` SQLite archive on first launch.
@MainActor
@Observable
public final class LocalArchiveStore {
    public private(set) var matches: [ArchivedMatch] = []
    public private(set) var presets: [ChallengePreset] = []

    private var byGameId: [Int64: ArchivedMatch] = [:]
    private let archiveURL: URL
    private let presetsURL: URL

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
    }

    public func save() {
        let sorted = byGameId.values.sorted { $0.playedAt > $1.playedAt }
        self.matches = sorted
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        if let data = try? encoder.encode(sorted) {
            try? data.write(to: archiveURL, options: .atomic)
        }
    }

    public func savePresets(_ newPresets: [ChallengePreset]) {
        self.presets = newPresets
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        if let data = try? encoder.encode(newPresets) {
            try? data.write(to: presetsURL, options: .atomic)
        }
    }

    private func setMatches(_ list: [ArchivedMatch]) {
        var map: [Int64: ArchivedMatch] = [:]
        for item in list {
            map[item.gameId] = item
        }
        self.byGameId = map
        self.matches = map.values.sorted { $0.playedAt > $1.playedAt }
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

            // CoreData / SwiftData stores timestamps as seconds since 2001-01-01 (CFAbsoluteTime)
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
