import AppKit
import SwiftUI
import UniformTypeIdentifiers

/// The look of the app, what it does by itself, the order for swaps, what it keeps on this Mac, and what it is.
public struct SettingsView: View {
    enum Tab: String, CaseIterable { case theme = "Theme", helpers = "Helpers", order = "Swap order", data = "Data", about = "About" }
    @State private var tab: Tab

    #if DEBUG
    static var preview: Tab?
    #endif

    public init() {
        #if DEBUG
        _tab = State(initialValue: Self.preview ?? .theme)
        #else
        _tab = State(initialValue: .theme)
        #endif
    }

    public var body: some View {
        TabPages(scope: "settings", tabs: Tab.allCases, tab: $tab, title: { $0.rawValue }, key: tab.rawValue) {
            EmptyView()
        } extra: {
            EmptyView()
        } page: {
            switch tab {
            case .theme: ThemePage()
            case .helpers: HelpersPage { withAnimation(AppTheme.skin.select) { tab = .order } }
            case .order: OrderPage()
            case .data: DataPage()
            case .about: AboutPage()
            }
        }
    }
}

// MARK: - Theme

private struct ThemePage: View {
    @AppStorage(SkinAmbience.storageKey) private var moves = true
    @AppStorage(ChampionTint.storageKey) private var wearsChampion = true
    @AppStorage(Streak.storageKey) private var showsStreak = true
    @AppStorage(MatchFinale.storageKey) private var tellsEnd = true
    @Environment(AppState.self) private var app
    @Environment(\.pageWidth) private var pageWidth
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        let row = pageWidth >= 1000 ? AnyLayout(HStackLayout(alignment: .top, spacing: 24)) : AnyLayout(VStackLayout(alignment: .leading, spacing: 24))
        ArchivePage(spacing: 30) {
            ThemePicker()
            row {
                living
                VStack(alignment: .leading, spacing: 24) {
                    sounds
                    ending
                }
            }
        }
    }

    /// What makes a theme follow the day and your matches.
    private var living: some View {
        @Bindable var clock = DayClock.shared
        let last = app.archiveStore.matches.first.flatMap { app.staticData.championsById[$0.championId] }
        return SettingsSheet("A living theme", .spark) {
            SwitchRow("Moving scenery", note: reduceMotion ? "Off, because your Mac is set to reduce motion." : "\(movement) It rests during a match, in Low Power Mode and while another window is in front.", isOn: $moves)
                .disabled(reduceMotion)
            SkinRule()
            SwitchRow("Time of day", note: "Morning, noon, evening and night change the light, by the clock of your Mac.", isOn: $clock.isOn)
            SkinRule()
            SwitchRow("Your champion's colour", note: last.map { "The highlight comes from the champion of your last match. Right now that is \($0.name)." } ?? "The highlight comes from the champion of your last match.", isOn: $wearsChampion)
            SkinRule()
            SwitchRow("Winning streaks", note: "From three wins in a row the theme comes alive, more with every win. After three losses it goes quiet.", isOn: $showsStreak)
        }
    }

    private var sounds: some View {
        @Bindable var soundscape = Soundscape.shared
        return SettingsSheet("Sounds", .bell) {
            VStack(alignment: .leading, spacing: 11) {
                Text("Every theme has its own for a match found, a champion of yours on the bench, a swap, and the end of a match.")
                    .font(AppTheme.font(13)).foregroundStyle(AppTheme.inkSecondary).fixedSize(horizontal: false, vertical: true)
                SkinTabs(Soundscape.Volume.allCases, selection: $soundscape.volume) { $0.title }
                if soundscape.volume != .off {
                    FlowRow(spacing: 8, lineSpacing: 8) {
                        ForEach([("Match found", AppSound.found), ("Bench", .bench), ("Swap", .swap), ("Victory", .victory), ("Defeat", .defeat)], id: \.0) { title, sound in
                            Button { soundscape.play(sound) } label: { HStack(spacing: 6) { SkinGlyph(.play, size: 9); Text(title) } }.buttonStyle(EditorialOutlineButtonStyle()).help("Play the sound for \(title.lowercased())")
                        }
                    }
                }
            }
            .padding(.top, 3)
            .padding(.bottom, 13)
        }
    }

    private var ending: some View {
        SettingsSheet("The end of a match", .flag) {
            SwitchRow("Tell me the result", note: "A scene of the theme plays when you come back from a match: one for a win, one for a loss.", isOn: $tellsEnd)
            HStack(spacing: 9) {
                ForEach([("Show a win", true), ("Show a loss", false)], id: \.0) { title, won in
                    if let match = app.archiveStore.matches.first(where: { $0.isGood == won }) {
                        Button(title) { withAnimation(.easeOut(duration: 0.3)) { app.finale = match } }.buttonStyle(EditorialOutlineButtonStyle()).help("Plays the scene with your last \(won ? "win" : "loss")")
                    }
                }
            }
            .padding(.bottom, 13)
        }
    }

    private var movement: String {
        switch AppTheme.skin {
        case .stainedGlass: "Dust drifts through the coloured light."
        case .arcana: "Stars come and go on the cloth."
        case .bountyBoard: "The lantern swings in front of the board."
        case .inGame: "Snow falls on the bridge, fireflies fly on the Rift, embers rise in the Arena."
        case .mayhem: "The scribbles never sit still."
        case .roster: "Snow falls on the bridge, petals on the Rift, sand blows through the Arena."
        case .ionia: "Petals drift past the screen, and flecks of gold come off the leaf."
        case .piltover: "Paper streamers fall over the fair while an airship passes."
        case .shadowIsles: "Dust hangs in the light, and now and then a soul gets out of the lantern."
        case .starGuardian: "Glitter catches the light on the page."
        case .freljord: "Snow falls, sparks rise from the fire, and the poros fidget."
        }
    }
}

// MARK: - Helpers

private struct HelpersPage: View {
    let openOrder: () -> Void
    @Environment(AppState.self) private var app
    @Environment(\.pageWidth) private var pageWidth

    var body: some View {
        @Bindable var app = app
        @Bindable var rest = MatchRest.shared
        let offline = Binding { app.appearOfflineEnabled } set: { on in Task { await app.setAppearOffline(on) } }
        let isWide = pageWidth >= 1000
        let row = isWide ? AnyLayout(HStackLayout(alignment: .top, spacing: 24)) : AnyLayout(VStackLayout(alignment: .leading, spacing: 24))
        ArchivePage {
            row {
                sheet("In champion select", .swap) {
                    SwitchRow("Swap by itself", note: "Takes the highest champion of your swap order as soon as it lies on the bench.", isOn: $app.autoSwapFavoritesEnabled)
                    Button("Set your swap order", action: openOrder).buttonStyle(EditorialOutlineButtonStyle()).padding(.bottom, 12)
                    SkinRule()
                    SwitchRow("Sound for the bench", note: "Rings when a champion of your swap order lands on it.", isOn: $app.favoriteBenchSoundEnabled)
                    SkinRule()
                    SwitchRow("Open the mini panel", note: "A small window above the client with the bench and your best pick.", isOn: $app.autoOpenFloatingChampSelectEnabled)
                    SkinRule()
                    SwitchRow("Bring this window to the front", note: app.autoOpenFloatingChampSelectEnabled ? "Only while the mini panel stays closed." : "As soon as champion select begins.", isOn: $app.autoFocusOnChampSelectEnabled)
                }
                VStack(alignment: .leading, spacing: 24) {
                    sheet("Before and after a match", .check) {
                        SwitchRow("Accept the match", note: "Presses Accept for you when a match is found.", isOn: $app.autoReadyCheckEnabled)
                        SkinRule()
                        SwitchRow("Follow the client", note: "Opens the hub for champion select and shows the map of your lobby.", isOn: $app.autoSwitchTabsEnabled)
                        SkinRule()
                        SwitchRow("Honor a premade", note: "Gives your vote to somebody from your party, never to a stranger.", isOn: $app.autoHonorPremadesEnabled)
                        if let last = app.lastHonorMessage {
                            Text("Last time: \(last)").font(AppTheme.font(13)).foregroundStyle(AppTheme.inkSecondary).padding(.bottom, 11)
                        }
                    }
                    sheet("On this Mac", .monitor) {
                        SwitchRow("Notch island", note: "Queue timer, accept and swap at the top of the screen. Click the notch to open or close it. It is away during a match.", isOn: $app.notchDynamicIslandEnabled)
                        SkinRule()
                        SwitchRow("Rest during a match", note: "Leaves memory and processor to the game: nothing moves, pictures are dropped from memory, and pages are put away while the window is covered. Everything comes back afterwards.", isOn: $rest.isEnabled)
                        SkinRule()
                        SwitchRow("Appear offline", note: "Friends see you as offline, also in lobbies and matches.", isOn: offline)
                    }
                }
            }
        }
    }

    private func sheet<Rows: View>(_ title: String, _ glyph: SkinGlyph.Kind, @ViewBuilder rows: @escaping () -> Rows) -> some View { SettingsSheet(title, glyph, rows: rows) }
}

/// Switches that belong together, under a heading.
private struct SettingsSheet<Rows: View>: View {
    let title: String
    let glyph: SkinGlyph.Kind
    @ViewBuilder let rows: () -> Rows

    init(_ title: String, _ glyph: SkinGlyph.Kind, @ViewBuilder rows: @escaping () -> Rows) {
        self.title = title
        self.glyph = glyph
        self.rows = rows
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 10) {
                SkinGlyph(glyph, size: 18).foregroundStyle(AppTheme.accent)
                SkinHeading(title, size: 18, hasStar: false)
            }
            .padding(.top, 13)
            .padding(.bottom, 5)
            rows()
        }
        .padding(.horizontal, 18)
        .padding(.bottom, 5)
        .frame(maxWidth: .infinity, alignment: .topLeading)
        .skinPlate(AppTheme.panel)
    }
}

// MARK: - Swap order

private struct OrderPage: View {
    @Environment(AppState.self) private var app
    @Environment(\.pageWidth) private var pageWidth
    @State private var search = ""

    var body: some View {
        ArchivePage {
            if pageWidth >= 960 {
                HStack(alignment: .top, spacing: 26) {
                    order.frame(width: 384)
                    wall
                }
            } else {
                order
                wall
            }
        }
    }

    private var order: some View {
        VStack(alignment: .leading, spacing: 0) {
            VStack(alignment: .leading, spacing: 4) {
                SkinHeading("Your swap order", size: 19)
                Text(app.favoriteChampionOrder.isEmpty ? "Pick champions to put them here." : "The first one on the bench is taken for you. Drag to change the order.")
                    .font(AppTheme.font(14))
                    .foregroundStyle(AppTheme.inkSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .padding(EdgeInsets(top: 14, leading: 18, bottom: 10, trailing: 18))
            if !app.favoriteChampionOrder.isEmpty {
                SkinRule()
                OrderList(championIds: app.favoriteChampionOrder) { app.moveFavorite(championId: $0, toTargetChampionId: $1) } onUp: { app.moveFavoriteUp(championId: $0) } onDown: { app.moveFavoriteDown(championId: $0) } onRemove: { app.toggleFavorite(championId: $0) }
                    .padding(.horizontal, 6)
            }
            SkinRule()
            @Bindable var app = app
            SwitchRow("Swap by itself", note: app.autoSwapFavoritesEnabled ? "On. ARAM only: other maps have no bench." : "Off. The order is only shown in the hub.", isOn: $app.autoSwapFavoritesEnabled)
                .padding(.horizontal, 18)
                .padding(.vertical, 3)
        }
        .skinPlate(AppTheme.panel)
    }

    private var wall: some View {
        let champions = app.staticData.allChampionsSorted.filter { search.isEmpty || $0.name.localizedCaseInsensitiveContains(search) || $0.alias.localizedCaseInsensitiveContains(search) }
        return VStack(alignment: .leading, spacing: 16) {
            SkinField("Find a champion", text: $search, size: 14).frame(maxWidth: 300)
            if champions.isEmpty {
                NothingFound(title: "No such champion", hint: "Nobody's name has \u{201C}\(search)\u{201D} in it.", action: ("Show everybody", { search = "" }))
            } else {
                LazyVGrid(columns: [GridItem(.adaptive(minimum: 76, maximum: 104), spacing: 10)], spacing: 14) {
                    ForEach(champions) { champion in OrderFace(champion: champion, place: app.favoriteRank(for: champion.id)) { withAnimation(AppTheme.skin.arrive) { app.toggleFavorite(championId: champion.id) } } }
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

private struct OrderFace: View {
    let champion: ChampionSummary
    let place: Int?
    let action: () -> Void
    @State private var isHovered = false

    var body: some View {
        Button(action: action) {
            VStack(spacing: 5) {
                ChampionAvatarView(champion: champion, size: 60, borderColor: place == nil ? nil : AppTheme.accent)
                    .overlay(alignment: .topTrailing) {
                        if let place { EditorialTag(AppTheme.place(place), color: AppTheme.accent, filled: true).fixedSize().offset(x: 9, y: -8).transition(AppTheme.skin.reveal) }
                    }
                Text(champion.name)
                    .font(AppTheme.font(13.5, place == nil ? .regular : .semibold))
                    .foregroundStyle(place != nil || isHovered ? AppTheme.accent : AppTheme.inkPrimary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.75)
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(PressStyle())
        .skinHover(isHovered)
        .onHover { isHovered = $0 }
        .help(place == nil ? "Add \(champion.name) to your swap order" : "Take \(champion.name) out of your swap order")
        .accessibilityLabel(champion.name)
        .accessibilityValue(place.map { "Number \($0)" } ?? "Not in your swap order")
    }
}

// MARK: - Data

private struct DataPage: View {
    @Environment(AppState.self) private var app
    @State private var pictures: (count: Int, bytes: Int64)?
    @State private var isClearing = false
    @State private var isSaving = false
    @State private var isAdding = false
    @State private var isRestarting = false
    @State private var isFetching = false
    @State private var outcome: (text: String, isBad: Bool)?

    var body: some View {
        @Bindable var app = app
        let data = app.staticData
        ArchivePage {
            VStack(alignment: .leading, spacing: 0) {
                DataRow(.monitor, "League client", app.isConnected ? "Connected. \(app.clientStatus)." : "Not running. Prismatic connects by itself when it starts.") {
                    if app.isConnected {
                        Button(isFetching ? "Fetching" : "Fetch matches") { Task { isFetching = true; await app.syncHistoryFromClient(); isFetching = false } }.disabled(isFetching)
                        Button(isRestarting ? "Restarting" : "Restart its windows") { Task { isRestarting = true; await app.restartClientUX(); isRestarting = false } }
                            .disabled(isRestarting)
                            .help("Helps when the client hangs. You stay signed in and in your party.")
                    } else {
                        Button("Look for it now") { Task { await app.attemptConnect() } }
                    }
                }
                VStack(alignment: .leading, spacing: 7) {
                    SkinField("/Applications/League of Legends.app/Contents/LoL/lockfile", text: $app.customLockfilePath, glyph: .link, size: 13)
                    Text("Only when League is installed somewhere else: the path to its lockfile.").font(AppTheme.font(13)).foregroundStyle(AppTheme.inkSecondary)
                }
                .padding(EdgeInsets(top: 0, leading: 48, bottom: 16, trailing: 18))
                SkinRule()
                DataRow(.book, "Your archive", "\(count(app.archiveStore.matches.count, "match", "matches")) and \(count(app.archiveStore.presets.count, "saved profile", "saved profiles")), \(RemoteImageMemoryCache.formattedByteCount(app.archiveStore.archiveFileSizeBytes)). The file stays on this Mac.") {
                    Button(isSaving ? "Saving" : "Save a copy", action: saveCopy).disabled(isSaving || isAdding)
                    Button(isAdding ? "Adding" : "Add from a copy", action: addFromCopy).disabled(isSaving || isAdding)
                }
                if let outcome {
                    HStack(spacing: 10) {
                        SkinMark(outcome.isBad ? AppTheme.loss : AppTheme.win, height: 16)
                        Text(outcome.text).font(AppTheme.font(14, .semibold)).foregroundStyle(outcome.isBad ? AppTheme.loss : AppTheme.inkPrimary).fixedSize(horizontal: false, vertical: true)
                        Spacer(minLength: 8)
                        SkinIconButton(.close, "Dismiss", size: 24) { withAnimation(AppTheme.skin.arrive) { self.outcome = nil } }
                    }
                    .padding(EdgeInsets(top: 0, leading: 48, bottom: 14, trailing: 18))
                    .transition(AppTheme.skin.reveal)
                }
                SkinRule()
                DataRow(.crown, "Champions and augments", data.championsById.isEmpty ? "Not loaded yet." : "\(data.championsById.count) champions, \(data.aramBalancesByNameLower.count) with changes in ARAM, \(data.titleCatalog.count.formatted()) titles.") {
                    Button(app.isRefreshingStaticData ? "Fetching" : "Fetch again") { Task { await app.refreshStaticData(force: true) } }.disabled(app.isRefreshingStaticData)
                }
                SkinRule()
                DataRow(.chart, "Win rates of this patch", app.opggRankedEntries.isEmpty && app.opggAramChampions.isEmpty ? "Not loaded yet." : "From OP.GG: \(app.opggMayhemChampions.count) champions for Mayhem, \(app.opggAramChampions.count) for ARAM, \(app.opggArenaChampions.count) for the Arena, and \(app.opggRankedEntries.count) picks on the Rift.") {
                    Button(app.isLoadingOPGGMeta ? "Fetching" : "Fetch again") { Task { await app.refreshOPGGMeta(force: true) } }.disabled(app.isLoadingOPGGMeta)
                }
                SkinRule()
                DataRow(.eye, "Pictures", pictures.map { $0.count == 0 ? "None kept." : "\($0.count.formatted()) kept, \(RemoteImageMemoryCache.formattedByteCount($0.bytes)). Champions redrawn for your themes are among them." } ?? "Counting them.") {
                    Button(isClearing ? "Deleting" : "Delete them") { Task { await clearPictures() } }.disabled(isClearing || pictures?.count ?? 0 == 0)
                }
            }
            .buttonStyle(EditorialOutlineButtonStyle())
            .padding(.vertical, 6)
            .skinPlate(AppTheme.panel)
        }
        .task { await countPictures() }
    }

    private func count(_ n: Int, _ one: String, _ many: String) -> String { n == 1 ? "1 \(one)" : "\(n.formatted()) \(many)" }

    private func countPictures() async {
        let plain = await RemoteImageMemoryCache.shared.cacheStats(), drawn = await SkinArtStore.shared.stats()
        pictures = (plain.fileCount + drawn.count, plain.byteCount + drawn.bytes)
    }

    private func clearPictures() async {
        isClearing = true
        await RemoteImageMemoryCache.shared.clearCache()
        await SkinArtStore.shared.clear()
        await countPictures()
        isClearing = false
    }

    private func say(_ text: String, isBad: Bool = false) { withAnimation(AppTheme.skin.arrive) { outcome = (text, isBad) } }

    private func saveCopy() {
        let panel = NSSavePanel(), day = DateFormatter()
        day.dateFormat = "yyyy-MM-dd"
        panel.allowedContentTypes = [.json]
        panel.canCreateDirectories = true
        panel.title = "Save a Copy of Your Archive"
        panel.nameFieldStringValue = "Prismatic-Archive-\(day.string(from: .now)).json"
        guard panel.runModal() == .OK, let url = panel.url else { return }
        isSaving = true
        outcome = nil
        Task {
            defer { isSaving = false }
            do {
                try await app.exportArchiveBackup(to: url)
                say("Saved \(count(app.archiveStore.matches.count, "match", "matches")) to \(url.lastPathComponent).")
            } catch { say("The copy was not saved. \(error.localizedDescription)", isBad: true) }
        }
    }

    private func addFromCopy() {
        let panel = NSOpenPanel()
        panel.allowedContentTypes = [.json]
        panel.allowsMultipleSelection = false
        panel.canChooseDirectories = false
        panel.title = "Add Matches from a Copy"
        guard panel.runModal() == .OK, let url = panel.url else { return }
        isAdding = true
        outcome = nil
        Task {
            defer { isAdding = false }
            do {
                let result = try await app.importArchiveBackup(from: url)
                if result.addedMatches == 0, result.upgradedMatches == 0, result.addedPresets == 0 {
                    say("Everything in this copy was already in your archive.")
                } else {
                    let more = result.upgradedMatches > 0 ? " \(count(result.upgradedMatches, "match has", "matches have")) more details now." : ""
                    say("Added \(count(result.addedMatches, "match", "matches")).\(more) Your archive holds \(result.totalMatchesAfter.formatted()).")
                }
            } catch { say("The copy could not be read. \(error.localizedDescription)", isBad: true) }
        }
    }
}

private struct DataRow<Buttons: View>: View {
    let glyph: SkinGlyph.Kind
    let title: String
    let text: String
    @ViewBuilder let buttons: () -> Buttons

    init(_ glyph: SkinGlyph.Kind, _ title: String, _ text: String, @ViewBuilder buttons: @escaping () -> Buttons) {
        self.glyph = glyph
        self.title = title
        self.text = text
        self.buttons = buttons
    }

    var body: some View {
        ViewThatFits(in: .horizontal) {
            HStack(spacing: 16) {
                words(wide: 520)
                Spacer(minLength: 12)
                HStack(spacing: 9) { buttons().fixedSize() }
            }
            VStack(alignment: .leading, spacing: 10) {
                words(wide: .infinity)
                HStack(spacing: 9) { buttons().fixedSize() }.padding(.leading, 30)
            }
        }
        .padding(EdgeInsets(top: 14, leading: 18, bottom: 14, trailing: 18))
    }

    private func words(wide: CGFloat) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 12) {
            SkinGlyph(glyph, size: 18).foregroundStyle(AppTheme.accent).alignmentGuide(.firstTextBaseline) { $0[.bottom] - 3 }
            VStack(alignment: .leading, spacing: 3) {
                Text(title).font(AppTheme.title(18)).foregroundStyle(AppTheme.inkPrimary)
                Text(text).font(AppTheme.font(14)).foregroundStyle(AppTheme.inkSecondary).fixedSize(horizontal: false, vertical: true)
            }
            .frame(maxWidth: wide, alignment: .leading)
        }
    }
}

// MARK: - About

private struct AboutPage: View {
    @AppStorage("prismatic.hasSeenTutorial.v1") private var hasSeenTutorial = false
    @Environment(\.pageWidth) private var pageWidth

    var body: some View {
        let info = Bundle.main.infoDictionary, version = info?["CFBundleShortVersionString"] as? String
        ArchivePage(spacing: 24) {
            PrismStage()
                .frame(height: max(250, min(400, pageWidth * 0.33)))
                .frame(maxWidth: .infinity)
                .padding(.horizontal, -22)
            HStack(alignment: .firstTextBaseline, spacing: 16) {
                Text("Prismatic").font(AppTheme.title(44)).foregroundStyle(AppTheme.inkPrimary)
                Text(version.map { "Version \($0)" } ?? "Development build").font(AppTheme.font(16)).foregroundStyle(AppTheme.inkSecondary)
                Spacer(minLength: 8)
                Button("Show the guide") { hasSeenTutorial = false }.buttonStyle(EditorialOutlineButtonStyle()).controlSize(.large)
            }
            VStack(alignment: .leading, spacing: 20) {
                EvenGrid(minimum: 270, spacing: 30) {
                    part("What it reads", "The League client on this Mac, and public win rates from OP.GG. Your matches are kept in a file on this Mac and are sent nowhere.")
                    part("What it leaves alone", "The game itself. Prismatic talks to the client only and does nothing for you once a match has started.")
                    part("Where things come from", "Pictures, names and numbers from CommunityDragon and the League of Legends Wiki. Poros, cranes, streets and everything else in the five regions are the game's own models and art, made by Riot Games. The lettering comes with macOS or is under the SIL Open Font License; the licences lie inside the app. The sounds are made by the app itself.")
                }
                SkinRule()
                Text("Prismatic isn't endorsed by Riot Games and doesn't reflect the views or opinions of Riot Games or anyone officially involved in producing or managing Riot Games properties. Riot Games and all associated properties are trademarks or registered trademarks of Riot Games, Inc.")
                    .font(AppTheme.font(12.5))
                    .foregroundStyle(AppTheme.inkSecondary)
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: 820, alignment: .leading)
            }
            .padding(EdgeInsets(top: 18, leading: 22, bottom: 18, trailing: 22))
            .skinPlate(AppTheme.panel)
        }
    }

    private func part(_ title: String, _ text: String) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            SkinHeading(title, size: 17)
            Text(text).font(AppTheme.font(14.5)).foregroundStyle(AppTheme.inkPrimary).fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity, alignment: .topLeading)
    }
}
