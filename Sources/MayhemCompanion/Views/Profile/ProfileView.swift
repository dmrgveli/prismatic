import SwiftUI

public struct ProfileView: View {
    public enum ProfileTab: String, CaseIterable, Identifiable {
        case tokensAndTitle = "TOKENS & TITLE"
        case background = "PROFILE BACKGROUND"
        public var id: String { rawValue }
    }

    @Environment(AppState.self) private var appState
    @Environment(\.modeAccent) private var modeAccent
    @Namespace private var profileTabNS
    @State private var selectedTab: ProfileTab = .tokensAndTitle

    // Direct Token & Title State
    @State private var slots: [Int64?] = [nil, nil, nil]
    @State private var activeSlotIndex: Int = 0
    @State private var selectedTitleId: String = ""
    @State private var selectedTitleName: String = ""
    @State private var tokenSearch: String = ""
    @State private var tokenTierFilter: String = "ALL"
    @State private var titleSearch: String = ""

    // Profile Background Skin State
    @State private var bgChampionSearch: String = ""
    @State private var bgSelectedChampionId: Int?
    @State private var bgSkins: [ChampionSkinInfo] = []
    @State private var isLoadingSkins: Bool = false
    @State private var focusedSkinIndex: Int = 0

    private let tierFilters = ["ALL", "CHALLENGER", "GRANDMASTER", "MASTER", "DIAMOND", "PLATINUM", "GOLD", "SILVER", "BRONZE", "IRON"]

    public init() {}

    public var body: some View {
        VStack(spacing: 0) {
            // Top Direct Control Strip
            ViewThatFits(in: .horizontal) {
                HStack(spacing: 12) {
                    tabSwitcher
                    Spacer(minLength: 8)
                    topActions
                }
                VStack(alignment: .leading, spacing: 8) {
                    tabSwitcher
                    topActions
                }
            }
            .padding(.horizontal, 18)
            .padding(.vertical, 12)
            .background(AppTheme.panel)

            Rectangle().fill(AppTheme.hairline).frame(height: 1)

            Group {
                switch selectedTab {
                case .tokensAndTitle:
                    tokensAndTitleEditor
                case .background:
                    profileBackgroundPicker
                }
            }
            .id(selectedTab)
            .transition(.opacity)
            .animation(.easeOut(duration: 0.16), value: selectedTab)
        }
        .background(AppTheme.canvas)
        .onAppear {
            syncFromEquippedSummary()
        }
        .onChange(of: appState.challengeSummary) { _, _ in
            syncFromEquippedSummary()
        }
    }

    private var tabSwitcher: some View {
        HStack(spacing: 0) {
            ForEach(Array(ProfileTab.allCases.enumerated()), id: \.element.id) { idx, tab in
                SavilleSegmentButton(
                    tab.rawValue,
                    isSelected: selectedTab == tab,
                    accent: modeAccent,
                    horizontalPadding: 14,
                    verticalPadding: 7,
                    namespace: profileTabNS
                ) {
                    selectedTab = tab
                }
                .fixedSize(horizontal: true, vertical: true)
                .overlay(alignment: .trailing) {
                    if idx < ProfileTab.allCases.count - 1 {
                        Rectangle().fill(AppTheme.hairline).frame(width: 1)
                    }
                }
            }
        }
        .overlay(Rectangle().strokeBorder(AppTheme.hairlineStrong, lineWidth: 1))
    }

    private var topActions: some View {
        HStack(spacing: 8) {
            if selectedTab == .tokensAndTitle {
                Button("CLEAR ALL") {
                    slots = [nil, nil, nil]
                    selectedTitleId = ""
                    selectedTitleName = ""
                    Task { await appState.clearAllChallengeTokensAndTitle() }
                }
                .buttonStyle(EditorialOutlineButtonStyle(border: AppTheme.crimson.opacity(0.7), foreground: AppTheme.crimson))
                .disabled(!appState.isConnected || appState.isApplyingPreset)

                Button(appState.isApplyingPreset ? "Applying..." : "Apply Changes") {
                    let ids = slots.compactMap { $0 }
                    Task {
                        await appState.applyChallengePreset(
                            challengeIds: ids,
                            titleId: selectedTitleId,
                            bannerAccent: appState.challengeSummary?.bannerId
                        )
                    }
                }
                .buttonStyle(EditorialPrimaryButtonStyle())
                .disabled(!appState.isConnected || appState.isApplyingPreset)
            }

            Button {
                Task {
                    await appState.refreshChallenges()
                    await appState.refreshChallengePreferencesData()
                }
            } label: {
                Image(systemName: "arrow.clockwise")
            }
            .buttonStyle(EditorialOutlineButtonStyle())
            .disabled(!appState.isConnected)
        }
    }

    // MARK: - 1) Direct Tokens & Title Editor

    private var tokensAndTitleEditor: some View {
        let challengeById = Dictionary(uniqueKeysWithValues: appState.challenges.map { ($0.id, $0) })

        return ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                // 3 Direct Token Slots
                VStack(alignment: .leading, spacing: 10) {
                    HStack {
                        EditorialLabel("EQUIPPED TOKENS (CLICK SLOT TO ASSIGN OR × TO REMOVE)")
                        Spacer()
                        Button("CLEAR TOKENS ONLY") {
                            slots = [nil, nil, nil]
                            Task {
                                await appState.applyChallengePreset(
                                    challengeIds: [],
                                    titleId: selectedTitleId,
                                    bannerAccent: appState.challengeSummary?.bannerId
                                )
                            }
                        }
                        .buttonStyle(.plain)
                        .font(.system(size: 10, weight: .bold, design: .monospaced))
                        .foregroundStyle(AppTheme.crimson)
                        .disabled(!appState.isConnected)
                    }

                    LazyVGrid(columns: [GridItem(.adaptive(minimum: 170), spacing: 10)], spacing: 10) {
                        ForEach(0..<3, id: \.self) { idx in
                            tokenSlotCard(index: idx, challengeById: challengeById)
                        }
                    }
                }

                // Token Picker for Active Slot
                tokenPickerSection

                Rectangle().fill(AppTheme.hairline).frame(height: 1)

                // Direct Title Picker
                titlePickerSection
            }
            .padding(18)
        }
    }

    private func tokenSlotCard(index: Int, challengeById: [Int64: LCUChallenge]) -> some View {
        let isSelected = activeSlotIndex == index
        let cid = slots[index]
        let ch = cid.flatMap { challengeById[$0] }

        return Button {
            activeSlotIndex = index
        } label: {
            VStack(alignment: .leading, spacing: 6) {
                HStack {
                    Text("SLOT 0\(index + 1)")
                        .font(.system(size: 10, weight: .black, design: .monospaced))
                        .foregroundStyle(isSelected ? modeAccent : AppTheme.inkMuted)
                    Spacer()
                    if cid != nil {
                        Button {
                            slots[index] = nil
                        } label: {
                            Text("×")
                                .font(.system(size: 14, weight: .bold, design: .monospaced))
                                .foregroundStyle(AppTheme.crimson)
                        }
                        .buttonStyle(.plain)
                    }
                }

                if let ch {
                    Text(ch.name.uppercased())
                        .font(.system(size: 12, weight: .black))
                        .foregroundStyle(AppTheme.inkPrimary)
                        .lineLimit(1)
                    Text(ch.currentLevel ?? "UNLOCKED")
                        .font(.system(size: 9, weight: .bold, design: .monospaced))
                        .foregroundStyle(modeAccent)
                } else if let cid {
                    Text("TOKEN #\(cid)")
                        .font(.system(size: 11, weight: .bold, design: .monospaced))
                        .foregroundStyle(AppTheme.inkPrimary)
                } else {
                    Text("EMPTY")
                        .font(.system(size: 11, weight: .semibold, design: .monospaced))
                        .foregroundStyle(AppTheme.inkMuted)
                }
            }
            .padding(12)
            .frame(maxWidth: .infinity, minHeight: 72, alignment: .topLeading)
            .background(isSelected ? modeAccent.opacity(0.07) : AppTheme.panel)
            .overlay(
                Rectangle()
                    .strokeBorder(isSelected ? modeAccent : AppTheme.hairlineStrong, lineWidth: isSelected ? 1.5 : 1)
            )
        }
        .buttonStyle(.plain)
    }

    private var tokenPickerSection: some View {
        let unlockedTokens = appState.challenges.filter { ch in
            let level = (ch.currentLevel ?? "NONE").uppercased()
            guard level != "NONE" && !level.isEmpty else { return false }
            if tokenTierFilter != "ALL" && level != tokenTierFilter { return false }
            if !tokenSearch.isEmpty {
                return ch.name.localizedCaseInsensitiveContains(tokenSearch)
                    || (ch.descriptionShort ?? "").localizedCaseInsensitiveContains(tokenSearch)
            }
            return true
        }

        return VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 8) {
                EditorialLabel("ASSIGN TOKEN TO SLOT 0\(activeSlotIndex + 1)", color: modeAccent)
                Spacer()
                HStack(spacing: 6) {
                    Image(systemName: "magnifyingglass")
                        .font(.caption2)
                        .foregroundStyle(AppTheme.inkMuted)
                    TextField("SEARCH UNLOCKED TOKENS...", text: $tokenSearch)
                        .textFieldStyle(.plain)
                        .font(.system(size: 10, weight: .semibold, design: .monospaced))
                }
                .padding(.horizontal, 8)
                .padding(.vertical, 5)
                .frame(maxWidth: 220)
                .background(AppTheme.surface)
                .overlay(Rectangle().strokeBorder(AppTheme.hairline, lineWidth: 1))
            }

            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 4) {
                    ForEach(tierFilters, id: \.self) { tier in
                        let selected = tokenTierFilter == tier
                        Button {
                            tokenTierFilter = tier
                        } label: {
                            Text(tier)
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

            if unlockedTokens.isEmpty {
                Text(appState.challenges.isEmpty
                     ? "Connect League Client to load your unlocked tokens."
                     : "No unlocked tokens match your filter.")
                    .font(.caption)
                    .foregroundStyle(AppTheme.inkMuted)
            } else {
                LazyVGrid(columns: [GridItem(.adaptive(minimum: 185), spacing: 8)], spacing: 8) {
                    ForEach(unlockedTokens.prefix(42)) { ch in
                        let equipped = slots.contains(ch.id)
                        Button {
                            slots[activeSlotIndex] = ch.id
                        } label: {
                            HStack(spacing: 6) {
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(ch.name)
                                        .font(.system(size: 11, weight: .bold))
                                        .foregroundStyle(AppTheme.inkPrimary)
                                        .lineLimit(1)
                                    Text(ch.currentLevel ?? "")
                                        .font(.system(size: 9, weight: .bold, design: .monospaced))
                                        .foregroundStyle(AppTheme.inkSecondary)
                                }
                                Spacer(minLength: 4)
                                if equipped {
                                    Text("✓")
                                        .font(.system(size: 11, weight: .black, design: .monospaced))
                                        .foregroundStyle(modeAccent)
                                }
                            }
                            .padding(8)
                            .background(AppTheme.panel)
                            .overlay(Rectangle().strokeBorder(equipped ? modeAccent : AppTheme.hairline, lineWidth: 1))
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
        }
    }

    private var titlePickerSection: some View {
        let filteredTitles = appState.unlockedTitles.filter { t in
            titleSearch.isEmpty || t.name.localizedCaseInsensitiveContains(titleSearch)
        }

        return VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 8) {
                EditorialLabel("UNLOCKED TITLES")
                if !selectedTitleName.isEmpty {
                    EditorialTag(selectedTitleName, color: modeAccent)
                } else {
                    EditorialTag("NO TITLE", color: AppTheme.inkMuted)
                }
                Spacer()
                HStack(spacing: 6) {
                    Image(systemName: "magnifyingglass")
                        .font(.caption2)
                        .foregroundStyle(AppTheme.inkMuted)
                    TextField("SEARCH TITLES...", text: $titleSearch)
                        .textFieldStyle(.plain)
                        .font(.system(size: 10, weight: .semibold, design: .monospaced))
                }
                .padding(.horizontal, 8)
                .padding(.vertical, 5)
                .frame(maxWidth: 220)
                .background(AppTheme.surface)
                .overlay(Rectangle().strokeBorder(AppTheme.hairline, lineWidth: 1))
            }

            LazyVGrid(columns: [GridItem(.adaptive(minimum: 160), spacing: 8)], spacing: 8) {
                Button {
                    selectedTitleId = ""
                    selectedTitleName = ""
                } label: {
                    HStack {
                        Text("NO TITLE (REMOVE)")
                            .font(.system(size: 10, weight: .bold, design: .monospaced))
                            .foregroundStyle(selectedTitleId.isEmpty ? modeAccent : AppTheme.crimson)
                        Spacer()
                        if selectedTitleId.isEmpty {
                            Text("✓")
                                .font(.system(size: 10, weight: .black, design: .monospaced))
                                .foregroundStyle(modeAccent)
                        }
                    }
                    .padding(8)
                    .background(AppTheme.panel)
                    .overlay(Rectangle().strokeBorder(selectedTitleId.isEmpty ? modeAccent : AppTheme.hairline, lineWidth: 1))
                }
                .buttonStyle(.plain)

                ForEach(filteredTitles.prefix(80)) { title in
                    let isSelected = selectedTitleId == title.preferenceValue && !title.preferenceValue.isEmpty
                    Button {
                        selectedTitleId = title.preferenceValue
                        selectedTitleName = title.name
                    } label: {
                        HStack {
                            Text(title.name)
                                .font(.system(size: 11, weight: .semibold))
                                .foregroundStyle(AppTheme.inkPrimary)
                                .lineLimit(1)
                            Spacer(minLength: 4)
                            if isSelected {
                                Text("✓")
                                    .font(.system(size: 10, weight: .black, design: .monospaced))
                                    .foregroundStyle(modeAccent)
                            }
                        }
                        .padding(8)
                        .background(AppTheme.panel)
                        .overlay(Rectangle().strokeBorder(isSelected ? modeAccent : AppTheme.hairline, lineWidth: 1))
                    }
                    .buttonStyle(.plain)
                }
            }
        }
    }

    // MARK: - 2) Profile Background Skin Splash Picker (Any Skin, Even Unowned)

    private var profileBackgroundPicker: some View {
        let champs = appState.staticData.allChampionsSorted.filter {
            bgChampionSearch.isEmpty || $0.name.localizedCaseInsensitiveContains(bgChampionSearch)
        }
        let activeChamp = champs.first { $0.id == bgSelectedChampionId } ?? champs.first

        return GeometryReader { geo in
            let isCompact = geo.size.width < 760
            let listWidth = min(max(geo.size.width * 0.28, 210), 270)

            Group {
                if isCompact {
                    VStack(spacing: 0) {
                        bgChampionList(champs: champs, activeId: activeChamp?.id)
                            .frame(height: 200)
                        Rectangle().fill(AppTheme.hairline).frame(height: 1)
                        bgSkinsGrid(champ: activeChamp)
                    }
                } else {
                    HStack(spacing: 0) {
                        bgChampionList(champs: champs, activeId: activeChamp?.id)
                            .frame(width: listWidth)
                        Rectangle().fill(AppTheme.hairline).frame(width: 1)
                        bgSkinsGrid(champ: activeChamp)
                    }
                }
            }
            .onAppear {
                if let first = activeChamp, bgSkins.isEmpty {
                    loadSkins(for: first.id)
                }
            }
        }
    }

    private func bgChampionList(champs: [ChampionSummary], activeId: Int?) -> some View {
        VStack(spacing: 0) {
            HStack(spacing: 6) {
                Image(systemName: "magnifyingglass")
                    .font(.caption2)
                    .foregroundStyle(AppTheme.inkMuted)
                TextField("SEARCH CHAMPION...", text: $bgChampionSearch)
                    .textFieldStyle(.plain)
                    .font(.system(size: 10, weight: .semibold, design: .monospaced))
            }
            .padding(10)
            .background(AppTheme.surface)
            .overlay(Rectangle().fill(AppTheme.hairline).frame(height: 1), alignment: .bottom)

            ScrollView {
                LazyVStack(spacing: 0) {
                    ForEach(champs) { champ in
                        let isSelected = activeId == champ.id
                        Button {
                            bgSelectedChampionId = champ.id
                            loadSkins(for: champ.id)
                        } label: {
                            HStack(spacing: 10) {
                                Rectangle()
                                    .fill(isSelected ? modeAccent : Color.clear)
                                    .frame(width: 3, height: 30)
                                ChampionAvatarView(champion: champ, size: 28, monochrome: !isSelected)
                                Text(champ.name.uppercased())
                                    .font(.system(size: 11, weight: isSelected ? .black : .semibold))
                                    .foregroundStyle(isSelected ? AppTheme.inkPrimary : AppTheme.inkSecondary)
                                    .lineLimit(1)
                                Spacer()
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

    private func bgSkinsGrid(champ: ChampionSummary?) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack {
                VStack(alignment: .leading, spacing: 3) {
                    EditorialLabel("PROFILE BACKGROUND SPLASH (WORKS EVEN FOR UNOWNED SKINS)", color: modeAccent)
                    Text((champ?.name ?? "SELECT CHAMPION").uppercased())
                        .font(.system(size: 24, weight: .black))
                        .foregroundStyle(AppTheme.inkPrimary)
                }
                Spacer()
                if isLoadingSkins {
                    ProgressView().controlSize(.small)
                }
            }
            .padding(18)
            .background(AppTheme.panel)

            Rectangle().fill(AppTheme.hairline).frame(height: 1)

            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    // ObsidianUI Split-Showcase / Parallax Hero Stage for Focused Skin
                    if !bgSkins.isEmpty {
                        let safeIndex = min(max(focusedSkinIndex, 0), bgSkins.count - 1)
                        let activeSkin = bgSkins[safeIndex]

                        ZStack(alignment: .bottomLeading) {
                            CachedRemoteImage(url: activeSkin.splashURL) {
                                Rectangle().fill(AppTheme.surface)
                            }
                            .id(activeSkin.id)
                            .frame(height: 230)
                            .frame(maxWidth: .infinity)
                            .clipped()
                            .transition(.opacity)
                            .animation(.easeOut(duration: 0.2), value: activeSkin.id)

                            // Matte bottom scrim for legible overlay typography
                            Rectangle()
                                .fill(Color.black.opacity(0.68))
                                .frame(height: 66)

                            HStack(alignment: .center, spacing: 12) {
                                VStack(alignment: .leading, spacing: 3) {
                                    HStack(spacing: 8) {
                                        EditorialTag(String(format: "%02d / %02d", safeIndex + 1, bgSkins.count), color: modeAccent)
                                        Text("SPLASH SHOWCASE")
                                            .font(.system(size: 10, weight: .bold, design: .monospaced))
                                            .foregroundStyle(AppTheme.inkMuted)
                                    }
                                    ObsidianFlipText(
                                        activeSkin.name.uppercased(),
                                        font: .system(size: 17, weight: .black),
                                        color: AppTheme.inkPrimary,
                                        tracking: 0.2
                                    )
                                }

                                Spacer()

                                HStack(spacing: 6) {
                                    Button {
                                        withAnimation(.easeOut(duration: 0.18)) {
                                            focusedSkinIndex = (safeIndex - 1 + bgSkins.count) % bgSkins.count
                                        }
                                    } label: {
                                        Image(systemName: "chevron.left")
                                            .font(.system(size: 11, weight: .bold))
                                            .foregroundStyle(AppTheme.inkPrimary)
                                            .frame(width: 28, height: 28)
                                            .background(AppTheme.panel)
                                            .overlay(Rectangle().strokeBorder(AppTheme.hairlineStrong, lineWidth: 1))
                                    }
                                    .buttonStyle(.plain)

                                    Button {
                                        withAnimation(.easeOut(duration: 0.18)) {
                                            focusedSkinIndex = (safeIndex + 1) % bgSkins.count
                                        }
                                    } label: {
                                        Image(systemName: "chevron.right")
                                            .font(.system(size: 11, weight: .bold))
                                            .foregroundStyle(AppTheme.inkPrimary)
                                            .frame(width: 28, height: 28)
                                            .background(AppTheme.panel)
                                            .overlay(Rectangle().strokeBorder(AppTheme.hairlineStrong, lineWidth: 1))
                                    }
                                    .buttonStyle(.plain)

                                    Button("SET AS PROFILE BACKGROUND") {
                                        Task {
                                            await appState.setProfileBackground(skinId: activeSkin.id, skinName: activeSkin.name)
                                        }
                                    }
                                    .buttonStyle(EditorialPrimaryButtonStyle())
                                    .disabled(!appState.isConnected || appState.isApplyingPreset)
                                }
                            }
                            .padding(.horizontal, 16)
                            .padding(.vertical, 12)
                        }
                        .overlay(Rectangle().strokeBorder(AppTheme.hairlineStrong, lineWidth: 1))
                    }

                    // ObsidianUI `parallax-slider` Horizontal Skin Splash Strip (Live Opposite-Direction Image Drift)
                    if bgSkins.count > 1 {
                        VStack(alignment: .leading, spacing: 6) {
                            HStack {
                                EditorialLabel("PARALLAX SPLASH SLIDER", color: modeAccent)
                                Spacer()
                                Text("SCROLL OR CLICK ANY SKIN TO FOCUS")
                                    .font(.system(size: 10, weight: .bold, design: .monospaced))
                                    .foregroundStyle(AppTheme.inkMuted)
                            }
                            ScrollView(.horizontal, showsIndicators: false) {
                                HStack(spacing: 12) {
                                    ForEach(Array(bgSkins.enumerated()), id: \.element.id) { idx, skin in
                                        let isFocused = idx == min(max(focusedSkinIndex, 0), bgSkins.count - 1)
                                        Button {
                                            withAnimation(.spring(response: 0.28, dampingFraction: 0.82)) {
                                                focusedSkinIndex = idx
                                            }
                                        } label: {
                                            VStack(alignment: .leading, spacing: 0) {
                                                GeometryReader { cardGeo in
                                                    let minX = cardGeo.frame(in: .global).minX
                                                    let drift = max(min((minX - 420.0) * -0.10, 26.0), -26.0)
                                                    CachedRemoteImage(url: skin.splashURL) {
                                                        Rectangle().fill(AppTheme.surface)
                                                    }
                                                    .scaleEffect(1.22)
                                                    .offset(x: drift)
                                                    .frame(width: cardGeo.size.width, height: cardGeo.size.height)
                                                    .clipped()
                                                }
                                                .frame(width: 260, height: 146)

                                                HStack(spacing: 8) {
                                                    Text(skin.name.uppercased())
                                                        .font(.system(size: 10.5, weight: .bold))
                                                        .foregroundStyle(isFocused ? modeAccent : AppTheme.inkPrimary)
                                                        .lineLimit(1)
                                                    Spacer(minLength: 4)
                                                    Button("SET") {
                                                        Task {
                                                            await appState.setProfileBackground(skinId: skin.id, skinName: skin.name)
                                                        }
                                                    }
                                                    .buttonStyle(EditorialPrimaryButtonStyle())
                                                    .disabled(!appState.isConnected || appState.isApplyingPreset)
                                                }
                                                .padding(8)
                                                .background(AppTheme.panel)
                                            }
                                            .frame(width: 260)
                                            .overlay(Rectangle().strokeBorder(isFocused ? modeAccent : AppTheme.hairlineStrong, lineWidth: isFocused ? 1.5 : 1))
                                        }
                                        .buttonStyle(.plain)
                                    }
                                }
                                .padding(.vertical, 2)
                            }
                        }
                    }

                    // Cached Skin Thumbnail Grid
                    LazyVGrid(columns: [GridItem(.adaptive(minimum: 205), spacing: 10)], spacing: 10) {
                        ForEach(Array(bgSkins.enumerated()), id: \.element.id) { idx, skin in
                            let isFocused = idx == min(max(focusedSkinIndex, 0), max(bgSkins.count - 1, 0))
                            VStack(alignment: .leading, spacing: 0) {
                                Button {
                                    withAnimation(.easeOut(duration: 0.18)) {
                                        focusedSkinIndex = idx
                                    }
                                } label: {
                                    CachedRemoteImage(url: skin.splashURL) {
                                        Rectangle().fill(AppTheme.surface)
                                    }
                                    .frame(height: 110)
                                    .frame(maxWidth: .infinity)
                                    .clipped()
                                }
                                .buttonStyle(.plain)

                                HStack(spacing: 8) {
                                    Text(skin.name.uppercased())
                                        .font(.system(size: 10.5, weight: .bold))
                                        .foregroundStyle(isFocused ? modeAccent : AppTheme.inkPrimary)
                                        .lineLimit(1)
                                    Spacer(minLength: 4)
                                    Button("SET") {
                                        Task {
                                            await appState.setProfileBackground(skinId: skin.id, skinName: skin.name)
                                        }
                                    }
                                    .buttonStyle(EditorialPrimaryButtonStyle())
                                    .disabled(!appState.isConnected || appState.isApplyingPreset)
                                }
                                .padding(8)
                                .background(AppTheme.panel)
                            }
                            .overlay(Rectangle().strokeBorder(isFocused ? modeAccent : AppTheme.hairlineStrong, lineWidth: isFocused ? 1.5 : 1))
                        }
                    }
                }
                .padding(18)
            }
        }
    }

    private func loadSkins(for championId: Int) {
        isLoadingSkins = true
        focusedSkinIndex = 0
        Task {
            let loaded = await appState.fetchChampionSkins(championId: championId)
            self.bgSkins = loaded
            self.isLoadingSkins = false
        }
    }

    private func syncFromEquippedSummary() {
        guard let summary = appState.challengeSummary else { return }
        let ids = summary.equippedTokenIds
        slots = [
            ids.indices.contains(0) ? ids[0] : nil,
            ids.indices.contains(1) ? ids[1] : nil,
            ids.indices.contains(2) ? ids[2] : nil
        ]
        selectedTitleId = summary.title?.preferenceValue ?? ""
        selectedTitleName = summary.title?.name ?? ""
    }
}
