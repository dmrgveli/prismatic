import SwiftUI

// MARK: - A friend's figures

/// Everything the squad pages say about one player in the chosen mode.
struct SquadPlayer: Identifiable {
    let member: SquadMemberRecord
    let isYou: Bool
    let matches: [ArchivedMatch]
    let overview: ArchiveOverviewMetrics
    /// Won, or in the upper half of the Arena. Per cent.
    let winRate: Double
    let firstPlaces: Int
    let averagePlace: Double
    let champions: [ChampionArchiveStat]
    let axes: [DNAAxis]
    let archetype: String
    let taken: Int
    /// Part in the team's kills and share of its damage. Per cent, nought when the archive has no such data.
    let partInKills: Double
    let damageShare: Double
    let helped: Int
    let damagePerGold: Double
    let minionsAMinute: Double
    let vision: Double

    var id: String { member.id }
    var games: Int { overview.totalGames }
    var name: String { String(member.riotId.split(separator: "#").first ?? "Unknown") }
    var champion: Int? { champions.first?.championId }

    init(_ member: SquadMemberRecord, mode: AppGameMode, isYou: Bool) {
        let list = member.matches(for: mode), count = Double(max(list.count, 1)), arena = MatchArchiveService.computeArenaOverviewMetrics(list), dna = MatchArchiveService.computePlaystyleDNA(list)
        func average(_ values: [Double]) -> Double { values.isEmpty ? 0 : values.reduce(0, +) / Double(values.count) }
        self.member = member
        self.isYou = isYou
        matches = list
        overview = MatchArchiveService.computeOverviewMetrics(list)
        winRate = mode == .arena ? arena.top4Rate : overview.winRate
        firstPlaces = arena.firstPlaces
        averagePlace = arena.avgPlacement
        champions = MatchArchiveService.aggregateByChampion(list).sorted { $0.games != $1.games ? $0.games > $1.games : $0.winRate > $1.winRate }
        axes = dna.axes
        archetype = list.isEmpty ? "" : AppTheme.sentenceCase(dna.archetypeTitle)
        damagePerGold = dna.avgDamagePer1kGold
        taken = list.isEmpty ? 0 : list.reduce(0) { $0 + $1.totalTanked } / list.count
        partInKills = average(list.map(\.killParticipation).filter { $0 > 0 }) * 100
        damageShare = average(list.map(\.teamDamagePercentage).filter { $0 > 0 }) * 100
        helped = list.isEmpty ? 0 : list.reduce(0) { $0 + $1.totalAllySupport } / list.count
        minionsAMinute = list.reduce(0) { $0 + $1.csPerMinute } / count
        vision = Double(list.reduce(0) { $0 + $1.visionScore }) / count
    }
}

// MARK: - Two players

/// A figure two players are measured by.
struct DuelFigure: Identifiable {
    let title: String
    let left, right: Double
    let text: (Double) -> String
    var lowerWins = false
    /// Nought means the archive does not know it.
    var needsData = true
    var id: String { title }

    init(_ title: String, _ left: Double, _ right: Double, lowerWins: Bool = false, needsData: Bool = true, text: @escaping (Double) -> String) {
        self.title = title
        self.left = left
        self.right = right
        self.text = text
        self.lowerWins = lowerWins
        self.needsData = needsData
    }

    func label(_ value: Double) -> String { needsData && value <= 0 ? "Unknown" : text(value) }

    /// -1 when the left player is better, 1 for the right one.
    var winner: Int {
        if needsData, left <= 0 || right <= 0 { return 0 }
        guard left != right else { return 0 }
        return (left > right) != lowerWins ? -1 : 1
    }
}

/// Both figures with their bars growing out of the middle.
struct DuelRow: View {
    let figure: DuelFigure
    let leftColor, rightColor: Color
    @Environment(\.pageWidth) private var pageWidth

    var body: some View {
        let most = max(figure.left, figure.right, 0.0001), wide = pageWidth > 860
        HStack(spacing: 12) {
            Text(figure.label(figure.left)).font(AppTheme.font(17, .semibold)).foregroundStyle(figure.winner == -1 ? leftColor : AppTheme.inkSecondary).frame(width: 92, alignment: .leading)
            SkinMeter(figure.left / most, color: leftColor).scaleEffect(x: -1).frame(height: 10).opacity(figure.winner == 1 ? 0.5 : 1)
            Text(figure.title).font(AppTheme.font(15)).foregroundStyle(AppTheme.inkPrimary).lineLimit(1).minimumScaleFactor(0.7).frame(width: wide ? 190 : 130)
            SkinMeter(figure.right / most, color: rightColor).frame(height: 10).opacity(figure.winner == -1 ? 0.5 : 1)
            Text(figure.label(figure.right)).font(AppTheme.font(17, .semibold)).foregroundStyle(figure.winner == 1 ? rightColor : AppTheme.inkSecondary).frame(width: 92, alignment: .trailing)
        }
        .padding(.horizontal, 18)
        .padding(.vertical, 9)
        .overlay(alignment: .bottom) { SkinRule() }
        .accessibilityElement(children: .combine)
    }
}

/// Two players facing each other, their playstyles drawn over one another between them.
struct DuelStage: View {
    let left, right: SquadPlayer
    let score: (left: Int, right: Int)
    let leftColor, rightColor: Color
    let half: String
    @Environment(AppState.self) private var app
    @Environment(\.pageWidth) private var pageWidth

    var body: some View {
        let card = min(236, max(150, pageWidth * 0.19))
        HStack(alignment: .center, spacing: 18) {
            portrait(left, leftColor).frame(width: card)
            VStack(spacing: 6) {
                HStack(alignment: .firstTextBaseline, spacing: 16) {
                    Figure("\(score.left)", size: 54, color: score.left >= score.right ? leftColor : AppTheme.inkSecondary)
                    Text("to").font(AppTheme.font(18)).foregroundStyle(AppTheme.inkSecondary)
                    Figure("\(score.right)", size: 54, color: score.right >= score.left ? rightColor : AppTheme.inkSecondary)
                }
                if left.games > 0, right.games > 0 {
                    if AppTheme.skin == .bountyBoard {
                        PlaystyleWheel(axes: left.axes, other: right.axes, colors: (leftColor, rightColor)).frame(height: min(296, pageWidth * 0.27)).padding(.horizontal, 12).padding(.vertical, 24).skinPlate(AppTheme.panel).padding(.bottom, 8)
                    } else {
                        PlaystyleWheel(axes: left.axes, other: right.axes, colors: (leftColor, rightColor)).frame(height: min(330, pageWidth * 0.29)).padding(.bottom, 6)
                    }
                    HStack(spacing: 22) {
                        legend(left, leftColor)
                        legend(right, rightColor)
                    }
                } else {
                    Text("Both need games in this mode before their playstyles can be drawn.").font(AppTheme.font(15)).foregroundStyle(AppTheme.inkSecondary).multilineTextAlignment(.center).frame(maxWidth: 280).padding(.vertical, 40)
                }
            }
            .frame(maxWidth: .infinity)
            portrait(right, rightColor).frame(width: card)
        }
    }

    private func portrait(_ player: SquadPlayer, _ color: Color) -> some View {
        ChampCard(
            champion: player.champion.flatMap { app.staticData.championsById[$0] }, top: player.games == 0 ? "No games yet" : String(format: half.isEmpty ? "%.1f%% won" : "%.1f%% \(half)", player.winRate), name: player.name,
            note: player.games == 0 ? "" : "\(player.games.formatted()) games", color: color, isLit: player.isYou, seed: player.isYou ? 4 : 9
        )
    }

    private func legend(_ player: SquadPlayer, _ color: Color) -> some View {
        HStack(spacing: 7) {
            SkinMark(color, height: 18)
            Text("\(player.name), \(player.archetype)").font(AppTheme.font(14)).foregroundStyle(AppTheme.inkSecondary).lineLimit(1)
        }
    }
}

// MARK: - To share

/// The table as a picture for friends.
struct SquadPoster: View {
    let players: [SquadPlayer]
    let modeName: String
    let half: String
    let date: Date
    @Environment(AppState.self) private var app

    static let width: CGFloat = 940

    var body: some View {
        VStack(alignment: .leading, spacing: 22) {
            HStack(alignment: .firstTextBaseline) {
                Text("The squad").font(AppTheme.title(50)).foregroundStyle(AppTheme.inkPrimary)
                Spacer()
                Text("\(modeName), \(date.formatted(.dateTime.day().month(.wide).year().locale(InterfaceLocale.current)))").font(AppTheme.font(18)).foregroundStyle(AppTheme.inkSecondary)
            }
            ChampWall(width: 190) { ForEach(Array(players.filter { $0.games > 0 }.prefix(4).enumerated()), id: \.element.id) { i, player in SquadCard(player: player, isFirst: i == 0, half: half) } }
            VStack(spacing: 0) {
                ForEach(Array(players.enumerated()), id: \.element.id) { i, player in
                    ListRow(place: i + 1, face: .champion(player.champion.flatMap { app.staticData.championsById[$0] }, nil), title: player.member.riotId, note: player.games == 0 ? "No games in this mode" : player.archetype, cells: SquadCard.cells(player, half: half))
                }
            }
            .padding(.vertical, 5)
            .padding(.horizontal, 4)
            .skinPlate(AppTheme.panel, clips: false)
            HStack(spacing: 8) {
                PrismMark(size: 18)
                Text("Made with Prismatic").font(AppTheme.font(14)).foregroundStyle(AppTheme.inkSecondary)
            }
        }
        .padding(34)
        .frame(width: Self.width)
        .environment(\.pageWidth, Self.width - 68)
        .environment(\.skinIsStill, true)
        .skinGround()
    }
}

/// A friend, shown as the champion they play most.
struct SquadCard: View {
    let player: SquadPlayer
    let isFirst: Bool
    let half: String
    var action: (() -> Void)?
    @Environment(AppState.self) private var app

    var body: some View {
        ChampCard(
            champion: player.champion.flatMap { app.staticData.championsById[$0] }, top: player.games == 0 ? "No games yet" : String(format: half.isEmpty ? "%.1f%% won" : "%.1f%% \(half)", player.winRate), name: player.name,
            note: player.games == 0 ? "" : "\(player.games.formatted()) games, \(String(format: "%.1f", player.overview.avgKDA)) KDA", color: player.games == 0 ? AppTheme.inkSecondary : (player.winRate >= 50 ? AppTheme.win : AppTheme.loss), isLit: isFirst,
            seed: abs(player.name.unicodeScalars.reduce(7) { $0 &* 31 &+ Int($1.value) }) % 90, action: action
        )
    }

    static func cells(_ player: SquadPlayer, half: String) -> [RowCell] {
        guard player.games > 0 else { return [] }
        return [
            RowCell(String(format: "%.1f%%", player.winRate), half.isEmpty ? "won" : half, player.winRate >= 50 ? AppTheme.win : AppTheme.loss, width: 66), RowCell(player.games.formatted(), "games", width: 60), RowCell(String(format: "%.2f", player.overview.avgKDA), "KDA", width: 52),
            RowCell(player.overview.avgDamage.formatted(), "damage a game", width: 100), RowCell("\(player.overview.totalPentas)", player.overview.totalPentas == 1 ? "pentakill" : "pentakills", player.overview.totalPentas > 0 ? AppTheme.gold : AppTheme.inkSecondary, width: 74)
        ]
    }
}
