import Foundation
import SwiftUI

public enum AppSection: String, CaseIterable, Identifiable, Sendable {
    case champSelect = "Hub"
    case meta = "Meta"
    case archive = "Archive"
    case squad = "Squad"
    case challenges = "Challenges"
    case profile = "Profile"
    case settings = "Settings"

    public var id: String { rawValue }

    public var systemImage: String {
        switch self {
        case .champSelect: return "sparkles.rectangle.stack"
        case .meta: return "chart.line.uptrend.xyaxis"
        case .archive: return "chart.bar.doc.horizontal"
        case .squad: return "person.3.fill"
        case .challenges: return "trophy"
        case .profile: return "person.text.rectangle"
        case .settings: return "slider.horizontal.3"
        }
    }
}

@MainActor
@Observable
public final class AppState {
    // Navigation & Active Game Mode
    public var selectedMode: AppGameMode = .aram
    public var selectedSection: AppSection = .champSelect

    // Connection & Player
    public var isConnected: Bool = false
    public var connectionStatusText: String = "Waiting for League Client..."
    public var currentSummoner: CurrentSummoner?
    public var localRankedStats: RankedStatsResponse?
    public var gameflowPhase: GameflowPhase = .unknown

    // Global Player Lookup Trigger (from top masthead search bar or clicking any player name)
    public var pendingPlayerLookupQuery: String? = nil
    public var isShowingPlayerLookup: Bool = false
    /// When non-nil, Hub & Archive across ARAM / Rift / Arena display this inspected player's data (including DNA).
    public var inspectedPlayerReport: PlayerLookupReport? = nil

    public var isInspectingOtherPlayer: Bool {
        inspectedPlayerReport != nil
    }

    public var activeArchiveMatches: [ArchivedMatch] {
        inspectedPlayerReport?.recentMatches ?? archiveStore.matches
    }

    public func exitPlayerInspection() {
        inspectedPlayerReport = nil
        isShowingPlayerLookup = false
        pendingPlayerLookupQuery = nil
    }

    public func acceptReadyCheckNow() async {
        guard isConnected else { return }
        try? await lcuService.acceptReadyCheck()
    }

    public func declineReadyCheckNow() async {
        guard isConnected else { return }
        try? await lcuService.declineReadyCheck()
    }

    /// Timestamp when the player entered Matchmaking queue (for live Notch Dynamic Island queue timer).
    public var queueStartDate: Date? = nil

    /// Master toggle for the macOS Hardware Notch Dynamic Island overlay (auto-hides during active gameplay).
    public var notchDynamicIslandEnabled: Bool = UserDefaults.standard.object(forKey: "prismatic.notchIslandEnabled.v1") as? Bool ?? true {
        didSet {
            UserDefaults.standard.set(notchDynamicIslandEnabled, forKey: "prismatic.notchIslandEnabled.v1")
            syncNotchDynamicIslandVisibility()
        }
    }

    public var isInActiveGameplay: Bool {
        switch gameflowPhase {
        case .gameStart, .inProgress, .reconnect, .waitingForStats:
            return true
        default:
            return liveGameSession != nil
        }
    }

    public func syncNotchDynamicIslandVisibility() {
        if notchDynamicIslandEnabled && !isInActiveGameplay {
            NotchDynamicIslandController.shared.show(appState: self)
        } else {
            NotchDynamicIslandController.shared.hide()
        }
    }

    // Live Summoner's Rift & Arena Meta (OP.GG Public Champion API)
    public var opggRankedEntries: [OPGGRankedLaneEntry] = []
    public var opggArenaChampions: [OPGGArenaChampion] = []
    public var isLoadingOPGGMeta: Bool = false
    private let opggMetaService = OPGGMetaService()

    // Private Squad League State (Persisted to disk in Application Support)
    public var squadRiotIds: [String] = UserDefaults.standard.stringArray(forKey: "prismatic.squadRiotIds") ?? []
    public var squadMembers: [SquadMemberRecord] = []
    public var isSyncingSquad: Bool = false
    public var squadSyncStatus: String? = nil
    private var squadSyncTask: Task<Void, Never>? = nil

    // Live Data
    public var lobbySession: LobbySession?
    public var currentPremades: PremadeSnapshot = .empty
    /// Persisted party snapshot captured before/during a match so Auto Honor still knows your premades even after lobby closes.
    public var rememberedPremades: PremadeSnapshot = .empty
    public var champSelectSession: ChampSelectSession?
    public var liveGameSession: LiveGameSession?
    public var liveClientPatchVersion: String = ""
    public var challenges: [LCUChallenge] = []
    public var lastMatchChallengeDeltas: [ChallengeProgressDelta] = []
    public var lastMatchChallengeUpdatedAt: Date?
    public var challengeSummary: ChallengePlayerSummary?
    public var allClientTitles: [ChallengeTitle] = []
    public var unlockedTitles: [ChallengeTitle] = []
    public var friends: [LCUFriend] = []
    public var championMasteryById: [Int: LCUChampionMastery] = [:]
    public var staticData: StaticDataBundle = .empty
    public var opggAramChampions: [OPGGAramChampion] = []
    public var opggAramById: [Int: OPGGAramChampion] = [:]
    public var opggMayhemChampions: [OPGGAramMayhemChampion] = []
    public var opggMayhemById: [Int: OPGGAramMayhemChampion] = [:]
    public var opggMetaPatch: String = ""
    public var requestedMetaSubTab: String?
    public var requestedMetaChampionId: Int?

    // UI Feedback & Status
    public var isSyncingHistory: Bool = false
    public var syncProgressText: String?
    public var isRefreshingStaticData: Bool = false
    public var isLoadingChallenges: Bool = false
    public var isApplyingPreset: Bool = false
    public var currentChatAvailability: String = "chat"
    public var lastStatusBanner: String?
    public var lastHonorMessage: String?
    public var swapInFlightChampionId: Int?

    // Persisted Preferences
    public var favoriteChampionOrder: [Int] {
        didSet { saveFavorites() }
    }
    public var favoriteChampionIds: Set<Int> {
        Set(favoriteChampionOrder)
    }
    public var autoSwapFavoritesEnabled: Bool {
        didSet { UserDefaults.standard.set(autoSwapFavoritesEnabled, forKey: Keys.autoSwapFavorites) }
    }
    public var autoFocusOnChampSelectEnabled: Bool {
        didSet { UserDefaults.standard.set(autoFocusOnChampSelectEnabled, forKey: Keys.autoFocusChampSelect) }
    }
    public var autoOpenFloatingChampSelectEnabled: Bool {
        didSet { UserDefaults.standard.set(autoOpenFloatingChampSelectEnabled, forKey: Keys.autoOpenFloatingChampSelect) }
    }
    public var appearOfflineEnabled: Bool {
        didSet { UserDefaults.standard.set(appearOfflineEnabled, forKey: Keys.appearOffline) }
    }
    public var autoHonorPremadesEnabled: Bool {
        didSet { UserDefaults.standard.set(autoHonorPremadesEnabled, forKey: Keys.autoHonorPremades) }
    }
    public var autoHonorCategory: HonorCategory {
        didSet { UserDefaults.standard.set(autoHonorCategory.rawValue, forKey: Keys.autoHonorCategory) }
    }
    public var autoReadyCheckEnabled: Bool {
        didSet { UserDefaults.standard.set(autoReadyCheckEnabled, forKey: Keys.autoReadyCheck) }
    }
    public var autoSwitchTabsEnabled: Bool {
        didSet { UserDefaults.standard.set(autoSwitchTabsEnabled, forKey: Keys.autoSwitchTabs) }
    }
    public var favoriteBenchSoundEnabled: Bool {
        didSet { UserDefaults.standard.set(favoriteBenchSoundEnabled, forKey: Keys.favoriteBenchSound) }
    }
    public var customLockfilePath: String {
        didSet { UserDefaults.standard.set(customLockfilePath, forKey: Keys.customLockfilePath) }
    }
    public var targetTitleId: Int64 {
        didSet { UserDefaults.standard.set(targetTitleId, forKey: Keys.targetTitleId) }
    }
    public var targetTitleName: String {
        didSet { UserDefaults.standard.set(targetTitleName, forKey: Keys.targetTitleName) }
    }
    public var targetTitleChallengeIds: [Int64] {
        didSet { UserDefaults.standard.set(targetTitleChallengeIds, forKey: Keys.targetTitleChallengeIds) }
    }

    // Internal Services
    public let lcuClient = LCUClient()
    public let lcuService: LCUService
    public let archiveStore = LocalArchiveStore()
    private let webSocket = LCUWebSocketClient()
    private let cdragon = CommunityDragonService()

    private var discoveryTask: Task<Void, Never>?
    private var syncHistoryTask: Task<Void, Never>?
    private var honorRetryTask: Task<Void, Never>?
    private var challengeDeltaTask: Task<Void, Never>?
    private var liveGameRetryTask: Task<Void, Never>?
    private var lastChampSelectChampionId: Int = 0
    private var didAutoSwitchForCurrentMatch: Bool = false
    private var preMatchChallengeSnapshot: [Int64: LCUChallenge] = [:]
    private var alertedBenchFavoritesInSession: Set<Int> = []
    private var manualSwapOverrideInSession: Bool = false
    private var lastAutoSwappedChampionId: Int?
    private var lastHonoredPuuid: String?
    private var honoredGameIds: Set<Int64> = []

    private enum Keys {
        static let favorites = "mc.favoriteChampionIds"
        static let autoSwapFavorites = "mc.autoSwapFavorites"
        static let autoFocusChampSelect = "mc.autoFocusChampSelect"
        static let autoOpenFloatingChampSelect = "mc.autoOpenFloatingChampSelect"
        static let appearOffline = "mc.appearOffline"
        static let autoHonorPremades = "mc.autoHonorPremades"
        static let autoHonorCategory = "mc.autoHonorCategory"
        static let autoReadyCheck = "mc.autoReadyCheck"
        static let autoSwitchTabs = "mc.autoSwitchTabs"
        static let favoriteBenchSound = "mc.favoriteBenchSound"
        static let customLockfilePath = "mc.customLockfilePath"
        static let targetTitleId = "mc.targetTitleId"
        static let targetTitleName = "mc.targetTitleName"
        static let targetTitleChallengeIds = "mc.targetTitleChallengeIds"
        static let rememberedPremades = "mc.rememberedPremades"
    }

    public init() {
        self.lcuService = LCUService(client: lcuClient)

        let defaults = UserDefaults.standard
        let savedFavs = defaults.array(forKey: Keys.favorites) as? [Int] ?? []
        var deduped: [Int] = []
        for id in savedFavs where !deduped.contains(id) {
            deduped.append(id)
        }
        self.favoriteChampionOrder = deduped
        self.autoSwapFavoritesEnabled = defaults.object(forKey: Keys.autoSwapFavorites) as? Bool ?? true
        self.autoFocusOnChampSelectEnabled = defaults.object(forKey: Keys.autoFocusChampSelect) as? Bool ?? true
        self.autoOpenFloatingChampSelectEnabled = defaults.object(forKey: Keys.autoOpenFloatingChampSelect) as? Bool ?? true
        self.appearOfflineEnabled = defaults.object(forKey: Keys.appearOffline) as? Bool ?? false
        self.autoHonorPremadesEnabled = defaults.object(forKey: Keys.autoHonorPremades) as? Bool ?? true
        if let catRaw = defaults.string(forKey: Keys.autoHonorCategory),
           let cat = HonorCategory(rawValue: catRaw) {
            self.autoHonorCategory = cat
        } else {
            self.autoHonorCategory = .heart
        }
        self.autoReadyCheckEnabled = defaults.object(forKey: Keys.autoReadyCheck) as? Bool ?? false
        self.autoSwitchTabsEnabled = defaults.object(forKey: Keys.autoSwitchTabs) as? Bool ?? true
        self.favoriteBenchSoundEnabled = defaults.object(forKey: Keys.favoriteBenchSound) as? Bool ?? true
        self.customLockfilePath = defaults.string(forKey: Keys.customLockfilePath) ?? ""
        self.targetTitleId = Int64(defaults.integer(forKey: Keys.targetTitleId))
        self.targetTitleName = defaults.string(forKey: Keys.targetTitleName) ?? ""
        self.targetTitleChallengeIds = (defaults.array(forKey: Keys.targetTitleChallengeIds) as? [Int64])
            ?? (defaults.array(forKey: Keys.targetTitleChallengeIds) as? [Int])?.map(Int64.init)
            ?? []
        if let savedPremadesData = defaults.data(forKey: Keys.rememberedPremades),
           let decodedPremades = try? JSONDecoder().decode(PremadeSnapshot.self, from: savedPremadesData) {
            self.rememberedPremades = decodedPremades
        }
    }

    public func start() {
        archiveStore.load()
        loadSquadCacheFromDisk()
        syncNotchDynamicIslandVisibility()
        Task { await refreshOPGGMeta(force: false) }
        Task {
            await refreshStaticData(force: false)
        }
        startDiscoveryLoop()
    }

    // MARK: - Priority-Ordered Favorites

    public func toggleFavorite(championId: Int) {
        if let idx = favoriteChampionOrder.firstIndex(of: championId) {
            favoriteChampionOrder.remove(at: idx)
        } else {
            favoriteChampionOrder.append(championId)
        }
    }

    public func moveFavoriteUp(championId: Int) {
        guard let idx = favoriteChampionOrder.firstIndex(of: championId), idx > 0 else { return }
        favoriteChampionOrder.swapAt(idx, idx - 1)
    }

    public func moveFavoriteDown(championId: Int) {
        guard let idx = favoriteChampionOrder.firstIndex(of: championId), idx < favoriteChampionOrder.count - 1 else { return }
        favoriteChampionOrder.swapAt(idx, idx + 1)
    }

    public func favoriteRank(for championId: Int) -> Int? {
        favoriteChampionOrder.firstIndex(of: championId).map { $0 + 1 }
    }

    // MARK: - #2 Title Hunter (Pinned Target Title -> Champ Select Badge)

    public func pinTargetTitle(itemId: Int64, name: String, feedingChallengeIds: [Int64]) {
        self.targetTitleId = itemId
        self.targetTitleName = name
        self.targetTitleChallengeIds = feedingChallengeIds
        self.lastStatusBanner = "Title Hunter locked onto «\(name)» — bench champions advancing it will be highlighted."
    }

    public func clearTargetTitle() {
        self.targetTitleId = 0
        self.targetTitleName = ""
        self.targetTitleChallengeIds = []
        self.lastStatusBanner = "Target Title cleared."
    }

    public func targetTitleChallenges(for championId: Int) -> [LCUChallenge] {
        guard targetTitleId > 0, !targetTitleChallengeIds.isEmpty else { return [] }
        let targetSet = Set(targetTitleChallengeIds)
        return challenges.filter { ch in
            targetSet.contains(ch.id)
                && ch.isChampionTracked
                && !ch.isMaxTier
                && ch.isChampionEligible(championId)
                && !ch.completedChampionSet.contains(championId)
        }
    }

    private func saveFavorites() {
        UserDefaults.standard.set(favoriteChampionOrder, forKey: Keys.favorites)
    }

    public func fetchChampionSkins(championId: Int) async -> [ChampionSkinInfo] {
        await cdragon.fetchChampionSkins(championId: championId)
    }

    public func setProfileBackground(skinId: Int, skinName: String) async {
        guard isConnected else {
            self.lastStatusBanner = "Connect League Client first to change profile background."
            return
        }
        isApplyingPreset = true
        defer { isApplyingPreset = false }
        do {
            try await lcuService.setProfileBackground(skinId: skinId)
            self.lastStatusBanner = "Profile background set to \"\(skinName)\"."
        } catch {
            self.lastStatusBanner = "Failed to set background: \(error.localizedDescription)"
        }
    }

    // MARK: - Appear Offline (Chat Presence)

    public func syncChatPresenceOnConnect() async {
        guard isConnected else { return }
        if appearOfflineEnabled {
            do {
                try await lcuService.setChatAvailability(.offline)
                self.currentChatAvailability = ChatAvailability.offline.rawValue
            } catch {
                // Retry silently if chat subsystem is still initializing
            }
        } else if let me = try? await lcuService.getChatMe(), let avail = me.availability {
            self.currentChatAvailability = avail
        }
    }

    public func setAppearOffline(_ enabled: Bool) async {
        self.appearOfflineEnabled = enabled
        guard isConnected else {
            self.lastStatusBanner = enabled
                ? "Appear Offline armed — will apply automatically when League Client connects."
                : "Appear Offline disabled."
            return
        }
        let target: ChatAvailability = enabled ? .offline : .chat
        do {
            try await lcuService.setChatAvailability(target)
            self.currentChatAvailability = target.rawValue
            self.lastStatusBanner = enabled
                ? "Appear Offline ON — you now appear offline to friends."
                : "Appear Offline OFF — status restored to Online."
        } catch {
            self.lastStatusBanner = "Failed to update chat status: \(error.localizedDescription)"
        }
    }

    // MARK: - Static Data

    public func refreshStaticData(force: Bool) async {
        isRefreshingStaticData = true
        defer { isRefreshingStaticData = false }
        let bundle = await cdragon.loadCachedOrFetch(forceRefresh: force)
        self.staticData = bundle
        if isConnected {
            await mergeLiveClientAugments()
        }
        if force {
            self.lastStatusBanner = "Updated \(staticData.championsById.count) champions, \(staticData.aramBalancesByNameLower.count) ARAM balances, \(staticData.augmentsById.count) augments."
        }
    }

    // MARK: - Unified Live OP.GG Meta (Ranked Rift · Classic ARAM · ARAM: Mayhem · Arena)

    public func openMetaChampionDetail(_ championId: Int) {
        requestedMetaChampionId = championId
        requestedMetaSubTab = "CHAMPIONS"
        selectedSection = .meta
    }

    // MARK: - Global Player Lookup + Live OP.GG Multi-Mode Meta

    public func openGlobalPlayerLookup(_ query: String) {
        let trimmed = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        self.pendingPlayerLookupQuery = trimmed
        withAnimation(.easeOut(duration: 0.16)) {
            self.isShowingPlayerLookup = true
        }
    }

    public func refreshOPGGMeta(force: Bool = false) async {
        guard !isLoadingOPGGMeta else { return }
        if !force && !opggRankedEntries.isEmpty && !opggArenaChampions.isEmpty && !opggAramChampions.isEmpty && !opggMayhemChampions.isEmpty {
            return
        }
        isLoadingOPGGMeta = true
        defer { isLoadingOPGGMeta = false }

        async let rankedTask = opggMetaService.fetchRankedLaneEntries(forceRefresh: force)
        async let arenaTask = opggMetaService.fetchArenaChampions(forceRefresh: force)
        async let aramTask = opggMetaService.fetchAramChampions(forceRefresh: force)
        async let mayhemTask = opggMetaService.fetchAramMayhemChampions(forceRefresh: force)
        let (ranked, arena, aram, mayhem) = await (rankedTask, arenaTask, aramTask, mayhemTask)

        if !ranked.isEmpty { self.opggRankedEntries = ranked }
        if !arena.isEmpty { self.opggArenaChampions = arena }
        if !aram.isEmpty {
            self.opggAramChampions = aram
            self.opggAramById = Dictionary(uniqueKeysWithValues: aram.map { ($0.championId, $0) })
        }
        if !mayhem.isEmpty {
            self.opggMayhemChampions = mayhem
            self.opggMayhemById = Dictionary(uniqueKeysWithValues: mayhem.map { ($0.championId, $0) })
            if let patch = mayhem.first?.patch, !patch.isEmpty {
                self.opggMetaPatch = patch
            }
        }
        if force {
            self.lastStatusBanner = "Updated OP.GG Meta (\(opggMayhemChampions.count) Mayhem, \(opggAramChampions.count) ARAM, \(opggRankedEntries.count) Rift, \(opggArenaChampions.count) Arena)."
        }
    }

    public func loadOPGGRankedDetail(championId: Int, position: String) async -> OPGGRankedChampionDetail? {
        await opggMetaService.fetchRankedChampionDetail(championId: championId, position: position)
    }

    public func loadOPGGArenaDetail(championId: Int) async -> OPGGArenaChampionDetail? {
        await opggMetaService.fetchArenaChampionDetail(championId: championId)
    }

    public func loadOPGGAramDetail(championId: Int) async -> OPGGAramChampionDetail? {
        await opggMetaService.fetchAramChampionDetail(championId: championId)
    }

    public func loadOPGGAramMayhemDetail(championId: Int, key: String? = nil) async -> OPGGAramMayhemDetail? {
        let resolvedKey = key
            ?? opggMayhemById[championId]?.key
            ?? staticData.championsById[championId]?.alias.lowercased()
            ?? ""
        guard !resolvedKey.isEmpty else { return nil }
        return await opggMetaService.fetchAramMayhemChampionDetail(championId: championId, key: resolvedKey)
    }

    // MARK: - Private Squad League (Full SGP Pagination + Persistent Disk Cache)

    private var squadCacheURL: URL {
        let appSupport = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
            ?? FileManager.default.temporaryDirectory
        let dir = appSupport.appendingPathComponent("MayhemCompanion", isDirectory: true)
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        return dir.appendingPathComponent("squad_cache_v1.json")
    }

    private func loadSquadCacheFromDisk() {
        guard let data = try? Data(contentsOf: squadCacheURL),
              let decoded = try? JSONDecoder().decode([SquadMemberRecord].self, from: data) else {
            return
        }
        self.squadMembers = decoded
        // Ensure every cached squad member's Riot ID is remembered in squadRiotIds
        for m in decoded {
            if let me = currentSummoner?.riotIdDisplay, me.caseInsensitiveCompare(m.riotId) == .orderedSame {
                continue
            }
            if !squadRiotIds.contains(where: { $0.caseInsensitiveCompare(m.riotId) == .orderedSame }) {
                squadRiotIds.append(m.riotId)
            }
        }
        UserDefaults.standard.set(squadRiotIds, forKey: "prismatic.squadRiotIds")
    }

    private func saveSquadCacheToDisk() {
        guard let data = try? JSONEncoder().encode(squadMembers) else { return }
        try? data.write(to: squadCacheURL, options: .atomic)
    }

    public func addSquadMember(_ rawRiotId: String) {
        let trimmed = rawRiotId.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        if !squadRiotIds.contains(where: { $0.caseInsensitiveCompare(trimmed) == .orderedSame }) {
            squadRiotIds.append(trimmed)
            UserDefaults.standard.set(squadRiotIds, forKey: "prismatic.squadRiotIds")
        }
    }

    public func removeSquadMember(_ riotId: String) {
        squadRiotIds.removeAll { $0.caseInsensitiveCompare(riotId) == .orderedSame }
        squadMembers.removeAll { $0.riotId.caseInsensitiveCompare(riotId) == .orderedSame }
        UserDefaults.standard.set(squadRiotIds, forKey: "prismatic.squadRiotIds")
        saveSquadCacheToDisk()
    }

    public func cancelSquadSync() {
        squadSyncTask?.cancel()
        squadSyncTask = nil
        isSyncingSquad = false
        squadSyncStatus = nil
    }

    public func syncSquadLeague(forceRefreshAll: Bool = false) async {
        guard isConnected, !isSyncingSquad else { return }
        isSyncingSquad = true
        defer {
            isSyncingSquad = false
            squadSyncStatus = nil
        }

        var targetIds: [String] = []
        if let me = currentSummoner?.riotIdDisplay, !me.isEmpty {
            targetIds.append(me)
        }
        for rid in squadRiotIds {
            if !targetIds.contains(where: { $0.caseInsensitiveCompare(rid) == .orderedSame }) {
                targetIds.append(rid)
            }
        }

        var updatedMap = Dictionary(uniqueKeysWithValues: squadMembers.map { ($0.riotId.lowercased(), $0) })
        var fetchedCount = 0

        for (idx, rid) in targetIds.enumerated() {
            if Task.isCancelled { break }
            let key = rid.lowercased()

            // Reuse disk-cached full match history unless user explicitly requested a re-sync!
            if !forceRefreshAll, let existing = updatedMap[key], !existing.matches.isEmpty {
                continue
            }

            if let record = await fetchFullSquadMemberRecord(riotId: rid, index: idx + 1, total: targetIds.count) {
                updatedMap[record.riotId.lowercased()] = record
                updatedMap.removeValue(forKey: key)
                updatedMap[record.riotId.lowercased()] = record
                // Update canonical Riot ID casing in saved roster if needed
                if let existingIdx = squadRiotIds.firstIndex(where: { $0.caseInsensitiveCompare(rid) == .orderedSame }) {
                    squadRiotIds[existingIdx] = record.riotId
                    UserDefaults.standard.set(squadRiotIds, forKey: "prismatic.squadRiotIds")
                }
                self.squadMembers = Array(updatedMap.values)
                saveSquadCacheToDisk()
                fetchedCount += 1
            }
        }

        self.squadMembers = targetIds.compactMap { rid in
            updatedMap.values.first(where: { $0.riotId.caseInsensitiveCompare(rid) == .orderedSame })
        }
        saveSquadCacheToDisk()
        self.lastStatusBanner = fetchedCount > 0
            ? "Squad synced & cached: \(fetchedCount) member(s) updated with full match history."
            : "All squad members are already cached locally. Click Re-Sync on any player to refresh."
    }

    public func refreshSingleSquadMember(_ riotId: String) async {
        guard isConnected, !isSyncingSquad else { return }
        isSyncingSquad = true
        defer {
            isSyncingSquad = false
            squadSyncStatus = nil
        }

        if let record = await fetchFullSquadMemberRecord(riotId: riotId, index: 1, total: 1) {
            squadMembers.removeAll { $0.riotId.caseInsensitiveCompare(riotId) == .orderedSame || $0.puuid == record.puuid }
            squadMembers.append(record)
            saveSquadCacheToDisk()
            lastStatusBanner = "Updated full history for \(record.riotId) (\(record.matches.count) matches cached)."
        }
    }

    private func fetchFullSquadMemberRecord(riotId: String, index: Int, total: Int) async -> SquadMemberRecord? {
        squadSyncStatus = "Fetching full history for \(riotId) (\(index)/\(total))..."

        if let me = currentSummoner, riotId.caseInsensitiveCompare(me.riotIdDisplay) == .orderedSame {
            let myRanked = await lcuService.getRankedStats(puuid: me.puuid) ?? localRankedStats
            let myMatches: [ArchivedMatch]
            let scannedCount: Int
            if !archiveStore.matches.isEmpty {
                myMatches = archiveStore.matches
                scannedCount = archiveStore.matches.count
            } else {
                let res = await MatchArchiveService.fetchMultiModeMatchesForPlayer(
                    lcu: lcuService,
                    puuid: me.puuid,
                    maxGames: 2000,
                    onProgress: { scanned, found in
                        self.squadSyncStatus = "\(me.riotIdDisplay) (\(index)/\(total)): \(scanned) scanned · \(found) matches..."
                    }
                )
                myMatches = res.matches
                scannedCount = res.totalScanned
            }
            return SquadMemberRecord(
                riotId: me.riotIdDisplay,
                puuid: me.puuid,
                summonerLevel: me.summonerLevel ?? 0,
                soloRank: myRanked?.soloDuo?.displayRank ?? "Unranked",
                flexRank: myRanked?.flex?.displayRank ?? "Unranked",
                matches: myMatches,
                lastSyncedAt: Date(),
                totalScanned: scannedCount
            )
        }

        guard let summoner = try? await lcuService.lookupSummoner(query: riotId) else { return nil }
        let ranked = await lcuService.getRankedStats(puuid: summoner.puuid)
        let res = await MatchArchiveService.fetchMultiModeMatchesForPlayer(
            lcu: lcuService,
            puuid: summoner.puuid,
            maxGames: 2000,
            onProgress: { scanned, found in
                self.squadSyncStatus = "\(summoner.riotIdDisplay) (\(index)/\(total)): \(scanned) scanned · \(found) matches..."
            }
        )
        return SquadMemberRecord(
            riotId: summoner.riotIdDisplay,
            puuid: summoner.puuid,
            summonerLevel: summoner.summonerLevel ?? 0,
            soloRank: ranked?.soloDuo?.displayRank ?? "Unranked",
            flexRank: ranked?.flex?.displayRank ?? "Unranked",
            matches: res.matches,
            lastSyncedAt: Date(),
            totalScanned: res.totalScanned
        )
    }

    public func toggleFloatingChampSelect() {
        FloatingChampSelectController.shared.toggle(appState: self)
    }

    public func lookupPlayer(query: String) async throws -> PlayerLookupReport {
        guard isConnected else { throw LCUError.notConnected }
        let summoner = try await lcuService.lookupSummoner(query: query)
        async let rankedTask = lcuService.getRankedStats(puuid: summoner.puuid)
        async let masteryTask = lcuService.getChampionMastery(puuid: summoner.puuid)
        let fetched = await MatchArchiveService.fetchRecentAramMatchesForPlayer(
            lcu: lcuService,
            puuid: summoner.puuid,
            maxGames: 100,
            includeAllModes: true
        )

        let ranked = await rankedTask
        let masteries = await masteryTask
        let result = PlayerLookupReport(
            summoner: summoner,
            ranked: ranked,
            topMasteries: masteries,
            recentMatches: fetched.matches,
            sourceLabel: fetched.sourceLabel,
            totalScanned: fetched.totalScanned,
            reachedHistoryEnd: fetched.reachedEnd
        )
        self.inspectedPlayerReport = result
        return result
    }

    public func loadFullHistoryForPlayer(
        report: PlayerLookupReport,
        maxGames: Int = 2000,
        onProgress: @escaping @MainActor (_ updated: PlayerLookupReport, _ status: String) -> Void
    ) async -> PlayerLookupReport {
        guard isConnected else { return report }
        let fetched = await MatchArchiveService.fetchRecentAramMatchesForPlayer(
            lcu: lcuService,
            puuid: report.summoner.puuid,
            maxGames: maxGames,
            includeAllModes: true,
            onProgress: { scanned, matches, status in
                let partial = PlayerLookupReport(
                    summoner: report.summoner,
                    ranked: report.ranked,
                    topMasteries: report.topMasteries,
                    recentMatches: matches,
                    sourceLabel: report.sourceLabel,
                    totalScanned: scanned,
                    reachedHistoryEnd: false
                )
                self.inspectedPlayerReport = partial
                onProgress(partial, status)
            }
        )
        let final = PlayerLookupReport(
            summoner: report.summoner,
            ranked: report.ranked,
            topMasteries: report.topMasteries,
            recentMatches: fetched.matches,
            sourceLabel: fetched.sourceLabel,
            totalScanned: fetched.totalScanned,
            reachedHistoryEnd: fetched.reachedEnd
        )
        self.inspectedPlayerReport = final
        return final
    }

    public func mergeLiveClientAugments() async {
        guard isConnected else { return }
        let rawChunks = await lcuService.getClientAugmentsRawData()
        guard !rawChunks.isEmpty else { return }
        var merged = staticData.augmentsById
        var added = 0
        for data in rawChunks {
            for aug in CommunityDragonService.parseAnyAugmentsJSON(data) {
                if merged[aug.id] == nil { added += 1 }
                merged[aug.id] = aug
            }
        }
        if added > 0 || merged.count != staticData.augmentsById.count {
            self.staticData = StaticDataBundle(
                championsById: staticData.championsById,
                championsByNameLower: staticData.championsByNameLower,
                aramBalancesByNameLower: staticData.aramBalancesByNameLower,
                augmentsById: merged,
                titleCatalog: staticData.titleCatalog,
                lastUpdated: staticData.lastUpdated
            )
        }
    }

    // MARK: - LCU Discovery & Connection

    private func startDiscoveryLoop() {
        discoveryTask?.cancel()
        discoveryTask = Task { [weak self] in
            while !Task.isCancelled {
                guard let self else { return }
                if !self.isConnected {
                    await self.attemptConnect()
                }
                try? await Task.sleep(for: .seconds(3))
            }
        }
    }

    public func attemptConnect() async {
        let customPath = customLockfilePath
        guard let creds = await LCUDiscovery.discoverAsync(customLockfilePath: customPath.isEmpty ? nil : customPath) else {
            self.isConnected = false
            self.connectionStatusText = "Waiting for League Client..."
            return
        }

        await lcuClient.updateCredentials(creds)
        do {
            let summoner = try await lcuService.getCurrentSummoner()
            let phase = try await lcuService.getGameflowPhase()

            self.currentSummoner = summoner
            self.isConnected = true
            self.connectionStatusText = "Connected • \(summoner.riotIdDisplay)"
            self.localRankedStats = await lcuService.getRankedStats(puuid: summoner.puuid)

            // Load challenges & lobby BEFORE handling initial phase so pre-match snapshots are never empty!
            await refreshLobby()
            await refreshChallenges()
            await refreshChallengePreferencesData()
            await mergeLiveClientAugments()
            await syncChatPresenceOnConnect()
            await refreshFriends()
            await refreshChampionMastery()
            if let clientVer = await lcuService.getGameVersion() {
                self.liveClientPatchVersion = OPGGMetaService.displayPatch(clientVer)
            }
            await handlePhaseTransition(to: phase)

            await webSocket.connect(
                credentials: creds,
                onEvent: { [weak self] event in
                    Task { @MainActor [weak self] in
                        await self?.handleWebSocketEvent(event)
                    }
                },
                onDisconnect: { [weak self] in
                    Task { @MainActor [weak self] in
                        self?.handleDisconnect()
                    }
                }
            )
        } catch {
            self.isConnected = false
            self.connectionStatusText = "League Client starting..."
        }
    }

    private func handleDisconnect() {
        self.isConnected = false
        self.gameflowPhase = .unknown
        self.champSelectSession = nil
        self.liveGameSession = nil
        self.connectionStatusText = "League Client disconnected"
    }

    // MARK: - WebSocket Event Handling

    private func handleWebSocketEvent(_ event: LCUWebSocketEvent) async {
        switch event.uri {
        case "/lol-gameflow/v1/gameflow-phase":
            if let raw = String(data: event.data, encoding: .utf8) {
                let phase = GameflowPhase(rawPhase: raw)
                await handlePhaseTransition(to: phase)
            }

        case "/lol-gameflow/v1/session":
            if event.eventType != "Delete",
               let parsed = LiveGameSession.parse(
                   fromGameflowSessionData: event.data,
                   localPuuid: currentSummoner?.puuid,
                   localSummonerId: currentSummoner?.summonerId,
                   fallbackLocalChampionId: lastChampSelectChampionId
               ),
               parsed.isValid {
                let currentCount = (self.liveGameSession?.myTeamChampionIds.count ?? 0) + (self.liveGameSession?.enemyTeamChampionIds.count ?? 0)
                let nextCount = parsed.myTeamChampionIds.count + parsed.enemyTeamChampionIds.count
                if nextCount >= currentCount || self.liveGameSession == nil {
                    self.liveGameSession = parsed
                }
            }

        case "/lol-champ-select/v1/session":
            if event.eventType == "Delete" {
                self.champSelectSession = nil
                self.alertedBenchFavoritesInSession.removeAll()
            } else if let session = try? JSONDecoder().decode(ChampSelectSession.self, from: event.data) {
                updateChampSelectSession(session)
            }

        case "/lol-lobby/v2/lobby":
            if event.eventType == "Delete" {
                // Keep `rememberedPremades` intact across game load & EOG!
                self.lobbySession = nil
            } else if let lobby = try? JSONDecoder().decode(LobbySession.self, from: event.data) {
                self.lobbySession = lobby
                if let summoner = currentSummoner {
                    let premades = AutomationEngine.extractPremades(
                        from: lobby,
                        localPuuid: summoner.puuid,
                        localSummonerId: summoner.summonerId
                    )
                    updatePremades(premades, lobbyMemberCount: lobby.members.count)
                }
            }

        case "/lol-honor-v2/v1/ballot":
            if event.eventType != "Delete",
               let ballot = try? JSONDecoder().decode(HonorBallot.self, from: event.data) {
                await runPremadeOnlyAutoHonor(ballotOverride: ballot)
            }

        case "/lol-challenges/v1/challenges/local-player":
            if event.eventType != "Delete",
               let dict = try? JSONDecoder().decode([String: LCUChallenge].self, from: event.data) {
                let updated = dict.values.sorted { lhs, rhs in
                    if lhs.normalizedCategory != rhs.normalizedCategory {
                        return lhs.normalizedCategory < rhs.normalizedCategory
                    }
                    return lhs.name < rhs.name
                }
                applyUpdatedChallenges(updated)
            }

        case "/lol-matchmaking/v1/ready-check":
            if autoReadyCheckEnabled,
               let obj = try? JSONSerialization.jsonObject(with: event.data) as? [String: Any],
               let state = obj["state"] as? String,
               state == "InProgress",
               let response = obj["playerResponse"] as? String,
               response == "None" {
                try? await lcuService.acceptReadyCheck()
            }

        case "/lol-end-of-game/v1/eog-stats-block":
            if let eog = try? JSONDecoder().decode(EOGStatsBlock.self, from: event.data),
               let puuid = currentSummoner?.puuid {
                await MatchArchiveService.ingestEndOfGame(
                    lcu: lcuService,
                    eog: eog,
                    puuid: puuid,
                    premadeNames: currentPremades.names,
                    archiveStore: archiveStore
                )
            }

        case "/lol-chat/v1/me":
            if let me = try? JSONDecoder().decode(ChatMeState.self, from: event.data),
               let avail = me.availability {
                self.currentChatAvailability = avail
                // Re-enforce Appear Offline if the League Client tries to flip status back to chat/dnd
                if appearOfflineEnabled && avail != ChatAvailability.offline.rawValue {
                    try? await lcuService.setChatAvailability(.offline)
                }
            }

        default:
            break
        }
    }

    // MARK: - Phase Transitions

    private func handlePhaseTransition(to newPhase: GameflowPhase) async {
        let oldPhase = self.gameflowPhase
        self.gameflowPhase = newPhase
        if newPhase == .matchmaking {
            if queueStartDate == nil {
                queueStartDate = Date()
            }
        } else {
            queueStartDate = nil
        }
        syncNotchDynamicIslandVisibility()
        guard oldPhase != newPhase else { return }

        switch newPhase {
        case .lobby:
            liveGameSession = nil
            liveGameRetryTask?.cancel()
            didAutoSwitchForCurrentMatch = false
            FloatingChampSelectController.shared.hide()
            await refreshLobby()

        case .champSelect:
            liveGameSession = nil
            liveGameRetryTask?.cancel()
            didAutoSwitchForCurrentMatch = false
            alertedBenchFavoritesInSession.removeAll()
            manualSwapOverrideInSession = false
            lastAutoSwappedChampionId = nil
            // Refresh challenges at Champ Select start so completedIds are 100% up-to-date
            // AND we capture an exact pre-match baseline for post-game delta tracking.
            await refreshChallenges()
            capturePreMatchChallengeSnapshot(force: true)
            await refreshLobby()
            if let session = try? await lcuService.getChampSelectSession() {
                updateChampSelectSession(session)
            }
            if autoSwitchTabsEnabled {
                selectedSection = .champSelect
            }
            if autoOpenFloatingChampSelectEnabled {
                FloatingChampSelectController.shared.show(appState: self)
            } else if autoFocusOnChampSelectEnabled {
                AppDelegate.focusMainWindow()
            }

        case .gameStart, .inProgress, .reconnect:
            champSelectSession = nil
            FloatingChampSelectController.shared.hide()
            if preMatchChallengeSnapshot.isEmpty {
                await refreshChallenges()
                capturePreMatchChallengeSnapshot(force: true)
            }
            scheduleLiveGameSessionFetch()
            if autoSwitchTabsEnabled && !didAutoSwitchForCurrentMatch {
                didAutoSwitchForCurrentMatch = true
                selectedSection = .champSelect
            }

        case .waitingForStats:
            schedulePostMatchChallengeDeltaPolling()

        case .preEndOfGame:
            scheduleAutoHonorWithRetries()
            schedulePostMatchChallengeDeltaPolling()

        case .endOfGame:
            liveGameSession = nil
            liveGameRetryTask?.cancel()
            didAutoSwitchForCurrentMatch = false
            scheduleAutoHonorWithRetries()
            if let eog = try? await lcuService.getEOGStatsBlock(),
               let puuid = currentSummoner?.puuid {
                let effectiveNames = !currentPremades.names.isEmpty ? currentPremades.names : rememberedPremades.names
                await MatchArchiveService.ingestEndOfGame(
                    lcu: lcuService,
                    eog: eog,
                    puuid: puuid,
                    premadeNames: effectiveNames,
                    archiveStore: archiveStore
                )
            }
            schedulePostMatchChallengeDeltaPolling()
            await refreshChampionMastery()
            // Do NOT force-switch back to HUB on EndOfGame so the user can freely browse Archive / Meta / Challenges post-match.

        case .none:
            champSelectSession = nil
            liveGameSession = nil
            liveGameRetryTask?.cancel()
            didAutoSwitchForCurrentMatch = false
            // Clear stale premades when returning to idle client (no lobby & no match)
            clearPremadesSession()

        default:
            break
        }
    }

    private func updateChampSelectSession(_ session: ChampSelectSession) {
        self.champSelectSession = session
        if let cid = session.localPlayer?.championId, cid > 0 {
            self.lastChampSelectChampionId = cid
        }

        let benchIds = session.activeBench.map(\.championId)
        let benchSet = Set(benchIds)
        let newFavoriteArrivals = benchSet
            .intersection(favoriteChampionIds)
            .subtracting(alertedBenchFavoritesInSession)

        if !newFavoriteArrivals.isEmpty {
            alertedBenchFavoritesInSession.formUnion(newFavoriteArrivals)
            if favoriteBenchSoundEnabled {
                AutomationEngine.playFavoriteBenchAlertSound()
            }
        }

        // Priority-ordered Automatic Favorite Swap
        if autoSwapFavoritesEnabled,
           !manualSwapOverrideInSession,
           let currentChampId = session.localPlayer?.championId,
           currentChampId > 0,
           let targetChampId = AutomationEngine.selectAutoSwapTarget(
               currentChampionId: currentChampId,
               benchChampionIds: benchIds,
               favoriteOrder: favoriteChampionOrder
           ),
           targetChampId != lastAutoSwappedChampionId,
           swapInFlightChampionId == nil {
            lastAutoSwappedChampionId = targetChampId
            Task {
                await benchSwap(championId: targetChampId, isAutomatic: true)
            }
        }
    }

    // MARK: - Actions

    public func benchSwap(championId: Int, isAutomatic: Bool = false) async {
        if !isAutomatic {
            manualSwapOverrideInSession = true
        }
        swapInFlightChampionId = championId
        defer { swapInFlightChampionId = nil }
        do {
            try await lcuService.benchSwap(championId: championId)
            if isAutomatic, let name = staticData.championsById[championId]?.name {
                self.lastStatusBanner = "Auto-swapped to priority favorite: \(name)"
            }
        } catch {
            if isAutomatic {
                lastAutoSwappedChampionId = nil
            } else {
                self.lastStatusBanner = "Swap failed: \(error.localizedDescription)"
            }
        }
    }

    public func refreshLobby() async {
        guard isConnected, let summoner = currentSummoner else { return }
        if let lobby = try? await lcuService.getLobby() {
            self.lobbySession = lobby
            if autoSwitchTabsEnabled && lobby.queueId > 0 {
                let detected = AppGameMode.detect(
                    queueId: lobby.queueId,
                    gameMode: lobby.gameConfig?.gameMode,
                    mapId: lobby.gameConfig?.mapId
                )
                if detected != selectedMode {
                    withAnimation(.spring(response: 0.36, dampingFraction: 0.86)) {
                        self.selectedMode = detected
                    }
                }
            }
            let premades = AutomationEngine.extractPremades(
                from: lobby,
                localPuuid: summoner.puuid,
                localSummonerId: summoner.summonerId
            )
            updatePremades(premades, lobbyMemberCount: lobby.members.count)
        }
    }

    private func scheduleLiveGameSessionFetch() {
        liveGameRetryTask?.cancel()
        liveGameRetryTask = Task { @MainActor [weak self] in
            guard let self else { return }
            let delays: [Duration] = [.zero, .seconds(2), .seconds(5), .seconds(10), .seconds(18)]
            for delay in delays {
                if Task.isCancelled { return }
                if delay > .zero {
                    try? await Task.sleep(for: delay)
                }
                let ok = await self.refreshLiveGameSession()
                if ok,
                   let live = self.liveGameSession,
                   live.localChampionId > 0,
                   live.myTeamChampionIds.count >= 5,
                   live.enemyTeamChampionIds.count >= 5 {
                    return
                }
            }
        }
    }

    @discardableResult
    public func refreshLiveGameSession() async -> Bool {
        var best: LiveGameSession? = nil
        if isConnected,
           let data = try? await lcuService.getGameflowSessionRawData(),
           let parsed = LiveGameSession.parse(
               fromGameflowSessionData: data,
               localPuuid: currentSummoner?.puuid,
               localSummonerId: currentSummoner?.summonerId,
               fallbackLocalChampionId: lastChampSelectChampionId
           ),
           parsed.isValid {
            best = parsed
        }

        // If LCU returned incomplete teams (<5 on either side) or nil, also consult Riot official local Live Client Data API (127.0.0.1:2999)
        let lcuComplete = (best?.myTeamChampionIds.count ?? 0) >= 5 && (best?.enemyTeamChampionIds.count ?? 0) >= 5
        if !lcuComplete,
           let liveData = await lcuService.getLiveClientAllGameData(),
           let fallback = LiveGameSession.parse(
               fromLiveClientAllGameData: liveData,
               championsByNameLower: staticData.championsByNameLower
           ),
           fallback.isValid {
            let bestCount = (best?.myTeamChampionIds.count ?? 0) + (best?.enemyTeamChampionIds.count ?? 0)
            let fbCount = fallback.myTeamChampionIds.count + fallback.enemyTeamChampionIds.count
            if fbCount >= bestCount {
                best = fallback
            }
        }

        if let best {
            // Never overwrite a complete 5v5 session with a partial update
            let currentCount = (liveGameSession?.myTeamChampionIds.count ?? 0) + (liveGameSession?.enemyTeamChampionIds.count ?? 0)
            let nextCount = best.myTeamChampionIds.count + best.enemyTeamChampionIds.count
            if nextCount >= currentCount || liveGameSession == nil {
                self.liveGameSession = best
            }
            return true
        }
        return false
    }

    private func updatePremades(_ premades: PremadeSnapshot, lobbyMemberCount: Int) {
        self.currentPremades = premades
        // Only overwrite persisted rememberedPremades when we actually have a live lobby:
        // - If there are premades, persist them so they survive lobby teardown during InProgress/EOG.
        // - If user is explicitly alone in a 1-person lobby, clear rememberedPremades so solo matches never honor anyone.
        if !premades.isEmpty || lobbyMemberCount == 1 {
            self.rememberedPremades = premades
            if let encoded = try? JSONEncoder().encode(premades) {
                UserDefaults.standard.set(encoded, forKey: Keys.rememberedPremades)
            }
        }
    }

    private func clearPremadesSession() {
        self.currentPremades = .empty
        self.rememberedPremades = .empty
        UserDefaults.standard.removeObject(forKey: Keys.rememberedPremades)
    }

    public var effectivePremades: PremadeSnapshot {
        !currentPremades.isEmpty ? currentPremades : rememberedPremades
    }

    /// Premades visible in the live top-right UI indicator: never stays lit when disconnected, idle (`.none`), or solo.
    public var activeSessionPremades: PremadeSnapshot {
        guard isConnected else { return .empty }
        if !currentPremades.isEmpty { return currentPremades }
        switch gameflowPhase {
        case .matchmaking, .readyCheck, .champSelect, .gameStart, .inProgress, .reconnect, .waitingForStats, .preEndOfGame, .endOfGame:
            return rememberedPremades
        default:
            return .empty
        }
    }

    private func capturePreMatchChallengeSnapshot(force: Bool = false) {
        guard !challenges.isEmpty else { return }
        if force || preMatchChallengeSnapshot.isEmpty {
            preMatchChallengeSnapshot = Dictionary(uniqueKeysWithValues: challenges.map { ($0.id, $0) })
        }
    }

    private func applyUpdatedChallenges(_ updated: [LCUChallenge]) {
        self.challenges = updated
        if preMatchChallengeSnapshot.isEmpty {
            capturePreMatchChallengeSnapshot(force: true)
            return
        }
        let deltas = LCUChallenge.computeProgressDeltas(before: preMatchChallengeSnapshot, after: updated)
        if !deltas.isEmpty {
            self.lastMatchChallengeDeltas = deltas
            self.lastMatchChallengeUpdatedAt = Date()
        }
    }

    private func schedulePostMatchChallengeDeltaPolling() {
        challengeDeltaTask?.cancel()
        challengeDeltaTask = Task { @MainActor [weak self] in
            guard let self else { return }
            let delays: [Duration] = [.zero, .seconds(3), .seconds(7), .seconds(14)]
            for delay in delays {
                if Task.isCancelled { return }
                if delay > .zero {
                    try? await Task.sleep(for: delay)
                }
                let found = await self.refreshChallengesAndComputeDelta()
                if found { return }
            }
        }
    }

    @discardableResult
    public func refreshChallengesAndComputeDelta() async -> Bool {
        let baseline = preMatchChallengeSnapshot
        await refreshChallenges()
        guard !baseline.isEmpty else { return false }
        let deltas = LCUChallenge.computeProgressDeltas(before: baseline, after: challenges)
        if !deltas.isEmpty {
            self.lastMatchChallengeDeltas = deltas
            self.lastMatchChallengeUpdatedAt = Date()
            return true
        }
        return false
    }

    public func refreshChallenges() async {
        guard isConnected else { return }
        isLoadingChallenges = true
        defer { isLoadingChallenges = false }
        if let list = try? await lcuService.getLocalPlayerChallenges() {
            self.challenges = list
            if preMatchChallengeSnapshot.isEmpty {
                capturePreMatchChallengeSnapshot(force: true)
            }
        }
    }

    public func refreshChallengePreferencesData() async {
        guard isConnected else { return }
        async let summaryTask = try? lcuService.getChallengePlayerSummary()
        async let allTitlesTask = try? lcuService.getAllTitles()
        async let unlockedTitlesTask = try? lcuService.getUnlockedTitles()
        if let summary = await summaryTask {
            self.challengeSummary = summary
        }
        if let allTitles = await allTitlesTask, !allTitles.isEmpty {
            self.allClientTitles = allTitles
        }
        if let titles = await unlockedTitlesTask {
            self.unlockedTitles = titles
        }
    }

    public func applyChallengePreset(
        challengeIds: [Int64],
        titleId: String,
        bannerAccent: String? = nil,
        presetName: String? = nil
    ) async {
        guard isConnected else {
            self.lastStatusBanner = "Connect to League Client first to apply profile presets."
            return
        }
        isApplyingPreset = true
        defer { isApplyingPreset = false }

        let effectiveBanner = (bannerAccent?.isEmpty == false ? bannerAccent : nil)
            ?? challengeSummary?.bannerId
            ?? ""
        let req = UpdateChallengePreferencesRequest(
            bannerAccent: effectiveBanner,
            title: titleId,
            challengeIds: challengeIds
        )
        do {
            try await lcuService.updateChallengePreferences(req)
            await refreshChallengePreferencesData()
            if let presetName {
                self.lastStatusBanner = "Applied preset \"\(presetName)\" to League Client."
            } else {
                self.lastStatusBanner = "Updated Challenge tokens & title."
            }
        } catch {
            self.lastStatusBanner = "Failed to update preferences: \(error.localizedDescription)"
        }
    }

    public func clearAllChallengeTokensAndTitle() async {
        await applyChallengePreset(
            challengeIds: [],
            titleId: "",
            bannerAccent: challengeSummary?.bannerId ?? "",
            presetName: "Cleared (Empty Tokens & Title)"
        )
    }

    public func refreshFriends() async {
        guard isConnected else { return }
        if let list = try? await lcuService.getFriends() {
            self.friends = list
        }
    }

    public func refreshChampionMastery() async {
        guard isConnected, let summonerId = currentSummoner?.summonerId else { return }
        let list = await lcuService.getLocalPlayerChampionMastery(summonerId: summonerId)
        if !list.isEmpty {
            self.championMasteryById = Dictionary(
                list.map { ($0.championId, $0) },
                uniquingKeysWith: { first, _ in first }
            )
        }
    }

    public func syncHistoryFromClient() async {
        guard isConnected, let puuid = currentSummoner?.puuid else {
            self.lastStatusBanner = "Connect to League Client first to sync history."
            return
        }
        syncHistoryTask?.cancel()
        isSyncingHistory = true
        syncProgressText = "Starting full SGP history sync..."

        let task = Task { @MainActor [weak self] in
            guard let self else { return }
            defer {
                self.isSyncingHistory = false
                self.syncProgressText = nil
                self.syncHistoryTask = nil
            }
            await self.refreshFriends()
            do {
                let result = try await MatchArchiveService.syncHistoricalMatches(
                    lcu: self.lcuService,
                    puuid: puuid,
                    archiveStore: self.archiveStore,
                    maxGames: 5000,
                    onProgress: { [weak self] msg in
                        self?.syncProgressText = msg
                    }
                )
                self.lastStatusBanner = "\(result.sourceLabel): Scanned \(result.scannedCount) matches • \(result.importedCount) new (\(result.mayhemCount) Mayhem) • \(result.enrichedCount) enriched."
            } catch {
                self.lastStatusBanner = "Sync failed: \(error.localizedDescription)"
            }
        }
        self.syncHistoryTask = task
        await task.value
    }

    public func cancelHistorySync() {
        syncHistoryTask?.cancel()
        self.lastStatusBanner = "Sync stopped — all matches fetched so far were saved."
    }

    private func scheduleAutoHonorWithRetries() {
        guard autoHonorPremadesEnabled else { return }
        honorRetryTask?.cancel()
        honorRetryTask = Task { @MainActor [weak self] in
            guard let self else { return }
            let delays: [Duration] = [.zero, .seconds(1), .seconds(2), .seconds(4), .seconds(7), .seconds(12)]
            for delay in delays {
                if Task.isCancelled { return }
                if delay > .zero {
                    try? await Task.sleep(for: delay)
                }
                let done = await self.runPremadeOnlyAutoHonor(ballotOverride: nil)
                if done { return }
            }
        }
    }

    @discardableResult
    private func runPremadeOnlyAutoHonor(ballotOverride: HonorBallot? = nil) async -> Bool {
        guard autoHonorPremadesEnabled else { return true }
        let party = effectivePremades
        guard !party.isEmpty else {
            self.lastHonorMessage = "Solo match — Auto Honor skipped."
            return true
        }

        let ballot: HonorBallot
        if let ballotOverride {
            ballot = ballotOverride
        } else if let fetched = try? await lcuService.getHonorBallot() {
            ballot = fetched
        } else {
            return false // Ballot not ready yet — allow retry
        }

        guard !ballot.allEligible.isEmpty else { return false }
        if ballot.gameId > 0, honoredGameIds.contains(ballot.gameId) { return true }

        let targets = AutomationEngine.selectPremadeHonorTargets(
            ballot: ballot,
            premades: party,
            lastHonoredPuuid: lastHonoredPuuid
        )
        guard !targets.isEmpty else {
            if !ballot.alreadyHonoredPuuids.isEmpty {
                if ballot.gameId > 0 { honoredGameIds.insert(ballot.gameId) }
                return true
            }
            self.lastHonorMessage = "No premade teammate eligible on honor ballot."
            return true
        }

        var honoredNames: [String] = []
        var lastError: Error?

        // Build ordered category preference list starting with user's configured autoHonorCategory
        let preferredCategories: [HonorCategory] = {
            var cats: [HonorCategory] = [autoHonorCategory]
            for c in [HonorCategory.heart, .cool, .shotcaller] where !cats.contains(c) {
                cats.append(c)
            }
            return cats
        }()

        for target in targets {
            let displayName = target.summonerName ?? target.championName ?? "Premade"
            var succeeded = false

            // 1) Primary: Live LCU Honor endpoint (`POST /lol-honor-v2/v1/honor-player`)
            for cat in preferredCategories {
                let req = HonorPlayerRequest(
                    gameId: ballot.gameId,
                    honorCategory: cat,
                    summonerId: target.summonerId,
                    puuid: target.puuid
                )
                do {
                    try await lcuService.honorPlayer(req)
                    succeeded = true
                    break
                } catch {
                    lastError = error
                }
            }

            // 2) Fallback: Ceremony V3 endpoint (`POST /lol-honor/v1/honor`)
            if !succeeded, let puuid = target.puuid, !puuid.isEmpty {
                for cat in preferredCategories {
                    do {
                        try await lcuService.honorPlayerV3(HonorPlayerV3Request(recipientPuuid: puuid, honorType: cat.rawValue))
                        succeeded = true
                        break
                    } catch {
                        lastError = error
                    }
                }
            }

            if succeeded {
                honoredNames.append(displayName)
                if let p = target.puuid, !p.isEmpty {
                    lastHonoredPuuid = p
                }
            }
        }

        if !honoredNames.isEmpty {
            if ballot.gameId > 0 { honoredGameIds.insert(ballot.gameId) }
            if honoredNames.count == 1 {
                self.lastHonorMessage = "Auto-honored premade: \(honoredNames[0])"
            } else {
                self.lastHonorMessage = "Auto-honored \(honoredNames.count) premades: \(honoredNames.joined(separator: ", "))"
            }
            return true
        } else {
            self.lastHonorMessage = "Auto Honor failed: \(lastError?.localizedDescription ?? "Unknown error")"
            return false
        }
    }
}
