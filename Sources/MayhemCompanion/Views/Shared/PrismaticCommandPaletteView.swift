import SwiftUI
import AppKit

/// ⌘K: finds champions, augments and players and knows every page and switch of the app. The arrow keys move, Return opens.
public struct PrismaticCommandPaletteView: View {
    @Environment(AppState.self) private var app
    let onDismiss: () -> Void
    @State private var query = ""
    @State private var picked = 0
    @State private var keys: Any?
    /// Where the pointer was when the list moved by itself. Rows that come to lie under a resting pointer are not meant.
    @State private var restingPointer = NSEvent.mouseLocation
    @FocusState private var isTyping: Bool

    public init(query: String = "", onDismiss: @escaping () -> Void) {
        self.onDismiss = onDismiss
        _query = State(initialValue: query)
    }

    private enum Face {
        case glyph(SkinGlyph.Kind)
        case champion(ChampionSummary)
        case augment(MayhemAugment)
    }

    private struct Hit: Identifiable {
        let id: String
        let face: Face
        let title: String
        var note = ""
        /// Said on the right: a tier, a rarity, whether a switch is on.
        var state = ""
        var color: Color = AppTheme.inkSecondary
        /// Other words somebody may type for it.
        var also = ""
        let run: () -> Void
    }

    private struct Shelf: Identifiable {
        let id: String
        let hits: [Hit]
    }

    private var wanted: String { query.trimmingCharacters(in: .whitespacesAndNewlines) }

    // MARK: What there is to find

    private var shelves: [Shelf] {
        let wanted = wanted
        var out: [Shelf] = []
        if wanted.contains("#") {
            out.append(Shelf(id: "Players", hits: [Hit(id: "player", face: .glyph(.person), title: wanted, note: "Look up this player's matches") { app.openGlobalPlayerLookup(wanted) }]))
        }
        let commands = commands.filter { hit in wanted.isEmpty || [hit.title, hit.note, hit.also].contains { $0.localizedCaseInsensitiveContains(wanted) } }
        guard !wanted.isEmpty else { return out + [Shelf(id: "Pages", hits: commands.filter { !$0.id.hasPrefix("do-") }), Shelf(id: "Switches and actions", hits: commands.filter { $0.id.hasPrefix("do-") })] }
        let champions = app.staticData.allChampionsSorted.filter { $0.name.localizedCaseInsensitiveContains(wanted) || $0.alias.localizedCaseInsensitiveContains(wanted) }
            .sorted { a, b in rank(a.name, wanted) == rank(b.name, wanted) ? a.name < b.name : rank(a.name, wanted) < rank(b.name, wanted) }.prefix(6)
        if !champions.isEmpty {
            out.append(Shelf(id: "Champions", hits: champions.map { champion in
                let tier = app.opggMayhemById[champion.id]?.tier, games = app.cachedChampionStatsById[champion.id]?.games ?? 0
                return Hit(id: "c\(champion.id)", face: .champion(champion), title: champion.name, note: games > 0 ? "\(games) of your games" : "Build, augments and win rate", state: tier.map { MetaPick.title(tier: $0) } ?? "", color: tier.map { AppTheme.color(forOPGGTier: $0) } ?? AppTheme.inkSecondary) {
                    app.isShowingPlayerLookup = false
                    app.openMetaChampionDetail(champion.id)
                }
            }))
        }
        if !commands.isEmpty { out.append(Shelf(id: "Pages and actions", hits: commands)) }
        let augments = (app.selectedMode == .arena ? app.arenaAugmentsSorted : app.staticData.mayhemAugmentsSorted).filter { $0.title.localizedCaseInsensitiveContains(wanted) }.sorted { rank($0.title, wanted) == rank($1.title, wanted) ? $0.title < $1.title : rank($0.title, wanted) < rank($1.title, wanted) }.prefix(6)
        if !augments.isEmpty {
            out.append(Shelf(id: "Augments", hits: augments.map { augment in
                Hit(id: "a\(augment.id)", face: .augment(augment), title: augment.title, note: augment.description, state: augment.rarity.rawValue, color: AppTheme.color(for: augment.rarity)) {
                    if app.selectedMode == .summonersRift { app.selectedMode = .aram }
                    open(.meta)
                    app.requestedMetaSubTab = "AUGMENTS"
                }
            }))
        }
        return out
    }

    private var height: CGFloat {
        let shelves = shelves, rows = shelves.reduce(0) { $0 + $1.hits.count }
        return rows == 0 ? 330 : min(520, 124 + CGFloat(shelves.count) * 34 + CGFloat(rows) * 44)
    }

    /// Names that begin with what was typed come first.
    private func rank(_ name: String, _ wanted: String) -> Int { name.lowercased().hasPrefix(wanted.lowercased()) ? 0 : 1 }

    private static var nextVolume: Soundscape.Volume { Soundscape.Volume(rawValue: (Soundscape.shared.volume.rawValue + 1) % Soundscape.Volume.allCases.count) ?? .normal }

    private var commands: [Hit] {
        var out: [Hit] = []
        if app.isInspectingOtherPlayer { out.append(Hit(id: "back", face: .glyph(.house), title: "Back to your own pages", note: "Stop looking at another player") { app.exitPlayerInspection() }) }
        out += [
            Hit(id: "hub", face: .glyph(.house), title: "Hub", note: "What to play next", also: "home champ select live") { open(.champSelect) },
            Hit(id: "meta", face: .glyph(.chart), title: "Meta", note: "Tier list, augments, buffs and nerfs") { open(.meta) },
            Hit(id: "archive", face: .glyph(.book), title: "Archive", note: "Every match you have played", also: "history") { open(.archive) },
            archive("ranked", .crown, "Mayhem ranked", "Your rank and what every match was worth", "RANKED", also: "mmr ladder"),
            archive("style", .pulse, "Your playstyle", "Six sides of how you play, as a poster too", "DNA", also: "dna archetype"),
            archive("combos", .link, "Augments that go together", "Pairs that win for you", "COMBOS & META", also: "combos synergy"),
            archive("friends", .addPerson, "Friends and rivals", "Who you win with and who beats you", "DUO & KRYPTONITE", also: "duo kryptonite premade"),
            archive("bench", .swap, "The bench", "What you took and what you left lying", "BENCH LOG", also: "bench log"),
            Hit(id: "squad", face: .glyph(.trophy), title: "Squad", note: "You and your friends side by side", also: "head to head") { open(.squad) },
            Hit(id: "challenges", face: .glyph(.flag), title: "Challenges", note: "Titles and what they still need") { open(.challenges) },
            Hit(id: "profile", face: .glyph(.person), title: "Profile", note: "Tokens, title and background") { open(.profile) },
            Hit(id: "settings", face: .glyph(.gear), title: "Settings", note: "Theme, helpers and backups", also: "options skin look preferences") { open(.settings) }
        ]
        for mode in AppGameMode.allCases where mode != app.selectedMode {
            out.append(Hit(id: "do-\(mode.rawValue)", face: .glyph(.map), title: "Go to \(mode.displayName)", note: "All pages show this map", also: "mode \(mode.rawValue)") {
                app.isShowingPlayerLookup = false
                withAnimation(AppTheme.skin.turnTiming) { app.selectedMode = mode }
            })
        }
        for skin in AppSkin.allCases where skin != AppTheme.skin {
            out.append(Hit(id: "do-skin-\(skin.rawValue)", face: .glyph(.sliders), title: "Theme: \(skin.title)", note: skin.blurb, also: "skin look design") { SkinSwitcher.select(skin) })
        }
        out += [
            Hit(id: "do-fetch", face: .glyph(.refresh), title: "Fetch new matches", note: "Reads your match history from the client", also: "sync history") { Task { await app.syncHistoryFromClient() } },
            Hit(id: "do-mini", face: .glyph(.window), title: "Mini panel", note: "A small window above the client", state: FloatingChampSelectController.shared.isVisible ? "On" : "Off", also: "floating hud") { app.toggleFloatingChampSelect() },
            Hit(id: "do-notch", face: .glyph(.monitor), title: "Notch island", note: "Accept and swap from the top of the screen", state: app.notchDynamicIslandEnabled ? "On" : "Off", also: "dynamic island") { app.notchDynamicIslandEnabled.toggle() },
            Hit(id: "do-rest", face: .glyph(.moon), title: "Rest during a match", note: "Leaves memory and processor to the game", state: MatchRest.shared.isEnabled ? "On" : "Off", also: "performance cpu ram memory animations effects") { MatchRest.shared.isEnabled.toggle() },
            Hit(id: "do-sound", face: .glyph(.bell), title: "Sounds", note: "Next: \(Self.nextVolume.title.lowercased())", state: Soundscape.shared.volume.title, also: "volume mute audio") { Soundscape.shared.volume = Self.nextVolume; Soundscape.shared.play(.bench) },
            Hit(id: "do-day", face: .glyph(.moon), title: "Time of day", note: "The light of the theme follows the clock", state: DayClock.shared.isOn ? "On" : "Off", also: "daylight night sun") { DayClock.shared.isOn.toggle() },
            Hit(id: "do-offline", face: .glyph(.moon), title: "Appear offline", note: "Your friends see you as offline", state: app.appearOfflineEnabled ? "On" : "Off", also: "online chat") { Task { await app.setAppearOffline(!app.appearOfflineEnabled) } },
            Hit(id: "do-restart", face: .glyph(.bolt), title: "Restart the client's windows", note: "Helps when the client hangs. You stay signed in.", also: "ux fix frozen") { Task { await app.restartClientUX() } }
        ]
        return out
    }

    private func archive(_ id: String, _ glyph: SkinGlyph.Kind, _ title: String, _ note: String, _ tab: String, also: String) -> Hit {
        Hit(id: id, face: .glyph(glyph), title: title, note: note, also: also) {
            app.selectedMode = .aram
            app.requestedArchiveSubTab = tab
            open(.archive)
        }
    }

    private func open(_ section: AppSection) {
        app.isShowingPlayerLookup = false
        withAnimation(AppTheme.skin.turnTiming) { app.selectedSection = section }
    }

    private func run(_ hit: Hit) {
        onDismiss()
        hit.run()
    }

    /// Works out the list anew: what the text field remembers may be one key press old.
    private func runPicked() {
        let hits = shelves.flatMap(\.hits)
        if !hits.isEmpty { run(hits[min(picked, hits.count - 1)]) }
    }

    // MARK: Drawing

    public var body: some View {
        let shelves = shelves, hits = shelves.flatMap(\.hits), lit = hits.isEmpty ? nil : hits[min(picked, hits.count - 1)].id
        VStack(spacing: 0) {
            HStack(spacing: 12) {
                SkinGlyph(.search, size: 19).foregroundStyle(AppTheme.accent)
                TextField("", text: $query, prompt: Text("Champion, augment, page or Name#Tag").foregroundStyle(AppTheme.inkMuted))
                    .textFieldStyle(.plain)
                    .font(AppTheme.title(22))
                    .foregroundStyle(AppTheme.inkPrimary)
                    .focused($isTyping)
                    .onSubmit { runPicked() }
                    .accessibilityLabel("Search")
                SkinIconButton(.close, "Close", action: onDismiss).keyboardShortcut(.escape, modifiers: [])
            }
            .padding(.horizontal, 20)
            .frame(height: 64)
            SkinRule(.strong)
            ScrollViewReader { reader in
                ScrollView {
                    VStack(alignment: .leading, spacing: 0) {
                        ForEach(shelves) { shelf in
                            Text(shelf.id).font(AppTheme.font(13)).foregroundStyle(AppTheme.inkSecondary).padding(EdgeInsets(top: 13, leading: 14, bottom: 4, trailing: 14))
                            ForEach(shelf.hits) { hit in
                                row(hit, isLit: hit.id == lit).id(hit.id).onContinuousHover { phase in
                                    guard case .active = phase, NSEvent.mouseLocation != restingPointer, let i = hits.firstIndex(where: { $0.id == hit.id }), i != picked else { return }
                                    picked = i
                                }
                            }
                        }
                        if hits.isEmpty { NothingFound(title: "Nothing with this name", hint: "Type a champion, an augment, a page of the app, or a player with the tag: Name#Tag.", action: nil) }
                    }
                    .padding(EdgeInsets(top: 0, leading: 8, bottom: 12, trailing: 8))
                }
                .onChange(of: picked) { withAnimation(AppTheme.skin.touch) { reader.scrollTo(lit) } }
            }
            SkinRule()
            HStack(spacing: 16) {
                hint("↑↓", "choose")
                hint("↵", "open")
                hint("esc", "close")
                Spacer()
                if wanted.isEmpty { Text("A player's name with the tag looks them up").font(AppTheme.font(13)).foregroundStyle(AppTheme.inkSecondary) }
            }
            .padding(.horizontal, 20)
            .frame(height: 42)
        }
        .frame(width: 620, height: height)
        .animation(AppTheme.skin.select, value: height)
        .skinPlate(AppTheme.panel)
        .onChange(of: query) { picked = 0; restingPointer = NSEvent.mouseLocation }
        .onAppear {
            // The text field would keep the arrow keys to itself.
            keys = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { event in
                let step = event.keyCode == 125 ? 1 : (event.keyCode == 126 ? -1 : 0)
                if step == 0 { return isTyping || !type(event) ? event : nil }
                let count = self.shelves.reduce(0) { $0 + $1.hits.count }
                if count > 0 { picked = (min(picked, count - 1) + step + count) % count }
                restingPointer = NSEvent.mouseLocation
                return nil
            }
        }
        .onDisappear { if let keys { NSEvent.removeMonitor(keys) } }
        .task {
            // A field that is still being uncovered cannot take the keyboard yet, so it is asked again until it does.
            for _ in 0..<20 where !Task.isCancelled {
                isTyping = true
                try? await Task.sleep(for: .milliseconds(60))
                if isTyping { break }
            }
        }
    }

    /// Whoever types faster than the window opens does not lose a letter.
    private func type(_ event: NSEvent) -> Bool {
        guard event.modifierFlags.isDisjoint(with: [.command, .control]), let text = event.characters, !text.isEmpty else { return false }
        if event.keyCode == 36 || event.keyCode == 76 { runPicked(); return true }
        guard text.unicodeScalars.allSatisfy({ $0.value >= 32 && $0.value != 127 && !(0xF700...0xF8FF).contains($0.value) }) else { return false }
        query += text
        return true
    }

    private func hint(_ key: String, _ text: String) -> some View {
        HStack(spacing: 6) {
            KeyCap(key)
            Text(text).font(AppTheme.font(13)).foregroundStyle(AppTheme.inkSecondary)
        }
    }

    private func row(_ hit: Hit, isLit: Bool) -> some View {
        Button { run(hit) } label: {
            HStack(spacing: 13) {
                Group {
                    switch hit.face {
                    case .glyph(let kind): SkinGlyph(kind, size: 18).foregroundStyle(isLit ? AppTheme.accent : AppTheme.inkPrimary)
                    case .champion(let champion): ChampionAvatarView(champion: champion, size: 34)
                    case .augment(let augment): SkinBadge(url: augment.iconURL, size: 34, color: SkinBadgeColor.fill(augment.rarity))
                    }
                }
                .frame(width: 36, height: 36)
                Text(hit.title).font(AppTheme.title(16.5)).foregroundStyle(isLit ? AppTheme.accent : AppTheme.inkPrimary).lineLimit(1).layoutPriority(1)
                Text(hit.note).font(AppTheme.font(13.5)).foregroundStyle(AppTheme.inkSecondary).lineLimit(1)
                Spacer(minLength: 6)
                if !hit.state.isEmpty { Text(hit.state).font(AppTheme.font(13.5, .semibold)).foregroundStyle(hit.state == "On" ? AppTheme.win : hit.color).fixedSize() }
                if isLit { KeyCap("↵") }
            }
            .padding(.horizontal, 12)
            .frame(height: 44)
            .background { if isLit { Rectangle().fill(AppTheme.surfaceHover.opacity(0.75)) } }
            .overlay(alignment: .leading) { if isLit { SkinMark(AppTheme.accent, height: 34) } }
            .contentShape(Rectangle())
        }
        .buttonStyle(PressStyle())
        .accessibilityAddTraits(isLit ? .isSelected : [])
    }
}
