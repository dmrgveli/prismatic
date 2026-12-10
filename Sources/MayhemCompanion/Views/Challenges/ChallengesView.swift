import SwiftUI

public struct ChallengesView: View {
    public enum ViewMode: String, CaseIterable, Identifiable {
        case byChallenge = "BY CHALLENGE"
        case byChampion = "BY CHAMPION"
        case byTitle = "BY TITLE"
        public var id: String { rawValue }
    }

    public enum CompletionFilter: String, CaseIterable, Identifiable {
        case all = "ALL"
        case missing = "MISSING"
        case completed = "DONE"
        public var id: String { rawValue }
    }

    public enum TitleStatusFilter: String, CaseIterable, Identifiable {
        case all = "ALL"
        case locked = "LOCKED"
        case unlocked = "UNLOCKED"
        public var id: String { rawValue }
    }

    @Environment(AppState.self) private var appState
    @Environment(\.modeAccent) private var modeAccent
    @Namespace private var challengeModeNS
    @State private var mode: ViewMode = .byChallenge
    @State private var challengeSearch: String = ""
    @State private var championSearch: String = ""
    @State private var titleSearch: String = ""
    @State private var titleFilter: TitleStatusFilter = .all
    @State private var selectedCategory: String = "ALL"
    @State private var championTrackedOnly: Bool = true
    @State private var completionFilter: CompletionFilter = .all
    @State private var selectedChallengeId: Int64?
    @State private var selectedChampionId: Int?
    @State private var selectedTitleId: Int64?
    @State private var inspectedTitleSubChallengeId: Int64?

    public init() {}

    public var body: some View {
        GeometryReader { geo in
            let isCompact = geo.size.width < 760
            let listWidth = min(max(geo.size.width * 0.32, 230), 310)

            VStack(spacing: 0) {
                if appState.challenges.isEmpty {
                    emptyChallengesState
                } else {
                    Group {
                        switch mode {
                        case .byChallenge:
                            byChallengeLayout(isCompact: isCompact, listWidth: listWidth)
                        case .byChampion:
                            byChampionLayout(isCompact: isCompact, listWidth: listWidth)
                        case .byTitle:
                            byTitleSplitLayout(isCompact: isCompact, listWidth: listWidth)
                        }
                    }
                    .id(mode)
                    .transition(.opacity)
                    .animation(.easeOut(duration: 0.16), value: mode)
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(AppTheme.canvas)
        }
    }

    private var emptyChallengesState: some View {
        ZStack {
            PaperHalftoneShaderBackdrop(accent: modeAccent, spacing: 14, opacity: 0.24)
            VStack(spacing: 12) {
                EditorialLabel("CHALLENGES")
                Text("OPEN LEAGUE CLIENT TO LOAD YOUR CHALLENGE MATRIX")
                    .font(.system(size: 14, weight: .black))
                    .foregroundStyle(AppTheme.inkPrimary)
                Button("REFRESH FROM CLIENT") {
                    Task { await appState.refreshChallenges() }
                }
                .buttonStyle(EditorialOutlineButtonStyle())
                .disabled(!appState.isConnected)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    // MARK: - Mode Switcher (Brutalist 2-Way Toggle)

    private var modeSwitcher: some View {
        HStack(spacing: 0) {
            ForEach(Array(ViewMode.allCases.enumerated()), id: \.element.id) { idx, m in
                SavilleSegmentButton(
                    m.rawValue,
                    isSelected: mode == m,
                    accent: modeAccent,
                    horizontalPadding: 4,
                    verticalPadding: 4,
                    namespace: challengeModeNS
                ) {
                    mode = m
                }
                .overlay(alignment: .trailing) {
                    if idx < ViewMode.allCases.count - 1 {
                        Rectangle().fill(AppTheme.hairline).frame(width: 1)
                    }
                }
            }
        }
        .frame(height: 30)
        .overlay(Rectangle().strokeBorder(AppTheme.hairlineStrong, lineWidth: 1))
    }

    // MARK: - By Challenge Mode

    private var categories: [String] {
        ["ALL"] + Set(appState.challenges.map(\.normalizedCategory)).sorted()
    }

    private var filteredChallenges: [LCUChallenge] {
        appState.challenges.filter { ch in
            if championTrackedOnly && !ch.isChampionTracked { return false }
            if selectedCategory != "ALL" && ch.normalizedCategory != selectedCategory { return false }
            if !challengeSearch.isEmpty {
                return ch.name.localizedCaseInsensitiveContains(challengeSearch)
                    || (ch.descriptionShort ?? "").localizedCaseInsensitiveContains(challengeSearch)
            }
            return true
        }
    }

    @ViewBuilder
    private func byChallengeLayout(isCompact: Bool, listWidth: CGFloat) -> some View {
        let list = filteredChallenges
        let active = list.first { $0.id == selectedChallengeId } ?? list.first

        if isCompact {
            VStack(spacing: 0) {
                challengeLedgerList(list: list, activeId: active?.id)
                    .frame(height: 240)
                Rectangle().fill(AppTheme.hairline).frame(height: 1)
                if let active {
                    challengeDetailPane(challenge: active)
                }
            }
        } else {
            HStack(spacing: 0) {
                challengeLedgerList(list: list, activeId: active?.id)
                    .frame(width: listWidth)
                Rectangle().fill(AppTheme.hairline).frame(width: 1)
                if let active {
                    challengeDetailPane(challenge: active)
                } else {
                    VStack { EditorialLabel("SELECT A CHALLENGE") }
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                }
            }
        }
    }

    private func challengeLedgerList(list: [LCUChallenge], activeId: Int64?) -> some View {
        VStack(spacing: 0) {
            VStack(spacing: 8) {
                modeSwitcher

                HStack(spacing: 8) {
                    Image(systemName: "magnifyingglass")
                        .font(.caption)
                        .foregroundStyle(AppTheme.inkMuted)
                    TextField("SEARCH CHALLENGES...", text: $challengeSearch)
                        .textFieldStyle(.plain)
                        .font(.system(size: 11, weight: .semibold, design: .monospaced))
                }
                .padding(8)
                .background(AppTheme.surface)
                .overlay(Rectangle().strokeBorder(AppTheme.hairline, lineWidth: 1))

                HStack {
                    Toggle("CHAMPION-TRACKED", isOn: $championTrackedOnly)
                        .toggleStyle(.checkbox)
                        .font(.system(size: 10, weight: .bold, design: .monospaced))
                        .foregroundStyle(AppTheme.inkSecondary)
                    Spacer()
                    Button {
                        Task { await appState.refreshChallenges() }
                    } label: {
                        Image(systemName: "arrow.clockwise")
                            .font(.caption)
                            .foregroundStyle(AppTheme.inkSecondary)
                    }
                    .buttonStyle(.plain)
                    .disabled(!appState.isConnected || appState.isLoadingChallenges)
                }

                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 4) {
                        ForEach(categories, id: \.self) { cat in
                            let selected = selectedCategory == cat
                            Button {
                                selectedCategory = cat
                            } label: {
                                Text(cat)
                                    .font(.system(size: 9, weight: .bold, design: .monospaced))
                                    .foregroundStyle(selected ? AppTheme.canvas : AppTheme.inkSecondary)
                                    .padding(.horizontal, 7)
                                    .padding(.vertical, 3.5)
                                    .background(selected ? AppTheme.inkPrimary : AppTheme.surface)
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }
            }
            .padding(12)
            .overlay(Rectangle().fill(AppTheme.hairline).frame(height: 1), alignment: .bottom)

            ScrollView {
                LazyVStack(spacing: 0) {
                    ForEach(list) { ch in
                        let isSelected = activeId == ch.id
                        let eligibleCount = ch.eligibleChampions(from: appState.staticData.allChampionsSorted).count
                        let doneCount = ch.completedChampionSet.count

                        Button {
                            selectedChallengeId = ch.id
                        } label: {
                            HStack(spacing: 0) {
                                Rectangle()
                                    .fill(isSelected ? modeAccent : Color.clear)
                                    .frame(width: 3)

                                VStack(alignment: .leading, spacing: 5) {
                                    HStack(spacing: 6) {
                                        Text(ch.name)
                                            .font(.system(size: 12, weight: isSelected ? .black : .semibold))
                                            .foregroundStyle(isSelected ? AppTheme.inkPrimary : AppTheme.inkSecondary)
                                            .lineLimit(1)
                                        Spacer(minLength: 4)
                                        if ch.isChampionTracked {
                                            Text("\(doneCount)/\(eligibleCount)")
                                                .font(.system(size: 11, weight: .bold, design: .monospaced))
                                                .foregroundStyle(isSelected ? modeAccent : AppTheme.inkSecondary)
                                        }
                                    }

                                    HStack(spacing: 6) {
                                        Text(ch.tierTransitionText)
                                            .font(.system(size: 9, weight: .bold, design: .monospaced))
                                            .foregroundStyle(ch.isMaxTier ? modeAccent : AppTheme.inkSecondary)
                                        Spacer()
                                        if let rem = ch.remainingToNextTier, !ch.isMaxTier {
                                            Text("\(Int(ceil(rem))) TO \(ch.shortNextTierName)")
                                                .font(.system(size: 9, weight: .black, design: .monospaced))
                                                .foregroundStyle(isSelected ? modeAccent : AppTheme.inkMuted)
                                        } else if ch.isMaxTier {
                                            Text("MAX")
                                                .font(.system(size: 9, weight: .black, design: .monospaced))
                                                .foregroundStyle(modeAccent)
                                        }
                                    }

                                    let ratio = ch.nextTierThreshold != nil
                                        ? ch.progressFraction
                                        : (ch.isChampionTracked && eligibleCount > 0 ? min(Double(doneCount) / Double(eligibleCount), 1.0) : ch.progressFraction)
                                    SavilleSignalReadout(
                                        fraction: ratio,
                                        segments: 12,
                                        activeColor: isSelected ? modeAccent : AppTheme.inkSecondary,
                                        cellHeight: 3
                                    )
                                }
                                .padding(.horizontal, 12)
                                .padding(.vertical, 10)
                            }
                            .background(isSelected ? AppTheme.surface : Color.clear)
                            .overlay(Rectangle().fill(AppTheme.hairline).frame(height: 1), alignment: .bottom)
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
        }
        .background(AppTheme.panel)
    }

    private func challengeDetailPane(challenge: LCUChallenge) -> some View {
        let completedSet = challenge.completedChampionSet
        // Strictly restrict to eligible champions for this challenge (`availableIds`)!
        let eligibleRoster = challenge.eligibleChampions(from: appState.staticData.allChampionsSorted)
        let displayedChamps = eligibleRoster.filter { champ in
            if !championSearch.isEmpty && !champ.name.localizedCaseInsensitiveContains(championSearch) {
                return false
            }
            let isDone = completedSet.contains(champ.id)
            switch completionFilter {
            case .all: return true
            case .missing: return !isDone
            case .completed: return isDone
            }
        }
        let completedInPool = eligibleRoster.filter { completedSet.contains($0.id) }.count
        let missingInPool = max(eligibleRoster.count - completedInPool, 0)

        return VStack(spacing: 0) {
            // Editorial Poster Header
            VStack(alignment: .leading, spacing: 10) {
                HStack(alignment: .top, spacing: 12) {
                    VStack(alignment: .leading, spacing: 4) {
                        HStack(spacing: 8) {
                            EditorialLabel(challenge.normalizedCategory, color: modeAccent)
                            if let level = challenge.currentLevel, level != "NONE" {
                                EditorialTag(level, color: AppTheme.inkSecondary)
                            }
                            if challenge.hasRestrictedChampionPool {
                                EditorialTag("ELIGIBLE POOL: \(eligibleRoster.count)", color: modeAccent)
                            }
                        }

                        Text(challenge.name.uppercased())
                            .font(.system(size: 26, weight: .black, design: .default))
                            .tracking(-0.6)
                            .foregroundStyle(AppTheme.inkPrimary)
                            .lineLimit(2)

                        if let desc = challenge.description ?? challenge.descriptionShort {
                            Text(desc)
                                .font(.caption)
                                .foregroundStyle(AppTheme.inkSecondary)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                    }

                    Spacer(minLength: 8)

                    if challenge.isChampionTracked {
                        VStack(alignment: .trailing, spacing: 2) {
                            HStack(alignment: .firstTextBaseline, spacing: 0) {
                                Text("\(completedInPool)")
                                    .font(.system(size: 28, weight: .black, design: .monospaced))
                                    .foregroundStyle(modeAccent)
                                Text("/\(eligibleRoster.count)")
                                    .font(.system(size: 18, weight: .bold, design: .monospaced))
                                    .foregroundStyle(AppTheme.inkMuted)
                            }
                            Text("\(missingInPool) MISSING")
                                .font(.system(size: 10, weight: .bold, design: .monospaced))
                                .foregroundStyle(AppTheme.inkSecondary)
                        }
                    }
                }

                // Next-Tier Progress Bar Strip
                if let nextTarget = challenge.nextTierThreshold, nextTarget > 0 {
                    let curVal = challenge.currentValue ?? 0
                    let rem = max(nextTarget - curVal, 0)
                    let pct = Int(challenge.progressFraction * 100)
                    VStack(alignment: .leading, spacing: 5) {
                        HStack {
                            EditorialLabel("NEXT TIER: \(challenge.tierTransitionText)", color: modeAccent)
                            Spacer()
                            Text("\(Int(curVal)) / \(Int(nextTarget))  •  \(Int(ceil(rem))) LEFT (\(pct)%)")
                                .font(.system(size: 10, weight: .black, design: .monospaced))
                                .foregroundStyle(AppTheme.inkPrimary)
                        }
                        SavilleSignalReadout(
                            fraction: challenge.progressFraction,
                            segments: 20,
                            activeColor: modeAccent,
                            cellHeight: 6
                        )
                    }
                    .padding(10)
                    .background(AppTheme.surface)
                    .overlay(Rectangle().strokeBorder(AppTheme.hairline, lineWidth: 1))
                } else if challenge.isMaxTier {
                    HStack {
                        EditorialTag("MAX TIER REACHED (\(challenge.currentLevel ?? "CHALLENGER"))", color: modeAccent, filled: true)
                        Spacer()
                    }
                }

                // Adaptive Filter Bar
                if challenge.isChampionTracked {
                    ViewThatFits(in: .horizontal) {
                        HStack(spacing: 10) {
                            completionFilterStrip
                            Spacer(minLength: 8)
                            championSearchField.frame(width: 200)
                        }
                        VStack(alignment: .leading, spacing: 8) {
                            completionFilterStrip
                            championSearchField
                        }
                    }
                }
            }
            .padding(18)
            .background(AppTheme.panel)

            Rectangle().fill(AppTheme.hairline).frame(height: 1)

            // Monochrome -> Color Portrait Grid
            if !challenge.isChampionTracked {
                VStack(spacing: 8) {
                    EditorialLabel("NON-CHAMPION CHALLENGE")
                    Text("CURRENT VALUE: \(Int(challenge.currentValue ?? 0))  •  NEXT TIER: \(Int(challenge.nextThreshold ?? 0))")
                        .font(.system(size: 12, weight: .bold, design: .monospaced))
                        .foregroundStyle(AppTheme.inkSecondary)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                ScrollView {
                    LazyVGrid(columns: [GridItem(.adaptive(minimum: 70, maximum: 92), spacing: 10)], spacing: 12) {
                        ForEach(displayedChamps) { champ in
                            let isDone = completedSet.contains(champ.id)
                            VStack(spacing: 5) {
                                ZStack(alignment: .bottomTrailing) {
                                    ChampionAvatarView(
                                        champion: champ,
                                        size: 58,
                                        borderColor: isDone ? modeAccent : AppTheme.hairline,
                                        monochrome: !isDone
                                    )
                                    if isDone {
                                        Text("✓")
                                            .font(.system(size: 10, weight: .black, design: .monospaced))
                                            .foregroundStyle(AppTheme.canvas)
                                            .padding(.horizontal, 4)
                                            .padding(.vertical, 1)
                                            .background(modeAccent)
                                    }
                                }
                                Text(champ.name)
                                    .font(.system(size: 10, weight: isDone ? .bold : .regular))
                                    .foregroundStyle(isDone ? AppTheme.inkPrimary : AppTheme.inkMuted)
                                    .lineLimit(1)
                            }
                        }
                    }
                    .padding(18)
                }
            }
        }
    }

    private var completionFilterStrip: some View {
        HStack(spacing: 0) {
            ForEach(CompletionFilter.allCases) { f in
                let isSelected = completionFilter == f
                Button {
                    completionFilter = f
                } label: {
                    Text(f.rawValue)
                        .font(.system(size: 10, weight: .black, design: .monospaced))
                        .foregroundStyle(isSelected ? AppTheme.canvas : AppTheme.inkSecondary)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 5)
                        .background(isSelected ? AppTheme.inkPrimary : AppTheme.surface)
                }
                .buttonStyle(.plain)
            }
        }
        .overlay(Rectangle().strokeBorder(AppTheme.hairlineStrong, lineWidth: 1))
    }

    private var championSearchField: some View {
        HStack(spacing: 6) {
            Image(systemName: "magnifyingglass")
                .font(.caption2)
                .foregroundStyle(AppTheme.inkMuted)
            TextField("FILTER CHAMPION...", text: $championSearch)
                .textFieldStyle(.plain)
                .font(.system(size: 10, weight: .semibold, design: .monospaced))
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 6)
        .background(AppTheme.surface)
        .overlay(Rectangle().strokeBorder(AppTheme.hairline, lineWidth: 1))
    }

    // MARK: - By Champion Mode (Strictly Eligible Challenges Only)

    @ViewBuilder
    private func byChampionLayout(isCompact: Bool, listWidth: CGFloat) -> some View {
        let champs = appState.staticData.allChampionsSorted.filter {
            championSearch.isEmpty || $0.name.localizedCaseInsensitiveContains(championSearch)
        }
        let activeChamp = champs.first { $0.id == selectedChampionId } ?? champs.first

        if isCompact {
            VStack(spacing: 0) {
                championLedgerList(champs: champs, activeId: activeChamp?.id)
                    .frame(height: 220)
                Rectangle().fill(AppTheme.hairline).frame(height: 1)
                if let activeChamp {
                    championEligibleChallengesDetail(champ: activeChamp)
                }
            }
        } else {
            HStack(spacing: 0) {
                championLedgerList(champs: champs, activeId: activeChamp?.id)
                    .frame(width: listWidth)
                Rectangle().fill(AppTheme.hairline).frame(width: 1)
                if let activeChamp {
                    championEligibleChallengesDetail(champ: activeChamp)
                }
            }
        }
    }

    private func championLedgerList(champs: [ChampionSummary], activeId: Int?) -> some View {
        VStack(spacing: 0) {
            VStack(spacing: 8) {
                modeSwitcher
                championSearchField
            }
            .padding(12)
            .overlay(Rectangle().fill(AppTheme.hairline).frame(height: 1), alignment: .bottom)

            ScrollView {
                LazyVStack(spacing: 0) {
                    ForEach(champs) { champ in
                        let isSelected = activeId == champ.id
                        let eligible = appState.challenges.filter { $0.isChampionEligible(champ.id) }
                        let done = eligible.filter { $0.completedChampionSet.contains(champ.id) }.count

                        Button {
                            selectedChampionId = champ.id
                        } label: {
                            HStack(spacing: 10) {
                                Rectangle()
                                    .fill(isSelected ? modeAccent : Color.clear)
                                    .frame(width: 3, height: 32)
                                ChampionAvatarView(champion: champ, size: 28, monochrome: !isSelected)
                                Text(champ.name.uppercased())
                                    .font(.system(size: 11, weight: isSelected ? .black : .semibold))
                                    .foregroundStyle(isSelected ? AppTheme.inkPrimary : AppTheme.inkSecondary)
                                    .lineLimit(1)
                                Spacer()
                                Text("\(done)/\(eligible.count)")
                                    .font(.system(size: 10, weight: .bold, design: .monospaced))
                                    .foregroundStyle(isSelected ? modeAccent : AppTheme.inkMuted)
                            }
                            .padding(.trailing, 10)
                            .padding(.vertical, 6)
                            .background(isSelected ? AppTheme.surface : Color.clear)
                            .overlay(Rectangle().fill(AppTheme.hairline).frame(height: 1), alignment: .bottom)
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
        }
        .background(AppTheme.panel)
    }

    private func championEligibleChallengesDetail(champ: ChampionSummary) -> some View {
        let eligible = appState.challenges.filter { $0.isChampionEligible(champ.id) }
        let missing = eligible.filter { !$0.completedChampionSet.contains(champ.id) }
        let completed = eligible.filter { $0.completedChampionSet.contains(champ.id) }

        return ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                HStack(spacing: 14) {
                    ChampionAvatarView(champion: champ, size: 56, borderColor: modeAccent)
                    VStack(alignment: .leading, spacing: 4) {
                        EditorialLabel("ELIGIBLE CHALLENGES ONLY")
                        Text(champ.name.uppercased())
                            .font(.system(size: 28, weight: .black))
                            .tracking(-0.8)
                            .foregroundStyle(AppTheme.inkPrimary)
                        Text("\(missing.count) MISSING  •  \(completed.count) COMPLETED")
                            .font(.system(size: 11, weight: .bold, design: .monospaced))
                            .foregroundStyle(modeAccent)
                    }
                    Spacer()
                }
                .padding(.bottom, 8)
                .overlay(Rectangle().fill(AppTheme.hairline).frame(height: 1), alignment: .bottom)

                if !missing.isEmpty {
                    VStack(alignment: .leading, spacing: 6) {
                        EditorialLabel("MISSING (\(missing.count))", color: AppTheme.inkPrimary)
                        ForEach(missing) { ch in
                            challengeLedgerRow(ch, completed: false)
                        }
                    }
                }

                if !completed.isEmpty {
                    VStack(alignment: .leading, spacing: 6) {
                        EditorialLabel("COMPLETED (\(completed.count))", color: modeAccent)
                        ForEach(completed) { ch in
                            challengeLedgerRow(ch, completed: true)
                        }
                    }
                }
            }
            .padding(20)
        }
    }

    private func challengeLedgerRow(_ ch: LCUChallenge, completed: Bool) -> some View {
        HStack(spacing: 10) {
            Text(completed ? "✓" : "□")
                .font(.system(size: 12, weight: .black, design: .monospaced))
                .foregroundStyle(completed ? modeAccent : AppTheme.inkMuted)
            VStack(alignment: .leading, spacing: 2) {
                Text(ch.name)
                    .font(.system(size: 12, weight: .bold))
                    .foregroundStyle(completed ? AppTheme.inkSecondary : AppTheme.inkPrimary)
                if let desc = ch.descriptionShort ?? ch.description {
                    Text(desc)
                        .font(.caption2)
                        .foregroundStyle(AppTheme.inkMuted)
                        .lineLimit(1)
                }
            }
            Spacer()
            EditorialTag(ch.normalizedCategory, color: AppTheme.inkSecondary)
        }
        .padding(.vertical, 8)
        .overlay(Rectangle().fill(AppTheme.hairline).frame(height: 1), alignment: .bottom)
    }

    // MARK: - By Title Mode (Interactive Split: Title -> Required Challenge(s) -> Champion Grid)

    private struct ResolvedTitle: Identifiable, Hashable {
        let itemId: Int64
        let name: String
        let challengeId: Int64?
        let requiredLevel: String?
        let requiredThreshold: Double?
        let isUnlocked: Bool
        let progress: Double
        let currentValue: Double
        let targetValue: Double

        var id: Int64 { itemId }
    }

    private func buildResolvedTitles(challengeById: [Int64: LCUChallenge]) -> [ResolvedTitle] {
        // Unlocked lookup from LCU local-player titles + currently equipped title
        var unlockedItemIds = Set(appState.unlockedTitles.compactMap(\.itemId))
        var unlockedNames = Set(appState.unlockedTitles.map { $0.name.trimmingCharacters(in: .whitespacesAndNewlines).lowercased() })
        if let equipped = appState.challengeSummary?.title {
            if let eid = equipped.itemId, eid > 0 { unlockedItemIds.insert(eid) }
            if !equipped.name.isEmpty { unlockedNames.insert(equipped.name.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()) }
        }
        for t in appState.allClientTitles where t.isUnlocked == true {
            if let id = t.itemId, id > 0 { unlockedItemIds.insert(id) }
            unlockedNames.insert(t.name.trimmingCharacters(in: .whitespacesAndNewlines).lowercased())
        }

        // Lookup from LCU challenges' threshold rewards (titleId -> (challengeId, level, threshold))
        var lcuRewardMap: [Int64: (challengeId: Int64, level: String, threshold: Double?)] = [:]
        for ch in appState.challenges {
            guard let thresholds = ch.thresholds else { continue }
            for (level, thresh) in thresholds {
                for reward in (thresh.rewards ?? []) where (reward.category ?? "").uppercased() == "TITLE" {
                    if let ridStr = reward.id, let rid = Int64(ridStr) {
                        lcuRewardMap[rid] = (ch.id, level.uppercased(), thresh.value)
                    }
                }
            }
        }

        let cdragonById = Dictionary(uniqueKeysWithValues: appState.staticData.titleCatalog.map { ($0.itemId, $0) })
        let cdragonByName = Dictionary(
            appState.staticData.titleCatalog.map { ($0.name.lowercased(), $0) },
            uniquingKeysWith: { first, _ in first }
        )

        // Merge sources: LCU allClientTitles + unlockedTitles + CommunityDragon titleCatalog
        var mergedById: [Int64: (name: String, cid: Int64?, level: String?, threshold: Double?, explicitUnlocked: Bool)] = [:]

        for entry in appState.staticData.titleCatalog {
            mergedById[entry.itemId] = (entry.name, entry.challengeId, entry.requiredLevel, entry.requiredThreshold, false)
        }

        for clientTitle in (appState.allClientTitles + appState.unlockedTitles) {
            let itemId = clientTitle.itemId ?? cdragonByName[clientTitle.name.lowercased()]?.itemId ?? Int64(abs(clientTitle.name.hashValue))
            let existing = mergedById[itemId]
            let cid = clientTitle.challengeTitleData?.challengeId
                ?? existing?.cid
                ?? lcuRewardMap[itemId]?.challengeId
                ?? cdragonById[itemId]?.challengeId
            let level = clientTitle.challengeTitleData?.level?.uppercased()
                ?? existing?.level
                ?? lcuRewardMap[itemId]?.level
                ?? cdragonById[itemId]?.requiredLevel
            let threshold = existing?.threshold
                ?? lcuRewardMap[itemId]?.threshold
                ?? cdragonById[itemId]?.requiredThreshold
            let isExplicit = (clientTitle.isUnlocked == true) || (existing?.explicitUnlocked == true)
            mergedById[itemId] = (clientTitle.name, cid, level, threshold, isExplicit)
        }

        var results: [ResolvedTitle] = []
        for (itemId, info) in mergedById {
            let normName = info.name.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
            let rewardFallback = lcuRewardMap[itemId]
            let cid = info.cid ?? rewardFallback?.challengeId
            let reqLevel = info.level ?? rewardFallback?.level
            let challenge = cid.flatMap { challengeById[$0] }

            let unlocked = info.explicitUnlocked
                || unlockedItemIds.contains(itemId)
                || unlockedNames.contains(normName)
                || (challenge?.meetsTier(reqLevel) == true)

            let currentVal = challenge?.currentValue ?? 0
            let targetVal = challenge?.thresholdValue(for: reqLevel)
                ?? info.threshold
                ?? rewardFallback?.threshold
                ?? challenge?.nextThreshold
                ?? challenge?.currentThreshold
                ?? 0

            let progress: Double
            if unlocked {
                progress = 1.0
            } else if targetVal > 0 {
                progress = min(max(currentVal / targetVal, 0.0), 1.0)
            } else {
                progress = 0.0
            }

            results.append(ResolvedTitle(
                itemId: itemId,
                name: info.name,
                challengeId: cid,
                requiredLevel: reqLevel,
                requiredThreshold: info.threshold,
                isUnlocked: unlocked,
                progress: progress,
                currentValue: currentVal,
                targetValue: targetVal
            ))
        }

        return results.sorted { lhs, rhs in
            if lhs.isUnlocked != rhs.isUnlocked { return lhs.isUnlocked }
            if abs(lhs.progress - rhs.progress) > 0.001 { return lhs.progress > rhs.progress }
            return lhs.name.localizedCaseInsensitiveCompare(rhs.name) == .orderedAscending
        }
    }

    @ViewBuilder
    private func byTitleSplitLayout(isCompact: Bool, listWidth: CGFloat) -> some View {
        let challengeById = Dictionary(uniqueKeysWithValues: appState.challenges.map { ($0.id, $0) })
        let allResolved = buildResolvedTitles(challengeById: challengeById)
        let filtered = allResolved.filter { item in
            switch titleFilter {
            case .all: break
            case .locked: if item.isUnlocked { return false }
            case .unlocked: if !item.isUnlocked { return false }
            }
            if !titleSearch.isEmpty {
                let chName = item.challengeId.flatMap { challengeById[$0]?.name } ?? ""
                return item.name.localizedCaseInsensitiveContains(titleSearch)
                    || chName.localizedCaseInsensitiveContains(titleSearch)
            }
            return true
        }
        let activeTitle = filtered.first { $0.itemId == selectedTitleId } ?? filtered.first

        if isCompact {
            VStack(spacing: 0) {
                titleLedgerList(items: filtered, activeId: activeTitle?.itemId, challengeById: challengeById)
                    .frame(height: 240)
                Rectangle().fill(AppTheme.hairline).frame(height: 1)
                if let activeTitle {
                    titleDetailInspector(title: activeTitle, challengeById: challengeById)
                }
            }
        } else {
            HStack(spacing: 0) {
                titleLedgerList(items: filtered, activeId: activeTitle?.itemId, challengeById: challengeById)
                    .frame(width: listWidth)
                Rectangle().fill(AppTheme.hairline).frame(width: 1)
                if let activeTitle {
                    titleDetailInspector(title: activeTitle, challengeById: challengeById)
                } else {
                    VStack { EditorialLabel("SELECT A TITLE") }
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                }
            }
        }
    }

    private func titleLedgerList(
        items: [ResolvedTitle],
        activeId: Int64?,
        challengeById: [Int64: LCUChallenge]
    ) -> some View {
        VStack(spacing: 0) {
            VStack(spacing: 8) {
                modeSwitcher
                titleStatusStrip
                titleSearchBox
            }
            .padding(12)
            .overlay(Rectangle().fill(AppTheme.hairline).frame(height: 1), alignment: .bottom)

            ScrollView {
                LazyVStack(spacing: 0) {
                    ForEach(items) { item in
                        let isSelected = activeId == item.itemId
                        let chName = item.challengeId.flatMap { challengeById[$0]?.name }
                        Button {
                            selectedTitleId = item.itemId
                            inspectedTitleSubChallengeId = nil
                        } label: {
                            HStack(spacing: 0) {
                                Rectangle()
                                    .fill(isSelected ? modeAccent : Color.clear)
                                    .frame(width: 3)

                                VStack(alignment: .leading, spacing: 5) {
                                    HStack(spacing: 6) {
                                        Text(item.name.uppercased())
                                            .font(.system(size: 11, weight: isSelected ? .black : .bold))
                                            .foregroundStyle(item.isUnlocked ? modeAccent : (isSelected ? AppTheme.inkPrimary : AppTheme.inkSecondary))
                                            .lineLimit(1)
                                        Spacer(minLength: 4)
                                        Text(item.isUnlocked ? "✓" : String(format: "%.0f%%", item.progress * 100))
                                            .font(.system(size: 10, weight: .black, design: .monospaced))
                                            .foregroundStyle(item.isUnlocked ? modeAccent : AppTheme.inkSecondary)
                                    }

                                    Text((chName ?? "SPECIAL TITLE").uppercased())
                                        .font(.system(size: 9, weight: .semibold, design: .monospaced))
                                        .foregroundStyle(AppTheme.inkMuted)
                                        .lineLimit(1)

                                    GeometryReader { barGeo in
                                        ZStack(alignment: .leading) {
                                            Rectangle().fill(AppTheme.hairline)
                                            Rectangle()
                                                .fill(item.isUnlocked ? modeAccent : AppTheme.inkSecondary)
                                                .frame(width: barGeo.size.width * item.progress)
                                        }
                                    }
                                    .frame(height: 2)
                                }
                                .padding(.horizontal, 12)
                                .padding(.vertical, 9)
                            }
                            .background(isSelected ? AppTheme.surface : Color.clear)
                            .overlay(Rectangle().fill(AppTheme.hairline).frame(height: 1), alignment: .bottom)
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
        }
        .background(AppTheme.panel)
    }

    private func titleDetailInspector(title: ResolvedTitle, challengeById: [Int64: LCUChallenge]) -> some View {
        let rootChallenge = title.challengeId.flatMap { challengeById[$0] }
        let childChallenges: [LCUChallenge] = rootChallenge.map { collectChildChallenges(for: $0, from: challengeById) } ?? []
        let feedingIds: [Int64] = ([rootChallenge?.id].compactMap { $0 }) + childChallenges.map(\.id)
        let isPinnedTarget = appState.targetTitleId == title.itemId
        let inspectedChallenge: LCUChallenge? = {
            if let subId = inspectedTitleSubChallengeId, let found = challengeById[subId] {
                return found
            }
            if let rootChallenge, rootChallenge.isChampionTracked {
                return rootChallenge
            }
            return childChallenges.first(where: \.isChampionTracked)
        }()

        return ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                // Title Poster Header
                VStack(alignment: .leading, spacing: 10) {
                    HStack(alignment: .top, spacing: 12) {
                        VStack(alignment: .leading, spacing: 5) {
                            HStack(spacing: 8) {
                                EditorialTag(title.isUnlocked ? "UNLOCKED" : "LOCKED", color: title.isUnlocked ? modeAccent : AppTheme.inkMuted, filled: title.isUnlocked)
                                if isPinnedTarget {
                                    EditorialTag("★ TARGET TITLE", color: modeAccent, filled: true)
                                }
                                if let reqLvl = title.requiredLevel, !reqLvl.isEmpty {
                                    EditorialTag("REQUIRED: \(reqLvl)", color: AppTheme.inkSecondary)
                                }
                                if let curLvl = rootChallenge?.currentLevel, curLvl != "NONE" {
                                    EditorialTag("CURRENT: \(curLvl)", color: modeAccent)
                                }
                            }

                            Text(title.name.uppercased())
                                .font(.system(size: 28, weight: .black))
                                .tracking(-0.8)
                                .foregroundStyle(title.isUnlocked ? modeAccent : AppTheme.inkPrimary)

                            if let rootChallenge {
                                Text("REQUIRED CHALLENGE: \(rootChallenge.name.uppercased())")
                                    .font(.system(size: 11, weight: .bold, design: .monospaced))
                                    .foregroundStyle(AppTheme.inkPrimary)
                                if let desc = rootChallenge.description ?? rootChallenge.descriptionShort {
                                    Text(desc)
                                        .font(.caption)
                                        .foregroundStyle(AppTheme.inkSecondary)
                                }
                            } else {
                                Text("This title is earned via a special event, seasonal reward, or legacy milestone.")
                                    .font(.caption)
                                    .foregroundStyle(AppTheme.inkSecondary)
                            }
                        }

                        Spacer(minLength: 8)

                        VStack(alignment: .trailing, spacing: 6) {
                            Text(String(format: "%.0f%%", title.progress * 100))
                                .font(.system(size: 28, weight: .black, design: .monospaced))
                                .foregroundStyle(title.isUnlocked ? modeAccent : AppTheme.inkPrimary)
                            if title.targetValue > 0 {
                                Text("\(Int(title.currentValue)) / \(Int(title.targetValue))")
                                    .font(.system(size: 11, weight: .bold, design: .monospaced))
                                    .foregroundStyle(AppTheme.inkSecondary)
                            }
                            if !feedingIds.isEmpty {
                                Button(isPinnedTarget ? "UNPIN TARGET" : "★ PIN AS TARGET") {
                                    if isPinnedTarget {
                                        appState.clearTargetTitle()
                                    } else {
                                        appState.pinTargetTitle(itemId: title.itemId, name: title.name, feedingChallengeIds: feedingIds)
                                    }
                                }
                                .buttonStyle(EditorialPrimaryButtonStyle(
                                    accent: isPinnedTarget ? AppTheme.surfaceHover : modeAccent,
                                    foreground: isPinnedTarget ? AppTheme.inkPrimary : AppTheme.canvas
                                ))
                            }
                        }
                    }

                    // Progress Bar
                    GeometryReader { barGeo in
                        ZStack(alignment: .leading) {
                            Rectangle().fill(AppTheme.hairline)
                            Rectangle()
                                .fill(title.isUnlocked ? modeAccent : AppTheme.inkPrimary)
                                .frame(width: barGeo.size.width * title.progress)
                        }
                    }
                    .frame(height: 4)

                    // Fastest Path Highlight for Locked Capstone Titles
                    if !title.isUnlocked, !childChallenges.isEmpty {
                        let fastest = childChallenges
                            .filter { $0.progressFraction < 1.0 }
                            .sorted { $0.progressFraction > $1.progressFraction }
                            .prefix(3)
                        if !fastest.isEmpty {
                            HStack(spacing: 6) {
                                EditorialLabel("FASTEST PATH:", color: modeAccent)
                                ForEach(Array(fastest)) { ch in
                                    EditorialTag("\(ch.name) (\(Int(ch.progressFraction * 100))%)", color: AppTheme.inkPrimary)
                                }
                            }
                            .padding(.top, 4)
                        }
                    }
                }
                .padding(18)
                .background(AppTheme.panel)

                Rectangle().fill(AppTheme.hairline).frame(height: 1)

                // Capstone Sub-Challenges Section (e.g. ARAM God -> all feeding ARAM challenges)
                if !childChallenges.isEmpty {
                    VStack(alignment: .leading, spacing: 8) {
                        HStack {
                            EditorialLabel("REQUIRED SUB-CHALLENGES (\(childChallenges.count))", color: modeAccent)
                            Spacer()
                        }

                        VStack(spacing: 0) {
                            ForEach(childChallenges) { child in
                                let isInspected = inspectedChallenge?.id == child.id
                                let eligibleCount = child.eligibleChampions(from: appState.staticData.allChampionsSorted).count
                                let doneCount = child.completedChampionSet.count

                                Button {
                                    if child.isChampionTracked {
                                        inspectedTitleSubChallengeId = child.id
                                    }
                                } label: {
                                    HStack(spacing: 10) {
                                        Rectangle()
                                            .fill(isInspected ? modeAccent : Color.clear)
                                            .frame(width: 3, height: 34)

                                        VStack(alignment: .leading, spacing: 3) {
                                            HStack(spacing: 6) {
                                                Text(child.name)
                                                    .font(.system(size: 12, weight: .bold))
                                                    .foregroundStyle(AppTheme.inkPrimary)
                                                if child.isChampionTracked {
                                                    EditorialTag("CHAMPS \(doneCount)/\(eligibleCount)", color: modeAccent)
                                                }
                                            }
                                            if let short = child.descriptionShort ?? child.description {
                                                Text(short)
                                                    .font(.caption2)
                                                    .foregroundStyle(AppTheme.inkSecondary)
                                                    .lineLimit(1)
                                            }
                                            GeometryReader { barGeo in
                                                ZStack(alignment: .leading) {
                                                    Rectangle().fill(AppTheme.hairline)
                                                    Rectangle()
                                                        .fill(modeAccent)
                                                        .frame(width: barGeo.size.width * child.progressFraction)
                                                }
                                            }
                                            .frame(height: 2)
                                        }

                                        Spacer(minLength: 8)

                                        VStack(alignment: .trailing, spacing: 2) {
                                            if let lvl = child.currentLevel, lvl != "NONE" {
                                                Text(lvl)
                                                    .font(.system(size: 9, weight: .black, design: .monospaced))
                                                    .foregroundStyle(modeAccent)
                                            }
                                            Text("\(Int(child.currentValue ?? 0)) / \(Int(child.nextThreshold ?? child.currentThreshold ?? 0))")
                                                .font(.system(size: 10, design: .monospaced))
                                                .foregroundStyle(AppTheme.inkSecondary)
                                        }
                                    }
                                    .padding(.vertical, 8)
                                    .padding(.trailing, 8)
                                    .background(isInspected ? AppTheme.surface : Color.clear)
                                    .overlay(Rectangle().fill(AppTheme.hairline).frame(height: 1), alignment: .bottom)
                                    .contentShape(Rectangle())
                                }
                                .buttonStyle(.plain)
                            }
                        }
                    }
                    .padding(18)

                    Rectangle().fill(AppTheme.hairline).frame(height: 1)
                }

                // Inline Champion Completion Grid for Champion-Specific Required Challenge
                if let champChallenge = inspectedChallenge, champChallenge.isChampionTracked {
                    let completedSet = champChallenge.completedChampionSet
                    let eligibleRoster = champChallenge.eligibleChampions(from: appState.staticData.allChampionsSorted)
                    let displayedChamps = eligibleRoster.filter { champ in
                        let isDone = completedSet.contains(champ.id)
                        switch completionFilter {
                        case .all: return true
                        case .missing: return !isDone
                        case .completed: return isDone
                        }
                    }
                    let doneInPool = eligibleRoster.filter { completedSet.contains($0.id) }.count

                    VStack(alignment: .leading, spacing: 12) {
                        HStack {
                            VStack(alignment: .leading, spacing: 2) {
                                EditorialLabel("CHAMPION PROGRESS · \(champChallenge.name)", color: modeAccent)
                                Text("\(doneInPool) / \(eligibleRoster.count) ELIGIBLE CHAMPIONS COMPLETED")
                                    .font(.system(size: 11, weight: .bold, design: .monospaced))
                                    .foregroundStyle(AppTheme.inkSecondary)
                            }
                            Spacer()
                            completionFilterStrip
                        }

                        LazyVGrid(columns: [GridItem(.adaptive(minimum: 68, maximum: 90), spacing: 10)], spacing: 12) {
                            ForEach(displayedChamps) { champ in
                                let isDone = completedSet.contains(champ.id)
                                VStack(spacing: 5) {
                                    ZStack(alignment: .bottomTrailing) {
                                        ChampionAvatarView(
                                            champion: champ,
                                            size: 56,
                                            borderColor: isDone ? modeAccent : AppTheme.hairline,
                                            monochrome: !isDone
                                        )
                                        if isDone {
                                            Text("✓")
                                                .font(.system(size: 10, weight: .black, design: .monospaced))
                                                .foregroundStyle(AppTheme.canvas)
                                                .padding(.horizontal, 4)
                                                .padding(.vertical, 1)
                                                .background(modeAccent)
                                        }
                                    }
                                    Text(champ.name)
                                        .font(.system(size: 10, weight: isDone ? .bold : .regular))
                                        .foregroundStyle(isDone ? AppTheme.inkPrimary : AppTheme.inkSecondary)
                                        .lineLimit(1)
                                }
                            }
                        }
                    }
                    .padding(18)
                }
            }
        }
    }

    private func collectChildChallenges(for root: LCUChallenge, from map: [Int64: LCUChallenge]) -> [LCUChallenge] {
        var result: [LCUChallenge] = []
        var visited: Set<Int64> = [root.id]

        func visit(_ parent: LCUChallenge) {
            let directChildren: [LCUChallenge]
            if let ids = parent.childrenIds, !ids.isEmpty {
                directChildren = ids.compactMap { map[$0] }
            } else {
                directChildren = map.values.filter { $0.parentId == parent.id }
            }
            for child in directChildren where visited.insert(child.id).inserted {
                result.append(child)
                if child.isCapstone == true || !(child.childrenIds ?? []).isEmpty {
                    visit(child)
                }
            }
        }

        visit(root)
        return result.sorted { lhs, rhs in
            if lhs.isChampionTracked != rhs.isChampionTracked { return lhs.isChampionTracked }
            return lhs.progressFraction > rhs.progressFraction
        }
    }

    private var titleStatusStrip: some View {
        HStack(spacing: 0) {
            ForEach(TitleStatusFilter.allCases) { f in
                let isSelected = titleFilter == f
                Button {
                    titleFilter = f
                } label: {
                    Text(f.rawValue)
                        .font(.system(size: 10, weight: .black, design: .monospaced))
                        .foregroundStyle(isSelected ? AppTheme.canvas : AppTheme.inkSecondary)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 5)
                        .background(isSelected ? AppTheme.inkPrimary : AppTheme.surface)
                }
                .buttonStyle(.plain)
            }
        }
        .overlay(Rectangle().strokeBorder(AppTheme.hairlineStrong, lineWidth: 1))
    }

    private var titleSearchBox: some View {
        HStack(spacing: 6) {
            Image(systemName: "magnifyingglass")
                .font(.caption2)
                .foregroundStyle(AppTheme.inkMuted)
            TextField("SEARCH TITLE OR CHALLENGE...", text: $titleSearch)
                .textFieldStyle(.plain)
                .font(.system(size: 10, weight: .semibold, design: .monospaced))
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 6)
        .background(AppTheme.surface)
        .overlay(Rectangle().strokeBorder(AppTheme.hairline, lineWidth: 1))
    }
}
