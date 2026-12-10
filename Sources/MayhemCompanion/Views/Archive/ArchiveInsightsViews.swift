import SwiftUI
import AppKit
import UniformTypeIdentifiers

// MARK: - #5 Playstyle DNA (Swiss Editorial 6-Axis Radar + Tilt & Fatigue + Efficiency + PNG Poster Export)

public struct PlaystyleDNAView: View {
    @Environment(AppState.self) private var appState
    let matches: [ArchivedMatch]

    @State private var exportFeedback: String?
    @State private var isExportingPoster: Bool = false

    public init(matches: [ArchivedMatch]) {
        self.matches = matches
    }

    private var activeSummoner: CurrentSummoner? {
        appState.inspectedPlayerReport?.summoner ?? appState.currentSummoner
    }

    public var body: some View {
        let dna = MatchArchiveService.computePlaystyleDNA(matches)
        let overview = MatchArchiveService.computeOverviewMetrics(matches)
        let recap = MayhemRecapPosterData.build(
            matches: matches,
            summoner: activeSummoner,
            friends: appState.friends,
            championsById: appState.staticData.championsById,
            dna: dna,
            overview: overview
        )

        ScrollView {
            VStack(spacing: 0) {
                // Export & Share Action Strip
                ViewThatFits(in: .horizontal) {
                    HStack(spacing: 10) {
                        EditorialLabel("PLAYSTYLE DNA & CAREER RECAP", color: AppTheme.acidLime)
                        Spacer(minLength: 8)
                        if let feedback = exportFeedback {
                            EditorialTag(feedback, color: AppTheme.acidLime, filled: true)
                        }
                        exportButtons(dna: dna, overview: overview)
                    }
                    VStack(alignment: .leading, spacing: 8) {
                        EditorialLabel("PLAYSTYLE DNA & CAREER RECAP", color: AppTheme.acidLime)
                        HStack(spacing: 8) {
                            exportButtons(dna: dna, overview: overview)
                            if let feedback = exportFeedback {
                                EditorialTag(feedback, color: AppTheme.acidLime, filled: true)
                            }
                        }
                    }
                }
                .padding(.horizontal, 18)
                .padding(.vertical, 10)
                .background(AppTheme.surface)

                Rectangle().fill(AppTheme.hairline).frame(height: 1)

                // Full Live Recap & DNA Dashboard (1:1 parity with exported Recap PNG)
                VStack(spacing: 14) {
                    liveRecapHeroBanner(recap: recap, dna: dna)
                    liveRecapKPIRow(recap: recap, overview: overview)
                    liveCombatTelemetryPanel(recap: recap, overview: overview)
                    liveThreeColumnLeaderboards(recap: recap, dna: dna)
                    if !recap.records.isEmpty {
                        liveCareerBestsSection(recap: recap)
                    }
                    liveSocialAndActivityRow(recap: recap)
                }
                .padding(18)
                .background(AppTheme.canvas)

                Rectangle().fill(AppTheme.hairline).frame(height: 1)

                // Gold Efficiency & Death Discipline Strip (Equal 3-Column Full Width)
                VStack(alignment: .leading, spacing: 10) {
                    EditorialLabel("GOLD EFFICIENCY & DEATH DISCIPLINE", color: AppTheme.acidLime)
                    LazyVGrid(columns: [GridItem(.flexible(), spacing: 10), GridItem(.flexible(), spacing: 10), GridItem(.flexible(), spacing: 10)], spacing: 10) {
                        efficiencyCard(
                            label: "DMG PER 1K GOLD",
                            value: "\(Int(dna.avgDamagePer1kGold).formatted())",
                            sub: dna.avgDamagePer1kGold >= 2200 ? "HIGH CONVERSION" : "STANDARD CONVERSION",
                            accent: dna.avgDamagePer1kGold >= 2200 ? AppTheme.acidLime : AppTheme.inkPrimary
                        )
                        efficiencyCard(
                            label: "KA / DEATH (RESET EFF.)",
                            value: String(format: "%.2f", dna.avgKAPerDeath),
                            sub: "KILLS + ASSISTS PER DEATH",
                            accent: dna.avgKAPerDeath >= 3.2 ? AppTheme.acidLime : AppTheme.inkPrimary
                        )
                        efficiencyCard(
                            label: "AVG DEATHS / GAME",
                            value: String(format: "%.1f", dna.avgDeaths),
                            sub: dna.avgDeaths <= 7.5 ? "DISCIPLINED RESETS" : "HIGH-TEMPO BRAWLING",
                            accent: dna.avgDeaths <= 7.5 ? AppTheme.acidLime : AppTheme.inkSecondary
                        )
                    }
                }
                .padding(18)
                .background(AppTheme.canvas)

                Rectangle().fill(AppTheme.hairline).frame(height: 1)

                // Tilt & Session Fatigue Detector
                sessionTiltSection(dna.sessionTilt)

                Rectangle().fill(AppTheme.hairline).frame(height: 1)

                // Time-of-Day Winrate + Match Duration Winrate Curve (Full-Width 2-Column Split)
                ViewThatFits(in: .horizontal) {
                    HStack(alignment: .top, spacing: 0) {
                        timeOfDaySection(dna.timeBuckets).frame(maxWidth: .infinity)
                        durationCurveSection(dna.durationBuckets).frame(maxWidth: .infinity)
                    }
                    VStack(spacing: 0) {
                        timeOfDaySection(dna.timeBuckets)
                        durationCurveSection(dna.durationBuckets)
                    }
                }

                Rectangle().fill(AppTheme.hairline).frame(height: 1)

                // Class Performance Breakdown + 1v9 Carry Index (Full-Width 2-Column Split)
                let classStats = MatchArchiveService.computeClassBreakdown(matches, championsById: appState.staticData.championsById)
                let carry = MatchArchiveService.computeCarryIndex(matches)
                ViewThatFits(in: .horizontal) {
                    HStack(alignment: .top, spacing: 0) {
                        classBreakdownSection(classStats).frame(maxWidth: .infinity)
                        carryIndexSection(carry).frame(maxWidth: .infinity)
                    }
                    VStack(spacing: 0) {
                        classBreakdownSection(classStats)
                        carryIndexSection(carry)
                    }
                }
            }
        }
    }

    // MARK: - Live Interactive Recap Dashboard Sections (Parity with Exported PNG)

    private func liveRecapHeroBanner(recap: MayhemRecapPosterData, dna: PlaystyleDNA) -> some View {
        let profileURL: URL? = activeSummoner?.profileIconId.flatMap {
            URL(string: "https://raw.communitydragon.org/latest/plugins/rcp-be-lol-game-data/global/default/v1/profile-icons/\($0).jpg")
        }

        return ViewThatFits(in: .horizontal) {
            HStack(alignment: .center, spacing: 16) {
                recapHeroIdentity(recap: recap, dna: dna, profileURL: profileURL)
                Spacer(minLength: 12)
                recapHeroMostPlayed(recap: recap)
            }
            VStack(alignment: .leading, spacing: 12) {
                recapHeroIdentity(recap: recap, dna: dna, profileURL: profileURL)
                recapHeroMostPlayed(recap: recap)
            }
        }
        .padding(18)
        .background {
            ZStack {
                AppTheme.panel
                PaperLiquidMetalBackdrop(accent: AppTheme.acidLime)
            }
        }
        .aceternityEvervaultMatrix(accent: AppTheme.acidLime)
        .reactBitsReflectiveCard(accent: AppTheme.acidLime)
        .overlay(Rectangle().strokeBorder(AppTheme.hairlineStrong, lineWidth: 1))
    }

    private func recapHeroIdentity(recap: MayhemRecapPosterData, dna: PlaystyleDNA, profileURL: URL?) -> some View {
        HStack(alignment: .center, spacing: 14) {
            MetaRemoteIcon(
                url: profileURL,
                size: 58,
                borderColor: AppTheme.acidLime,
                fallbackText: String(recap.summonerName.prefix(2))
            )
            VStack(alignment: .leading, spacing: 4) {
                HStack(spacing: 8) {
                    EditorialLabel("ARAM: MAYHEM  •  CAREER RECAP & DNA", color: AppTheme.acidLime)
                    EditorialTag(dna.archetypeTitle, color: AppTheme.cyan)
                }
                HStack(alignment: .firstTextBaseline, spacing: 6) {
                    Text(recap.summonerName)
                        .font(.system(size: 26, weight: .black))
                        .foregroundStyle(AppTheme.inkPrimary)
                        .lineLimit(1)
                    if !recap.summonerTag.isEmpty {
                        Text(recap.summonerTag)
                            .font(.system(size: 18, weight: .bold, design: .monospaced))
                            .foregroundStyle(AppTheme.inkSecondary)
                    }
                }
                Text("\(recap.dateRangeLabel)  •  \(recap.activity.totalActiveDays) ACTIVE DAYS  •  \(dna.sessionTilt.verdictTitle)")
                    .font(.system(size: 10.5, weight: .semibold, design: .monospaced))
                    .foregroundStyle(AppTheme.inkSecondary)
                Text(dna.archetypeSubtitle)
                    .font(.system(size: 11))
                    .foregroundStyle(AppTheme.inkSecondary)
                    .lineLimit(2)
            }
        }
    }

    @ViewBuilder
    private func recapHeroMostPlayed(recap: MayhemRecapPosterData) -> some View {
        if let mp = recap.mostPlayedChampion {
            let champ = appState.staticData.championsById[mp.championId]
            HStack(spacing: 10) {
                VStack(alignment: .trailing, spacing: 2) {
                    Text("MOST PLAYED")
                        .font(.system(size: 9.5, weight: .bold, design: .monospaced))
                        .foregroundStyle(AppTheme.inkSecondary)
                    Text((champ?.name ?? "#\(mp.championId)").uppercased())
                        .font(.system(size: 15, weight: .black))
                        .foregroundStyle(AppTheme.inkPrimary)
                    Text(String(format: "%d GAMES • %.1f%% WR", mp.games, mp.winRate))
                        .font(.system(size: 10, weight: .bold, design: .monospaced))
                        .foregroundStyle(mp.winRate >= 50 ? AppTheme.acidLime : AppTheme.crimson)
                }
                ChampionAvatarView(champion: champ, size: 46, borderColor: AppTheme.acidLime)
            }
        }
    }

    private func liveRecapKPIRow(recap: MayhemRecapPosterData, overview: ArchiveOverviewMetrics) -> some View {
        let hours = overview.totalSecondsPlayed / 3600
        let avgMin = recap.avgGameSeconds / 60
        let avgSec = recap.avgGameSeconds % 60
        let g = max(Double(overview.totalGames), 1.0)
        let avgKills = Double(recap.totalKills) / g
        let avgDeaths = Double(recap.totalDeaths) / g
        let avgAssists = Double(recap.totalAssists) / g

        return LazyVGrid(columns: [GridItem(.adaptive(minimum: 165), spacing: 10)], spacing: 10) {
            recapKPICard(
                label: "GAMES",
                value: "\(overview.totalGames)",
                sub: "\(recap.activity.totalActiveDays) days played",
                accent: AppTheme.inkPrimary
            )

            VStack(alignment: .leading, spacing: 6) {
                EditorialLabel("RECORD", color: AppTheme.inkSecondary)
                HStack(spacing: 6) {
                    Text("\(overview.wins)W")
                        .font(.system(size: 20, weight: .black, design: .monospaced))
                        .foregroundStyle(AppTheme.acidLime)
                    Text("\(overview.losses)L")
                        .font(.system(size: 20, weight: .black, design: .monospaced))
                        .foregroundStyle(AppTheme.crimson)
                }
                HStack(spacing: 8) {
                    GeometryReader { geo in
                        let wRatio = min(max(overview.winRate / 100.0, 0.0), 1.0)
                        ZStack(alignment: .leading) {
                            Rectangle().fill(AppTheme.crimson.opacity(0.65))
                            Rectangle().fill(AppTheme.acidLime).frame(width: geo.size.width * wRatio)
                        }
                    }
                    .frame(height: 5)
                    Text(String(format: "%.1f%%", overview.winRate))
                        .font(.system(size: 10.5, weight: .black, design: .monospaced))
                        .foregroundStyle(overview.winRate >= 50 ? AppTheme.acidLime : AppTheme.crimson)
                }
            }
            .padding(12)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
            .background(AppTheme.panel)
            .overlay(Rectangle().strokeBorder(AppTheme.hairline, lineWidth: 1))

            recapKPICard(
                label: "TIME PLAYED",
                value: "\(hours)h",
                sub: String(format: "%d:%02d avg game length", avgMin, avgSec),
                accent: AppTheme.inkPrimary
            )
            recapKPICard(
                label: "BEST WIN STREAK",
                value: "\(overview.bestWinStreak) wins",
                sub: "Longest skid: \(overview.worstLossStreak) losses",
                accent: AppTheme.acidLime
            )
            recapKPICard(
                label: "KDA",
                value: String(format: "%.2f", overview.avgKDA),
                sub: String(format: "%.1f / %.1f / %.1f per game", avgKills, avgDeaths, avgAssists),
                accent: AppTheme.cyan
            )
        }
    }

    private func recapKPICard(label: String, value: String, sub: String, accent: Color) -> some View {
        VStack(alignment: .leading, spacing: 5) {
            EditorialLabel(label, color: AppTheme.inkSecondary)
            Text(value)
                .font(.system(size: 22, weight: .black, design: .monospaced))
                .foregroundStyle(accent)
                .lineLimit(1)
                .minimumScaleFactor(0.8)
            Text(sub)
                .font(.system(size: 10, weight: .medium, design: .monospaced))
                .foregroundStyle(AppTheme.inkSecondary)
                .lineLimit(1)
        }
        .padding(12)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
        .background(AppTheme.panel)
        .overlay(Rectangle().strokeBorder(AppTheme.hairline, lineWidth: 1))
    }

    private func liveCombatTelemetryPanel(recap: MayhemRecapPosterData, overview: ArchiveOverviewMetrics) -> some View {
        let g = max(Double(overview.totalGames), 1.0)
        return VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 8) {
                EditorialLabel("COMBAT", color: AppTheme.acidLime)
                Text("ACROSS \(overview.totalGames) GAMES")
                    .font(.system(size: 10, weight: .semibold, design: .monospaced))
                    .foregroundStyle(AppTheme.inkSecondary)
                Spacer()
            }

            LazyVGrid(columns: [GridItem(.adaptive(minimum: 125), spacing: 10)], spacing: 12) {
                liveCombatCell("KILLS", recap.totalKills.formatted(), String(format: "%.1f / game", Double(recap.totalKills) / g), AppTheme.inkPrimary)
                liveCombatCell("DEATHS", recap.totalDeaths.formatted(), String(format: "%.1f / game", Double(recap.totalDeaths) / g), AppTheme.inkPrimary)
                liveCombatCell("ASSISTS", recap.totalAssists.formatted(), String(format: "%.1f / game", Double(recap.totalAssists) / g), AppTheme.inkPrimary)
                liveCombatCell("KILL SHARE", String(format: "%.1f%%", overview.avgKillParticipation), "kill participation", AppTheme.inkPrimary)
                liveCombatCell("DAMAGE DEALT", formatMillionsCompact(recap.totalDamageDealt), String(format: "%.1f%% of team", overview.avgTeamDamageShare), AppTheme.inkPrimary)
                liveCombatCell("DAMAGE TAKEN", formatMillionsCompact(recap.totalDamageTaken), "\(formatThousandsCompact(Int(Double(recap.totalDamageTaken) / g))) / game", AppTheme.inkPrimary)
                liveCombatCell("HEAL & SHIELD", formatMillionsCompact(recap.totalHealingAndShield), "\(formatThousandsCompact(Int(Double(recap.totalHealingAndShield) / g))) / game", AppTheme.inkPrimary)
                liveCombatCell("GOLD EARNED", formatMillionsCompact(recap.totalGoldEarned), "\(formatThousandsCompact(Int(Double(recap.totalGoldEarned) / g))) / game", AppTheme.inkPrimary)

                liveCombatCell("DOUBLE KILLS", overview.totalDoubles.formatted(), "career total", AppTheme.cyan)
                liveCombatCell("TRIPLE KILLS", overview.totalTriples.formatted(), "career total", AppTheme.rarityGold)
                liveCombatCell("QUADRA KILLS", overview.totalQuadras.formatted(), "career total", AppTheme.rarityPrismatic)
                liveCombatCell("PENTAKILLS", overview.totalPentas.formatted(), "career total", overview.totalPentas > 0 ? AppTheme.crimson : AppTheme.inkSecondary)
                liveCombatCell("1v9 CARRIES", "\(recap.hardCarryCount)", String(format: "%.1f%% of games", Double(recap.hardCarryCount) / g * 100.0), AppTheme.acidLime)
                liveCombatCell("SNOWBALLS HIT", overview.totalSnowballsHit.formatted(), String(format: "%.1f / game", Double(overview.totalSnowballsHit) / g), AppTheme.cyan)
                liveCombatCell("DMG / 1K GOLD", overview.avgDamagePer1kGold.formatted(), "gold efficiency", AppTheme.acidLime)
                liveCombatCell("DAMAGE / MIN", overview.avgDPM.formatted(), "to champions", AppTheme.inkPrimary)
            }
        }
        .padding(16)
        .background(AppTheme.panel)
        .overlay(Rectangle().strokeBorder(AppTheme.hairline, lineWidth: 1))
    }

    private func liveCombatCell(_ label: String, _ value: String, _ sub: String, _ color: Color) -> some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(label)
                .font(.system(size: 9.5, weight: .bold, design: .monospaced))
                .foregroundStyle(AppTheme.inkSecondary)
                .lineLimit(1)
            Text(value)
                .font(.system(size: 17, weight: .black, design: .monospaced))
                .foregroundStyle(color)
                .lineLimit(1)
            Text(sub)
                .font(.system(size: 9.5, weight: .medium, design: .monospaced))
                .foregroundStyle(AppTheme.inkMuted)
                .lineLimit(1)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func liveThreeColumnLeaderboards(recap: MayhemRecapPosterData, dna: PlaystyleDNA) -> some View {
        LazyVGrid(columns: [GridItem(.adaptive(minimum: 290), spacing: 12)], spacing: 12) {
            // Column 1: Top Champions
            VStack(alignment: .leading, spacing: 10) {
                HStack {
                    EditorialLabel("TOP CHAMPIONS", color: AppTheme.inkPrimary)
                    Text("\(recap.uniqueChampionsPlayed) PLAYED")
                        .font(.system(size: 10, weight: .semibold, design: .monospaced))
                        .foregroundStyle(AppTheme.inkSecondary)
                    Spacer()
                }
                VStack(spacing: 8) {
                    ForEach(recap.topChampions) { stat in
                        let champ = appState.staticData.championsById[stat.championId]
                        HStack(spacing: 10) {
                            ChampionAvatarView(champion: champ, size: 34, borderColor: AppTheme.hairlineStrong)
                            VStack(alignment: .leading, spacing: 2) {
                                Text(champ?.name ?? "#\(stat.championId)")
                                    .font(.system(size: 12, weight: .bold))
                                    .foregroundStyle(AppTheme.inkPrimary)
                                    .lineLimit(1)
                                Text(String(format: "%.2f KDA · %@ avg DMG", stat.kda, formatThousandsCompact(Int(stat.avgDamage))))
                                    .font(.system(size: 10, design: .monospaced))
                                    .foregroundStyle(AppTheme.inkSecondary)
                            }
                            Spacer()
                            VStack(alignment: .trailing, spacing: 2) {
                                Text(String(format: "%.1f%%", stat.winRate))
                                    .font(.system(size: 12, weight: .black, design: .monospaced))
                                    .foregroundStyle(stat.winRate >= 50 ? AppTheme.acidLime : AppTheme.crimson)
                                Text("\(stat.games) games")
                                    .font(.system(size: 9.5, design: .monospaced))
                                    .foregroundStyle(AppTheme.inkSecondary)
                            }
                        }
                    }
                }
                Spacer(minLength: 0)
            }
            .padding(14)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            .background(AppTheme.panel)
            .overlay(Rectangle().strokeBorder(AppTheme.hairline, lineWidth: 1))

            // Column 2: Top Augments
            VStack(alignment: .leading, spacing: 10) {
                EditorialLabel("TOP AUGMENTS", color: AppTheme.inkPrimary)
                VStack(spacing: 8) {
                    ForEach(recap.topAugments) { stat in
                        let aug = appState.staticData.augmentsById[stat.augmentId]
                        let rarity = aug?.rarity ?? .silver
                        let rarityColor = AppTheme.color(for: rarity)
                        let name = aug?.name ?? "Augment #\(stat.augmentId)"
                        HStack(spacing: 10) {
                            MetaRemoteIcon(url: aug?.iconURL, size: 34, borderColor: rarityColor, fallbackText: "AU")
                            VStack(alignment: .leading, spacing: 2) {
                                Text(name)
                                    .font(.system(size: 11.5, weight: .bold))
                                    .foregroundStyle(rarityColor)
                                    .lineLimit(1)
                                Text(rarity.rawValue.uppercased())
                                    .font(.system(size: 9.5, weight: .bold, design: .monospaced))
                                    .foregroundStyle(AppTheme.inkSecondary)
                            }
                            Spacer()
                            VStack(alignment: .trailing, spacing: 2) {
                                Text(String(format: "%.1f%%", stat.winRate))
                                    .font(.system(size: 12, weight: .black, design: .monospaced))
                                    .foregroundStyle(stat.winRate >= 50 ? AppTheme.acidLime : AppTheme.crimson)
                                Text("\(stat.games) picks")
                                    .font(.system(size: 9.5, design: .monospaced))
                                    .foregroundStyle(AppTheme.inkSecondary)
                            }
                        }
                    }
                }
                Spacer(minLength: 0)
            }
            .padding(14)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            .background(AppTheme.panel)
            .overlay(Rectangle().strokeBorder(AppTheme.hairline, lineWidth: 1))

            // Column 3: Playstyle DNA Radar + 6 Axis Scores
            VStack(alignment: .leading, spacing: 8) {
                EditorialLabel("PLAYSTYLE DNA", color: AppTheme.acidLime)
                HStack {
                    Spacer()
                    DNARadarChart(axes: dna.axes)
                        .frame(width: 210, height: 175)
                    Spacer()
                }
                VStack(spacing: 5) {
                    ForEach(dna.axes) { axis in
                        HStack {
                            Text(axis.label)
                                .font(.system(size: 9.5, weight: .bold, design: .monospaced))
                                .foregroundStyle(AppTheme.inkSecondary)
                            Spacer()
                            Text(axis.rawLabel)
                                .font(.system(size: 10.5, weight: .black, design: .monospaced))
                                .foregroundStyle(axis.score >= 0.65 ? AppTheme.acidLime : AppTheme.inkPrimary)
                        }
                    }
                }
                .padding(8)
                .background(AppTheme.surface)
                .overlay(Rectangle().strokeBorder(AppTheme.hairline, lineWidth: 1))
                Spacer(minLength: 0)
            }
            .padding(14)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            .background(AppTheme.panel)
            .overlay(Rectangle().strokeBorder(AppTheme.hairline, lineWidth: 1))
        }
    }

    private func liveCareerBestsSection(recap: MayhemRecapPosterData) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            EditorialLabel("CAREER BESTS", color: AppTheme.rarityGold)
            LazyVGrid(columns: [GridItem(.adaptive(minimum: 220), spacing: 10)], spacing: 10) {
                ForEach(recap.records) { rec in
                    let champ = appState.staticData.championsById[rec.championId]
                    VStack(alignment: .leading, spacing: 8) {
                        Text(rec.title)
                            .font(.system(size: 9.5, weight: .bold, design: .monospaced))
                            .foregroundStyle(AppTheme.inkSecondary)
                        Text(rec.value)
                            .font(.system(size: 22, weight: .black, design: .monospaced))
                            .foregroundStyle(rec.accent)
                            .lineLimit(1)
                        HStack(spacing: 8) {
                            ChampionAvatarView(champion: champ, size: 28, borderColor: AppTheme.hairlineStrong)
                            VStack(alignment: .leading, spacing: 1) {
                                Text(rec.championName)
                                    .font(.system(size: 11, weight: .bold))
                                    .foregroundStyle(AppTheme.inkPrimary)
                                Text(rec.subtitle)
                                    .font(.system(size: 9.5, design: .monospaced))
                                    .foregroundStyle(AppTheme.inkSecondary)
                                    .lineLimit(1)
                            }
                        }
                    }
                    .padding(12)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(AppTheme.panel)
                    .overlay(Rectangle().strokeBorder(AppTheme.hairline, lineWidth: 1))
                }
            }
        }
    }

    private func liveSocialAndActivityRow(recap: MayhemRecapPosterData) -> some View {
        ViewThatFits(in: .horizontal) {
            HStack(alignment: .top, spacing: 12) {
                livePlayedMostWithCard(recap: recap)
                liveActivityHeatmapCard(recap: recap)
            }
            .fixedSize(horizontal: false, vertical: true)

            VStack(spacing: 12) {
                livePlayedMostWithCard(recap: recap)
                liveActivityHeatmapCard(recap: recap)
            }
        }
    }

    private func livePlayedMostWithCard(recap: MayhemRecapPosterData) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 8) {
                EditorialLabel("PLAYED MOST WITH", color: AppTheme.inkPrimary)
                Text("GAMES ON YOUR TEAM")
                    .font(.system(size: 9.5, weight: .semibold, design: .monospaced))
                    .foregroundStyle(AppTheme.inkSecondary)
                Spacer()
            }

            if recap.topTeammates.isEmpty {
                Text("Sync matches with teammates to unlock squad statistics.")
                    .font(.system(size: 11))
                    .foregroundStyle(AppTheme.inkSecondary)
                    .padding(.vertical, 16)
            } else {
                VStack(spacing: 9) {
                    ForEach(recap.topTeammates) { tm in
                        HStack(spacing: 10) {
                            ZStack {
                                AppTheme.surface
                                Text(String(tm.displayName.prefix(2)).uppercased())
                                    .font(.system(size: 10.5, weight: .black, design: .monospaced))
                                    .foregroundStyle(AppTheme.cyan)
                            }
                            .frame(width: 32, height: 32)
                            .overlay(Rectangle().strokeBorder(AppTheme.cyan.opacity(0.6), lineWidth: 1))

                            VStack(alignment: .leading, spacing: 2) {
                                PlayerNameActionMenu(tm.displayName, font: .system(size: 12, weight: .bold), color: AppTheme.inkPrimary)
                                Text("\(tm.games) games together")
                                    .font(.system(size: 9.5, design: .monospaced))
                                    .foregroundStyle(AppTheme.inkSecondary)
                            }

                            Spacer(minLength: 4)

                            HStack(spacing: 3) {
                                ForEach(tm.topChampionIds, id: \.self) { cid in
                                    ChampionAvatarView(champion: appState.staticData.championsById[cid], size: 22)
                                }
                            }

                            VStack(alignment: .trailing, spacing: 1) {
                                Text(String(format: "%.1f%%", tm.winRate))
                                    .font(.system(size: 12, weight: .black, design: .monospaced))
                                    .foregroundStyle(tm.winRate >= 50 ? AppTheme.acidLime : AppTheme.crimson)
                                Text("\(tm.wins)W \(tm.losses)L")
                                    .font(.system(size: 9.5, design: .monospaced))
                                    .foregroundStyle(AppTheme.inkSecondary)
                            }
                            .frame(width: 68, alignment: .trailing)
                        }
                    }
                }
            }
            Spacer(minLength: 0)
        }
        .padding(14)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .background(AppTheme.panel)
        .overlay(Rectangle().strokeBorder(AppTheme.hairline, lineWidth: 1))
    }

    private func liveActivityHeatmapCard(recap: MayhemRecapPosterData) -> some View {
        let cellSize: CGFloat = 15
        let gap: CGFloat = 3.5
        let weeks = recap.activity.weeksCount
        let monthByWeek = Dictionary(uniqueKeysWithValues: recap.activity.monthLabels.map { ($0.weekIndex, $0.label) })
        let tipFormatter: DateFormatter = {
            let df = DateFormatter()
            df.dateFormat = "EEE, MMM d, yyyy"
            return df
        }()

        return VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 8) {
                EditorialLabel("ACTIVITY", color: AppTheme.inkPrimary)
                Text("\(recap.activity.totalActiveDays) OF \(recap.activity.spanDays) DAYS PLAYED")
                    .font(.system(size: 9.5, weight: .semibold, design: .monospaced))
                    .foregroundStyle(AppTheme.inkSecondary)
                Spacer()
            }

            ScrollView(.horizontal, showsIndicators: false) {
                VStack(alignment: .leading, spacing: 5) {
                    HStack(spacing: gap) {
                        Text("").frame(width: 24)
                        ForEach(0..<weeks, id: \.self) { w in
                            Text(monthByWeek[w] ?? "")
                                .font(.system(size: 9, weight: .bold, design: .monospaced))
                                .foregroundStyle(AppTheme.inkSecondary)
                                .lineLimit(1)
                                .fixedSize(horizontal: true, vertical: false)
                                .frame(width: cellSize, alignment: .leading)
                        }
                    }

                    HStack(alignment: .top, spacing: gap) {
                        VStack(spacing: gap) {
                            ForEach(0..<7, id: \.self) { d in
                                let label = d == 0 ? "Mon" : (d == 2 ? "Wed" : (d == 4 ? "Fri" : ""))
                                Text(label)
                                    .font(.system(size: 9, weight: .semibold, design: .monospaced))
                                    .foregroundStyle(AppTheme.inkSecondary)
                                    .frame(width: 24, height: cellSize, alignment: .leading)
                            }
                        }

                        ForEach(0..<weeks, id: \.self) { w in
                            VStack(spacing: gap) {
                                ForEach(0..<7, id: \.self) { d in
                                    let count = recap.activity.gridCounts[w][d]
                                    let dayDate = recap.activity.gridDates[w][d]
                                    Rectangle()
                                        .fill(liveHeatColor(for: count))
                                        .frame(width: cellSize, height: cellSize)
                                        .overlay(Rectangle().strokeBorder(AppTheme.hairline.opacity(0.6), lineWidth: 0.5))
                                        .help("\(tipFormatter.string(from: dayDate)): \(count) \(count == 1 ? "game" : "games")")
                                }
                            }
                        }
                    }
                }
            }

            HStack(spacing: 4) {
                Spacer()
                Text("LESS")
                    .font(.system(size: 8.5, weight: .bold, design: .monospaced))
                    .foregroundStyle(AppTheme.inkSecondary)
                ForEach([0, 1, 3, 6, 10], id: \.self) { level in
                    Rectangle()
                        .fill(liveHeatColor(for: level))
                        .frame(width: 10, height: 10)
                        .overlay(Rectangle().strokeBorder(AppTheme.hairline, lineWidth: 0.5))
                }
                Text("MORE")
                    .font(.system(size: 8.5, weight: .bold, design: .monospaced))
                    .foregroundStyle(AppTheme.inkSecondary)
            }

            Rectangle().fill(AppTheme.hairline).frame(height: 1)

            LazyVGrid(columns: [GridItem(.adaptive(minimum: 95), spacing: 8)], spacing: 8) {
                liveActivityFooterStat("BUSIEST DAY", recap.activity.busiestDayLabel, recap.activity.busiestDaySub)
                liveActivityFooterStat("PRIME TIME", recap.activity.primeHourLabel, "most games started")
                liveActivityFooterStat("FAVORITE DAY", recap.activity.favoriteWeekdayLabel, "most games played")
                liveActivityFooterStat("LONGEST STREAK", "\(recap.activity.longestDayStreak) days", recap.activity.longestStreakRange)
            }
        }
        .padding(14)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .background(AppTheme.panel)
        .overlay(Rectangle().strokeBorder(AppTheme.hairline, lineWidth: 1))
    }

    private func liveHeatColor(for count: Int) -> Color {
        if count <= 0 { return AppTheme.surface }
        if count <= 2 { return AppTheme.acidLime.opacity(0.24) }
        if count <= 4 { return AppTheme.acidLime.opacity(0.48) }
        if count <= 7 { return AppTheme.acidLime.opacity(0.75) }
        return AppTheme.acidLime
    }

    private func liveActivityFooterStat(_ label: String, _ value: String, _ sub: String) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(label)
                .font(.system(size: 8.5, weight: .bold, design: .monospaced))
                .foregroundStyle(AppTheme.inkSecondary)
                .lineLimit(1)
            Text(value)
                .font(.system(size: 11.5, weight: .black))
                .foregroundStyle(AppTheme.inkPrimary)
                .lineLimit(1)
            Text(sub)
                .font(.system(size: 9, design: .monospaced))
                .foregroundStyle(AppTheme.inkMuted)
                .lineLimit(1)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func formatMillionsCompact(_ val: Int) -> String {
        if val >= 1_000_000 { return String(format: "%.1fM", Double(val) / 1_000_000.0) }
        if val >= 1_000 { return String(format: "%.1fK", Double(val) / 1_000.0) }
        return "\(val)"
    }

    private func formatThousandsCompact(_ val: Int) -> String {
        if val >= 1_000 { return String(format: "%.1fK", Double(val) / 1_000.0) }
        return "\(val)"
    }

    private func exportButtons(dna: PlaystyleDNA, overview: ArchiveOverviewMetrics) -> some View {
        HStack(spacing: 8) {
            Button(isExportingPoster ? "RENDERING..." : "COPY RECAP PNG") {
                Task { await copyPosterToClipboard(dna: dna, overview: overview) }
            }
            .buttonStyle(EditorialPrimaryButtonStyle())
            .disabled(isExportingPoster)

            Button("SAVE RECAP PNG...") {
                Task { await savePosterToFile(dna: dna, overview: overview) }
            }
            .buttonStyle(EditorialOutlineButtonStyle())
            .disabled(isExportingPoster)
        }
    }

    @MainActor
    private func renderPosterPNG(dna: PlaystyleDNA, overview: ArchiveOverviewMetrics) async -> Data? {
        isExportingPoster = true
        defer { isExportingPoster = false }

        let recapData = MayhemRecapPosterData.build(
            matches: matches,
            summoner: activeSummoner,
            friends: appState.friends,
            championsById: appState.staticData.championsById,
            dna: dna,
            overview: overview
        )
        let images = await MayhemRecapPosterData.preloadImages(
            data: recapData,
            summoner: activeSummoner,
            championsById: appState.staticData.championsById,
            augmentsById: appState.staticData.augmentsById
        )

        let poster = MayhemDNAPosterView(
            data: recapData,
            dna: dna,
            overview: overview,
            championsById: appState.staticData.championsById,
            augmentsById: appState.staticData.augmentsById,
            profileImage: images.profile,
            championImages: images.champions,
            augmentImages: images.augments
        )

        let renderer = ImageRenderer(content: poster)
        renderer.scale = 2.0
        guard let nsImage = renderer.nsImage,
              let tiff = nsImage.tiffRepresentation,
              let bitmap = NSBitmapImageRep(data: tiff) else {
            return nil
        }
        return bitmap.representation(using: .png, properties: [:])
    }

    @MainActor
    private func copyPosterToClipboard(dna: PlaystyleDNA, overview: ArchiveOverviewMetrics) async {
        guard let pngData = await renderPosterPNG(dna: dna, overview: overview) else {
            showExportFeedback("EXPORT FAILED")
            return
        }
        let pb = NSPasteboard.general
        pb.clearContents()
        pb.setData(pngData, forType: .png)
        showExportFeedback("COPIED RECAP PNG TO CLIPBOARD")
    }

    @MainActor
    private func savePosterToFile(dna: PlaystyleDNA, overview: ArchiveOverviewMetrics) async {
        guard let pngData = await renderPosterPNG(dna: dna, overview: overview) else {
            showExportFeedback("EXPORT FAILED")
            return
        }
        let panel = NSSavePanel()
        panel.allowedContentTypes = [.png]
        panel.nameFieldStringValue = "prismatic-recap-dna.png"
        panel.canCreateDirectories = true
        if panel.runModal() == .OK, let url = panel.url {
            do {
                try pngData.write(to: url)
                showExportFeedback("SAVED \(url.lastPathComponent.uppercased())")
            } catch {
                showExportFeedback("SAVE ERROR")
            }
        }
    }

    @MainActor
    private func showExportFeedback(_ message: String) {
        exportFeedback = message
        Task {
            try? await Task.sleep(for: .seconds(3.5))
            if exportFeedback == message {
                exportFeedback = nil
            }
        }
    }

    private func efficiencyCard(label: String, value: String, sub: String, accent: Color) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(label)
                .font(.system(size: 9, weight: .bold, design: .monospaced))
                .foregroundStyle(AppTheme.inkMuted)
            Text(value)
                .font(.system(size: 22, weight: .black, design: .monospaced))
                .foregroundStyle(accent)
            Text(sub)
                .font(.system(size: 9, weight: .semibold, design: .monospaced))
                .foregroundStyle(AppTheme.inkSecondary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(12)
        .background(AppTheme.panel)
        .overlay(Rectangle().strokeBorder(AppTheme.hairline, lineWidth: 1))
    }

    private func sessionTiltSection(_ tilt: SessionTiltMetrics) -> some View {
        let delta = tilt.lateSessionWR - tilt.earlySessionWR
        let hasComparison = tilt.earlySessionGames >= 3 && tilt.lateSessionGames >= 3
        let recommendation: (badge: String, color: Color, summary: String) = {
            if !hasComparison {
                return ("CALIBRATING", AppTheme.cyan, "Play more multi-game sessions to calibrate your optimal session length.")
            }
            if delta <= -4.5 {
                return ("OPTIMAL CAP: 3 GAMES", AppTheme.crimson, String(format: "Your win rate drops %.1f%% after Game 3. Taking a short break protects your peak win rate.", abs(delta)))
            } else if delta >= 3.5 {
                return ("MARATHON FLOW", AppTheme.acidLime, String(format: "You warm up into longer runs (+%.1f%% WR after Game 3). Extended sessions suit your rhythm.", delta))
            } else {
                return ("STEADY ENDURANCE", AppTheme.acidLime, "Your performance stays consistent across both short bursts and long sessions.")
            }
        }()
        let bounceLabel: String = tilt.postTwoLossGames < 3 ? "BOUNCE-BACK" : (tilt.postTwoLossWR >= 50 ? "BOUNCE-BACK · CLUTCH" : "BOUNCE-BACK · RESET")

        return VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .center, spacing: 10) {
                VStack(alignment: .leading, spacing: 4) {
                    EditorialLabel("SESSION MOMENTUM & OPTIMAL LENGTH (>45M GAP = NEW SESSION)", color: AppTheme.acidLime)
                    HStack(spacing: 8) {
                        EditorialTag(recommendation.badge, color: recommendation.color, filled: true)
                        Text("\(tilt.totalSessions) SESSIONS • \(String(format: "%.1f", tilt.avgGamesPerSession)) AVG GAMES/SESSION")
                            .font(.system(size: 10.5, weight: .bold, design: .monospaced))
                            .foregroundStyle(AppTheme.inkSecondary)
                    }
                    Text(recommendation.summary)
                        .font(.system(size: 11.5))
                        .foregroundStyle(AppTheme.inkSecondary)
                }
                Spacer()
            }

            LazyVGrid(columns: [
                GridItem(.flexible(), spacing: 10),
                GridItem(.flexible(), spacing: 10),
                GridItem(.flexible(), spacing: 10),
                GridItem(.flexible(), spacing: 10)
            ], spacing: 10) {
                momentumBucketCard(title: "GAME 1 (WARM-UP)", games: tilt.warmUpGames, wins: tilt.warmUpWins, wr: tilt.warmUpWR, baseline: tilt.earlySessionWR)
                momentumBucketCard(title: "GAMES 1–3 (PEAK FLOW)", games: tilt.earlySessionGames, wins: tilt.earlySessionWins, wr: tilt.earlySessionWR, baseline: nil)
                momentumBucketCard(title: "GAME 4+ (EXTENDED)", games: tilt.lateSessionGames, wins: tilt.lateSessionWins, wr: tilt.lateSessionWR, baseline: tilt.earlySessionWR)
                momentumBucketCard(title: bounceLabel, games: tilt.postTwoLossGames, wins: tilt.postTwoLossWins, wr: tilt.postTwoLossWR, baseline: tilt.earlySessionWR)
            }
        }
        .padding(18)
        .background(AppTheme.panel)
    }

    private func momentumBucketCard(title: String, games: Int, wins: Int, wr: Double, baseline: Double?) -> some View {
        let color: Color = games == 0 ? AppTheme.inkMuted : (wr >= 50 ? AppTheme.acidLime : AppTheme.crimson)
        let deltaVal: Double? = (games > 0 && baseline != nil) ? (wr - baseline!) : nil

        return VStack(alignment: .leading, spacing: 6) {
            Text(title)
                .font(.system(size: 10, weight: .bold, design: .monospaced))
                .foregroundStyle(AppTheme.inkMuted)
                .lineLimit(1)
            HStack(alignment: .firstTextBaseline, spacing: 6) {
                Text(games > 0 ? String(format: "%.1f%%", wr) : "—")
                    .font(.system(size: 20, weight: .black, design: .monospaced))
                    .foregroundStyle(color)
                if let d = deltaVal, abs(d) >= 0.5 {
                    Text(String(format: "%+.1f%%", d))
                        .font(.system(size: 10.5, weight: .bold, design: .monospaced))
                        .foregroundStyle(d >= 0 ? AppTheme.acidLime : AppTheme.crimson)
                }
            }
            SavilleSignalReadout(
                fraction: games > 0 ? min(max((wr - 30.0) / 40.0, 0.08), 1.0) : 0,
                segments: 10,
                activeColor: color,
                cellHeight: 3
            )
            Text(games > 0 ? "\(wins)W – \(games - wins)L (\(games)G)" : "NO SAMPLES")
                .font(.system(size: 10, design: .monospaced))
                .foregroundStyle(AppTheme.inkSecondary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(12)
        .background(AppTheme.surface)
        .overlay(Rectangle().strokeBorder(AppTheme.hairline, lineWidth: 1))
    }

    private func archetypeHeader(_ dna: PlaystyleDNA) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            EditorialLabel("PLAYSTYLE DNA ARCHETYPE", color: AppTheme.acidLime)
            ObsidianFlipText(
                dna.archetypeTitle,
                font: .system(size: 30, weight: .black),
                color: AppTheme.inkPrimary,
                tracking: -0.8
            )
            Text(dna.archetypeSubtitle)
                .font(.caption)
                .foregroundStyle(AppTheme.inkSecondary)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    private func radarSection(_ dna: PlaystyleDNA) -> some View {
        VStack(spacing: 12) {
            DNARadarChart(axes: dna.axes)
                .frame(width: 230, height: 215)
            axesLedger(dna)
        }
    }

    private func axesLedger(_ dna: PlaystyleDNA) -> some View {
        LazyVGrid(columns: [GridItem(.adaptive(minimum: 120), spacing: 8)], spacing: 8) {
            ForEach(dna.axes) { axis in
                HStack {
                    Text(axis.label)
                        .font(.system(size: 9, weight: .bold, design: .monospaced))
                        .foregroundStyle(AppTheme.inkMuted)
                    Spacer()
                    Text(axis.rawLabel)
                        .font(.system(size: 11, weight: .black, design: .monospaced))
                        .foregroundStyle(axis.score >= 0.65 ? AppTheme.acidLime : AppTheme.inkPrimary)
                }
                .padding(.horizontal, 8)
                .padding(.vertical, 6)
                .background(AppTheme.surface)
                .overlay(Rectangle().strokeBorder(AppTheme.hairline, lineWidth: 1))
            }
        }
    }

    private func timeOfDaySection(_ buckets: [TimeBucketStat]) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            EditorialLabel("WIN RATE BY TIME OF DAY", color: AppTheme.acidLime)
            ForEach(buckets) { b in
                VStack(alignment: .leading, spacing: 4) {
                    HStack {
                        Text(b.label)
                            .font(.system(size: 11, weight: .black, design: .monospaced))
                            .foregroundStyle(AppTheme.inkPrimary)
                        Text(b.hoursLabel)
                            .font(.system(size: 9, design: .monospaced))
                            .foregroundStyle(AppTheme.inkMuted)
                        Spacer()
                        Text(b.games > 0 ? String(format: "%.1f%% (%dG)", b.winRate, b.games) : "0G")
                            .font(.system(size: 11, weight: .bold, design: .monospaced))
                            .foregroundStyle(b.games == 0 ? AppTheme.inkMuted : (b.winRate >= 50 ? AppTheme.acidLime : AppTheme.crimson))
                    }
                    GeometryReader { geo in
                        ZStack(alignment: .leading) {
                            Rectangle().fill(AppTheme.hairline)
                            Rectangle()
                                .fill(b.winRate >= 50 ? AppTheme.acidLime : AppTheme.crimson)
                                .frame(width: b.games > 0 ? geo.size.width * min(b.winRate / 100.0, 1.0) : 0)
                        }
                    }
                    .frame(height: 5)
                }
            }
        }
        .padding(18)
        .frame(maxWidth: .infinity, alignment: .leading)
        .overlay(Rectangle().strokeBorder(AppTheme.hairline, lineWidth: 0.5))
    }

    private func classBreakdownSection(_ stats: [ClassBreakdownStat]) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            EditorialLabel("CLASS PERFORMANCE BREAKDOWN", color: AppTheme.acidLime)
            ForEach(stats) { stat in
                let bestName = stat.bestChampionId.flatMap { appState.staticData.championsById[$0]?.name }
                VStack(alignment: .leading, spacing: 4) {
                    HStack {
                        Text(stat.role)
                            .font(.system(size: 11, weight: .black, design: .monospaced))
                            .foregroundStyle(AppTheme.inkPrimary)
                        if let bestName {
                            Text("BEST: \(bestName.uppercased())")
                                .font(.system(size: 9, design: .monospaced))
                                .foregroundStyle(AppTheme.inkMuted)
                        }
                        Spacer()
                        Text(String(format: "%.1f%% (%dG)", stat.winRate, stat.games))
                            .font(.system(size: 11, weight: .bold, design: .monospaced))
                            .foregroundStyle(stat.winRate >= 50 ? AppTheme.acidLime : AppTheme.crimson)
                    }
                    GeometryReader { geo in
                        ZStack(alignment: .leading) {
                            Rectangle().fill(AppTheme.hairline)
                            Rectangle()
                                .fill(stat.winRate >= 50 ? AppTheme.acidLime : AppTheme.crimson)
                                .frame(width: geo.size.width * min(stat.winRate / 100.0, 1.0))
                        }
                    }
                    .frame(height: 5)
                }
            }
        }
        .padding(18)
        .frame(maxWidth: .infinity, alignment: .leading)
        .overlay(Rectangle().strokeBorder(AppTheme.hairline, lineWidth: 0.5))
    }

    private func carryIndexSection(_ carry: CarryIndexMetrics) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            EditorialLabel("1v9 CARRY INDEX (35%+ TEAM DMG) & TEAM DIFF", color: AppTheme.acidLime)

            HStack(spacing: 10) {
                VStack(alignment: .leading, spacing: 3) {
                    Text("HARD CARRY WR")
                        .font(.system(size: 9, weight: .bold, design: .monospaced))
                        .foregroundStyle(AppTheme.inkMuted)
                    Text(carry.hardCarryGames > 0 ? String(format: "%.1f%%", carry.hardCarryWR) : "—")
                        .font(.system(size: 20, weight: .black, design: .monospaced))
                        .foregroundStyle(carry.hardCarryWR >= 50 ? AppTheme.acidLime : AppTheme.crimson)
                    Text("\(carry.hardCarryWins)W–\(carry.teamDiffLosses)L (\(carry.hardCarryGames)G)")
                        .font(.system(size: 9, design: .monospaced))
                        .foregroundStyle(AppTheme.inkSecondary)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(10)
                .background(AppTheme.surface)
                .overlay(Rectangle().strokeBorder(AppTheme.hairline, lineWidth: 1))

                VStack(alignment: .leading, spacing: 3) {
                    Text("PAINFUL TEAM DIFFS")
                        .font(.system(size: 9, weight: .bold, design: .monospaced))
                        .foregroundStyle(AppTheme.inkMuted)
                    Text("\(carry.teamDiffLosses)")
                        .font(.system(size: 20, weight: .black, design: .monospaced))
                        .foregroundStyle(carry.teamDiffLosses > 0 ? AppTheme.crimson : AppTheme.inkSecondary)
                    Text("35%+ TEAM DMG LOSSES")
                        .font(.system(size: 9, design: .monospaced))
                        .foregroundStyle(AppTheme.inkSecondary)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(10)
                .background(AppTheme.surface)
                .overlay(Rectangle().strokeBorder(AppTheme.hairline, lineWidth: 1))
            }

            if !carry.worstTeamDiffs.isEmpty {
                VStack(alignment: .leading, spacing: 5) {
                    Text("UNLUCKIEST 1v9 LOSSES")
                        .font(.system(size: 9, weight: .bold, design: .monospaced))
                        .foregroundStyle(AppTheme.crimson)
                    ForEach(carry.worstTeamDiffs) { item in
                        let c = appState.staticData.championsById[item.championId]
                        HStack(spacing: 8) {
                            ChampionAvatarView(champion: c, size: 20)
                            Text((c?.name ?? "#\(item.championId)").uppercased())
                                .font(.system(size: 10, weight: .black))
                                .foregroundStyle(AppTheme.inkPrimary)
                            Text("\(item.kills)/\(item.deaths)/\(item.assists)")
                                .font(.system(size: 9, design: .monospaced))
                                .foregroundStyle(AppTheme.inkSecondary)
                            Spacer()
                            Text(String(format: "%@ DMG (%.0f%%)", item.damage.formatted(), item.teamDamagePct))
                                .font(.system(size: 10, weight: .black, design: .monospaced))
                                .foregroundStyle(AppTheme.crimson)
                        }
                    }
                }
            }
        }
        .padding(18)
        .frame(maxWidth: .infinity, alignment: .leading)
        .overlay(Rectangle().strokeBorder(AppTheme.hairline, lineWidth: 0.5))
    }

    private func durationCurveSection(_ buckets: [DurationBucketStat]) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            EditorialLabel("WIN RATE BY MATCH DURATION", color: AppTheme.acidLime)
            ForEach(buckets) { b in
                VStack(alignment: .leading, spacing: 4) {
                    HStack {
                        Text(b.label)
                            .font(.system(size: 11, weight: .black, design: .monospaced))
                            .foregroundStyle(AppTheme.inkPrimary)
                        Spacer()
                        Text(b.games > 0 ? String(format: "%.1f%% (%dW-%dL)", b.winRate, b.wins, b.games - b.wins) : "0G")
                            .font(.system(size: 11, weight: .bold, design: .monospaced))
                            .foregroundStyle(b.games == 0 ? AppTheme.inkMuted : (b.winRate >= 50 ? AppTheme.acidLime : AppTheme.crimson))
                    }
                    GeometryReader { geo in
                        ZStack(alignment: .leading) {
                            Rectangle().fill(AppTheme.hairline)
                            Rectangle()
                                .fill(b.winRate >= 50 ? AppTheme.acidLime : AppTheme.crimson)
                                .frame(width: b.games > 0 ? geo.size.width * min(b.winRate / 100.0, 1.0) : 0)
                        }
                    }
                    .frame(height: 5)
                }
            }
        }
        .padding(18)
        .frame(maxWidth: .infinity, alignment: .leading)
        .overlay(Rectangle().strokeBorder(AppTheme.hairline, lineWidth: 0.5))
    }
}

// MARK: - Reusable 6-Axis Radar Chart & Shareable Swiss Editorial PNG Poster

struct DNARadarChart: View {
    let axes: [DNAAxis]

    var body: some View {
        GeometryReader { geo in
            let center = CGPoint(x: geo.size.width / 2, y: geo.size.height / 2)
            let radius = min(geo.size.width, geo.size.height) * 0.36
            let count = max(axes.count, 3)

            ZStack {
                ForEach([0.33, 0.66, 1.0], id: \.self) { ring in
                    Path { path in
                        for i in 0..<count {
                            let pt = radarPoint(index: i, total: count, center: center, radius: radius * ring)
                            if i == 0 { path.move(to: pt) } else { path.addLine(to: pt) }
                        }
                        path.closeSubpath()
                    }
                    .stroke(AppTheme.hairlineStrong, lineWidth: 1)
                }

                ForEach(0..<count, id: \.self) { i in
                    Path { path in
                        path.move(to: center)
                        path.addLine(to: radarPoint(index: i, total: count, center: center, radius: radius))
                    }
                    .stroke(AppTheme.hairline, lineWidth: 1)
                }

                Path { path in
                    for (i, axis) in axes.enumerated() {
                        let pt = radarPoint(index: i, total: count, center: center, radius: radius * axis.score)
                        if i == 0 { path.move(to: pt) } else { path.addLine(to: pt) }
                    }
                    path.closeSubpath()
                }
                .fill(AppTheme.acidLime.opacity(0.18))

                Path { path in
                    for (i, axis) in axes.enumerated() {
                        let pt = radarPoint(index: i, total: count, center: center, radius: radius * axis.score)
                        if i == 0 { path.move(to: pt) } else { path.addLine(to: pt) }
                    }
                    path.closeSubpath()
                }
                .stroke(AppTheme.acidLime, lineWidth: 2)

                ForEach(Array(axes.enumerated()), id: \.element.id) { i, axis in
                    let labelPt = radarPoint(index: i, total: count, center: center, radius: radius + 22)
                    Text(axis.label)
                        .font(.system(size: 8, weight: .black, design: .monospaced))
                        .foregroundStyle(axis.score >= 0.65 ? AppTheme.acidLime : AppTheme.inkSecondary)
                        .position(labelPt)
                }
            }
        }
    }

    private func radarPoint(index: Int, total: Int, center: CGPoint, radius: CGFloat) -> CGPoint {
        let angle = (Double(index) / Double(total)) * 2.0 * .pi - (.pi / 2.0)
        return CGPoint(
            x: center.x + CGFloat(cos(angle)) * radius,
            y: center.y + CGFloat(sin(angle)) * radius
        )
    }
}

// MARK: - #1 Broken Augment Combos & Lobby Meta Radar (All 10 Players per Match)

public struct CombosAndMetaView: View {
    public enum Mode: String, CaseIterable, Identifiable {
        case combos = "AUGMENT COMBOS"
        case lobbyMeta = "LOBBY META CHAMPS"
        public var id: String { rawValue }
    }

    @Environment(AppState.self) private var appState
    let matches: [ArchivedMatch]

    @State private var mode: Mode = .combos
    @State private var minGames: Int = 3
    @State private var sortByGames: Bool = false
    @State private var searchText: String = ""

    public init(matches: [ArchivedMatch]) {
        self.matches = matches
    }

    public var body: some View {
        let totalSamples = matches.reduce(0) { $0 + max($1.lobbySamples.count, 1) }

        VStack(spacing: 0) {
            ViewThatFits(in: .horizontal) {
                HStack(spacing: 10) {
                    modeStrip
                    minGamesPicker
                    sortToggle
                    Spacer(minLength: 8)
                    EditorialLabel("\(totalSamples.formatted()) LOBBY SAMPLES", color: AppTheme.inkMuted)
                    searchField.frame(width: 190)
                }
                VStack(alignment: .leading, spacing: 8) {
                    HStack {
                        modeStrip
                        Spacer()
                        EditorialLabel("\(totalSamples.formatted()) SAMPLES", color: AppTheme.inkMuted)
                    }
                    HStack {
                        minGamesPicker
                        sortToggle
                        Spacer()
                        searchField.frame(maxWidth: 170)
                    }
                }
            }
            .padding(.horizontal, 18)
            .padding(.vertical, 10)
            .background(AppTheme.panel)

            Rectangle().fill(AppTheme.hairline).frame(height: 1)

            switch mode {
            case .combos:
                combosList
            case .lobbyMeta:
                metaChampionsList
            }
        }
    }

    private var modeStrip: some View {
        HStack(spacing: 0) {
            ForEach(Mode.allCases) { m in
                let sel = mode == m
                Button { mode = m } label: {
                    Text(m.rawValue)
                        .font(.system(size: 9, weight: .black, design: .monospaced))
                        .foregroundStyle(sel ? AppTheme.canvas : AppTheme.inkSecondary)
                        .padding(.horizontal, 9)
                        .padding(.vertical, 5)
                        .background(sel ? AppTheme.acidLime : AppTheme.surface)
                }
                .buttonStyle(.plain)
            }
        }
        .overlay(Rectangle().strokeBorder(AppTheme.hairlineStrong, lineWidth: 1))
    }

    private var minGamesPicker: some View {
        HStack(spacing: 0) {
            ForEach([2, 3, 5, 10], id: \.self) { n in
                let sel = minGames == n
                Button { minGames = n } label: {
                    Text("\(n)+G")
                        .font(.system(size: 9, weight: .black, design: .monospaced))
                        .foregroundStyle(sel ? AppTheme.canvas : AppTheme.inkSecondary)
                        .padding(.horizontal, 7)
                        .padding(.vertical, 5)
                        .background(sel ? AppTheme.inkPrimary : AppTheme.surface)
                }
                .buttonStyle(.plain)
            }
        }
        .overlay(Rectangle().strokeBorder(AppTheme.hairlineStrong, lineWidth: 1))
    }

    private var sortToggle: some View {
        Button { sortByGames.toggle() } label: {
            Text(sortByGames ? "SORT: GAMES ↓" : "SORT: WIN RATE ↓")
                .font(.system(size: 9, weight: .black, design: .monospaced))
                .foregroundStyle(AppTheme.inkPrimary)
                .padding(.horizontal, 8)
                .padding(.vertical, 5)
                .background(AppTheme.surface)
                .overlay(Rectangle().strokeBorder(AppTheme.hairlineStrong, lineWidth: 1))
        }
        .buttonStyle(.plain)
    }

    private var searchField: some View {
        HStack(spacing: 6) {
            Image(systemName: "magnifyingglass").font(.caption2).foregroundStyle(AppTheme.inkMuted)
            TextField("SEARCH...", text: $searchText)
                .textFieldStyle(.plain)
                .font(.system(size: 10, weight: .semibold, design: .monospaced))
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 5)
        .background(AppTheme.surface)
        .overlay(Rectangle().strokeBorder(AppTheme.hairline, lineWidth: 1))
    }

    private var combosList: some View {
        let raw = MatchArchiveService.aggregateAugmentCombos(matches, minGames: minGames)
            .filter { combo in
                guard !searchText.isEmpty else { return true }
                let nA = appState.staticData.augmentsById[combo.augA]?.name ?? "#\(combo.augA)"
                let nB = appState.staticData.augmentsById[combo.augB]?.name ?? "#\(combo.augB)"
                return nA.localizedCaseInsensitiveContains(searchText) || nB.localizedCaseInsensitiveContains(searchText)
            }
            .sorted { lhs, rhs in
                if sortByGames {
                    if lhs.games != rhs.games { return lhs.games > rhs.games }
                    return lhs.winRate > rhs.winRate
                }
                if abs(lhs.winRate - rhs.winRate) > 0.01 { return lhs.winRate > rhs.winRate }
                return lhs.games > rhs.games
            }

        return Group {
            if raw.isEmpty {
                VStack(spacing: 8) {
                    EditorialLabel("NO AUGMENT COMBOS YET")
                    Text("Click SYNC ALL HISTORY to extract all 10 players' augments per match, or lower the min games filter.")
                        .font(.caption)
                        .foregroundStyle(AppTheme.inkMuted)
                        .multilineTextAlignment(.center)
                }
                .padding(24)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                ScrollView {
                    LazyVStack(spacing: 0) {
                        ForEach(raw.prefix(120)) { combo in
                            let augA = appState.staticData.augmentsById[combo.augA]
                            let augB = appState.staticData.augmentsById[combo.augB]
                            HStack(spacing: 12) {
                                Rectangle()
                                    .fill(combo.winRate >= 55 ? AppTheme.acidLime : (combo.winRate < 45 ? AppTheme.crimson : AppTheme.hairlineStrong))
                                    .frame(width: 3, height: 34)

                                VStack(alignment: .leading, spacing: 4) {
                                    HStack(spacing: 6) {
                                        EditorialTag(augA?.name ?? "AUG #\(combo.augA)", color: augA.map { AppTheme.color(for: $0.rarity) } ?? AppTheme.inkPrimary)
                                        MagicSynergyBeam(accent: combo.winRate >= 55 ? AppTheme.acidLime : AppTheme.cyan, width: 24)
                                        EditorialTag(augB?.name ?? "AUG #\(combo.augB)", color: augB.map { AppTheme.color(for: $0.rarity) } ?? AppTheme.inkPrimary)
                                    }
                                    Text("\(combo.games) LOBBY GAMES (\(combo.wins)W–\(combo.games - combo.wins)L)")
                                        .font(.system(size: 10, design: .monospaced))
                                        .foregroundStyle(AppTheme.inkSecondary)
                                }

                                Spacer(minLength: 8)

                                Text(String(format: "%.1f%% WR", combo.winRate))
                                    .font(.system(size: 14, weight: .black, design: .monospaced))
                                    .foregroundStyle(combo.winRate >= 50 ? AppTheme.acidLime : AppTheme.crimson)
                                    .frame(width: 78, alignment: .trailing)

                                HStack(spacing: 4) {
                                    ForEach(combo.topChampionIds, id: \.self) { cid in
                                        ChampionAvatarView(champion: appState.staticData.championsById[cid], size: 28)
                                    }
                                }
                            }
                            .padding(.horizontal, 18)
                            .padding(.vertical, 10)
                            .overlay(Rectangle().fill(AppTheme.hairline).frame(height: 1), alignment: .bottom)
                        }
                    }
                }
            }
        }
    }

    private var metaChampionsList: some View {
        let raw = MatchArchiveService.aggregateLobbyMetaChampions(matches, minGames: minGames)
            .filter { stat in
                guard !searchText.isEmpty else { return true }
                let name = appState.staticData.championsById[stat.championId]?.name ?? ""
                return name.localizedCaseInsensitiveContains(searchText)
            }
            .sorted { lhs, rhs in
                if sortByGames {
                    if lhs.games != rhs.games { return lhs.games > rhs.games }
                    return lhs.winRate > rhs.winRate
                }
                if abs(lhs.winRate - rhs.winRate) > 0.01 { return lhs.winRate > rhs.winRate }
                return lhs.games > rhs.games
            }

        return ScrollView {
            LazyVStack(spacing: 0) {
                ForEach(Array(raw.enumerated()), id: \.element.id) { idx, stat in
                    let champ = appState.staticData.championsById[stat.championId]
                    HStack(spacing: 12) {
                        Text("#\(idx + 1)")
                            .font(.system(size: 11, weight: .black, design: .monospaced))
                            .foregroundStyle(idx < 5 ? AppTheme.acidLime : AppTheme.inkMuted)
                            .frame(width: 30, alignment: .leading)

                        ChampionAvatarView(champion: champ, size: 34)

                        VStack(alignment: .leading, spacing: 2) {
                            Text((champ?.name ?? "#\(stat.championId)").uppercased())
                                .font(.system(size: 12, weight: .black))
                                .foregroundStyle(AppTheme.inkPrimary)
                            Text("\(stat.games) APPEARANCES IN YOUR LOBBIES (\(stat.wins)W–\(stat.games - stat.wins)L)")
                                .font(.system(size: 10, design: .monospaced))
                                .foregroundStyle(AppTheme.inkSecondary)
                        }

                        Spacer()

                        Text(String(format: "%.1f%% WR", stat.winRate))
                            .font(.system(size: 14, weight: .black, design: .monospaced))
                            .foregroundStyle(stat.winRate >= 50 ? AppTheme.acidLime : AppTheme.crimson)
                    }
                    .padding(.horizontal, 18)
                    .padding(.vertical, 9)
                    .overlay(Rectangle().fill(AppTheme.hairline).frame(height: 1), alignment: .bottom)
                }
            }
        }
    }
}
