import SwiftUI
import AppKit

// MARK: - Rank crest

@MainActor
private enum MayhemRankEmblemCache {
    private static var images: [String: NSImage] = [:]

    static func image(for tier: MayhemRankTier) -> NSImage? {
        let name = tier.assetName
        if let cached = images[name] { return cached }

        let candidates: [URL?] = [
            Bundle.main.url(forResource: name, withExtension: "png", subdirectory: "RankEmblems"),
            Bundle.main.bundleURL.appendingPathComponent("Contents/Resources/RankEmblems/\(name).png"),
            URL(fileURLWithPath: FileManager.default.currentDirectoryPath)
                .appendingPathComponent("docs/rank_emblems/\(name).png")
        ]

        for candidate in candidates.compactMap({ $0 }) {
            if FileManager.default.fileExists(atPath: candidate.path),
               let img = NSImage(contentsOf: candidate) {
                images[name] = img
                return img
            }
        }
        return nil
    }
}

public struct MayhemRankCrestView: View {
    let tier: MayhemRankTier
    let size: CGFloat

    public init(tier: MayhemRankTier, size: CGFloat = 56) {
        self.tier = tier
        self.size = size
    }

    public var body: some View {
        Group {
            if AppTheme.skin == .inGame, let emblem = MayhemRankEmblemCache.image(for: tier) {
                // The pictures sit on black; on the console only their light should show.
                Image(nsImage: emblem).resizable().scaledToFit().scaleEffect(1.18).blendMode(.screen)
            } else {
                SkinCrest(height: Double(tier.rawValue) / 10, color: tier.accentColor, size: size)
            }
        }
        .frame(width: size, height: size)
        .accessibilityLabel(AppTheme.sentenceCase(tier.title))
    }
}

// MARK: - Full ARAM: Mayhem Ranked Ladder, Merit Fairness & Deep Analytics View

public struct MayhemRankedView: View {
    @Environment(AppState.self) private var appState
    let matches: [ArchivedMatch]

    @State private var expandedLedgerId: Int64? = nil

    private struct RankedCacheKey: Equatable {
        let matchFP: MatchFingerprint
        let champCount: Int
        let opggCount: Int
    }
    @State private var profileCache = ArchiveViewCacheBox<RankedCacheKey, MayhemRankedProfile>()

    public init(matches: [ArchivedMatch]) {
        self.matches = matches
    }

    private var profile: MayhemRankedProfile {
        let key = RankedCacheKey(
            matchFP: MatchFingerprint(matches),
            champCount: appState.staticData.championsById.count,
            opggCount: appState.opggAramById.count
        )
        return profileCache.get(for: key) {
            appState.mayhemRankedProfile(for: matches)
        }
    }

    public var body: some View {
        let p = profile
        if p.totalMayhemGames == 0 {
            EmptyStage("No rank yet", message: appState.isInspectingOtherPlayer ? "There is no ARAM: Mayhem game in this player's recent history." : "Prismatic gives you a rank of its own, from Wood to Mythic. It needs your ARAM: Mayhem matches for that.") {
                if !appState.isInspectingOtherPlayer {
                    Button("Fetch all matches") { Task { await appState.syncHistoryFromClient() } }.buttonStyle(EditorialPrimaryButtonStyle()).disabled(!appState.isConnected || appState.isSyncingHistory)
                }
            }
        } else {
            ScrollView {
                VStack(alignment: .leading, spacing: 28) {
                    throne(p)
                    road(p)
                    EvenGrid(minimum: 390, spacing: 18) {
                        TrendChart(title: "Your rating, game by game", unit: "", points: p.history.suffix(40).map { entry in
                            TrendChart.Point(id: "\(entry.id)", value: entry.mmrAfter, isWin: entry.win, name: appState.championName(entry.championId), note: "\(signed(entry.lpDelta)), rating \(Int(entry.mmrAfter.rounded()).formatted())")
                        }, color: p.tier.accentColor, height: 176, isRating: true)
                        grades(p)
                    }
                    sides(p)
                    movers(p)
                    recent(p)
                    Text("This rank is Prismatic's own; Riot has none for ARAM. A win gives points and a loss takes them. Playing well makes a win worth more, and doing your part makes a loss cost less, so being carried does not climb the ladder. Your hidden rating settles faster the more you play.")
                        .font(AppTheme.font(14)).foregroundStyle(AppTheme.inkSecondary).lineSpacing(3).frame(maxWidth: 760, alignment: .leading)
                }
                .padding(EdgeInsets(top: 8, leading: 22, bottom: 30, trailing: 22))
            }
            .scrollIndicators(.never)
        }
    }

    private func signed(_ lp: Int) -> String { lp > 0 ? "+\(lp) LP" : "\(lp) LP" }

    // MARK: Where you stand

    private func throne(_ p: MayhemRankedProfile) -> some View {
        let target = AppTheme.sentenceCase(p.nextRankTargetLabel)
        let share: Double = p.tier.hasDivisions ? Double(p.lp) / 100 : (p.tier == .master ? Double(p.lp) / 200 : (p.tier == .grandmaster ? Double(p.lp - 200) / 250 : 1))
        let words = p.isCalibrating ? "Your first five games decide where you start." : (p.demotionShieldActive ? "One more loss could cost you the tier. You are protected for now."
            : (p.tier == .mythic ? "There is nothing above you. Keep it that way." : (p.tier.hasDivisions && p.lp >= 75 ? "One good win takes you to \(target)." : (p.mmrGap >= 60 ? "You play better than your rank. \(target) is coming." : "Next stop: \(target)."))))
        return ViewThatFits(in: .horizontal) {
            HStack(spacing: 34) {
                MayhemRankCrestView(tier: p.tier, size: 200)
                VStack(alignment: .leading, spacing: 16) {
                    rankTitle(p, words, share)
                    rankFigures(p)
                }
                .frame(minWidth: 460, maxWidth: .infinity)
            }
            VStack(spacing: 16) {
                HStack(spacing: 20) {
                    MayhemRankCrestView(tier: p.tier, size: 132)
                    rankTitle(p, words, share)
                }
                rankFigures(p)
            }
        }
        .padding(24)
        .frame(maxWidth: .infinity)
        .skinPlate(AppTheme.panel, p.tier.accentColor)
    }

    private func rankTitle(_ p: MayhemRankedProfile, _ words: String, _ share: Double) -> some View {
        VStack(alignment: .leading, spacing: 9) {
            HStack(alignment: .firstTextBaseline, spacing: 14) {
                Text(rankName(p.rankDisplayTitle)).font(AppTheme.title(52)).foregroundStyle(p.tier.accentColor)
                Text("\(p.lp.formatted()) LP").font(AppTheme.number(25)).foregroundStyle(AppTheme.inkPrimary)
            }
            .lineLimit(1)
            .minimumScaleFactor(0.5)
            SkinMeter(min(max(share, 0.02), 1), color: p.tier.accentColor, segments: 10).frame(height: 14)
            Text(words).font(AppTheme.font(16)).foregroundStyle(AppTheme.inkPrimary).fixedSize(horizontal: false, vertical: true)
        }
    }

    private func rankFigures(_ p: MayhemRankedProfile) -> some View {
        EvenGrid(minimum: 118, spacing: 14) {
            SmallFigure("Hidden rating", "\(p.mmr.formatted()), give or take \(p.ratingDeviation)")
            SmallFigure("Highest ever", "\(rankName(p.peakDisplayTitle)), \(p.peakMMR.formatted())", p.peakTier.accentColor)
            SmallFigure("Record", String(format: "%.1f%% of %@", p.winRate, p.totalMayhemGames.formatted()), p.winRate >= 50 ? AppTheme.win : AppTheme.loss)
            SmallFigure("Best on your side", "\(p.mvpCount) wins, \(p.aceCount) losses")
        }
    }

    /// "GOLD II" as "Gold II".
    private func rankName(_ text: String) -> String {
        text.split(separator: " ").map { part in ["I", "II", "III", "IV"].contains(String(part)) ? String(part) : String(part).capitalized }.joined(separator: " ")
    }

    // MARK: The ladder

    private func road(_ p: MayhemRankedProfile) -> some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(alignment: .firstTextBaseline) {
                SkinHeading("From Wood to Mythic", size: 18)
                Spacer()
                let rest = max(0, Int(MayhemRankTier.mythic.floorMMR) - p.mmr)
                Text(rest == 0 ? "You are at the top" : "\(rest.formatted()) rating points to Mythic").font(AppTheme.font(14)).foregroundStyle(AppTheme.inkSecondary)
            }
            HStack(alignment: .bottom, spacing: 0) {
                ForEach(MayhemRankTier.allCases, id: \.self) { tier in
                    let isHere = tier == p.tier, isReached = tier <= p.peakTier
                    VStack(spacing: 6) {
                        MayhemRankCrestView(tier: tier, size: isHere ? 78 : 50)
                            .saturation(isReached ? 1 : 0)
                            .opacity(isReached ? 1 : 0.42)
                        SkinMark(isReached ? tier.accentColor : AppTheme.inkMuted.opacity(0.4), height: isHere ? 20 : 11)
                        Text(tier.title.capitalized).font(isHere ? AppTheme.label(15) : AppTheme.font(12.5)).foregroundStyle(isHere ? tier.accentColor : (isReached ? AppTheme.inkPrimary : AppTheme.inkSecondary)).lineLimit(1).minimumScaleFactor(0.55)
                        Text(Int(tier.floorMMR).formatted()).font(AppTheme.font(12)).foregroundStyle(AppTheme.inkSecondary).lineLimit(1).minimumScaleFactor(0.7)
                    }
                    .frame(maxWidth: .infinity)
                    .accessibilityElement(children: .combine)
                }
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 16)
            .overlay(alignment: .bottom) { SkinRule().padding(.horizontal, 24).padding(.bottom, 58) }
            .skinPlate(AppTheme.panel)
        }
    }

    // MARK: How you play

    private func grades(_ p: MayhemRankedProfile) -> some View {
        let order = ["S+", "S", "A", "B", "C", "D"], total = max(1, p.totalMayhemGames), best = order.max { (p.gradeCounts[$0] ?? 0) < (p.gradeCounts[$1] ?? 0) }
        return VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .firstTextBaseline) {
                SkinHeading("Your grades")
                Spacer(minLength: 6)
                Text(String(format: "%.1f out of 10 on average", p.avgPerformanceScore)).font(AppTheme.font(13, .semibold)).foregroundStyle(AppTheme.inkSecondary)
            }
            ColumnChart(bars: order.map { g in
                let n = p.gradeCounts[g] ?? 0
                return ColumnChart.Bar(id: g, label: g, note: "\(n)", value: Double(n), text: n > 0 ? "\(Int((Double(n) / Double(total) * 100).rounded()))%" : "", color: g.hasPrefix("S") ? AppTheme.gold : (g == "D" ? AppTheme.loss : AppTheme.info), isPeak: g == best)
            }, baseline: nil, height: 140)
        }
        .padding(16)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .skinPlate(AppTheme.panel)
    }

    private static let sideNames = ["COMBAT OUTPUT": "Damage", "GOLD EFFICIENCY": "Use of gold", "FIGHT IMPACT": "Part in fights", "FRONTLINE & UTILITY": "Front line and support", "OBJECTIVE & MECHANICS": "Snowballs and dodging", "CLUTCH FACTOR": "Big moments"]

    private func sides(_ p: MayhemRankedProfile) -> some View {
        let won = Dictionary(uniqueKeysWithValues: p.winPillars.namedPillars.map { ($0.name, $0.score) }), lost = Dictionary(uniqueKeysWithValues: p.lossPillars.namedPillars.map { ($0.name, $0.score) })
        return VStack(alignment: .leading, spacing: 12) {
            SkinHeading("What your grade is made of", size: 18)
            Text("You are at your best with \((Self.sideNames[p.strongestPillarName] ?? p.strongestPillarName).lowercased()). There is most to gain in \((Self.sideNames[p.focusPillarName] ?? p.focusPillarName).lowercased()).")
                .font(AppTheme.font(15.5)).foregroundStyle(AppTheme.inkPrimary)
            EvenGrid(minimum: 300, spacing: 26) {
                ForEach(p.averagePillars.namedPillars, id: \.name) { side in
                    VStack(alignment: .leading, spacing: 6) {
                        HStack(alignment: .firstTextBaseline) {
                            Text(Self.sideNames[side.name] ?? AppTheme.sentenceCase(side.name)).font(AppTheme.label(15.5)).foregroundStyle(AppTheme.inkPrimary)
                            Spacer(minLength: 6)
                            Text(String(format: "%.1f", side.score)).font(AppTheme.number(22)).foregroundStyle(side.name == p.strongestPillarName ? AppTheme.accent : AppTheme.inkPrimary)
                        }
                        SkinMeter(min(max(side.score / 10, 0.04), 1), color: side.name == p.focusPillarName ? AppTheme.loss : (side.name == p.strongestPillarName ? AppTheme.accent : AppTheme.info)).frame(height: 10)
                        Text(String(format: "%.1f when you win, %.1f when you lose", won[side.name] ?? side.score, lost[side.name] ?? side.score)).font(AppTheme.font(13)).foregroundStyle(AppTheme.inkSecondary)
                    }
                    .accessibilityElement(children: .combine)
                }
            }
            .padding(20)
            .skinPlate(AppTheme.panel)
            EvenGrid(minimum: 190, spacing: 0) {
                FigureCell(label: "Losses softened", value: "\(p.aceShieldedLosses)", note: p.aceShieldedLosses > 0 ? "about \(p.avgLPSavedOnCarryLoss) LP saved each time" : "You did your part and lost less")
                FigureCell(label: "Wins worth more", value: "\(p.carryBonusWins)", note: "because you carried", color: AppTheme.win)
                FigureCell(label: "Wins worth less", value: "\(p.lowImpactWins)", note: "because others carried", color: AppTheme.loss)
                FigureCell(label: "Best on your side", value: "\(p.mvpCount + p.aceCount)", note: "of \(p.totalMayhemGames.formatted()) games", color: AppTheme.accent)
            }
            .padding(.vertical, 3)
            .skinPlate(AppTheme.panel)
        }
    }

    // MARK: Champions

    @ViewBuilder private func movers(_ p: MayhemRankedProfile) -> some View {
        if !p.topLPGainers.isEmpty || !p.topLPDrainers.isEmpty {
            VStack(alignment: .leading, spacing: 12) {
                SkinHeading("Who moves your rank", size: 18)
                ChampWall(width: 148) {
                    ForEach(Array((p.topLPGainers + p.topLPDrainers).enumerated()), id: \.element.id) { i, stat in
                        ChampCard(champion: appState.staticData.championsById[stat.championId], top: signed(stat.netLP), name: appState.championName(stat.championId), note: String(format: "%.0f%% of %d games", stat.winRate, stat.games), color: stat.netLP > 0 ? AppTheme.win : AppTheme.loss, isLit: i == 0, seed: stat.championId) { appState.openMetaChampionDetail(stat.championId) }
                    }
                }
            }
        }
    }

    // MARK: Matches

    private func recent(_ p: MayhemRankedProfile) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            SkinHeading("Your last 25 games", size: 18)
            ListSheet { ForEach(Array(p.history.reversed().prefix(25))) { row($0) } }
        }
    }

    private func row(_ entry: MayhemMatchRankEntry) -> some View {
        let match = matches.first { $0.gameId == entry.id }
        return ListRow(
            face: .champion(appState.staticData.championsById[entry.championId], entry.win ? AppTheme.win : AppTheme.loss),
            title: appState.championName(entry.championId),
            tags: entry.badge.map { [($0 == "MVP" ? "Best on the winning side" : "Best on the losing side", AppTheme.gold)] } ?? [],
            note: "\(entry.kills)/\(entry.deaths)/\(entry.assists), \(entry.playedAt.formatted(.relative(presentation: .named)))",
            cells: [
                RowCell(entry.lpDelta == 0 ? "Start" : signed(entry.lpDelta), entry.win ? "won" : "lost", entry.lpDelta >= 0 ? AppTheme.win : AppTheme.loss, width: 84),
                RowCell(entry.gradeLabel, String(format: "%.1f of 10", entry.performanceScore), width: 78),
                RowCell(rankName(MayhemRankTier.formatRank(tier: entry.tierAfter, division: entry.divisionAfter)), "rating \(Int(entry.mmrAfter.rounded()).formatted())", entry.tierAfter.accentColor, width: 116)
            ],
            mark: entry.win ? AppTheme.win : AppTheme.loss, isOpen: expandedLedgerId == entry.id,
            action: { withAnimation(AppTheme.skin.arrive) { expandedLedgerId = expandedLedgerId == entry.id ? nil : entry.id } }
        ) {
            VStack(alignment: .leading, spacing: 14) {
                EvenGrid(minimum: 220, spacing: 18) {
                    ForEach(entry.pillarScores.namedPillars, id: \.name) { side in
                        VStack(alignment: .leading, spacing: 5) {
                            HStack {
                                Text(Self.sideNames[side.name] ?? side.name).font(AppTheme.font(14)).foregroundStyle(AppTheme.inkPrimary)
                                Spacer(minLength: 4)
                                Text(String(format: "%.1f", side.score)).font(AppTheme.font(15, .semibold)).foregroundStyle(AppTheme.inkPrimary)
                            }
                            SkinMeter(min(max(side.score / 10, 0.04), 1), color: side.score >= 7 ? AppTheme.win : (side.score >= 5 ? AppTheme.info : AppTheme.loss)).frame(height: 8)
                        }
                    }
                }
                HStack(spacing: 14) {
                    Text("\(entry.damage.formatted()) damage\(entry.teamDamagePct > 0 ? String(format: ", %.0f%% of your team's", entry.teamDamagePct) : "")").font(AppTheme.font(14)).foregroundStyle(AppTheme.inkSecondary)
                    Spacer()
                    if let match { Button("Open the whole match") { withAnimation(AppTheme.skin.arrive) { appState.openedMatch = match } }.buttonStyle(EditorialOutlineButtonStyle()) }
                }
            }
            .padding(18)
        }
    }
}
