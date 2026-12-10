import SwiftUI
import AppKit

/// Manages the Always-on-Top floating mini Champ Select NSPanel that stays visible above League Client.
@MainActor
public final class FloatingChampSelectController {
    public static let shared = FloatingChampSelectController()

    private var panel: NSPanel?

    private init() {}

    public var isVisible: Bool {
        panel?.isVisible == true
    }

    public func show(appState: AppState) {
        if let existing = panel {
            existing.orderFrontRegardless()
            return
        }

        let contentView = FloatingChampSelectView(onClose: { [weak self] in
            self?.hide()
        })
        .environment(appState)

        let hosting = NSHostingView(rootView: contentView)
        let width: CGFloat = 410
        let height: CGFloat = 460

        let initialRect: NSRect = {
            if let screen = NSScreen.main?.visibleFrame {
                let x = screen.maxX - width - 20
                let y = screen.midY - (height / 2)
                return NSRect(x: x, y: y, width: width, height: height)
            }
            return NSRect(x: 120, y: 120, width: width, height: height)
        }()

        let p = NSPanel(
            contentRect: initialRect,
            styleMask: [.titled, .closable, .resizable, .utilityWindow, .nonactivatingPanel, .fullSizeContentView],
            backing: .buffered,
            defer: false
        )
        p.contentView = hosting
        p.title = "Prismatic — Mini Select"
        p.titlebarAppearsTransparent = true
        p.titleVisibility = .hidden
        p.isMovableByWindowBackground = true
        p.level = .floating
        p.isFloatingPanel = true
        p.hidesOnDeactivate = false
        p.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]
        p.minSize = NSSize(width: 310, height: 340)
        p.maxSize = NSSize(width: 520, height: 820)
        p.backgroundColor = NSColor(red: 0.047, green: 0.047, blue: 0.055, alpha: 1.0)
        p.isReleasedWhenClosed = false
        p.orderFrontRegardless()
        self.panel = p
    }

    public func hide() {
        panel?.orderOut(nil)
    }

    public func toggle(appState: AppState) {
        if isVisible {
            hide()
        } else {
            show(appState: appState)
        }
    }
}

public struct FloatingChampSelectView: View {
    @Environment(AppState.self) private var appState
    let onClose: () -> Void

    public init(onClose: @escaping () -> Void) {
        self.onClose = onClose
    }

    private var personalStatsByChampId: [Int: ChampionArchiveStat] {
        Dictionary(uniqueKeysWithValues: MatchArchiveService.aggregateByChampion(appState.archiveStore.matches).map { ($0.championId, $0) })
    }

    public var body: some View {
        VStack(spacing: 0) {
            // Compact Catalog Draggable Header
            HStack(spacing: 7) {
                Spacer().frame(width: 44)
                SavilleSpectrumStrip.brandMark(activeAccent: appState.selectedMode.accent)
                Text("PRISMATIC")
                    .font(.system(size: 10.5, weight: .bold, design: .monospaced))
                    .tracking(2.0)
                    .foregroundStyle(AppTheme.inkPrimary)
                Text("MINI")
                    .font(.system(size: 9.5, weight: .bold, design: .monospaced))
                    .tracking(1.0)
                    .foregroundStyle(appState.selectedMode.accent)
                Spacer()
                if let cid = appState.champSelectSession?.localPlayer?.championId, cid > 0 {
                    Button("Meta") {
                        appState.openMetaChampionDetail(cid)
                        AppDelegate.focusMainWindow()
                    }
                    .buttonStyle(EditorialOutlineButtonStyle())
                }
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 9)
            .background(AppTheme.canvas)

            Rectangle().fill(AppTheme.hairlineStrong).frame(height: 1)

            if let session = appState.champSelectSession {
                activeSessionBody(session: session)
            } else {
                standbyBody
            }
        }
        .background(AppTheme.canvas)
        .environment(\.modeAccent, appState.selectedMode.accent)
        .preferredColorScheme(.dark)
    }

    private var standbyBody: some View {
        VStack(spacing: 10) {
            Spacer()
            EditorialTag(appState.isConnected ? appState.gameflowPhase.displayName.uppercased() : "LCU OFFLINE", color: appState.isConnected ? AppTheme.cyan : AppTheme.crimson)
            Text("WAITING FOR CHAMP SELECT")
                .font(.system(size: 13, weight: .black))
                .foregroundStyle(AppTheme.inkPrimary)
            Text("This floating panel stays above League Client and shows your dealt Champion Cards, Shared Bench, Global Tier, Title targets, and 1-click Swaps.")
                .font(.system(size: 10.5))
                .foregroundStyle(AppTheme.inkSecondary)
                .multilineTextAlignment(.center)
                .padding(.horizontal, 18)
            Spacer()
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private func activeSessionBody(session: ChampSelectSession) -> some View {
        let personalMap = personalStatsByChampId
        let dealtCards = session.dealtCardChampionIds
        let bench = session.sharedBenchChampions
        let localChampId = session.localPlayer?.championId ?? 0
        let localChamp = appState.staticData.championsById[localChampId]
        let gridCols = [GridItem(.flexible(), spacing: 6), GridItem(.flexible(), spacing: 6)]

        return VStack(spacing: 0) {
            VStack(alignment: .leading, spacing: 10) {
                // Phase 1: Dealt Champion Cards (Zero-scroll 2-column instant tiles)
                if !dealtCards.isEmpty {
                    VStack(alignment: .leading, spacing: 5) {
                        EditorialLabel("YOUR CARDS (\(dealtCards.count))", color: AppTheme.acidLime)
                        LazyVGrid(columns: gridCols, spacing: 6) {
                            ForEach(dealtCards, id: \.self) { cid in
                                instantPickTile(
                                    championId: cid,
                                    isCurrentlyHeld: cid == localChampId,
                                    personalStat: personalMap[cid]
                                )
                            }
                        }
                    }
                }

                // Phase 2: Shared Team Bench (Zero-scroll 2-column instant tiles)
                VStack(alignment: .leading, spacing: 5) {
                    HStack {
                        EditorialLabel("SHARED BENCH (\(bench.count))", color: AppTheme.inkPrimary)
                        Spacer()
                        if appState.autoSwapFavoritesEnabled {
                            EditorialTag("AUTO-FAV", color: AppTheme.acidLime)
                        }
                    }

                    if bench.isEmpty {
                        Text(session.isInChampionCardPhase ? "Unpicked teammate cards drop here..." : "Bench is empty.")
                            .font(.system(size: 10.5, design: .monospaced))
                            .foregroundStyle(AppTheme.inkSecondary)
                            .padding(10)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .background(AppTheme.panel)
                            .overlay(Rectangle().strokeBorder(AppTheme.hairline, lineWidth: 1))
                    } else {
                        LazyVGrid(columns: gridCols, spacing: 6) {
                            ForEach(bench) { item in
                                instantPickTile(
                                    championId: item.championId,
                                    isCurrentlyHeld: false,
                                    personalStat: personalMap[item.championId]
                                )
                            }
                        }
                    }
                }

                Spacer(minLength: 0)
            }
            .padding(10)

            Rectangle().fill(AppTheme.hairline).frame(height: 1)

            // Compact Current Pick Footer
            HStack(spacing: 8) {
                ChampionAvatarView(champion: localChamp, size: 32, borderColor: AppTheme.acidLime)
                VStack(alignment: .leading, spacing: 2) {
                    HStack(spacing: 5) {
                        Text((localChamp?.name ?? "ASSIGNING...").uppercased())
                            .font(.system(size: 11.5, weight: .black))
                            .foregroundStyle(AppTheme.inkPrimary)
                            .lineLimit(1)
                        if let mayhem = appState.opggMayhemById[localChampId] {
                            let wr = appState.opggAramById[localChampId].map { String(format: " %.1f%%", $0.winRate * 100.0) } ?? ""
                            EditorialTag("\(mayhem.tierLabel)\(wr)", color: AppTheme.color(forOPGGTier: mayhem.tier), filled: mayhem.tier == 0)
                        }
                    }
                    if let p = personalMap[localChampId] {
                        Text(String(format: "MY WR: %.0f%% (%dG)", p.winRate, p.games))
                            .font(.system(size: 10, weight: .bold, design: .monospaced))
                            .foregroundStyle(p.winRate >= 50 ? AppTheme.acidLime : AppTheme.crimson)
                    }
                }
                Spacer()
                if localChampId > 0 {
                    Button("Builds") {
                        appState.openMetaChampionDetail(localChampId)
                        AppDelegate.focusMainWindow()
                    }
                    .buttonStyle(EditorialOutlineButtonStyle(border: AppTheme.cyan.opacity(0.75), foreground: AppTheme.cyan))
                }
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 8)
            .background(AppTheme.panel)
        }
    }

    /// Compact zero-scroll instant-pick tile for Mini Champ Select.
    private func instantPickTile(
        championId: Int,
        isCurrentlyHeld: Bool,
        personalStat: ChampionArchiveStat?
    ) -> some View {
        let champ = appState.staticData.championsById[championId]
        let mayhemChamp = appState.opggMayhemById[championId]
        let classicChamp = appState.opggAramById[championId]
        let balance = appState.staticData.balance(for: championId)
        let titleHits = appState.targetTitleChallenges(for: championId)
        let isTitleTarget = !titleHits.isEmpty
        let isSwapping = appState.swapInFlightChampionId == championId
        let borderColor: Color = isCurrentlyHeld ? AppTheme.acidLime : (isTitleTarget ? AppTheme.riftGold : AppTheme.hairlineStrong)

        return Button {
            guard !isCurrentlyHeld else { return }
            Task { await appState.benchSwap(championId: championId, isAutomatic: false) }
        } label: {
            HStack(spacing: 7) {
                ChampionAvatarView(champion: champ, size: 32, borderColor: borderColor)
                VStack(alignment: .leading, spacing: 2) {
                    HStack(spacing: 4) {
                        Text(champ?.name ?? "#\(championId)")
                            .font(.system(size: 11, weight: .bold))
                            .foregroundStyle(isCurrentlyHeld ? AppTheme.acidLime : AppTheme.inkPrimary)
                            .lineLimit(1)
                        Spacer(minLength: 2)
                        if isCurrentlyHeld {
                            Text("YOU")
                                .font(.system(size: 9, weight: .black, design: .monospaced))
                                .foregroundStyle(AppTheme.canvas)
                                .padding(.horizontal, 4)
                                .padding(.vertical, 1)
                                .background(AppTheme.acidLime)
                        } else if isSwapping {
                            ProgressView().controlSize(.mini)
                        }
                    }

                    HStack(spacing: 4) {
                        if let m = mayhemChamp {
                            Text(m.tierLabel)
                                .font(.system(size: 9.5, weight: .black, design: .monospaced))
                                .foregroundStyle(AppTheme.color(forOPGGTier: m.tier))
                        }
                        if let c = classicChamp {
                            Text(String(format: "%.0f%%", c.winRate * 100.0))
                                .font(.system(size: 9.5, weight: .bold, design: .monospaced))
                                .foregroundStyle(c.winRate >= 0.51 ? AppTheme.acidLime : AppTheme.inkSecondary)
                        }
                        if let bal = balance, bal.damageDealt != 1.0 {
                            let pct = Int(((bal.damageDealt - 1.0) * 100.0).rounded())
                            Text(pct > 0 ? "+\(pct)%" : "\(pct)%")
                                .font(.system(size: 9.5, weight: .bold, design: .monospaced))
                                .foregroundStyle(pct > 0 ? AppTheme.acidLime : AppTheme.crimson)
                        }
                        if isTitleTarget {
                            Image(systemName: "star.fill")
                                .font(.system(size: 8.5))
                                .foregroundStyle(AppTheme.riftGold)
                        }
                        Spacer(minLength: 0)
                        if let p = personalStat, p.games > 0 {
                            Text("\(p.games)G")
                                .font(.system(size: 9.5, design: .monospaced))
                                .foregroundStyle(AppTheme.inkMuted)
                        }
                    }
                }
            }
            .padding(.horizontal, 7)
            .padding(.vertical, 6)
            .background(isCurrentlyHeld ? AppTheme.acidLime.opacity(0.08) : AppTheme.panel)
            .overlay(Rectangle().strokeBorder(borderColor, lineWidth: isCurrentlyHeld ? 1.5 : 1))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .disabled(isCurrentlyHeld || isSwapping)
        .help(isCurrentlyHeld ? "Currently selected" : "Click to instant-swap to \(champ?.name ?? "champion")")
    }

    private func compactSwapRow(
        championId: Int,
        isCurrentlyHeld: Bool,
        personalStat: ChampionArchiveStat?
    ) -> some View {
        let champ = appState.staticData.championsById[championId]
        let mayhemChamp = appState.opggMayhemById[championId]
        let classicChamp = appState.opggAramById[championId]
        let rank = appState.favoriteRank(for: championId)
        let titleHits = appState.targetTitleChallenges(for: championId)
        let isTitleTarget = !titleHits.isEmpty
        let isSwapping = appState.swapInFlightChampionId == championId

        let masteryBadge: String? = {
            guard isTitleTarget else { return nil }
            guard let m = appState.championMasteryById[championId] else { return "M0" }
            let until = m.championPointsUntilNextLevel ?? 0
            if until <= 0 { return "M\(m.level)" }
            if until >= 1000 { return String(format: "M%d · %.1fk to M%d", m.level, Double(until) / 1000.0, m.level + 1) }
            return "M\(m.level) · \(until) to M\(m.level + 1)"
        }()

        return Button {
            guard !isCurrentlyHeld else { return }
            Task { await appState.benchSwap(championId: championId, isAutomatic: false) }
        } label: {
            HStack(spacing: 9) {
                ChampionAvatarView(
                    champion: champ,
                    size: 38,
                    borderColor: isCurrentlyHeld ? AppTheme.cyan : ((rank != nil || isTitleTarget) ? AppTheme.hextechGold : AppTheme.hairlineStrong)
                )

                VStack(alignment: .leading, spacing: 3) {
                    HStack(spacing: 5) {
                        Text(champ?.name ?? "#\(championId)")
                            .font(.system(size: 12, weight: .bold))
                            .foregroundStyle(AppTheme.inkPrimary)
                            .lineLimit(1)
                        if let rank {
                            EditorialTag("Fav #\(rank)", color: AppTheme.hextechGold, filled: true)
                        }
                        if isTitleTarget {
                            EditorialTag("Title", color: AppTheme.cyan, filled: true)
                        }
                    }

                    HStack(spacing: 6) {
                        if let mayhemChamp {
                            let wr = classicChamp.map { String(format: " %.1f%%", $0.winRate * 100.0) } ?? ""
                            Text("\(mayhemChamp.tierLabel)\(wr)")
                                .font(.system(size: 9.5, weight: .bold, design: .monospaced))
                                .foregroundStyle(AppTheme.color(forOPGGTier: mayhemChamp.tier))
                        }
                        if let personalStat {
                            Text(String(format: "My %.0f%% (%dG)", personalStat.winRate, personalStat.games))
                                .font(.system(size: 9.5, weight: .bold, design: .monospaced))
                                .foregroundStyle(personalStat.winRate >= 50 ? AppTheme.cyan : AppTheme.crimson)
                        }
                        if let masteryBadge {
                            Text(masteryBadge)
                                .font(.system(size: 9, weight: .bold, design: .monospaced))
                                .foregroundStyle(AppTheme.cyan)
                                .lineLimit(1)
                        }
                    }
                }

                Spacer(minLength: 4)

                HStack(spacing: 0) {
                    Text(isCurrentlyHeld ? "ACTIVE" : (isSwapping ? "..." : "SWAP"))
                        .font(.system(size: 9.5, weight: .bold, design: .monospaced))
                        .tracking(0.8)
                        .foregroundStyle(isCurrentlyHeld ? appState.selectedMode.accent : AppTheme.inkPrimary)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 5)
                    if !isCurrentlyHeld {
                        Rectangle()
                            .fill(appState.selectedMode.accent)
                            .frame(width: 5)
                    }
                }
                .fixedSize(horizontal: true, vertical: true)
                .background(isCurrentlyHeld ? AppTheme.surface : AppTheme.panel)
                .overlay(
                    Rectangle()
                        .strokeBorder(isCurrentlyHeld ? appState.selectedMode.accent : AppTheme.inkPrimary.opacity(0.75), lineWidth: 1)
                )
            }
            .padding(9)
            .editorialPanel(
                background: AppTheme.panel,
                border: isCurrentlyHeld ? appState.selectedMode.accent : ((rank != nil || isTitleTarget) ? AppTheme.inkPrimary.opacity(0.7) : AppTheme.hairline)
            )
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .disabled(isCurrentlyHeld || isSwapping)
    }
}
