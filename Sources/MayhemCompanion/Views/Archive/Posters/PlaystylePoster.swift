import AppKit
import SwiftUI

/// What goes on a poster, in plain words.
struct PosterFacts {
    struct Face: Identifiable { let id: Int; let champion: ChampionSummary?; let name: String; let games: Int; let rate: Double }
    struct Mate: Identifiable { let id: String; let name: String; let games: Int; let rate: Double }
    struct Deed: Identifiable { let id: String; let title: String; let value: String; let champion: ChampionSummary?; let name: String }

    let name, map, dates, style, line: String
    let games, wins, kills, deaths, assists, champions, days: Int
    let rate: Double
    let damage: String
    let faces: [Face]
    let mates: [Mate]
    let deeds: [Deed]
    let axes: [DNAAxis]
    let mode: AppGameMode

    var hero: Face? { faces.first }
    var percent: String { Self.percent(rate) }
    static func percent(_ rate: Double) -> String { String(format: "%.1f%%", rate) }
    static func games(_ n: Int) -> String { "\(n.formatted()) \(n == 1 ? "game" : "games")" }

    init(_ recap: MayhemRecapPosterData, dna: PlaystyleDNA, overview: ArchiveOverviewMetrics, championsById: [Int: ChampionSummary], mode: AppGameMode) {
        (name, map, dates) = (recap.summonerName, recap.modeTitle, recap.dateRangeLabel)
        (style, line) = (AppTheme.sentenceCase(dna.archetypeTitle), AppTheme.sentenceCase(dna.archetypeSubtitle))
        (games, wins, rate) = (overview.totalGames, overview.wins, overview.winRate)
        (kills, deaths, assists) = (recap.totalKills, recap.totalDeaths, recap.totalAssists)
        (champions, days) = (recap.uniqueChampionsPlayed, recap.activity.totalActiveDays)
        damage = recap.totalDamageDealt >= 10_000_000 ? "\((recap.totalDamageDealt / 1_000_000).formatted()) million" : recap.totalDamageDealt.formatted()
        faces = recap.topChampions.map { Face(id: $0.championId, champion: championsById[$0.championId], name: championsById[$0.championId]?.name ?? "#\($0.championId)", games: $0.games, rate: $0.winRate) }
        mates = recap.topTeammates.map { Mate(id: $0.id, name: $0.displayName.components(separatedBy: "#").first ?? $0.displayName, games: $0.games, rate: $0.winRate) }
        deeds = recap.records.map { Deed(id: $0.id, title: ["kills": "Most kills", "damage": "Most damage", "fastest": "Fastest win", "spree": "Longest spree", "snowball": "Snowballs hit"][$0.id] ?? $0.title, value: $0.value, champion: championsById[$0.championId], name: $0.championName) }
        axes = dna.axes
        self.mode = mode
    }
}

/// One sheet about a player, made the way the look in use would make it: a church window, a tarot card, a wanted bill,
/// a scoreboard, a gig poster, a loading screen, or the work of one of the five regions.
struct PlaystylePoster: View {
    static let size = CGSize(width: 1080, height: 1530)
    let facts: PosterFacts

    var body: some View {
        ZStack(alignment: .topLeading) {
            SkinGround()
            switch AppTheme.skin {
            case .stainedGlass: GlassPoster(facts: facts)
            case .arcana: ArcanaPoster(facts: facts)
            case .bountyBoard: BountyPoster(facts: facts)
            case .inGame: HudPoster(facts: facts)
            case .mayhem: MayhemPoster(facts: facts)
            case .roster: RosterPoster(facts: facts)
            case .ionia, .piltover, .shadowIsles, .starGuardian, .freljord: RealmPoster(facts: facts)
            }
        }
        .frame(width: Self.size.width, height: Self.size.height, alignment: .topLeading)
        .clipped()
        .environment(\.skinGroundIsPainted, true)
        .environment(\.skinIsStill, true)
        .environment(\.pageWidth, Self.size.width)
        .environment(\.colorScheme, AppTheme.skin.groundScheme)
        .environment(\.locale, InterfaceLocale.current)
    }

    /// Draws it off screen. The first try finds out which pictures it takes, the later ones have them.
    @MainActor static func picture(_ facts: PosterFacts, app: AppState) async -> CGImage? {
        let skin = AppTheme.skin
        var latest: CGImage?
        for round in 0..<5 {
            let (image, missing) = ArtLedger.watch {
                ThemeState.shared.borrow(skin) { () -> CGImage? in
                    let renderer = ImageRenderer(content: PlaystylePoster(facts: facts).environment(app))
                    renderer.scale = 2
                    renderer.isOpaque = true
                    return renderer.cgImage
                }
            }
            latest = image ?? latest
            if missing.isEmpty || round == 4 { break }
            await missing.fetch()
        }
        return latest
    }

    nonisolated static func png(_ image: CGImage) async -> Data? {
        await Task.detached(priority: .userInitiated) { NSBitmapImageRep(cgImage: image).representation(using: .png, properties: [:]) }.value
    }
}

// MARK: - Shared by the posters

/// Lettering that follows a circle. Below the middle it turns around, so nothing stands on its head.
struct RingText: View {
    let words: [String]
    let role: SkinTextRole
    let size: CGFloat
    let color: Color
    /// Of the line the letters stand on, in shares of half the width.
    var reach: CGFloat = 0.86
    var tracking: CGFloat = 0.4

    var body: some View {
        let words = words, font = Font(SkinType.ctFont(role, size)), color = color, reach = reach, tracking = tracking, size = size
        Canvas { context, box in
            let o = CGPoint(x: box.width / 2, y: box.height / 2), R = min(box.width, box.height) / 2 * reach
            for (i, word) in words.enumerated() {
                let middle = CGFloat(i) * 360 / CGFloat(max(1, words.count)), isLow = cos(middle * .pi / 180) < -0.01
                let letters = word.map { context.resolve(Text(String($0)).font(font).foregroundStyle(color)) }, widths = letters.map { $0.measure(in: CGSize(width: 999, height: 999)).width + tracking }
                let r = isLow ? R + size * 0.56 : R, turn = 180 / .pi / r
                var along = -widths.reduce(0, +) / 2
                for (letter, width) in zip(letters, widths) {
                    let angle = middle + (along + width / 2) * turn * (isLow ? -1 : 1)
                    var c = context
                    let p = CGPoint.dial(o, r, angle)
                    c.translateBy(x: p.x, y: p.y)
                    c.rotate(by: .degrees(Double(angle + (isLow ? 180 : 0))))
                    let m = letter.measure(in: CGSize(width: 999, height: 999)), base = letter.firstBaseline(in: m)
                    c.draw(letter, in: CGRect(x: -m.width / 2, y: -base, width: m.width, height: m.height))
                    along += width
                }
            }
        }
        .accessibilityHidden(true)
    }
}

extension DNAAxis {
    /// Short enough to stand on a ring.
    var legend: String { id == "surv" ? "KDA \(figure)" : "\(title) \(figure)" }
}
