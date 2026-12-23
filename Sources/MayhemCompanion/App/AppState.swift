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
    public var selectedMode: AppGameMode = .aram {
        didSet { ThemeState.shared.mode = selectedMode }
    }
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
        inspectionGeneration &+= 1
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

    /// Recovers frozen/laggy League Client UI on macOS without logging out or breaking party.
    public func restartClientUX() async {
        guard isConnected else { return }
        do {
            try await lcuService.restartClientUX()
            lastStatusBanner = "The League client is restarting."
        } catch {
            lastStatusBanner = "The client could not be restarted: \(error.localizedDescription)"
        }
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
        case .unknown:
            // The client is gone. It may have closed itself for the match.
            return gameWatch.isRunning || liveGameSession != nil
        default:
            return gameWatch.isRunning
        }
    }

    private let gameWatch = GameWatch()

    public func syncNotchDynamicIslandVisibility() {
        MatchRest.shared.follow(isPlaying: isInActiveGameplay)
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
    public var requestedArchiveSubTab: String? = nil
    /// The match shown over the page.
    public var openedMatch: ArchivedMatch? = nil
    /// The match whose end is being told.
    public var finale: ArchivedMatch? = nil
    var lastToldGameId: Int64 = 0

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
    public let benchDecisionStore: BenchDecisionStore
    private let webSocket = LCUWebSocketClient()
    private let cdragon = CommunityDragonService()

    private var discoveryTask: Task<Void, Never>?
    private var syncHistoryTask: Task<Void, Never>?
    private var honorRetryTask: Task<Void, Never>?
    private var challengeDeltaTask: Task<Void, Never>?
    private var liveGameRetryTask: Task<Void, Never>?
    private var wsConsumerTask: Task<Void, Never>?
    private var wsEventContinuation: AsyncStream<LCUWebSocketEvent>.Continuation?
    private var didStart: Bool = false
    private var isAttemptingConnect: Bool = false
    private var lastConnectedPuuid: String?
    private var inspectionGeneration: Int = 0
    private var lastChampSelectChampionId: Int = 0
    private var didAutoSwitchForCurrentMatch: Bool = false
    private var preMatchChallengeSnapshot: [Int64: LCUChallenge] = [:]
    private var alertedBenchFavoritesInSession: Set<Int> = []
    private var manualSwapOverrideInSession: Bool = false
    private var lastAutoSwappedChampionId: Int?
    private var lastHonoredPuuid: String?
    private var honoredGameIds: Set<Int64> = []

    @ObservationIgnored
    private let analyticsCache = AnalyticsCacheBox()

    private final class AnalyticsCacheBox {
        var snapshots: [String: ArchiveAnalyticsSnapshot] = [:]
        var snapshotOrder: [String] = []
        var rankedProfiles: [String: MayhemRankedProfile] = [:]
        var rankedOrder: [String] = []
        var compCoverageKey: String = ""
        var compCoverageValue: DraftCompCoverage?
        var benchFixesKey: String = ""
        var benchFixesValue: [Int: BenchFixRecommendation] = [:]
        var counterAdviceKey: String = ""
        var counterAdviceValue: [LiveCounterAdvice] = []
    }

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

    public init(benchDecisionStore: BenchDecisionStore? = nil) {
        self.lcuService = LCUService(client: lcuClient)
        self.benchDecisionStore = benchDecisionStore ?? BenchDecisionStore()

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
        guard !didStart else { return }
        didStart = true
        archiveStore.load()
        benchDecisionStore.load()
        loadSquadCacheFromDisk()
        gameWatch.start { [weak self] in self?.syncNotchDynamicIslandVisibility() }
        syncNotchDynamicIslandVisibility()
        SkinArtStore.shared.trim()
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

    public func moveFavorite(championId: Int, toTargetChampionId targetId: Int) {
        guard championId != targetId,
              let fromIdx = favoriteChampionOrder.firstIndex(of: championId),
              let toIdx = favoriteChampionOrder.firstIndex(of: targetId) else { return }
        var updated = favoriteChampionOrder
        let moved = updated.remove(at: fromIdx)
        updated.insert(moved, at: toIdx)
        favoriteChampionOrder = updated
    }

    public func favoriteRank(for championId: Int) -> Int? {
        favoriteChampionOrder.firstIndex(of: championId).map { $0 + 1 }
    }

    // MARK: - #2 Title Hunter (Pinned Target Title -> Champ Select Badge)

    public func pinTargetTitle(itemId: Int64, name: String, feedingChallengeIds: [Int64]) {
        self.targetTitleId = itemId
        self.targetTitleName = name
        self.targetTitleChallengeIds = feedingChallengeIds
        self.lastStatusBanner = "\(name) is your goal now. Champions on the bench that bring it closer are marked."
    }

    public func clearTargetTitle() {
        self.targetTitleId = 0
        self.targetTitleName = ""
        self.targetTitleChallengeIds = []
        self.lastStatusBanner = "You are not working on a title any more."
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
            self.lastStatusBanner = "Open the League client to change your profile background."
            return
        }
        isApplyingPreset = true
        defer { isApplyingPreset = false }
        do {
            try await lcuService.setProfileBackground(skinId: skinId)
            self.lastStatusBanner = "\(skinName) is now behind your profile."
        } catch {
            self.lastStatusBanner = "The background could not be changed: \(error.localizedDescription)"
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
                ? "You will appear offline as soon as the client starts."
                : "Your friends will see you online."
            return
        }
        let target: ChatAvailability = enabled ? .offline : .chat
        do {
            try await lcuService.setChatAvailability(target)
            self.currentChatAvailability = target.rawValue
            self.lastStatusBanner = enabled
                ? "Your friends now see you as offline."
                : "Your friends see you online again."
        } catch {
            self.lastStatusBanner = "Your status could not be changed: \(error.localizedDescription)"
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
            self.lastStatusBanner = "Champions, augments and ARAM changes are up to date."
        }
    }

    // MARK: - Unified Live OP.GG Meta (Ranked Rift · Classic ARAM · ARAM: Mayhem · Arena)

    public func abilityIcons(for championId: Int) async -> [URL] { await cdragon.fetchAbilityIcons(championId: championId) }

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
        withAnimation(AppTheme.skin.turnTiming) { self.isShowingPlayerLookup = true }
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
            self.lastStatusBanner = "The tier lists are up to date."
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
        let url = squadCacheURL
        Task.detached(priority: .utility) {
            try? data.write(to: url, options: .atomic)
        }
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

        let task = Task { @MainActor [weak self] in
            guard let self else { return }
            defer {
                self.isSyncingSquad = false
                self.squadSyncStatus = nil
                self.squadSyncTask = nil
            }

            var targetIds: [String] = []
            if let me = self.currentSummoner?.riotIdDisplay, !me.isEmpty {
                targetIds.append(me)
            }
            for rid in self.squadRiotIds {
                if !targetIds.contains(where: { $0.caseInsensitiveCompare(rid) == .orderedSame }) {
                    targetIds.append(rid)
                }
            }

            var updatedMap = Dictionary(uniqueKeysWithValues: self.squadMembers.map { ($0.riotId.lowercased(), $0) })
            var fetchedCount = 0

            for (idx, rid) in targetIds.enumerated() {
                if Task.isCancelled { break }
                let key = rid.lowercased()

                // Reuse disk-cached full match history unless user explicitly requested a re-sync!
                if !forceRefreshAll, let existing = updatedMap[key], !existing.matches.isEmpty {
                    continue
                }

                if let record = await self.fetchFullSquadMemberRecord(riotId: rid, index: idx + 1, total: targetIds.count) {
                    if Task.isCancelled { break }
                    updatedMap.removeValue(forKey: key)
                    updatedMap[record.riotId.lowercased()] = record
                    // Update canonical Riot ID casing in saved roster if needed
                    if let existingIdx = self.squadRiotIds.firstIndex(where: { $0.caseInsensitiveCompare(rid) == .orderedSame }) {
                        self.squadRiotIds[existingIdx] = record.riotId
                        UserDefaults.standard.set(self.squadRiotIds, forKey: "prismatic.squadRiotIds")
                    }
                    self.squadMembers = Array(updatedMap.values)
                    self.saveSquadCacheToDisk()
                    fetchedCount += 1
                }
            }

            guard !Task.isCancelled else { return }
            self.squadMembers = targetIds.compactMap { rid in
                updatedMap.values.first(where: { $0.riotId.caseInsensitiveCompare(rid) == .orderedSame })
            }
            self.saveSquadCacheToDisk()
            self.lastStatusBanner = fetchedCount > 0
                ? "Read the games of \(fetchedCount) \(fetchedCount == 1 ? "player" : "players")."
                : "Everybody's games are already here."
        }
        self.squadSyncTask = task
        await task.value
    }

    public func refreshSingleSquadMember(_ riotId: String) async {
        guard isConnected, !isSyncingSquad else { return }
        isSyncingSquad = true

        let task = Task { @MainActor [weak self] in
            guard let self else { return }
            defer {
                self.isSyncingSquad = false
                self.squadSyncStatus = nil
                self.squadSyncTask = nil
            }

            if let record = await self.fetchFullSquadMemberRecord(riotId: riotId, index: 1, total: 1),
               !Task.isCancelled {
                self.squadMembers.removeAll { $0.riotId.caseInsensitiveCompare(riotId) == .orderedSame || $0.puuid == record.puuid }
                self.squadMembers.append(record)
                self.saveSquadCacheToDisk()
                self.lastStatusBanner = "Read \(record.matches.count.formatted()) games of \(record.riotId)."
            }
        }
        self.squadSyncTask = task
        await task.value
    }

    private func fetchFullSquadMemberRecord(riotId: String, index: Int, total: Int) async -> SquadMemberRecord? {
        squadSyncStatus = total > 1 ? "Reading the games of \(riotId), player \(index) of \(total)" : "Reading the games of \(riotId)"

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
                    maxGames: .max,
                    onProgress: { scanned, found in
                        self.squadSyncStatus = "\(me.riotIdDisplay): \(scanned.formatted()) games read, \(found.formatted()) kept"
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
            maxGames: .max,
            onProgress: { scanned, found in
                self.squadSyncStatus = "\(summoner.riotIdDisplay): \(scanned.formatted()) games read, \(found.formatted()) kept"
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
        inspectionGeneration &+= 1
        let gen = inspectionGeneration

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
        if inspectionGeneration == gen {
            self.inspectedPlayerReport = result
        }
        return result
    }

    public func loadFullHistoryForPlayer(
        report: PlayerLookupReport,
        maxGames: Int = .max,
        onProgress: @escaping @MainActor (_ updated: PlayerLookupReport, _ status: String) -> Void
    ) async -> PlayerLookupReport {
        guard isConnected else { return report }
        let gen = inspectionGeneration
        let fetched = await MatchArchiveService.fetchRecentAramMatchesForPlayer(
            lcu: lcuService,
            puuid: report.summoner.puuid,
            maxGames: maxGames,
            includeAllModes: true,
            onProgress: { [weak self] scanned, matches, status in
                guard let self, self.inspectionGeneration == gen else { return }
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
        if self.inspectionGeneration == gen {
            self.inspectedPlayerReport = final
        }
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
                // Looking for the client starts other programs, so it happens less often next to a running game.
                try? await Task.sleep(for: .seconds(MatchRest.shared.isActive && !self.isConnected ? 15 : 3))
            }
        }
    }

    public func attemptConnect() async {
        guard !isAttemptingConnect else { return }
        isAttemptingConnect = true
        defer { isAttemptingConnect = false }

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

            if let prevPuuid = lastConnectedPuuid, prevPuuid != summoner.puuid {
                preMatchChallengeSnapshot.removeAll()
                lastMatchChallengeDeltas.removeAll()
                lastMatchChallengeUpdatedAt = nil
                honoredGameIds.removeAll()
                lastHonoredPuuid = nil
                lastAutoSwappedChampionId = nil
                championMasteryById.removeAll()
            }
            lastConnectedPuuid = summoner.puuid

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

            startWebSocketEventConsumer()
            let continuation = wsEventContinuation
            await webSocket.connect(
                credentials: creds,
                onEvent: { event in
                    continuation?.yield(event)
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

    private func startWebSocketEventConsumer() {
        wsConsumerTask?.cancel()
        wsEventContinuation?.finish()

        let (stream, continuation) = AsyncStream.makeStream(of: LCUWebSocketEvent.self)
        self.wsEventContinuation = continuation
        self.wsConsumerTask = Task { @MainActor [weak self] in
            for await event in stream {
                guard !Task.isCancelled, let self else { break }
                await self.handleWebSocketEvent(event)
            }
        }
    }

    private func handleDisconnect() {
        wsConsumerTask?.cancel()
        wsConsumerTask = nil
        wsEventContinuation?.finish()
        wsEventContinuation = nil

        liveGameRetryTask?.cancel()
        liveGameRetryTask = nil
        honorRetryTask?.cancel()
        honorRetryTask = nil
        challengeDeltaTask?.cancel()
        challengeDeltaTask = nil

        self.isConnected = false
        self.gameflowPhase = .unknown
        self.queueStartDate = nil
        self.lobbySession = nil
        self.champSelectSession = nil
        self.liveGameSession = nil
        self.swapInFlightChampionId = nil
        self.lastAutoSwappedChampionId = nil
        self.manualSwapOverrideInSession = false
        self.alertedBenchFavoritesInSession.removeAll()
        self.connectionStatusText = "League Client disconnected"
        FloatingChampSelectController.shared.hide()
        syncNotchDynamicIslandVisibility()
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
            attachLiveGameToBenchDecision(event.data)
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
                    premadeNames: effectivePremades.names,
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
        recordBenchDecision(for: newPhase)

        if [.readyCheck, .champSelect, .gameStart, .inProgress].contains(newPhase) { finale = nil }
        if newPhase == .readyCheck { Soundscape.shared.play(.found) }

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
                let known = Set(archiveStore.matches.prefix(40).map(\.gameId))
                await MatchArchiveService.ingestEndOfGame(
                    lcu: lcuService,
                    eog: eog,
                    puuid: puuid,
                    premadeNames: effectiveNames,
                    archiveStore: archiveStore
                )
                // A match that was here before has been told before.
                tellResult(of: archiveStore.matches.first.flatMap { known.contains($0.gameId) ? nil : $0 })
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

    // MARK: - Bench Decision Log

    private func recordBenchDecision(for phase: GameflowPhase) {
        switch phase {
        case .gameStart, .inProgress, .reconnect:
            benchDecisionStore.commitDraft(
                accountPuuid: currentSummoner?.puuid ?? "",
                queueId: lobbySession?.queueId ?? 0,
                gameMode: lobbySession?.gameConfig?.gameMode ?? ""
            )
        case .none, .lobby, .matchmaking, .readyCheck:
            benchDecisionStore.discardDraft()
        default:
            break
        }
    }

    private func attachLiveGameToBenchDecision(_ data: Data) {
        guard let gameId = BenchDecisionEngine.gameId(fromGameflowSessionData: data) else { return }
        let live = LiveGameSession.parse(
            fromGameflowSessionData: data,
            localPuuid: currentSummoner?.puuid,
            localSummonerId: currentSummoner?.summonerId
        )
        benchDecisionStore.attachLiveGame(gameId: gameId, queueId: live?.queueId ?? 0, gameMode: live?.gameMode ?? "")
    }

    /// The connected account's log, or the most recently logged account's while the client is closed.
    public var activeBenchDecisions: [BenchDecision] {
        let all = benchDecisionStore.decisions
        guard let puuid = currentSummoner?.puuid ?? all.last?.accountPuuid else { return [] }
        return all.filter { $0.accountPuuid == puuid }
    }

    private func updateChampSelectSession(_ session: ChampSelectSession) {
        self.champSelectSession = session
        if !isInActiveGameplay {
            benchDecisionStore.observe(session)
        }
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
                if Soundscape.shared.volume == .off { AutomationEngine.playFavoriteBenchAlertSound() } else { Soundscape.shared.play(.bench) }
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

    /// True after a swap by hand: auto-swap leaves the rest of this champ select alone.
    public var isAutoSwapPaused: Bool { manualSwapOverrideInSession }

    /// Stay on the champion in hand until this champ select is over.
    public func keepCurrentChampion() { manualSwapOverrideInSession = true }

    public func benchSwap(championId: Int, isAutomatic: Bool = false) async {
        if !isAutomatic {
            manualSwapOverrideInSession = true
        }
        swapInFlightChampionId = championId
        defer { swapInFlightChampionId = nil }
        do {
            try await lcuService.benchSwap(championId: championId)
            Soundscape.shared.play(.swap)
            if isAutomatic, let name = staticData.championsById[championId]?.name {
                self.lastStatusBanner = "Took \(name) from the bench for you."
            }
        } catch {
            if isAutomatic {
                lastAutoSwappedChampionId = nil
            } else {
                self.lastStatusBanner = "The swap did not work: \(error.localizedDescription)"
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
                    withAnimation(AppTheme.skin.turnTiming) { self.selectedMode = detected }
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
           let data = try? await lcuService.getGameflowSessionRawData() {
            attachLiveGameToBenchDecision(data)
            if let parsed = LiveGameSession.parse(
                fromGameflowSessionData: data,
                localPuuid: currentSummoner?.puuid,
                localSummonerId: currentSummoner?.summonerId,
                fallbackLocalChampionId: lastChampSelectChampionId
            ), parsed.isValid {
                best = parsed
            }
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
            self.lastStatusBanner = "Open the League client to change your profile."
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
                self.lastStatusBanner = "\(presetName) is on your profile now."
            } else {
                self.lastStatusBanner = "Your tokens and title are saved."
            }
        } catch {
            self.lastStatusBanner = "Your profile could not be saved: \(error.localizedDescription)"
        }
    }

    public func clearAllChallengeTokensAndTitle() async {
        await applyChallengePreset(
            challengeIds: [],
            titleId: "",
            bannerAccent: challengeSummary?.bannerId ?? "",
            presetName: "An empty profile"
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
            self.lastStatusBanner = "Open the League client to fetch your matches."
            return
        }
        syncHistoryTask?.cancel()
        isSyncingHistory = true
        syncProgressText = "Asking for your matches"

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
                    maxGames: .max,
                    onProgress: { [weak self] msg in
                        self?.syncProgressText = msg
                    }
                )
                self.lastStatusBanner = result.importedCount == 0 ? "No new matches. All \(result.scannedCount.formatted()) were already here." : "\(result.importedCount.formatted()) new \(result.importedCount == 1 ? "match" : "matches") out of \(result.scannedCount.formatted())."
            } catch {
                self.lastStatusBanner = "The matches could not be fetched: \(error.localizedDescription)"
            }
        }
        self.syncHistoryTask = task
        await task.value
    }

    public func cancelHistorySync() {
        syncHistoryTask?.cancel()
        self.lastStatusBanner = "Stopped. The matches fetched so far are saved."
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
            self.lastHonorMessage = "you played without a party, so nobody was honored."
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
            self.lastHonorMessage = "nobody from your party could be honored."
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
                self.lastHonorMessage = "\(honoredNames[0]) got your vote."
            } else {
                self.lastHonorMessage = "\(honoredNames.formatted(.list(type: .and).locale(InterfaceLocale.current))) got your vote."
            }
            return true
        } else {
            self.lastHonorMessage = "the client did not take the vote. \(lastError?.localizedDescription ?? "")".trimmingCharacters(in: .whitespaces)
            return false
        }
    }

    // MARK: - Memoized Archive Analytics Snapshots

    private func archiveFingerprint(for matches: [ArchivedMatch], filterKey: String) -> String {
        let inspectedPuuid = inspectedPlayerReport?.summoner.puuid ?? "local"
        let storeRev = inspectedPlayerReport == nil ? archiveStore.revision : 0
        let firstId = matches.first?.gameId ?? 0
        let lastId = matches.last?.gameId ?? 0
        return "\(filterKey)|\(inspectedPuuid)|r\(storeRev)|c\(matches.count)|f\(firstId)|l\(lastId)"
    }

    public func analyticsSnapshot(for matches: [ArchivedMatch], filterKey: String = "default") -> ArchiveAnalyticsSnapshot {
        let key = archiveFingerprint(for: matches, filterKey: filterKey)
        if let hit = analyticsCache.snapshots[key] {
            return hit
        }

        let overview = MatchArchiveService.computeOverviewMetrics(matches)
        let tilt = MatchArchiveService.computeSessionTiltMetrics(matches)
        let sessions = MatchArchiveService.computeGamingSessions(matches)
        let champs = MatchArchiveService.aggregateByChampion(matches)
        let champMap = Dictionary(champs.map { ($0.championId, $0) }, uniquingKeysWith: { first, _ in first })
        let lobbyMeta = MatchArchiveService.aggregateLobbyMetaChampions(matches, minGames: 3)
        let lobbyMap = Dictionary(lobbyMeta.map { ($0.championId, $0) }, uniquingKeysWith: { first, _ in first })

        let snapshot = ArchiveAnalyticsSnapshot(
            fingerprint: key,
            overview: overview,
            sessionTilt: tilt,
            sessions: sessions,
            championStats: champs,
            championStatsById: champMap,
            lobbyMetaChampions: lobbyMeta,
            lobbyMetaById: lobbyMap
        )

        analyticsCache.snapshots[key] = snapshot
        analyticsCache.snapshotOrder.removeAll { $0 == key }
        analyticsCache.snapshotOrder.append(key)
        if analyticsCache.snapshotOrder.count > 12, let oldest = analyticsCache.snapshotOrder.first {
            analyticsCache.snapshotOrder.removeFirst()
            analyticsCache.snapshots.removeValue(forKey: oldest)
        }
        return snapshot
    }

    public func analyticsSnapshot(forMode mode: AppGameMode? = nil, mayhemOnly: Bool = false) -> ArchiveAnalyticsSnapshot {
        let base = activeArchiveMatches
        let filtered: [ArchivedMatch]
        let filterKey: String
        if let mode {
            if mode == .aram && mayhemOnly {
                filtered = base.filter { $0.isAramMode && $0.isMayhem }
                filterKey = "mode_\(mode.rawValue)_mayhem"
            } else {
                filtered = base.filter { $0.appMode == mode }
                filterKey = "mode_\(mode.rawValue)"
            }
        } else if mayhemOnly {
            filtered = base.filter(\.isMayhem)
            filterKey = "all_mayhem"
        } else {
            filtered = base
            filterKey = "all"
        }
        return analyticsSnapshot(for: filtered, filterKey: filterKey)
    }

    public func mayhemRankedProfile(for matches: [ArchivedMatch]) -> MayhemRankedProfile {
        let key = "\(archiveFingerprint(for: matches, filterKey: "ranked"))|c\(staticData.championsById.count)|o\(opggAramById.count)"
        if let hit = analyticsCache.rankedProfiles[key] {
            return hit
        }
        let profile = MayhemRankedEngine.evaluate(
            matches: matches,
            championsById: staticData.championsById,
            opggAramById: opggAramById
        )
        analyticsCache.rankedProfiles[key] = profile
        analyticsCache.rankedOrder.removeAll { $0 == key }
        analyticsCache.rankedOrder.append(key)
        if analyticsCache.rankedOrder.count > 8, let oldest = analyticsCache.rankedOrder.first {
            analyticsCache.rankedOrder.removeFirst()
            analyticsCache.rankedProfiles.removeValue(forKey: oldest)
        }
        return profile
    }

    public var cachedOverviewMetrics: ArchiveOverviewMetrics {
        analyticsSnapshot(for: activeArchiveMatches, filterKey: "active").overview
    }

    public var cachedSessionTiltMetrics: SessionTiltMetrics {
        analyticsSnapshot(for: activeArchiveMatches, filterKey: "active").sessionTilt
    }

    public var cachedGamingSessions: [GamingSession] {
        analyticsSnapshot(for: activeArchiveMatches, filterKey: "active").sessions
    }

    public var cachedChampionStats: [ChampionArchiveStat] {
        analyticsSnapshot(for: activeArchiveMatches, filterKey: "active").championStats
    }

    public var cachedChampionStatsById: [Int: ChampionArchiveStat] {
        analyticsSnapshot(for: activeArchiveMatches, filterKey: "active").championStatsById
    }

    @ObservationIgnored private var arenaAugmentsSeen: (count: Int, latest: Int64, ids: Set<Int>) = (-1, 0, [])

    /// The Arena's own augments and those both modes share, as far as your lobbies have shown them.
    public var arenaAugmentsSorted: [MayhemAugment] {
        let matches = archiveStore.matches
        if arenaAugmentsSeen.count != matches.count || arenaAugmentsSeen.latest != (matches.first?.gameId ?? 0) {
            arenaAugmentsSeen = (matches.count, matches.first?.gameId ?? 0, Set(matches.lazy.filter(\.isArena).flatMap { $0.augmentIds + $0.lobbySamples.flatMap(\.augmentIds) }))
        }
        return staticData.arenaAugmentsSorted(seen: arenaAugmentsSeen.ids)
    }

    public var cachedLobbyMetaChampions: [LobbyMetaChampionStat] {
        analyticsSnapshot(for: activeArchiveMatches, filterKey: "active").lobbyMetaChampions
    }

    public var cachedLobbyMetaById: [Int: LobbyMetaChampionStat] {
        analyticsSnapshot(for: activeArchiveMatches, filterKey: "active").lobbyMetaById
    }

    public var cachedMayhemRankedProfile: MayhemRankedProfile {
        mayhemRankedProfile(for: activeArchiveMatches)
    }

    // MARK: - Draft Comp Hole & Bench Fix-It Recommender

    public func draftCompCoverage(for teamChampionIds: [Int]) -> DraftCompCoverage {
        OPGGMetaService.evaluateDraftCompCoverage(
            championIds: teamChampionIds,
            championsById: staticData.championsById
        )
    }

    public var champSelectCompCoverage: DraftCompCoverage? {
        guard let session = champSelectSession else { return nil }
        let teamIds = session.myTeam.map(\.championId).filter { $0 > 0 }
        guard !teamIds.isEmpty else { return nil }
        let key = "\(teamIds.map(String.init).joined(separator: ","))|c\(staticData.championsById.count)"
        if analyticsCache.compCoverageKey == key, let cached = analyticsCache.compCoverageValue {
            return cached
        }
        let evaluated = OPGGMetaService.evaluateDraftCompCoverage(
            championIds: teamIds,
            championsById: staticData.championsById
        )
        analyticsCache.compCoverageKey = key
        analyticsCache.compCoverageValue = evaluated
        return evaluated
    }

    public var benchFixRecommendationsById: [Int: BenchFixRecommendation] {
        guard let session = champSelectSession else { return [:] }
        let teamIds = session.myTeam.map(\.championId).filter { $0 > 0 }
        let localId = session.localPlayer?.championId ?? 0
        let benchIds = session.activeBench.map(\.championId).filter { $0 > 0 }
        guard !teamIds.isEmpty, !benchIds.isEmpty else { return [:] }

        let key = "\(teamIds.map(String.init).joined(separator: ","))|\(localId)|\(benchIds.map(String.init).joined(separator: ","))|c\(staticData.championsById.count)"
        if analyticsCache.benchFixesKey == key {
            return analyticsCache.benchFixesValue
        }
        let map = OPGGMetaService.recommendBenchFixesById(
            myTeamChampionIds: teamIds,
            localChampionId: localId,
            benchChampionIds: benchIds,
            championsById: staticData.championsById
        )
        analyticsCache.benchFixesKey = key
        analyticsCache.benchFixesValue = map
        return map
    }

    // MARK: - Live Enemy Counter-Item Advisor

    public var liveEnemyCounterAdvice: [LiveCounterAdvice] {
        guard let live = liveGameSession else { return [] }
        let enemyIds = live.enemyTeamChampionIds.filter { $0 > 0 }
        guard !enemyIds.isEmpty else { return [] }

        let key = "\(enemyIds.map(String.init).joined(separator: ","))|c\(staticData.championsById.count)"
        if analyticsCache.counterAdviceKey == key {
            return analyticsCache.counterAdviceValue
        }
        let advice = OPGGMetaService.adviseEnemyCounters(
            enemyChampionIds: enemyIds,
            championsById: staticData.championsById
        )
        analyticsCache.counterAdviceKey = key
        analyticsCache.counterAdviceValue = advice
        return advice
    }

    // MARK: - Archive Backup Export & Import

    public func exportArchiveBackupData() async throws -> Data {
        try await archiveStore.exportBackupData()
    }

    public func exportArchiveBackup(to url: URL) async throws {
        try await archiveStore.exportBackup(to: url)
        self.lastStatusBanner = "\(archiveStore.matches.count.formatted()) matches are in the backup."
    }

    @discardableResult
    public func importArchiveBackup(from url: URL) async throws -> ArchiveBackupImportResult {
        let result = try await archiveStore.importBackup(from: url)
        self.lastStatusBanner = "Read the backup: \(result.addedMatches.formatted()) new matches, \(result.totalMatchesAfter.formatted()) in all."
        return result
    }

    @discardableResult
    public func importArchiveBackup(data: Data) async throws -> ArchiveBackupImportResult {
        let result = try await archiveStore.importBackup(from: data)
        self.lastStatusBanner = "Read the backup: \(result.addedMatches.formatted()) new matches, \(result.totalMatchesAfter.formatted()) in all."
        return result
    }
}
