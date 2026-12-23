import SwiftUI

// MARK: - Ranks

/// The nine ranks a challenge climbs through.
enum ChallengeRank {
    static let all = ["IRON", "BRONZE", "SILVER", "GOLD", "PLATINUM", "DIAMOND", "MASTER", "GRANDMASTER", "CHALLENGER"]

    static func title(_ level: String?) -> String { LCUChallenge.tierRank(level) == 0 ? "No rank yet" : AppTheme.sentenceCase(level ?? "") }

    static func tier(_ level: String?) -> MayhemRankTier? {
        let name = (level ?? "").uppercased()
        return name == "CHALLENGER" ? .mythic : MayhemRankTier.allCases.first { $0.title == name && $0 != .wood && $0 != .mythic }
    }

    @MainActor static func color(_ level: String?) -> Color { tier(level)?.accentColor ?? AppTheme.inkSecondary }

    /// What the next rank takes, in words.
    static func goal(_ challenge: LCUChallenge) -> String {
        if challenge.isMaxTier { return "As high as it goes" }
        guard let left = challenge.remainingToNextTier else { return title(challenge.currentLevel) }
        return "\(number(ceil(left))) more for \(title(challenge.nextLevel))"
    }

    static func number(_ value: Double?) -> String {
        guard let value, value.isFinite else { return "0" }
        return value == value.rounded() ? Int(value).formatted() : String(format: "%.1f", value)
    }
}

/// The crest of a rank, or an empty shield before the first one.
struct ChallengeCrest: View {
    let level: String?
    var size: CGFloat = 56

    var body: some View {
        if let tier = ChallengeRank.tier(level) { MayhemRankCrestView(tier: tier, size: size) } else { SkinCrest(height: 0, color: AppTheme.inkMuted, size: size).opacity(0.7) }
    }
}

// MARK: - A challenge that is nearly there

/// A challenge close to its next rank, with the champions that would get it there.
struct ChallengeCard: View {
    let challenge: LCUChallenge
    /// Champions still missing, the ones you play most first.
    let next: [Int]
    var isLit = false
    let action: () -> Void
    @Environment(AppState.self) private var app
    @State private var isHovered = false

    var body: some View {
        Button(action: action) {
            VStack(alignment: .leading, spacing: 11) {
                HStack(alignment: .top, spacing: 15) {
                    ChallengeCrest(level: challenge.nextLevel ?? challenge.currentLevel, size: 84)
                    VStack(alignment: .leading, spacing: 3) {
                        Text(challenge.name).font(AppTheme.name(20, challenge.name)).foregroundStyle(isHovered || isLit ? AppTheme.accent : AppTheme.inkPrimary).lineLimit(2).fixedSize(horizontal: false, vertical: true)
                        Text(ChallengeRank.goal(challenge)).font(AppTheme.font(16, .semibold)).foregroundStyle(ChallengeRank.color(challenge.nextLevel)).lineLimit(1).minimumScaleFactor(0.8)
                        if let text = challenge.descriptionShort ?? challenge.description { Text(text).font(AppTheme.font(13.5)).foregroundStyle(AppTheme.inkSecondary).lineLimit(2).fixedSize(horizontal: false, vertical: true) }
                    }
                    Spacer(minLength: 0)
                }
                Spacer(minLength: 0)
                SkinMeter(challenge.progressFraction, color: ChallengeRank.color(challenge.nextLevel), segments: 20).frame(height: 10)
                HStack(spacing: 7) {
                    if next.isEmpty {
                        Text("\(ChallengeRank.number(challenge.currentValue)) of \(ChallengeRank.number(challenge.nextTierThreshold))").font(AppTheme.font(14)).foregroundStyle(AppTheme.inkSecondary)
                    } else {
                        Text("Play").font(AppTheme.font(14)).foregroundStyle(AppTheme.inkSecondary)
                        ForEach(next.prefix(7), id: \.self) { ChampionAvatarView(champion: app.staticData.championsById[$0], size: 34).help(app.championName($0)) }
                    }
                }
                .frame(height: 38)
            }
            .padding(15)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            .skinPlate(AppTheme.panel, isLit ? AppTheme.accent : .clear)
            .contentShape(Rectangle())
        }
        .buttonStyle(PressStyle())
        .skinHover(isHovered)
        .onHover { isHovered = $0 }
        .accessibilityElement(children: .combine)
    }
}

// MARK: - The way up

/// All nine ranks with what each of them takes, and how far you are.
struct RankLadder: View {
    let challenge: LCUChallenge

    var body: some View {
        let steps = ChallengeRank.all.compactMap { level in challenge.thresholdValue(for: level).map { (level: level, value: $0) } }
        let own = LCUChallenge.tierRank(challenge.currentLevel)
        if steps.count > 1 {
            VStack(spacing: 9) {
                HStack(alignment: .top, spacing: 0) {
                    ForEach(steps, id: \.level) { step in
                        let rank = LCUChallenge.tierRank(step.level)
                        VStack(spacing: 2) {
                            ChallengeCrest(level: step.level, size: rank == own ? 58 : 46).frame(height: 58).saturation(rank <= own ? 1 : 0.1).opacity(rank <= own ? 1 : 0.45)
                            Text(ChallengeRank.title(step.level)).font(AppTheme.font(13, rank == own ? .semibold : .regular)).foregroundStyle(rank == own ? AppTheme.inkPrimary : AppTheme.inkSecondary)
                            Text(ChallengeRank.number(step.value)).font(AppTheme.font(14.5, .semibold)).foregroundStyle(rank <= own ? AppTheme.inkPrimary : AppTheme.inkSecondary)
                        }
                        .lineLimit(1)
                        .minimumScaleFactor(0.6)
                        .frame(maxWidth: .infinity)
                        .accessibilityElement(children: .combine)
                    }
                }
                SkinMeter(Self.position(challenge.currentValue ?? 0, steps.map(\.value)), color: ChallengeRank.color(challenge.currentLevel), segments: steps.count * 4).frame(height: 13)
            }
        } else if let next = challenge.nextTierThreshold {
            VStack(alignment: .leading, spacing: 7) {
                HStack {
                    Text("\(ChallengeRank.number(challenge.currentValue)) of \(ChallengeRank.number(next))").foregroundStyle(AppTheme.inkPrimary)
                    Spacer()
                    Text(ChallengeRank.goal(challenge)).foregroundStyle(ChallengeRank.color(challenge.nextLevel))
                }
                .font(AppTheme.font(15, .semibold))
                SkinMeter(challenge.progressFraction, color: ChallengeRank.color(challenge.nextLevel), segments: 36).frame(height: 13)
            }
        }
    }

    /// Where a value stands between the ranks, which are drawn at even distances.
    nonisolated static func position(_ value: Double, _ steps: [Double]) -> Double {
        guard let first = steps.first, first > 0 else { return 0 }
        let n = Double(steps.count)
        if value < first { return value / first * 0.5 / n }
        for i in 1..<steps.count where value < steps[i] { return (Double(i) - 0.5 + (value - steps[i - 1]) / max(0.0001, steps[i] - steps[i - 1])) / n }
        return 1
    }
}

// MARK: - Who is done

/// Every champion a challenge asks for: the missing ones first, those you play most in front.
struct DoneWall: View {
    enum Part: String, CaseIterable { case missing = "To do", done = "Done", all = "All" }

    let champions: [ChampionSummary]
    let done: Set<Int>
    let open: (Int) -> Void
    @Environment(AppState.self) private var app
    @State private var part: Part = .missing
    @State private var search = ""

    var body: some View {
        let left = champions.filter { !done.contains($0.id) }.count
        let shown = champions.filter { champion in
            guard search.isEmpty || champion.name.localizedCaseInsensitiveContains(search) else { return false }
            return part == .all || (part == .done) == done.contains(champion.id)
        }.sorted { a, b in
            let x = app.cachedChampionStatsById[a.id]?.games ?? 0, y = app.cachedChampionStatsById[b.id]?.games ?? 0
            return x != y ? x > y : a.name < b.name
        }
        VStack(alignment: .leading, spacing: 14) {
            FilterLine(hint: "Search champions", search: $search, title: left == 0 ? "Every champion is done" : "\(left) \(left == 1 ? "champion" : "champions") to go") {
                SkinTabs(Part.allCases, selection: $part, padding: 10) { $0.rawValue }
            }
            if shown.isEmpty {
                NothingFound(title: "Nobody here", hint: part == .missing ? "You have done this with everybody." : "Nobody fits this search.", action: ("Show everybody", { search = ""; part = .all }))
            } else {
                LazyVGrid(columns: [GridItem(.adaptive(minimum: 84, maximum: 116), spacing: 10)], spacing: 14) {
                    ForEach(shown) { champion in DoneFace(champion: champion, isDone: done.contains(champion.id)) { open(champion.id) } }
                }
            }
        }
        .padding(18)
        .skinPlate(AppTheme.panel, clips: false, isLong: true)
        .onAppear { if left == 0 { part = .all } }
    }
}

/// One champion of the wall, with a tick once it is done.
private struct DoneFace: View {
    let champion: ChampionSummary
    let isDone: Bool
    let action: () -> Void
    @Environment(AppState.self) private var app
    @State private var isHovered = false

    var body: some View {
        let own = app.cachedChampionStatsById[champion.id]
        Button(action: action) {
            VStack(spacing: 4) {
                ChampionAvatarView(champion: champion, size: 64, borderColor: isDone ? AppTheme.win : nil, monochrome: isDone)
                    .overlay(alignment: .bottomTrailing) {
                        if isDone { SkinGlyph(.check, size: 13).foregroundStyle(AppTheme.ink(on: AppTheme.win)).frame(width: 23, height: 23).skinFill(AppTheme.win).offset(x: 5, y: 4) }
                    }
                Text(champion.name).font(AppTheme.font(13.5, .semibold)).foregroundStyle(isHovered ? AppTheme.accent : (isDone ? AppTheme.inkSecondary : AppTheme.inkPrimary)).lineLimit(1).minimumScaleFactor(0.7)
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(PressStyle())
        .skinHover(isHovered)
        .onHover { isHovered = $0 }
        .help(own.map { "\(champion.name): \(Int($0.winRate.rounded()))% won in \($0.games) games" } ?? "\(champion.name): not played yet")
        .accessibilityLabel("\(champion.name), \(isDone ? "done" : "to do")")
    }
}

// MARK: - Titles

/// A title in the skin's largest letters.
struct TitlePlate: View {
    let title: String
    var size: CGFloat = 50
    var color: Color = AppTheme.inkPrimary

    var body: some View {
        switch AppTheme.skin {
        case .bountyBoard: PosterLine(text: title.uppercased(), height: size * 0.92, color: color == AppTheme.inkPrimary ? BountyCraft.ink : color, stretch: 1.3, alignment: .leading)
        case .mayhem: TapeLabel(text: title, size: size * 0.8, color: MayhemCraft.yellow, seed: 31)
        default: Text(title).font(AppTheme.name(size, title)).foregroundStyle(color).lineLimit(1).minimumScaleFactor(0.4)
        }
    }
}
