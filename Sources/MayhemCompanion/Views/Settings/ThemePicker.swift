import AppKit
import InkEngine
import SwiftUI

// MARK: - Choosing

/// The looks. Each one is the real hub with your own matches in it, framed the way that look frames a picture.
struct ThemePicker: View {
    var minimum: CGFloat = 300
    var spacing: CGFloat = 26
    /// Leaves the descriptions out.
    var isCompact = false
    @Environment(AppState.self) private var app

    var body: some View {
        let previews = ThemePreviews.shared
        EvenGrid(minimum: minimum, spacing: spacing) {
            ForEach(AppSkin.allCases) { skin in ThemeChoice(skin: skin, picture: previews.pictures[skin], isCompact: isCompact) }
        }
        .task(id: "\(app.selectedMode.rawValue)|\(app.staticData.championsById.count)|\(app.archiveStore.revision)") { await previews.refresh(app) }
    }
}

private struct ThemeChoice: View {
    let skin: AppSkin
    let picture: NSImage?
    let isCompact: Bool
    @State private var isHovered = false

    var body: some View {
        let isChosen = AppTheme.skin == skin
        Button { SkinSwitcher.select(skin) } label: {
            VStack(alignment: .leading, spacing: isCompact ? 7 : 11) {
                ZStack {
                    ThemeGround(skin: skin)
                    if let picture {
                        Image(nsImage: picture).resizable().interpolation(.high).id(ObjectIdentifier(picture)).transition(.opacity)
                    }
                }
                .aspectRatio(ThemeMiniature.size.width / ThemeMiniature.size.height, contentMode: .fit)
                .modifier(OwnFrame(skin: skin, isLit: isChosen))
                VStack(alignment: .leading, spacing: 2) {
                    HStack(spacing: 10) {
                        Text(skin.title)
                            .font(SkinType.font(.display, isCompact ? 18 : 25, skin: skin))
                            .foregroundStyle(isChosen || isHovered ? AppTheme.accent : AppTheme.inkPrimary)
                            .lineLimit(1)
                            .minimumScaleFactor(0.7)
                        Spacer(minLength: 0)
                        if isChosen { EditorialTag("In use", color: AppTheme.accent, filled: true).fixedSize().transition(AppTheme.skin.reveal) }
                    }
                    .frame(minHeight: isCompact ? 24 : 32)
                    if !isCompact {
                        Text(skin.blurb).font(AppTheme.font(14)).foregroundStyle(AppTheme.inkSecondary).multilineTextAlignment(.leading).fixedSize(horizontal: false, vertical: true)
                    }
                }
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(PressStyle())
        .skinHover(isHovered && !isChosen)
        .onHover { isHovered = $0 }
        .animation(.easeOut(duration: 0.3), value: picture.map(ObjectIdentifier.init))
        .help(isChosen ? "This theme is in use" : "Use \(skin.title)")
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(skin.title) theme. \(skin.blurb)")
        .accessibilityAddTraits(isChosen ? [.isButton, .isSelected] : .isButton)
    }
}

/// The bare scenery of a look with its emblem. Stands in until the picture is ready.
private struct ThemeGround: View {
    let skin: AppSkin
    @Environment(AppState.self) private var app

    var body: some View {
        let skin = skin, mode = app.selectedMode
        Canvas { context, size in
            let full = ThemeMiniature.size
            context.scaleBy(x: size.width / full.width, y: size.height / full.height)
            ThemeState.shared.borrow(skin) {
                skin.craft.ground(context, full, mode)
                skin.craft.emblem(context, CGRect(center: CGPoint(x: full.width / 2, y: full.height / 2), radius: 200), mode)
            }
        }
        .environment(\.colorScheme, skin.groundScheme)
        .accessibilityHidden(true)
    }
}

private struct OwnFrame: ViewModifier {
    private struct Outline: Shape {
        let skin: AppSkin
        func path(in rect: CGRect) -> Path { skin.craft.pictureShape(rect) }
    }
    let skin: AppSkin
    let isLit: Bool

    func body(content: Content) -> some View {
        let skin = skin, isLit = isLit
        content
            .clipShape(Outline(skin: skin))
            .overlay {
                Canvas { context, size in
                    let r = CGRect(origin: .zero, size: size).insetBy(dx: 8, dy: 8)
                    ThemeState.shared.borrow(skin) { skin.craft.pictureFrame(context, r, isLit ? AppTheme.accentFill : nil, isLit: isLit, seed: 5) }
                }
                .padding(-8)
                .environment(\.colorScheme, skin.panelScheme)
                .allowsHitTesting(false)
            }
            .shadow(color: .black.opacity(0.38), radius: 9, y: 5)
    }
}

// MARK: - Pictures

/// The app itself, small: the bar or the console and the hub of the map that is open.
struct ThemeMiniature: View {
    let facts: HubFacts
    let abilities: [URL]
    static let size = CGSize(width: 1180, height: 760)

    var body: some View {
        let skin = AppTheme.skin, isHud = skin == .inGame, size = Self.size
        let top = isHud ? HudTopStrip.height : ShellBar.height, bottom = isHud ? HudConsole.height : 0, plan = skin.realm.map { RealmPlan($0, size) }
        ZStack {
            SkinGround(isNear: true)
            if let plan {
                HubStage(facts: facts, room: plan.stage.size).frame(width: plan.stage.width, height: plan.stage.height).padding(plan.insets)
                RealmShell(plan: plan, showsSearch: .constant(false), showsGuide: .constant(false))
            } else { VStack(spacing: 0) {
                Group {
                    if isHud { HudTopStrip(showsGuide: .constant(false)) } else { ShellBar(showsSearch: .constant(false), showsGuide: .constant(false)) }
                }
                .frame(height: top)
                .zIndex(1)
                HubStage(facts: facts, room: CGSize(width: size.width, height: size.height - top - bottom))
                    .frame(width: size.width, height: size.height - top - bottom, alignment: .top)
                if isHud { HudConsole(showsSearch: .constant(false), isHub: true, abilities: abilities).zIndex(1) }
            } }
        }
        .environment(\.realmPlan, plan)
        .frame(width: size.width, height: size.height)
        .clipped()
        .environment(\.skinGroundIsPainted, true)
        .environment(\.skinIsStill, true)
        .environment(\.pageWidth, size.width)
        .environment(\.modeAccent, facts.mode.accent)
        .environment(\.colorScheme, skin.groundScheme)
        .environment(\.locale, InterfaceLocale.current)
    }
}

/// Draws the app in all looks, one after the other, and keeps the pictures until there are new matches.
@MainActor
@Observable
final class ThemePreviews {
    static let shared = ThemePreviews()
    private(set) var pictures: [AppSkin: NSImage] = [:]
    @ObservationIgnored private var drawn: [AppSkin: String] = [:]
    @ObservationIgnored private var turn = 0
    @ObservationIgnored private let folder: URL? = {
        let folder = FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask).first?.appendingPathComponent("PrismaticSkinArt/previews", isDirectory: true)
        if let folder { try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true) }
        return folder
    }()

    /// The pictures are on disk and come back when the page is opened.
    func letGo() {
        turn += 1
        (pictures, drawn) = ([:], [:])
    }

    func refresh(_ app: AppState) async {
        turn += 1
        let turn = turn, mode = app.selectedMode, own = HubFactsStore.shared.facts(app)
        let version = Bundle.main.infoDictionary?["CFBundleVersion"] as? String ?? "0"
        let key = Self.hash("\(own.games)|\(own.wins)|\(own.last?.game.id ?? 0)|\(own.picks.map(\.id))|\(app.staticData.championsById.count)|\(InkEngine.version)|\(version)")
        // What was drawn last time is shown at once, even when it is one match behind.
        for skin in AppSkin.allCases where drawn[skin] != "\(mode.rawValue)\(key)" {
            guard let known = stored(skin, mode) else { continue }
            pictures[skin] = known.image
            if known.key == key { drawn[skin] = "\(mode.rawValue)\(key)" }
        }
        guard !app.staticData.championsById.isEmpty, AppSkin.allCases.contains(where: { drawn[$0] != "\(mode.rawValue)\(key)" }) else { return }
        // The page is still being turned.
        try? await Task.sleep(for: .milliseconds(750))
        let abilities = await app.abilityIcons(for: own.last?.game.championId ?? own.next?.id ?? 0)
        for skin in [AppTheme.skin] + AppSkin.allCases.filter({ $0 != AppTheme.skin }) where drawn[skin] != "\(mode.rawValue)\(key)" {
            guard let (image, isWhole) = await draw(skin, app, abilities, while: { self.turn == turn && !Task.isCancelled }) else { return }
            pictures[skin] = NSImage(cgImage: image, size: .zero)
            guard isWhole else { continue }
            drawn[skin] = "\(mode.rawValue)\(key)"
            keep(image, skin, mode, key)
        }
    }

    /// Draws once to find out which pictures it takes, fetches those and draws again.
    private func draw(_ skin: AppSkin, _ app: AppState, _ abilities: [URL], while isWanted: () -> Bool) async -> (CGImage, Bool)? {
        var latest: CGImage?
        for round in 0..<4 {
            try? await Task.sleep(for: .milliseconds(40))
            guard isWanted() else { return nil }
            let (image, missing) = ArtLedger.watch {
                ThemeState.shared.borrow(skin) { () -> CGImage? in
                    let own = HubFactsStore.shared.facts(app)
                    let renderer = ImageRenderer(content: ThemeMiniature(facts: own.isEmpty ? .example(app) : own, abilities: abilities).environment(app))
                    renderer.scale = 0.68
                    renderer.isOpaque = true
                    return renderer.cgImage
                }
            }
            latest = image ?? latest
            if missing.isEmpty || round == 3 { return latest.map { ($0, missing.isEmpty) } }
            await missing.fetch()
        }
        return nil
    }

    // MARK: On disk

    private func stored(_ skin: AppSkin, _ mode: AppGameMode) -> (image: NSImage, key: String)? {
        let start = "\(skin.rawValue)-\(mode.index)-"
        guard let folder, let name = (try? FileManager.default.contentsOfDirectory(atPath: folder.path))?.first(where: { $0.hasPrefix(start) }), let image = NSImage(contentsOf: folder.appendingPathComponent(name)) else { return nil }
        return (image, String(name.dropFirst(start.count).prefix { $0 != "." }))
    }

    private func keep(_ image: CGImage, _ skin: AppSkin, _ mode: AppGameMode, _ key: String) {
        guard let folder else { return }
        let start = "\(skin.rawValue)-\(mode.index)-"
        Task.detached(priority: .utility) {
            guard let data = NSBitmapImageRep(cgImage: image).representation(using: .jpeg, properties: [.compressionFactor: 0.88]) else { return }
            for old in (try? FileManager.default.contentsOfDirectory(atPath: folder.path)) ?? [] where old.hasPrefix(start) { try? FileManager.default.removeItem(at: folder.appendingPathComponent(old)) }
            try? data.write(to: folder.appendingPathComponent("\(start)\(key).jpg"), options: .atomic)
        }
    }

    /// The same text gives the same short name in every session.
    private static func hash(_ text: String) -> String {
        String(text.utf8.reduce(UInt64(0xcbf29ce484222325)) { ($0 ^ UInt64($1)) &* 0x100000001b3 }, radix: 16)
    }
}

extension HubFacts {
    /// Made-up matches for the pictures of the looks while there are no real ones.
    @MainActor static func example(_ app: AppState) -> HubFacts {
        let mode = app.selectedMode, ids = [222, 103, 157, 99, 21, 360, 875, 22]
        let wins = [true, true, false, true, true, true, false, true, false, true, true, false, true, true, false, false, true, true]
        var facts = HubFacts(mode: mode)
        facts.recent = wins.enumerated().map { i, win in
            Game(id: Int64(i + 1), championId: ids[(i * 3) % ids.count], win: win, kills: 6 + (i * 5) % 11, deaths: 3 + (i * 7) % 6, assists: 11 + (i * 11) % 15, placement: mode == .arena ? (win ? 1 + i % 3 : 4 + i % 3) : 0)
        }
        facts.last = Last(game: facts.recent[0], damage: 38_412, minutes: 19, winRate: 61.5, games: 26)
        facts.picks = ids.enumerated().map { i, id in Pick(id: id, swapRank: mode == .aram && i < 3 ? i + 1 : nil, games: 26 - i * 2, wins: 16 - i, pentas: i == 0 ? 2 : (i == 3 ? 1 : 0)) }
        facts.seats = facts.picks.sorted { $0.winRate > $1.winRate }
        (facts.games, facts.wins, facts.pentas, facts.hours) = (148, 82, 4, 46)
        facts.averages = (9.4, 6.1, 17.8)
        (facts.todayWins, facts.todayLosses, facts.gamesLeft) = (2, 1, 3)
        facts.standing = Standing(name: "Gold II", points: "1,240 LP", next: "60 LP to go", goal: "1,300", fraction: 0.4, height: 0.42, color: AppTheme.gold, tier: .gold)
        facts.rewards = app.staticData.namedArenaAugmentsSorted.filter { $0.iconURL != nil }.prefix(3).enumerated().map { i, augment in
            Reward(id: "\(augment.id)", name: augment.title, icon: augment.iconURL, championId: nil, color: AppTheme.color(for: augment.rarity), value: ["68%", "64%", "59%"][i], isGood: true)
        }
        return facts
    }
}
