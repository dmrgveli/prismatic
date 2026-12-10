import SwiftUI
import AppKit

public struct SquadLeagueView: View {
    public enum SortMetric: String, CaseIterable, Identifiable {
        case winRate = "Win Rate"
        case games = "Games"
        case kda = "KDA"
        case avgDamage = "Avg DMG"
        case pentas = "Pentas"
        public var id: String { rawValue }
    }

    @Environment(AppState.self) private var appState
    @Environment(\.modeAccent) private var modeAccent
    @State private var newMemberInput: String = ""
    @State private var sortMetric: SortMetric = .winRate
    @State private var exportStatusMessage: String? = nil
    @State private var compareLeftId: String = ""
    @State private var compareRightId: String = ""
    @State private var isHeaderCollapsed: Bool = false
    @State private var showDNACurtainCompare: Bool = false

    public init() {}

    private struct RankedSquadRow: Identifiable {
        let member: SquadMemberRecord
        let modeMatches: [ArchivedMatch]
        let games: Int
        let wins: Int
        let winRate: Double
        let avgKDA: Double
        let avgDamage: Int
        let avgDPM: Int
        let avgDeaths: Double
        let pentas: Int
        let quadras: Int
        let firstPlaces: Int
        let avgPlacement: Double
        // DNA-Style Rich Telemetry
        let dnaArchetype: String
        let avgGoldEff: Double
        let avgTanked: Int
        let avgKP: Double
        let avgTeamDmgPct: Double
        let avgAllySupport: Int
        let firstBloodRate: Double
        let avgCSPerMin: Double
        let avgVision: Double

        var id: String { member.id }
    }

    private var rankedRows: [RankedSquadRow] {
        let mode = appState.selectedMode
        let rows: [RankedSquadRow] = appState.squadMembers.map { member in
            let list = member.matches(for: mode)
            let overview = MatchArchiveService.computeOverviewMetrics(list)
            let arena = MatchArchiveService.computeArenaOverviewMetrics(list)
            let dna = MatchArchiveService.computePlaystyleDNA(list)
            let count = Double(max(list.count, 1))
            let avgTanked = list.isEmpty ? 0 : list.reduce(0) { $0 + $1.totalTanked } / list.count
            let kpMatches = list.filter { $0.killParticipation > 0 }
            let avgKP = kpMatches.isEmpty ? 0.0 : (kpMatches.reduce(0.0) { $0 + $1.killParticipation } / Double(kpMatches.count)) * 100.0
            let dmgShareMatches = list.filter { $0.teamDamagePercentage > 0 }
            let avgTeamDmgPct = dmgShareMatches.isEmpty ? 0.0 : (dmgShareMatches.reduce(0.0) { $0 + $1.teamDamagePercentage } / Double(dmgShareMatches.count)) * 100.0
            let avgAllySupport = list.isEmpty ? 0 : list.reduce(0) { $0 + $1.totalAllySupport } / list.count
            let fbRate = list.isEmpty ? 0.0 : (Double(list.filter(\.firstBloodKill).count) / count) * 100.0
            let avgCS = list.isEmpty ? 0.0 : list.reduce(0.0) { $0 + $1.csPerMinute } / count
            let avgVision = list.isEmpty ? 0.0 : Double(list.reduce(0) { $0 + $1.visionScore }) / count

            return RankedSquadRow(
                member: member,
                modeMatches: list,
                games: overview.totalGames,
                wins: overview.wins,
                winRate: mode == .arena ? arena.top4Rate : overview.winRate,
                avgKDA: overview.avgKDA,
                avgDamage: overview.avgDamage,
                avgDPM: overview.avgDPM,
                avgDeaths: overview.avgDeaths,
                pentas: overview.totalPentas,
                quadras: overview.totalQuadras,
                firstPlaces: arena.firstPlaces,
                avgPlacement: arena.avgPlacement,
                dnaArchetype: list.isEmpty ? "NO DATA" : dna.archetypeTitle,
                avgGoldEff: dna.avgDamagePer1kGold,
                avgTanked: avgTanked,
                avgKP: avgKP,
                avgTeamDmgPct: avgTeamDmgPct,
                avgAllySupport: avgAllySupport,
                firstBloodRate: fbRate,
                avgCSPerMin: avgCS,
                avgVision: avgVision
            )
        }

        return rows.sorted { lhs, rhs in
            if (lhs.games == 0) != (rhs.games == 0) { return lhs.games > 0 }
            switch sortMetric {
            case .winRate:
                if abs(lhs.winRate - rhs.winRate) > 0.05 { return lhs.winRate > rhs.winRate }
                return lhs.games > rhs.games
            case .games:
                if lhs.games != rhs.games { return lhs.games > rhs.games }
                return lhs.winRate > rhs.winRate
            case .kda:
                return lhs.avgKDA > rhs.avgKDA
            case .avgDamage:
                return lhs.avgDamage > rhs.avgDamage
            case .pentas:
                if lhs.pentas != rhs.pentas { return lhs.pentas > rhs.pentas }
                return lhs.avgDamage > rhs.avgDamage
            }
        }
    }

    public var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                headerAndRosterPanel

                if let status = appState.squadSyncStatus {
                    HStack(spacing: 10) {
                        ProgressView().controlSize(.small)
                        Text(status)
                            .font(.system(size: 12, weight: .semibold))
                            .foregroundStyle(modeAccent)
                        Spacer()
                        Button("Stop") {
                            appState.cancelSquadSync()
                        }
                        .buttonStyle(EditorialOutlineButtonStyle(border: AppTheme.crimson.opacity(0.75), foreground: AppTheme.crimson))
                    }
                    .padding(12)
                    .editorialPanel(background: AppTheme.panel, border: modeAccent.opacity(0.6))
                }

                if let exportStatusMessage {
                    HStack(spacing: 10) {
                        Text(exportStatusMessage)
                            .font(.system(size: 12, weight: .semibold))
                            .foregroundStyle(modeAccent)
                        Spacer()
                        Button("Dismiss") { self.exportStatusMessage = nil }
                            .buttonStyle(EditorialOutlineButtonStyle())
                    }
                    .padding(12)
                    .editorialPanel()
                }

                if rankedRows.isEmpty {
                    emptySquadState
                } else {
                    squadAwardsStrip
                    if rankedRows.count >= 2 {
                        squadComparisonPanel
                    }
                    squadLeaderboardTable
                }
            }
            .padding(20)
        }
        .background(AppTheme.canvas)
    }

    private var headerAndRosterPanel: some View {
        let selfRiotLower = appState.currentSummoner?.riotIdDisplay.lowercased() ?? ""
        let friendIds = appState.squadRiotIds.filter { $0.lowercased() != selfRiotLower }
        let totalRosterCount = friendIds.count + (appState.currentSummoner != nil ? 1 : 0)

        return VStack(alignment: .leading, spacing: isHeaderCollapsed ? 0 : 14) {
            HStack(alignment: .center, spacing: 10) {
                VStack(alignment: .leading, spacing: 3) {
                    HStack(spacing: 8) {
                        Text("Private Squad League · \(appState.selectedMode.displayName)")
                            .font(.system(size: isHeaderCollapsed ? 15 : 20, weight: .black))
                            .foregroundStyle(AppTheme.inkPrimary)
                        if isHeaderCollapsed {
                            EditorialTag("\(totalRosterCount) MEMBERS", color: modeAccent)
                        }
                    }
                    if !isHeaderCollapsed {
                        Text("Full-history SGP analysis across ARAM, Rift & Arena · Members & histories are cached locally to avoid repeat API calls.")
                            .font(.system(size: 12))
                            .foregroundStyle(AppTheme.inkSecondary)
                    }
                }
                Spacer()
                if !rankedRows.isEmpty && !isHeaderCollapsed {
                    Button("Export PNG") {
                        exportSquadPNG()
                    }
                    .buttonStyle(ClipCornersButtonStyle(accent: modeAccent))
                }
                if appState.isSyncingSquad {
                    Button("Stop Sync") {
                        appState.cancelSquadSync()
                    }
                    .buttonStyle(EditorialOutlineButtonStyle(border: AppTheme.crimson.opacity(0.75), foreground: AppTheme.crimson))
                } else {
                    if !rankedRows.isEmpty && !isHeaderCollapsed {
                        Button("Re-Sync All") {
                            Task { await appState.syncSquadLeague(forceRefreshAll: true) }
                        }
                        .buttonStyle(EditorialOutlineButtonStyle())
                        .disabled(!appState.isConnected)
                        .help("Force full SGP re-download for every squad member")
                    }
                    Button(rankedRows.isEmpty ? "Sync Full History" : "Sync New") {
                        Task { await appState.syncSquadLeague(forceRefreshAll: false) }
                    }
                    .buttonStyle(EditorialPrimaryButtonStyle())
                    .disabled(!appState.isConnected)
                    .help("Downloads full history only for uncached squad members")
                }

                // Collapse / Expand Private Squad Header Button
                Button {
                    withAnimation(.easeOut(duration: 0.18)) {
                        isHeaderCollapsed.toggle()
                    }
                } label: {
                    HStack(spacing: 4) {
                        Image(systemName: isHeaderCollapsed ? "chevron.down" : "chevron.up")
                            .font(.system(size: 10, weight: .bold))
                        Text(isHeaderCollapsed ? "Expand" : "Minimize")
                            .font(.system(size: 11, weight: .semibold))
                    }
                    .foregroundStyle(AppTheme.inkSecondary)
                    .padding(.horizontal, 9)
                    .padding(.vertical, 6)
                    .background(AppTheme.surface)
                    .overlay(Rectangle().strokeBorder(AppTheme.hairlineStrong, lineWidth: 1))
                }
                .buttonStyle(.plain)
                .help(isHeaderCollapsed ? "Expand Squad Roster controls" : "Minimize Squad Roster header")
            }

            if !isHeaderCollapsed {
                // Add Member Input
                HStack(spacing: 10) {
                    HStack(spacing: 8) {
                        Image(systemName: "person.badge.plus")
                            .font(.system(size: 12, weight: .semibold))
                            .foregroundStyle(AppTheme.inkSecondary)
                        TextField("Add friend Riot ID (e.g. Oberon#976)", text: $newMemberInput)
                            .textFieldStyle(.plain)
                            .font(.system(size: 12.5, weight: .medium))
                            .onSubmit { addInputMember() }
                    }
                    .padding(.horizontal, 12)
                    .padding(.vertical, 8)
                    .editorialPanel(background: AppTheme.surface, border: AppTheme.hairlineStrong)

                    Button("Add Player") { addInputMember() }
                        .buttonStyle(EditorialOutlineButtonStyle())
                        .disabled(newMemberInput.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                }

                // Active Roster Chips (Deduplicated so Self only appears once as YOU)
                if appState.currentSummoner != nil || !friendIds.isEmpty {
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 8) {
                            if let me = appState.currentSummoner?.riotIdDisplay {
                                EditorialTag("\(me) (You)", color: modeAccent, filled: true)
                            }
                            ForEach(friendIds, id: \.self) { rid in
                                HStack(spacing: 6) {
                                    PlayerNameActionMenu(rid, font: .system(size: 11.5, weight: .semibold), color: AppTheme.inkPrimary)
                                    Button {
                                        appState.removeSquadMember(rid)
                                    } label: {
                                        Image(systemName: "xmark")
                                            .font(.system(size: 9, weight: .bold))
                                            .foregroundStyle(AppTheme.crimson)
                                    }
                                    .buttonStyle(.plain)
                                }
                                .padding(.horizontal, 9)
                                .padding(.vertical, 4.5)
                                .editorialPanel(background: AppTheme.surface, border: AppTheme.hairlineStrong)
                            }
                        }
                    }
                }
            }
        }
        .padding(isHeaderCollapsed ? 12 : 18)
        .editorialPanel()
    }

    private var emptySquadState: some View {
        VStack(spacing: 10) {
            Text("Build your Squad Roster")
                .font(.system(size: 16, weight: .bold))
                .foregroundStyle(AppTheme.inkPrimary)
            Text("Add your friends' Riot IDs above and click Sync Squad to generate your live \(appState.selectedMode.displayName) league table.")
                .font(.system(size: 12.5))
                .foregroundStyle(AppTheme.inkSecondary)
                .multilineTextAlignment(.center)
                .frame(maxWidth: 460)
        }
        .padding(36)
        .frame(maxWidth: .infinity)
        .editorialPanel()
    }

    private var squadAwardsStrip: some View {
        let active = rankedRows.filter { $0.games > 0 }
        let topWR = active.max(by: { $0.winRate < $1.winRate })
        let topDmg = active.max(by: { $0.avgDamage < $1.avgDamage })
        let topKDA = active.max(by: { $0.avgKDA < $1.avgKDA })
        let topGames = active.max(by: { $0.games < $1.games })

        return LazyVGrid(columns: [
            GridItem(.flexible(), spacing: 12),
            GridItem(.flexible(), spacing: 12),
            GridItem(.flexible(), spacing: 12),
            GridItem(.flexible(), spacing: 12)
        ], spacing: 12) {
            awardCard(
                title: appState.selectedMode == .arena ? "Top 4 Leader" : "Win Rate Leader",
                winner: topWR?.member.riotId ?? "—",
                stat: topWR.map { String(format: "%.1f%% (%dG)", $0.winRate, $0.games) } ?? "—",
                color: modeAccent,
                withBeam: true
            )
            awardCard(
                title: "Damage Carry",
                winner: topDmg?.member.riotId ?? "—",
                stat: topDmg.map { "\($0.avgDamage.formatted()) avg DMG" } ?? "—",
                color: AppTheme.crimson
            )
            awardCard(
                title: "KDA Specialist",
                winner: topKDA?.member.riotId ?? "—",
                stat: topKDA.map { String(format: "%.2f KDA", $0.avgKDA) } ?? "—",
                color: AppTheme.cyan
            )
            awardCard(
                title: "Most Active",
                winner: topGames?.member.riotId ?? "—",
                stat: topGames.map { "\($0.games) games" } ?? "—",
                color: AppTheme.inkPrimary
            )
        }
    }

    private func awardCard(title: String, winner: String, stat: String, color: Color, withBeam: Bool = false) -> some View {
        VStack(alignment: .leading, spacing: 5) {
            Text(title)
                .font(.system(size: 11, weight: .semibold))
                .foregroundStyle(AppTheme.inkSecondary)
            Text(winner)
                .font(.system(size: 15, weight: .black))
                .foregroundStyle(color)
                .lineLimit(1)
            Text(stat)
                .font(.system(size: 12, weight: .semibold))
                .monospacedDigit()
                .foregroundStyle(AppTheme.inkPrimary)
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .editorialPanel()
        .reactBitsSpotlight(color: color)
        .magicBorderBeam(color: color, active: withBeam)
        .motionPrismaticGlow(accent: color, active: withBeam)
        .modifier(Conditional3DPinModifier(active: withBeam, title: "SQUAD #1", accent: color))
    }

    private struct ComparisonMetricItem: Identifiable {
        let label: String
        let leftText: String
        let rightText: String
        let leftVal: Double
        let rightVal: Double
        let higherIsBetter: Bool
        var id: String { label }

        var leftWins: Bool {
            higherIsBetter ? (leftVal > rightVal) : (leftVal > 0 && (rightVal == 0 || leftVal < rightVal))
        }
        var rightWins: Bool {
            higherIsBetter ? (rightVal > leftVal) : (rightVal > 0 && (leftVal == 0 || rightVal < leftVal))
        }
    }

    private var squadComparisonPanel: some View {
        let leftRow = rankedRows.first { $0.id == compareLeftId } ?? rankedRows[0]
        let rightRow = rankedRows.first { $0.id == compareRightId && $0.id != leftRow.id }
            ?? rankedRows.first { $0.id != leftRow.id }
            ?? rankedRows[0]
        let leftTopChamps = Array(MatchArchiveService.aggregateByChampion(leftRow.modeMatches).sorted { $0.games > $1.games }.prefix(3))
        let rightTopChamps = Array(MatchArchiveService.aggregateByChampion(rightRow.modeMatches).sorted { $0.games > $1.games }.prefix(3))
        let mode = appState.selectedMode
        let isArena = mode == .arena

        var metrics: [ComparisonMetricItem] = [
            ComparisonMetricItem(
                label: isArena ? "TOP 4 RATE" : "WIN RATE",
                leftText: leftRow.games > 0 ? String(format: "%.1f%%", leftRow.winRate) : "—",
                rightText: rightRow.games > 0 ? String(format: "%.1f%%", rightRow.winRate) : "—",
                leftVal: leftRow.winRate, rightVal: rightRow.winRate, higherIsBetter: true
            ),
            ComparisonMetricItem(
                label: "AVG KDA",
                leftText: leftRow.games > 0 ? String(format: "%.2f", leftRow.avgKDA) : "—",
                rightText: rightRow.games > 0 ? String(format: "%.2f", rightRow.avgKDA) : "—",
                leftVal: leftRow.avgKDA, rightVal: rightRow.avgKDA, higherIsBetter: true
            ),
            ComparisonMetricItem(
                label: "AVG DAMAGE",
                leftText: leftRow.games > 0 ? leftRow.avgDamage.formatted() : "—",
                rightText: rightRow.games > 0 ? rightRow.avgDamage.formatted() : "—",
                leftVal: Double(leftRow.avgDamage), rightVal: Double(rightRow.avgDamage), higherIsBetter: true
            ),
            ComparisonMetricItem(
                label: "DAMAGE / MIN",
                leftText: leftRow.games > 0 ? "\(leftRow.avgDPM.formatted())/m" : "—",
                rightText: rightRow.games > 0 ? "\(rightRow.avgDPM.formatted())/m" : "—",
                leftVal: Double(leftRow.avgDPM), rightVal: Double(rightRow.avgDPM), higherIsBetter: true
            ),
            ComparisonMetricItem(
                label: "GOLD EFFICIENCY (DMG / 1K G)",
                leftText: leftRow.avgGoldEff > 0 ? "\(Int(leftRow.avgGoldEff).formatted())" : "—",
                rightText: rightRow.avgGoldEff > 0 ? "\(Int(rightRow.avgGoldEff).formatted())" : "—",
                leftVal: leftRow.avgGoldEff, rightVal: rightRow.avgGoldEff, higherIsBetter: true
            ),
            ComparisonMetricItem(
                label: "DAMAGE TANKED / GAME",
                leftText: leftRow.avgTanked > 0 ? leftRow.avgTanked.formatted() : "—",
                rightText: rightRow.avgTanked > 0 ? rightRow.avgTanked.formatted() : "—",
                leftVal: Double(leftRow.avgTanked), rightVal: Double(rightRow.avgTanked), higherIsBetter: true
            ),
            ComparisonMetricItem(
                label: "KILL PARTICIPATION",
                leftText: leftRow.avgKP > 0 ? String(format: "%.1f%%", leftRow.avgKP) : "—",
                rightText: rightRow.avgKP > 0 ? String(format: "%.1f%%", rightRow.avgKP) : "—",
                leftVal: leftRow.avgKP, rightVal: rightRow.avgKP, higherIsBetter: true
            ),
            ComparisonMetricItem(
                label: "TEAM DAMAGE SHARE",
                leftText: leftRow.avgTeamDmgPct > 0 ? String(format: "%.1f%%", leftRow.avgTeamDmgPct) : "—",
                rightText: rightRow.avgTeamDmgPct > 0 ? String(format: "%.1f%%", rightRow.avgTeamDmgPct) : "—",
                leftVal: leftRow.avgTeamDmgPct, rightVal: rightRow.avgTeamDmgPct, higherIsBetter: true
            ),
            ComparisonMetricItem(
                label: "ALLY HEAL + SHIELD / G",
                leftText: leftRow.avgAllySupport > 0 ? leftRow.avgAllySupport.formatted() : "—",
                rightText: rightRow.avgAllySupport > 0 ? rightRow.avgAllySupport.formatted() : "—",
                leftVal: Double(leftRow.avgAllySupport), rightVal: Double(rightRow.avgAllySupport), higherIsBetter: true
            ),
            ComparisonMetricItem(
                label: "AVG DEATHS (LOWER WINS)",
                leftText: leftRow.games > 0 ? String(format: "%.1f", leftRow.avgDeaths) : "—",
                rightText: rightRow.games > 0 ? String(format: "%.1f", rightRow.avgDeaths) : "—",
                leftVal: leftRow.avgDeaths, rightVal: rightRow.avgDeaths, higherIsBetter: false
            )
        ]

        if mode == .summonersRift {
            metrics.append(ComparisonMetricItem(
                label: "AVG CS / MIN",
                leftText: leftRow.games > 0 ? String(format: "%.1f", leftRow.avgCSPerMin) : "—",
                rightText: rightRow.games > 0 ? String(format: "%.1f", rightRow.avgCSPerMin) : "—",
                leftVal: leftRow.avgCSPerMin, rightVal: rightRow.avgCSPerMin, higherIsBetter: true
            ))
            metrics.append(ComparisonMetricItem(
                label: "AVG VISION SCORE",
                leftText: leftRow.games > 0 ? String(format: "%.1f", leftRow.avgVision) : "—",
                rightText: rightRow.games > 0 ? String(format: "%.1f", rightRow.avgVision) : "—",
                leftVal: leftRow.avgVision, rightVal: rightRow.avgVision, higherIsBetter: true
            ))
        } else if isArena {
            metrics.append(ComparisonMetricItem(
                label: "AVG PLACEMENT (LOWER WINS)",
                leftText: leftRow.games > 0 ? String(format: "#%.2f", leftRow.avgPlacement) : "—",
                rightText: rightRow.games > 0 ? String(format: "#%.2f", rightRow.avgPlacement) : "—",
                leftVal: leftRow.avgPlacement, rightVal: rightRow.avgPlacement, higherIsBetter: false
            ))
            metrics.append(ComparisonMetricItem(
                label: "1ST PLACE CROWNS",
                leftText: "\(leftRow.firstPlaces)",
                rightText: "\(rightRow.firstPlaces)",
                leftVal: Double(leftRow.firstPlaces), rightVal: Double(rightRow.firstPlaces), higherIsBetter: true
            ))
        } else {
            metrics.append(ComparisonMetricItem(
                label: "PENTAS & QUADRAS",
                leftText: "\(leftRow.pentas)P / \(leftRow.quadras)Q",
                rightText: "\(rightRow.pentas)P / \(rightRow.quadras)Q",
                leftVal: Double(leftRow.pentas * 3 + leftRow.quadras),
                rightVal: Double(rightRow.pentas * 3 + rightRow.quadras),
                higherIsBetter: true
            ))
            metrics.append(ComparisonMetricItem(
                label: "FIRST BLOOD RATE",
                leftText: leftRow.games > 0 ? String(format: "%.1f%%", leftRow.firstBloodRate) : "—",
                rightText: rightRow.games > 0 ? String(format: "%.1f%%", rightRow.firstBloodRate) : "—",
                leftVal: leftRow.firstBloodRate, rightVal: rightRow.firstBloodRate, higherIsBetter: true
            ))
        }

        let leftWinsTotal = metrics.filter(\.leftWins).count
        let rightWinsTotal = metrics.filter(\.rightWins).count

        return VStack(alignment: .leading, spacing: 14) {
            HStack(spacing: 12) {
                EditorialLabel("Head-to-Head DNA Comparison · \(mode.displayName)", color: modeAccent)
                Spacer()
                HStack(spacing: 8) {
                    Picker("Left", selection: Binding(
                        get: { leftRow.id },
                        set: { compareLeftId = $0 }
                    )) {
                        ForEach(rankedRows) { r in
                            Text(r.member.riotId).tag(r.id)
                        }
                    }
                    .labelsHidden()
                    .frame(width: 170)

                    Text("VS")
                        .font(.system(size: 11, weight: .bold, design: .monospaced))
                        .foregroundStyle(modeAccent)

                    Picker("Right", selection: Binding(
                        get: { rightRow.id },
                        set: { compareRightId = $0 }
                    )) {
                        ForEach(rankedRows) { r in
                            Text(r.member.riotId).tag(r.id)
                        }
                    }
                    .labelsHidden()
                    .frame(width: 170)
                }
            }

            // Player Headers + DNA Archetype + Category Score Tally
            HStack(alignment: .center, spacing: 16) {
                VStack(alignment: .leading, spacing: 4) {
                    HStack(spacing: 8) {
                        PlayerNameActionMenu(leftRow.member.riotId, font: .system(size: 15, weight: .bold), color: modeAccent)
                        EditorialTag(leftRow.dnaArchetype, color: modeAccent)
                    }
                    Text("\(leftRow.member.soloRank) · \(leftRow.games) \(mode.shortLabel) games")
                        .font(.system(size: 11, design: .monospaced))
                        .foregroundStyle(AppTheme.inkSecondary)
                }
                .frame(maxWidth: .infinity, alignment: .leading)

                // Category Win Tally (Kinetic FlipText)
                HStack(spacing: 6) {
                    ObsidianFlipText(
                        "\(leftWinsTotal)",
                        font: .system(size: 18, weight: .black, design: .monospaced),
                        color: leftWinsTotal >= rightWinsTotal ? modeAccent : AppTheme.inkSecondary,
                        tracking: 0
                    )
                    Text("—")
                        .font(.system(size: 14, weight: .bold, design: .monospaced))
                        .foregroundStyle(AppTheme.inkMuted)
                    ObsidianFlipText(
                        "\(rightWinsTotal)",
                        font: .system(size: 18, weight: .black, design: .monospaced),
                        color: rightWinsTotal >= leftWinsTotal ? AppTheme.cyan : AppTheme.inkSecondary,
                        tracking: 0
                    )
                }
                .padding(.horizontal, 12)
                .padding(.vertical, 5)
                .background(AppTheme.surface)
                .overlay(Rectangle().strokeBorder(AppTheme.hairlineStrong, lineWidth: 1))

                VStack(alignment: .trailing, spacing: 4) {
                    HStack(spacing: 8) {
                        EditorialTag(rightRow.dnaArchetype, color: AppTheme.cyan)
                        PlayerNameActionMenu(rightRow.member.riotId, font: .system(size: 15, weight: .bold), color: AppTheme.cyan)
                    }
                    Text("\(rightRow.member.soloRank) · \(rightRow.games) \(mode.shortLabel) games")
                        .font(.system(size: 11, design: .monospaced))
                        .foregroundStyle(AppTheme.inkSecondary)
                }
                .frame(maxWidth: .infinity, alignment: .trailing)
            }
            .padding(.bottom, 8)
            .overlay(Rectangle().fill(AppTheme.hairline).frame(height: 1), alignment: .bottom)

            // Balanced 2-Column Split: Left = Single Column of Core Proportional Bars | Right = Bar-Free Extended Telemetry Ledger
            let barMetrics = Array(metrics.prefix(6))
            let ledgerMetrics = Array(metrics.dropFirst(6))

            ViewThatFits(in: .horizontal) {
                HStack(alignment: .top, spacing: 14) {
                    VStack(alignment: .leading, spacing: 8) {
                        EditorialLabel("PROPORTIONAL CORE COMPARISON", color: modeAccent)
                        ForEach(barMetrics) { m in
                            proportionalMetricRow(m)
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .topLeading)

                    VStack(alignment: .leading, spacing: 8) {
                        EditorialLabel("EXTENDED DNA & COMBAT LEDGER", color: AppTheme.cyan)
                        VStack(spacing: 0) {
                            ForEach(ledgerMetrics) { m in
                                ledgerComparisonRow(m)
                            }
                            ledgerComparisonRow(ComparisonMetricItem(
                                label: "GAMES PLAYED",
                                leftText: "\(leftRow.games)",
                                rightText: "\(rightRow.games)",
                                leftVal: Double(leftRow.games),
                                rightVal: Double(rightRow.games),
                                higherIsBetter: true
                            ))
                            ledgerComparisonRow(ComparisonMetricItem(
                                label: "WINS",
                                leftText: "\(leftRow.wins)W",
                                rightText: "\(rightRow.wins)W",
                                leftVal: Double(leftRow.wins),
                                rightVal: Double(rightRow.wins),
                                higherIsBetter: true
                            ))
                        }
                        .background(AppTheme.surface)
                        .overlay(Rectangle().strokeBorder(AppTheme.hairline, lineWidth: 1))
                    }
                    .frame(maxWidth: .infinity, alignment: .topLeading)
                }

                VStack(alignment: .leading, spacing: 12) {
                    VStack(alignment: .leading, spacing: 8) {
                        EditorialLabel("PROPORTIONAL CORE COMPARISON", color: modeAccent)
                        ForEach(barMetrics) { m in
                            proportionalMetricRow(m)
                        }
                    }
                    VStack(alignment: .leading, spacing: 8) {
                        EditorialLabel("EXTENDED DNA & COMBAT LEDGER", color: AppTheme.cyan)
                        VStack(spacing: 0) {
                            ForEach(ledgerMetrics) { m in
                                ledgerComparisonRow(m)
                            }
                        }
                        .background(AppTheme.surface)
                        .overlay(Rectangle().strokeBorder(AppTheme.hairline, lineWidth: 1))
                    }
                }
            }

            // Top 3 Champions Each
            if !leftTopChamps.isEmpty || !rightTopChamps.isEmpty {
                Rectangle().fill(AppTheme.hairline).frame(height: 1)
                HStack(alignment: .top, spacing: 16) {
                    comparisonTopChampsColumn(title: "TOP CHAMPIONS", stats: leftTopChamps, accent: modeAccent, alignRight: false)
                    comparisonTopChampsColumn(title: "TOP CHAMPIONS", stats: rightTopChamps, accent: AppTheme.cyan, alignRight: true)
                }
            }

            // Aceternity UI `Compare` — Draggable Split-Curtain DNA Radar Comparison
            Rectangle().fill(AppTheme.hairline).frame(height: 1)
            VStack(alignment: .leading, spacing: 10) {
                HStack {
                    EditorialLabel("DNA SPLIT-CURTAIN COMPARE (DRAG HANDLE)", color: modeAccent)
                    Spacer()
                    Button(showDNACurtainCompare ? "Hide Curtain" : "Open DNA Curtain") {
                        withAnimation(.spring(response: 0.28, dampingFraction: 0.8)) {
                            showDNACurtainCompare.toggle()
                        }
                    }
                    .buttonStyle(EditorialOutlineButtonStyle())
                }

                if showDNACurtainCompare {
                    let leftDNA = MatchArchiveService.computePlaystyleDNA(leftRow.modeMatches)
                    let rightDNA = MatchArchiveService.computePlaystyleDNA(rightRow.modeMatches)
                    AceternityCompareSlider(
                        leftLabel: "\(leftRow.member.riotId) · \(leftDNA.archetypeTitle)",
                        rightLabel: "\(rightRow.member.riotId) · \(rightDNA.archetypeTitle)",
                        accent: modeAccent
                    ) {
                        HStack(spacing: 18) {
                            DNARadarChart(axes: leftDNA.axes)
                                .frame(width: 170, height: 155)
                            VStack(alignment: .leading, spacing: 4) {
                                ForEach(leftDNA.axes) { axis in
                                    HStack {
                                        Text(axis.label)
                                            .font(.system(size: 10, weight: .bold, design: .monospaced))
                                            .foregroundStyle(AppTheme.inkSecondary)
                                        Spacer()
                                        Text(axis.rawLabel)
                                            .font(.system(size: 11, weight: .black, design: .monospaced))
                                            .foregroundStyle(modeAccent)
                                    }
                                    .frame(width: 180)
                                }
                            }
                        }
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                        .background(AppTheme.panel)
                    } right: {
                        HStack(spacing: 18) {
                            DNARadarChart(axes: rightDNA.axes)
                                .frame(width: 170, height: 155)
                            VStack(alignment: .leading, spacing: 4) {
                                ForEach(rightDNA.axes) { axis in
                                    HStack {
                                        Text(axis.label)
                                            .font(.system(size: 10, weight: .bold, design: .monospaced))
                                            .foregroundStyle(AppTheme.inkSecondary)
                                        Spacer()
                                        Text(axis.rawLabel)
                                            .font(.system(size: 11, weight: .black, design: .monospaced))
                                            .foregroundStyle(AppTheme.cyan)
                                    }
                                    .frame(width: 180)
                                }
                            }
                        }
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                        .background(AppTheme.surface)
                    }
                    .frame(height: 215)
                    .transition(.opacity)
                }
            }
        }
        .padding(16)
        .editorialPanel()
    }

    /// True proportional split bar: left & right segments scale strictly by `leftVal / (leftVal + rightVal)` vs `rightVal / (leftVal + rightVal)`.
    private func proportionalMetricRow(_ item: ComparisonMetricItem) -> some View {
        let lVal = max(item.leftVal, 0)
        let rVal = max(item.rightVal, 0)
        let sum = lVal + rVal
        let leftShare: Double = sum > 0.0001 ? min(max(lVal / sum, 0.04), 0.96) : 0.5
        let rightShare: Double = 1.0 - leftShare

        return VStack(spacing: 5) {
            HStack(alignment: .firstTextBaseline) {
                Text(item.leftText)
                    .font(.system(size: 12, weight: item.leftWins ? .bold : .medium, design: .monospaced))
                    .monospacedDigit()
                    .foregroundStyle(item.leftWins ? modeAccent : AppTheme.inkSecondary)

                Spacer()

                Text(item.label)
                    .font(.system(size: 10.5, weight: .bold, design: .monospaced))
                    .foregroundStyle(AppTheme.inkMuted)
                    .lineLimit(1)

                Spacer()

                Text(item.rightText)
                    .font(.system(size: 12, weight: item.rightWins ? .bold : .medium, design: .monospaced))
                    .monospacedDigit()
                    .foregroundStyle(item.rightWins ? AppTheme.cyan : AppTheme.inkSecondary)
            }

            GeometryReader { geo in
                let gap: CGFloat = 2
                let usable = max(geo.size.width - gap, 4)
                HStack(spacing: gap) {
                    Rectangle()
                        .fill(item.leftWins ? modeAccent : modeAccent.opacity(0.28))
                        .frame(width: usable * leftShare, height: 7)
                    Rectangle()
                        .fill(item.rightWins ? AppTheme.cyan : AppTheme.cyan.opacity(0.28))
                        .frame(width: usable * rightShare, height: 7)
                }
            }
            .frame(height: 7)
            .animation(.easeOut(duration: 0.22), value: leftShare)
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 8)
        .background(AppTheme.surface)
        .overlay(Rectangle().strokeBorder(AppTheme.hairline, lineWidth: 1))
    }

    private func ledgerComparisonRow(_ item: ComparisonMetricItem) -> some View {
        HStack(spacing: 10) {
            Text(item.leftText)
                .font(.system(size: 12, weight: item.leftWins ? .bold : .medium, design: .monospaced))
                .monospacedDigit()
                .foregroundStyle(item.leftWins ? modeAccent : AppTheme.inkSecondary)
                .frame(width: 96, alignment: .leading)

            Spacer(minLength: 4)

            Text(item.label)
                .font(.system(size: 10.5, weight: .bold, design: .monospaced))
                .foregroundStyle(AppTheme.inkMuted)
                .lineLimit(1)

            Spacer(minLength: 4)

            Text(item.rightText)
                .font(.system(size: 12, weight: item.rightWins ? .bold : .medium, design: .monospaced))
                .monospacedDigit()
                .foregroundStyle(item.rightWins ? AppTheme.cyan : AppTheme.inkSecondary)
                .frame(width: 96, alignment: .trailing)
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 9.5)
        .overlay(Rectangle().fill(AppTheme.hairline).frame(height: 1), alignment: .bottom)
    }

    private func comparisonTopChampsColumn(title: String, stats: [ChampionArchiveStat], accent: Color, alignRight: Bool) -> some View {
        VStack(alignment: alignRight ? .trailing : .leading, spacing: 6) {
            Text(title)
                .font(.system(size: 10.5, weight: .bold, design: .monospaced))
                .foregroundStyle(AppTheme.inkMuted)
            HStack(spacing: 10) {
                ForEach(stats) { s in
                    let c = appState.staticData.championsById[s.championId]
                    HStack(spacing: 6) {
                        ChampionAvatarView(champion: c, size: 26, borderColor: accent.opacity(0.75))
                        VStack(alignment: .leading, spacing: 1) {
                            Text(c?.name ?? "#\(s.championId)")
                                .font(.system(size: 11, weight: .semibold))
                                .foregroundStyle(AppTheme.inkPrimary)
                                .lineLimit(1)
                            Text(String(format: "%dG · %.0f%%", s.games, s.winRate))
                                .font(.system(size: 10.5, design: .monospaced))
                                .foregroundStyle(s.winRate >= 50 ? accent : AppTheme.crimson)
                        }
                    }
                    .padding(.horizontal, 8)
                    .padding(.vertical, 5)
                    .background(AppTheme.surface)
                    .overlay(Rectangle().strokeBorder(AppTheme.hairline, lineWidth: 1))
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: alignRight ? .trailing : .leading)
    }

    private var squadLeaderboardTable: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                EditorialLabel("Squad Leaderboard (\(rankedRows.count) Players)", color: modeAccent)
                Spacer()
                HStack(spacing: 0) {
                    ForEach(Array(SortMetric.allCases.enumerated()), id: \.element.id) { idx, metric in
                        SavilleSegmentButton(
                            metric.rawValue.uppercased(),
                            isSelected: sortMetric == metric,
                            accent: modeAccent,
                            horizontalPadding: 10,
                            verticalPadding: 5
                        ) {
                            withAnimation(.easeInOut(duration: 0.16)) { sortMetric = metric }
                        }
                        .fixedSize(horizontal: true, vertical: true)
                        .overlay(alignment: .trailing) {
                            if idx < SortMetric.allCases.count - 1 {
                                Rectangle().fill(AppTheme.hairline).frame(width: 1)
                            }
                        }
                    }
                }
                .overlay(Rectangle().strokeBorder(AppTheme.hairlineStrong, lineWidth: 1))
            }

            VStack(spacing: 0) {
                // Header
                HStack(spacing: 10) {
                    Text("#").frame(width: 24, alignment: .leading)
                    Text("Player").frame(maxWidth: .infinity, alignment: .leading)
                    Text("Solo Rank").frame(width: 105, alignment: .leading)
                    Text("Games").frame(width: 56, alignment: .trailing)
                    Text(appState.selectedMode == .arena ? "Top 4%" : "Win Rate").frame(width: 78, alignment: .trailing)
                    Text("KDA").frame(width: 58, alignment: .trailing)
                    Text("Avg DMG").frame(width: 78, alignment: .trailing)
                    Text("Pentas").frame(width: 48, alignment: .trailing)
                    Text("").frame(width: 30, alignment: .trailing)
                }
                .font(.system(size: 11, weight: .bold))
                .foregroundStyle(AppTheme.inkSecondary)
                .padding(.horizontal, 14)
                .padding(.vertical, 10)
                .background(AppTheme.surface)
                .overlay(Rectangle().fill(AppTheme.hairline).frame(height: 1), alignment: .bottom)

                ForEach(Array(rankedRows.enumerated()), id: \.element.id) { idx, row in
                    let isTop = idx == 0 && row.games > 0
                    HStack(spacing: 10) {
                        Text("\(idx + 1)")
                            .font(.system(size: 13, weight: .black))
                            .monospacedDigit()
                            .foregroundStyle(isTop ? modeAccent : AppTheme.inkMuted)
                            .frame(width: 24, alignment: .leading)

                        VStack(alignment: .leading, spacing: 2) {
                            HStack(spacing: 6) {
                                PlayerNameActionMenu(row.member.riotId, font: .system(size: 13, weight: .bold), color: AppTheme.inkPrimary)
                            }
                            HStack(spacing: 4) {
                                if row.member.summonerLevel > 0 {
                                    Text("Lv.\(row.member.summonerLevel)")
                                    Text("·")
                                }
                                Text("\(max(row.member.totalScanned, row.member.matches.count)) scanned")
                                Text("·")
                                Text(row.member.lastSyncedAt, style: .relative)
                            }
                            .font(.system(size: 10))
                            .monospacedDigit()
                            .foregroundStyle(AppTheme.inkMuted)
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)

                        Text(row.member.soloRank)
                            .font(.system(size: 11.5, weight: .semibold))
                            .foregroundStyle(AppTheme.inkSecondary)
                            .lineLimit(1)
                            .frame(width: 105, alignment: .leading)

                        Text("\(row.games)")
                            .font(.system(size: 12.5, weight: .bold))
                            .monospacedDigit()
                            .foregroundStyle(AppTheme.inkPrimary)
                            .frame(width: 56, alignment: .trailing)

                        Text(row.games > 0 ? String(format: "%.1f%%", row.winRate) : "—")
                            .font(.system(size: 13, weight: .black))
                            .monospacedDigit()
                            .foregroundStyle(row.games == 0 ? AppTheme.inkMuted : (row.winRate >= 50 ? modeAccent : AppTheme.crimson))
                            .frame(width: 78, alignment: .trailing)

                        Text(row.games > 0 ? String(format: "%.2f", row.avgKDA) : "—")
                            .font(.system(size: 12.5, weight: .bold))
                            .monospacedDigit()
                            .foregroundStyle(AppTheme.cyan)
                            .frame(width: 58, alignment: .trailing)

                        Text(row.games > 0 ? row.avgDamage.formatted() : "—")
                            .font(.system(size: 12.5, weight: .semibold))
                            .monospacedDigit()
                            .foregroundStyle(AppTheme.inkPrimary)
                            .frame(width: 78, alignment: .trailing)

                        Text("\(row.pentas)")
                            .font(.system(size: 12.5, weight: .bold))
                            .monospacedDigit()
                            .foregroundStyle(row.pentas > 0 ? modeAccent : AppTheme.inkMuted)
                            .frame(width: 48, alignment: .trailing)

                        Button {
                            Task { await appState.refreshSingleSquadMember(row.member.riotId) }
                        } label: {
                            Image(systemName: "arrow.clockwise")
                                .font(.system(size: 11, weight: .bold))
                                .foregroundStyle(modeAccent)
                                .frame(width: 26, height: 26)
                                .background(AppTheme.surface)
                                .overlay(Rectangle().strokeBorder(AppTheme.hairlineStrong, lineWidth: 1))
                        }
                        .buttonStyle(.plain)
                        .disabled(!appState.isConnected || appState.isSyncingSquad)
                        .help("Re-sync full match history for \(row.member.riotId)")
                        .frame(width: 30, alignment: .trailing)
                    }
                    .padding(.horizontal, 14)
                    .padding(.vertical, 10)
                    .background(isTop ? modeAccent.opacity(0.07) : AppTheme.panel)
                    .overlay(Rectangle().fill(AppTheme.hairline).frame(height: 1), alignment: .bottom)
                }
            }
            .overlay(Rectangle().strokeBorder(AppTheme.hairline, lineWidth: 1))
        }
    }

    private func addInputMember() {
        let trimmed = newMemberInput.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        appState.addSquadMember(trimmed)
        newMemberInput = ""
    }

    @MainActor
    private func exportSquadPNG() {
        let bulletin = VStack(alignment: .leading, spacing: 14) {
            HStack {
                VStack(alignment: .leading, spacing: 4) {
                    Text("PRISMATIC · SQUAD LEAGUE BULLETIN")
                        .font(.system(size: 12, weight: .bold))
                        .foregroundStyle(modeAccent)
                    Text("\(appState.selectedMode.displayName) Leaderboard")
                        .font(.system(size: 26, weight: .black))
                        .foregroundStyle(AppTheme.inkPrimary)
                }
                Spacer()
                Text(Date().formatted(date: .abbreviated, time: .omitted))
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(AppTheme.inkSecondary)
            }
            squadAwardsStrip
            squadLeaderboardTable
        }
        .padding(24)
        .frame(width: 960)
        .background(AppTheme.canvas)
        .environment(\.modeAccent, modeAccent)
        .environment(appState)

        let renderer = ImageRenderer(content: bulletin)
        renderer.scale = 2.0
        guard let nsImage = renderer.nsImage,
              let tiff = nsImage.tiffRepresentation,
              let rep = NSBitmapImageRep(data: tiff),
              let png = rep.representation(using: .png, properties: [:]) else {
            exportStatusMessage = "Could not render Squad Bulletin PNG."
            return
        }

        let panel = NSSavePanel()
        panel.allowedContentTypes = [.png]
        panel.nameFieldStringValue = "Prismatic-Squad-\(appState.selectedMode.shortLabel).png"
        if panel.runModal() == .OK, let url = panel.url {
            do {
                try png.write(to: url)
                exportStatusMessage = "Saved Squad Bulletin to \(url.lastPathComponent)."
            } catch {
                exportStatusMessage = "Failed to save PNG: \(error.localizedDescription)"
            }
        }
    }
}
