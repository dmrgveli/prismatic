import SwiftUI

/// The result of the match that has just ended, told by the look in use. It waits until the window can be seen and stays until it is closed.
struct MatchFinale: View {
    static let storageKey = "prismatic.finale.v1"
    static var isOn: Bool { UserDefaults.standard.object(forKey: storageKey) as? Bool ?? true }
    static let length = 2.6

    let match: ArchivedMatch
    let close: () -> Void
    let openMatch: () -> Void
    @Environment(AppState.self) private var app
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.skinIsStill) private var isStill
    @Environment(\.pageWidth) private var pageWidth
    @State private var told: CGFloat = 0
    /// Where a picture of the scene stands still.
    var frozen: CGFloat?

    var body: some View {
        let won = match.isGood, skin = AppTheme.skin, t = frozen ?? told, isWide = pageWidth >= 900
        ZStack {
            ProgressCanvas(t) { c, size, t in FinaleArt.draw(c, size, t, won: won, skin) }
                .contentShape(Rectangle())
                .onTapGesture(perform: close)
            HStack(spacing: isWide ? 42 : 24) {
                ChampCard(champion: app.staticData.championsById[match.championId], top: "\(match.kills) / \(match.deaths) / \(match.assists)", name: app.championName(match.championId), note: "\(match.damageToChampions.formatted()) damage", color: won ? AppTheme.win : AppTheme.loss, isLit: won, seed: 4)
                    .frame(width: isWide ? 262 : 196)
                    .background {
                        // The window and the card have their words on the bare ground, and here the ground is as bright as it likes.
                        if skin == .stainedGlass || skin == .arcana { RoundedRectangle(cornerRadius: 40).fill(Color.black.opacity(0.72)).padding(-6).blur(radius: 24) }
                    }
                    .modifier(StaggerIn(progress: t, order: 0.34, offset: CGSize(width: -80, height: 40), degrees: won ? -10 : 5, scale: 1.25, share: 0.24))
                words(won, isWide)
                    .frame(width: isWide ? 430 : 330)
                    .modifier(StaggerIn(progress: t, order: 0.55, offset: CGSize(width: 90, height: 0), share: 0.24))
            }
            .padding(24)
            Button("Close", action: close).keyboardShortcut(.cancelAction).opacity(0).frame(width: 0, height: 0).accessibilityHidden(true)
        }
        .environment(\.skinDepth, 0)
        .environment(\.skinGroundIsPainted, true)
        .environment(\.colorScheme, skin.groundScheme)
        .accessibilityElement(children: .contain)
        .accessibilityLabel("The match is over")
        .onAppear {
            guard frozen == nil else { return }
            Soundscape.shared.play(won ? .victory : .defeat)
            if reduceMotion || isStill { told = 1 } else { withAnimation(.linear(duration: Self.length)) { told = 1 } }
        }
    }

    private func words(_ won: Bool, _ isWide: Bool) -> some View {
        let run = HubFactsStore.shared.facts(app, match.appMode).streak, minutes = max(1, match.durationSeconds / 60)
        return VStack(alignment: .leading, spacing: 13) {
            VStack(alignment: .leading, spacing: AppTheme.skin == .starGuardian ? 15 : 3) {
                TitlePlate(title: match.resultTitle, size: isWide ? 58 : 42, color: won ? AppTheme.win : AppTheme.loss)
                Text("\(match.queueDisplayName), \(minutes == 1 ? "1 minute" : "\(minutes) minutes")").font(AppTheme.font(16)).foregroundStyle(AppTheme.inkSecondary)
            }
            if !match.feats.isEmpty { FlowRow(spacing: 7, lineSpacing: 6) { ForEach(Array(match.feats.prefix(4).enumerated()), id: \.offset) { _, feat in EditorialTag(feat.text, color: feat.color, filled: true) } } }
            SkinRule(.strong)
            Text(story(won, run)).font(AppTheme.font(16.5)).foregroundStyle(AppTheme.inkPrimary).fixedSize(horizontal: false, vertical: true)
            HStack(spacing: 12) {
                Button("Continue", action: close).buttonStyle(EditorialPrimaryButtonStyle()).controlSize(.large).keyboardShortcut(.defaultAction)
                Button("Look at the match", action: openMatch).buttonStyle(EditorialOutlineButtonStyle()).controlSize(.large)
            }
            .padding(.top, 5)
        }
        .padding(EdgeInsets(top: 26, leading: 28, bottom: 24, trailing: 28))
        .frame(maxWidth: .infinity, alignment: .leading)
        .skinPlate(AppTheme.panel)
    }

    private func story(_ won: Bool, _ run: Int) -> String {
        let name = app.championName(match.championId), stat = app.analyticsSnapshot(for: app.activeArchiveMatches.filter { $0.appMode == match.appMode }, filterKey: "select_\(match.appMode.rawValue)").championStatsById[match.championId]
        var parts: [String] = []
        if let stat { parts.append(stat.games == 1 ? "Your first game with \(name) on this map." : "You have won \(stat.wins) of \(stat.games) games with \(name).") }
        if abs(run) >= Streak.least, (run > 0) == match.win { parts.append("That makes \(Streak.words(run).lowercased())\(run > 0 ? "." : ". A short break might help.")") }
        return parts.isEmpty ? (won ? "Well played." : "The next one is yours.") : parts.joined(separator: " ")
    }
}

extension AppState {
    /// Called when the client has told the result. Shows the newest match once.
    func tellResult(of match: ArchivedMatch?) {
        guard let match, match.gameId != lastToldGameId, Date.now.timeIntervalSince(match.playedAt) < 1800 else { return }
        lastToldGameId = match.gameId
        guard MatchFinale.isOn else { return Soundscape.shared.play(match.isGood ? .victory : .defeat) }
        withAnimation(.easeOut(duration: 0.3)) { finale = match }
    }
}
