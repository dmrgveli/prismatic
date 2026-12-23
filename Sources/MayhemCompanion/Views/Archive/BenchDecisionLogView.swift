import SwiftUI

/// Archive -> BENCH LOG: every ARAM pick you locked in, next to the bench you left behind.
public struct BenchDecisionLogView: View {
    @Environment(AppState.self) private var appState
    let matches: [ArchivedMatch]
    let mayhemOnly: Bool

    @State private var showAllLeftBehind = false
    @State private var reportCache = ArchiveViewCacheBox<ReportKey, BenchDecisionReport>()

    private struct ReportKey: Equatable {
        let account: String
        let logRevision: Int
        let archiveRevision: Int
        let matchFP: MatchFingerprint
        let mayhemOnly: Bool
        let baselineCount: Int
    }

    public init(matches: [ArchivedMatch], mayhemOnly: Bool) {
        self.matches = matches
        self.mayhemOnly = mayhemOnly
    }

    private var report: BenchDecisionReport {
        let decisions = appState.activeBenchDecisions
        let key = ReportKey(
            account: decisions.last?.accountPuuid ?? "",
            logRevision: appState.benchDecisionStore.revision,
            archiveRevision: appState.archiveStore.revision,
            matchFP: MatchFingerprint(matches),
            mayhemOnly: mayhemOnly,
            baselineCount: appState.opggAramById.count
        )
        return reportCache.get(for: key) {
            BenchDecisionEngine.evaluate(
                decisions: mayhemOnly ? decisions.filter(\.isMayhem) : decisions,
                matches: matches,
                baselineWinRates: appState.opggAramById.mapValues(\.winRate)
            )
        }
    }

    public var body: some View {
        if appState.isInspectingOtherPlayer {
            EmptyStage("Only for your own games", message: "The bench is written down live on this Mac, so there is no log for players you look up.")
        } else {
            let report = report
            if report.outcomes.isEmpty {
                EmptyStage("Nothing in the log yet", message: "Keep Prismatic open while you play ARAM. When a game starts, your pick and the champions you left on the bench are written down here.")
            } else {
                ScrollView {
                    VStack(alignment: .leading, spacing: 28) {
                        summary(report)
                        leftBehind(report)
                        VStack(alignment: .leading, spacing: 12) {
                            SkinHeading("Every choice", size: 18)
                            ListSheet { ForEach(report.outcomes) { row($0) } }
                        }
                    }
                    .padding(EdgeInsets(top: 8, leading: 22, bottom: 30, trailing: 22))
                }
                .scrollIndicators(.never)
            }
        }
    }

    // MARK: What it tells you

    private func summary(_ report: BenchDecisionReport) -> some View {
        VStack(alignment: .leading, spacing: 14) {
            Text(headline(report.insight)).font(AppTheme.title(32)).foregroundStyle(AppTheme.inkPrimary).fixedSize(horizontal: false, vertical: true)
            Text(explanation(report.insight)).font(AppTheme.font(16)).foregroundStyle(AppTheme.inkPrimary).fixedSize(horizontal: false, vertical: true)
            FigureStrip(minimum: 200) {
                ForEach(BenchVerdict.allCases, id: \.self) { verdict in
                    let record = report.record(for: verdict)
                    FigureCell(label: title(verdict), value: record.games > 0 ? String(format: "%.0f%%", record.winRate) : "Not yet", note: record.games > 0 ? "\(record.wins) won, \(record.losses) lost" : "No results so far", color: color(verdict), size: 32)
                }
            }
            Text("A strong pick was in the best third of what you could have played, a weak one in the worst third. That counts the public ARAM win rate and your own games on each champion.")
                .font(AppTheme.font(14)).foregroundStyle(AppTheme.inkSecondary).lineSpacing(2).frame(maxWidth: 760, alignment: .leading)
        }
    }

    private func headline(_ insight: BenchDecisionInsight) -> String {
        switch insight {
        case .collecting: return "Still collecting games"
        case .withinNoise: return "No clear difference so far"
        case .strongPickWinsMore: return "You win more when you pick from the top of the bench"
        case .weakPickWinsMore: return "Your own picks beat the numbers"
        }
    }

    private func explanation(_ insight: BenchDecisionInsight) -> String {
        switch insight {
        case .collecting(let best, let left):
            let needs = [
                best > 0 ? "\(best) more strong pick\(best == 1 ? "" : "s")" : nil,
                left > 0 ? "\(left) more weak pick\(left == 1 ? "" : "s")" : nil
            ].compactMap { $0 }
            return "A fair comparison needs \(needs.joined(separator: " and "))."
        case .withinNoise(let gap):
            return String(format: "The gap is %.0f points, which could still be luck at this number of games.", abs(gap))
        case .strongPickWinsMore(let gap):
            return String(format: "Your win rate is %.0f points higher on strong picks than on weak ones.", gap)
        case .weakPickWinsMore(let gap):
            return String(format: "Your win rate is %.0f points higher on champions that look weaker on paper.", gap)
        }
    }

    // MARK: What you left

    private func leftBehind(_ report: BenchDecisionReport) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                SkinHeading("Left on the bench most often", size: 18)
                Spacer()
                if report.leftBehind.count > 6 {
                    Button(showAllLeftBehind ? "Show the first 6" : "Show all \(report.leftBehind.count)") { withAnimation(AppTheme.skin.arrive) { showAllLeftBehind.toggle() } }.buttonStyle(EditorialOutlineButtonStyle())
                }
            }
            ChampWall(width: 176) {
                ForEach(Array((showAllLeftBehind ? report.leftBehind : Array(report.leftBehind.prefix(6))).enumerated()), id: \.element.id) { i, stat in
                    ChampCard(champion: champion(stat.championId), top: stat.timesLeft == 1 ? "Once" : "\(stat.timesLeft) times", name: name(stat.championId), note: "Without it \(short(stat.recordWithoutIt))", isLit: i == 0, seed: stat.championId)
                        .help("Without \(name(stat.championId)): \(long(stat.recordWithoutIt)). Playing it: \(long(stat.recordPlaying)).")
                }
            }
        }
    }

    private func short(_ record: BenchRecord) -> String { record.games > 0 ? "\(record.wins) to \(record.losses)" : "no result" }
    private func long(_ record: BenchRecord) -> String { record.games > 0 ? "\(record.wins) won, \(record.losses) lost" : "no results yet" }

    // MARK: Every choice

    private func row(_ outcome: BenchDecisionOutcome) -> some View {
        ListRow(
            face: .champion(champion(outcome.decision.pickedChampionId), nil), title: name(outcome.decision.pickedChampionId), tags: [(title(outcome.verdict), color(outcome.verdict))],
            note: "\(resultText(outcome)), \(outcome.decision.decidedAt.formatted(.relative(presentation: .named)))",
            cells: [RowCell(outcome.edgePoints > 0 ? String(format: "%.1f points", outcome.edgePoints) : "The best", outcome.edgePoints > 0 ? "\(name(outcome.bestBenchChampionId)) was better" : "of what was there", outcome.edgePoints > 0 ? AppTheme.loss : AppTheme.win, width: 168)],
            faces: Array(outcome.decision.benchChampionIds.prefix(10)),
            mark: outcome.win.map { $0 ? AppTheme.win : AppTheme.loss } ?? AppTheme.inkMuted
        )
        .accessibilityLabel(accessibilityText(outcome))
    }

    private func resultText(_ outcome: BenchDecisionOutcome) -> String {
        guard let win = outcome.win else { return "No result yet" }
        return win ? "Won" : "Lost"
    }

    private func edgeText(_ outcome: BenchDecisionOutcome) -> String {
        outcome.edgePoints > 0
            ? String(format: "%@ +%.1f pts", name(outcome.bestBenchChampionId), outcome.edgePoints)
            : "Top of the bench"
    }

    private func accessibilityText(_ outcome: BenchDecisionOutcome) -> String {
        let bench = outcome.decision.benchChampionIds.map { name($0) }.joined(separator: ", ")
        return "Played \(name(outcome.decision.pickedChampionId)), \(resultText(outcome)). Left \(bench). \(title(outcome.verdict)), \(edgeText(outcome))."
    }

    // MARK: - Helpers

    private func title(_ verdict: BenchVerdict) -> String {
        switch verdict {
        case .strongPick: return "Strong pick"
        case .middle: return "Middle pick"
        case .weakPick: return "Weak pick"
        }
    }

    private func color(_ verdict: BenchVerdict) -> Color {
        switch verdict {
        case .strongPick: return AppTheme.win
        case .middle: return AppTheme.inkSecondary
        case .weakPick: return AppTheme.loss
        }
    }

    private func champion(_ id: Int) -> ChampionSummary? {
        appState.staticData.championsById[id]
    }

    private func name(_ id: Int) -> String {
        champion(id)?.name ?? "Champion \(id)"
    }
}
