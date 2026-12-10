import SwiftUI

public struct SettingsView: View {
    @Environment(AppState.self) private var appState
    @Environment(\.modeAccent) private var modeAccent
    @State private var favoriteSearch: String = ""

    public init() {}

    public var body: some View {
        @Bindable var state = appState

        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                // Section 1: Automation Ledger + SmoothUI Switchboard LED Matrix
                VStack(alignment: .leading, spacing: 12) {
                    HStack {
                        EditorialLabel("AUTOMATION & BEHAVIOR", color: modeAccent)
                        Spacer()
                        SwitchboardLEDMatrix(
                            states: [
                                state.autoSwapFavoritesEnabled,
                                state.autoFocusOnChampSelectEnabled,
                                state.autoOpenFloatingChampSelectEnabled,
                                state.notchDynamicIslandEnabled,
                                appState.appearOfflineEnabled,
                                state.autoHonorPremadesEnabled,
                                state.autoReadyCheckEnabled,
                                state.favoriteBenchSoundEnabled
                            ],
                            accent: modeAccent
                        )
                    }

                    Toggle("Auto-Swap to Highest Priority Favorite on Bench", isOn: $state.autoSwapFavoritesEnabled)
                        .font(.system(size: 12, weight: .bold))
                    Toggle("Auto-Focus Window When Champ Select Starts", isOn: $state.autoFocusOnChampSelectEnabled)
                        .font(.system(size: 12, weight: .medium))
                    Toggle("Auto-Open Always-on-Top Mini Champ Select Panel", isOn: $state.autoOpenFloatingChampSelectEnabled)
                        .font(.system(size: 12, weight: .bold))
                    Toggle("MacBook Notch Dynamic Island (Queue timer, Accept/Decline, Live Bench · auto-hides in-game)", isOn: $state.notchDynamicIslandEnabled)
                        .font(.system(size: 12, weight: .bold))
                    Toggle(
                        "Appear Offline (Lock League chat status to offline even across lobbies & games)",
                        isOn: Binding(
                            get: { appState.appearOfflineEnabled },
                            set: { newValue in
                                Task { await appState.setAppearOffline(newValue) }
                            }
                        )
                    )
                    .font(.system(size: 12, weight: .bold))

                    Rectangle().fill(AppTheme.hairline).frame(height: 1)

                    Toggle("Premade-Only Auto Honor (never honors randoms in solo queue)", isOn: $state.autoHonorPremadesEnabled)
                        .font(.system(size: 12, weight: .medium))

                    if state.autoHonorPremadesEnabled {
                        Text("Sends League's single Honor vote (HEART) to a premade teammate automatically when the ballot appears. Remembers your party even after lobby closes.")
                            .font(.system(size: 10, design: .monospaced))
                            .foregroundStyle(AppTheme.inkMuted)
                    }

                    Rectangle().fill(AppTheme.hairline).frame(height: 1)

                    Toggle("Auto-Accept Ready Check", isOn: $state.autoReadyCheckEnabled)
                        .font(.system(size: 12, weight: .medium))
                    Toggle("Auto-Switch Active Tab by Game Phase", isOn: $state.autoSwitchTabsEnabled)
                        .font(.system(size: 12, weight: .medium))
                    Toggle("Play Sound Alert When Favorite Champion Hits Bench", isOn: $state.favoriteBenchSoundEnabled)
                        .font(.system(size: 12, weight: .medium))
                }
                .padding(20)
                .background(AppTheme.panel)

                Rectangle().fill(AppTheme.hairline).frame(height: 1)

                // Section 2: Priority-Ordered Favorite Champions Queue
                VStack(alignment: .leading, spacing: 12) {
                    EditorialLabel("FAVORITE PRIORITY ORDER (#1 = HIGHEST AUTO-SWAP PRIORITY)", color: modeAccent)

                    if state.favoriteChampionOrder.isEmpty {
                        Text("No favorites yet. Click any champion below to add to your priority queue.")
                            .font(.caption)
                            .foregroundStyle(AppTheme.inkMuted)
                    } else {
                        VStack(spacing: 0) {
                            ForEach(Array(state.favoriteChampionOrder.enumerated()), id: \.element) { idx, champId in
                                let champ = appState.staticData.championsById[champId]
                                HStack(spacing: 10) {
                                    Text("#\(idx + 1)")
                                        .font(.system(size: 12, weight: .black, design: .monospaced))
                                        .foregroundStyle(modeAccent)
                                        .frame(width: 28, alignment: .leading)

                                    ChampionAvatarView(champion: champ, size: 30, borderColor: modeAccent)

                                    Text((champ?.name ?? "#\(champId)").uppercased())
                                        .font(.system(size: 12, weight: .black))
                                        .foregroundStyle(AppTheme.inkPrimary)

                                    Spacer()

                                    Button("↑") {
                                        appState.moveFavoriteUp(championId: champId)
                                    }
                                    .buttonStyle(EditorialOutlineButtonStyle())
                                    .disabled(idx == 0)

                                    Button("↓") {
                                        appState.moveFavoriteDown(championId: champId)
                                    }
                                    .buttonStyle(EditorialOutlineButtonStyle())
                                    .disabled(idx == state.favoriteChampionOrder.count - 1)

                                    Button("×") {
                                        appState.toggleFavorite(championId: champId)
                                    }
                                    .buttonStyle(EditorialOutlineButtonStyle(border: AppTheme.crimson.opacity(0.6), foreground: AppTheme.crimson))
                                }
                                .padding(.vertical, 7)
                                .overlay(Rectangle().fill(AppTheme.hairline).frame(height: 1), alignment: .bottom)
                            }
                        }
                    }

                    // Search & Add Champion Grid
                    HStack(spacing: 10) {
                        EditorialLabel("ADD / REMOVE CHAMPIONS")
                        Spacer()
                        HStack(spacing: 6) {
                            Image(systemName: "magnifyingglass")
                                .font(.caption2)
                                .foregroundStyle(AppTheme.inkMuted)
                            TextField("SEARCH CHAMPIONS...", text: $favoriteSearch)
                                .textFieldStyle(.plain)
                                .font(.system(size: 10, weight: .semibold, design: .monospaced))
                        }
                        .padding(.horizontal, 8)
                        .padding(.vertical, 5)
                        .frame(maxWidth: 220)
                        .background(AppTheme.surface)
                        .overlay(Rectangle().strokeBorder(AppTheme.hairline, lineWidth: 1))
                    }
                    .padding(.top, 8)

                    let champs = appState.staticData.allChampionsSorted.filter {
                        favoriteSearch.isEmpty || $0.name.localizedCaseInsensitiveContains(favoriteSearch)
                    }

                    LazyVGrid(columns: [GridItem(.adaptive(minimum: 70, maximum: 92), spacing: 10)], spacing: 12) {
                        ForEach(champs) { champ in
                            let rank = appState.favoriteRank(for: champ.id)
                            let isFav = rank != nil
                            Button {
                                appState.toggleFavorite(championId: champ.id)
                            } label: {
                                VStack(spacing: 5) {
                                    ZStack(alignment: .topTrailing) {
                                        ChampionAvatarView(
                                            champion: champ,
                                            size: 56,
                                            borderColor: isFav ? modeAccent : AppTheme.hairline,
                                            monochrome: !isFav
                                        )
                                        if let rank {
                                            Text("#\(rank)")
                                                .font(.system(size: 10.5, weight: .black, design: .monospaced))
                                                .foregroundStyle(AppTheme.canvas)
                                                .padding(.horizontal, 4)
                                                .padding(.vertical, 1)
                                                .background(modeAccent)
                                        }
                                    }
                                    Text(champ.name)
                                        .font(.system(size: 11, weight: isFav ? .bold : .regular))
                                        .foregroundStyle(isFav ? modeAccent : AppTheme.inkMuted)
                                        .lineLimit(1)
                                }
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }
                .padding(20)

                Rectangle().fill(AppTheme.hairline).frame(height: 1)

                // Section 3: Active Sessions & Data Cache
                VStack(alignment: .leading, spacing: 14) {
                    ObsidianActiveSessionsPanel()

                    Rectangle().fill(AppTheme.hairline).frame(height: 1)

                    EditorialLabel("DATA CACHE & LCU CONNECTION")

                    HStack {
                        VStack(alignment: .leading, spacing: 3) {
                            Text("CommunityDragon & Wiki ARAM/Mayhem Balance Cache")
                                .font(.system(size: 12, weight: .bold))
                                .foregroundStyle(AppTheme.inkPrimary)
                            Text("\(appState.staticData.championsById.count) CHAMPIONS  •  \(appState.staticData.aramBalancesByNameLower.count) ARAM MODS  •  \(appState.staticData.titleCatalog.count) TITLES")
                                .font(.system(size: 10, design: .monospaced))
                                .foregroundStyle(AppTheme.inkSecondary)
                        }
                        Spacer()
                        Button(appState.isRefreshingStaticData ? "REFRESHING..." : "FORCE REFRESH") {
                            Task { await appState.refreshStaticData(force: true) }
                        }
                        .buttonStyle(EditorialOutlineButtonStyle())
                        .disabled(appState.isRefreshingStaticData)
                    }

                    Rectangle().fill(AppTheme.hairline).frame(height: 1)

                    HStack {
                        VStack(alignment: .leading, spacing: 3) {
                            Text("Global Multi-Mode Meta Intelligence (OP.GG Live API)")
                                .font(.system(size: 12, weight: .bold))
                                .foregroundStyle(AppTheme.inkPrimary)
                            Text(
                                appState.opggRankedEntries.isEmpty && appState.opggAramChampions.isEmpty
                                    ? "Not loaded yet. Click Refresh to download OP.GG stats."
                                    : "\(appState.opggMayhemChampions.count) MAYHEM  •  \(appState.opggAramChampions.count) ARAM  •  \(appState.opggRankedEntries.count) RIFT  •  \(appState.opggArenaChampions.count) ARENA"
                            )
                            .font(.system(size: 10, design: .monospaced))
                            .foregroundStyle(AppTheme.inkSecondary)
                        }
                        Spacer()
                        Button(appState.isLoadingOPGGMeta ? "SYNCING..." : "REFRESH OP.GG") {
                            Task { await appState.refreshOPGGMeta(force: true) }
                        }
                        .buttonStyle(EditorialOutlineButtonStyle())
                        .disabled(appState.isLoadingOPGGMeta)
                    }

                    Rectangle().fill(AppTheme.hairline).frame(height: 1)

                    VStack(alignment: .leading, spacing: 6) {
                        EditorialLabel("CUSTOM LOCKFILE PATH (OPTIONAL)")
                        TextField("/Applications/League of Legends.app/Contents/LoL/lockfile", text: $state.customLockfilePath)
                            .textFieldStyle(.plain)
                            .font(.system(size: 11, design: .monospaced))
                            .padding(8)
                            .background(AppTheme.surface)
                            .overlay(Rectangle().strokeBorder(AppTheme.hairline, lineWidth: 1))
                    }
                }
                .padding(20)
                .background(AppTheme.panel)

                Rectangle().fill(AppTheme.hairline).frame(height: 1)

                // Section 4: About Prismatic (Interactive V-Prism Optical Stage)
                aboutSection
            }
        }
        .background(AppTheme.canvas)
    }

    private var aboutSection: some View {
        let appVersion = Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "2.5.1"
        let buildNumber = Bundle.main.infoDictionary?["CFBundleVersion"] as? String ?? "22"

        return VStack(alignment: .leading, spacing: 14) {
            HStack {
                EditorialLabel("ABOUT PRISMATIC", color: modeAccent)
                Spacer()
                Text("CLICK & DRAG ACROSS PRISM TO AIM BEAM")
                    .font(.system(size: 10, weight: .bold, design: .monospaced))
                    .foregroundStyle(AppTheme.inkMuted)
            }

            // Interactive V-Prism Stage (Exact ObsidianUI Three.js + GLSL + prism.glb)
            ZStack(alignment: .bottomLeading) {
                VPrismView()
                    .frame(height: 300)
                    .frame(maxWidth: .infinity)
                    .clipped()

                HStack(alignment: .bottom) {
                    VStack(alignment: .leading, spacing: 4) {
                        HStack(spacing: 8) {
                            SavilleSpectrumStrip.brandMark(activeAccent: modeAccent)
                            Text("PRISMATIC")
                                .font(.system(size: 18, weight: .black))
                                .tracking(1.6)
                                .foregroundStyle(AppTheme.inkPrimary)
                            EditorialTag("v\(appVersion) (\(buildNumber))", color: modeAccent)
                        }
                        Text("Native macOS League of Legends Companion · ARAM, Summoner's Rift & Arena")
                            .font(.system(size: 11.5, weight: .medium))
                            .foregroundStyle(AppTheme.inkSecondary)
                    }
                    Spacer()
                    EditorialTag("ZERO MEMORY INJECTION", color: AppTheme.inkSecondary)
                }
                .padding(16)
                .allowsHitTesting(false)
            }
            .overlay(Rectangle().strokeBorder(AppTheme.hairlineStrong, lineWidth: 1))

            // Compact 3-Column Technical Credits Strip
            HStack(spacing: 12) {
                aboutInfoTile(
                    label: "DATA SOURCES",
                    value: "LCU · Riot SGP · OP.GG · CommunityDragon · LoL Wiki"
                )
                aboutInfoTile(
                    label: "ARCHITECTURE",
                    value: "Swift 6 · Native SwiftUI · macOS 14+ · Local Disk Cache"
                )
                aboutInfoTile(
                    label: "OPTICAL PRISM",
                    value: "V-Prism (Snell's Law + Zucconi 6-Bump Spectral Dispersion)"
                )
            }
        }
        .padding(20)
        .background {
            ZStack {
                AppTheme.canvas
                PaperHalftoneShaderBackdrop(accent: modeAccent, spacing: 16, opacity: 0.16)
            }
        }
    }

    private func aboutInfoTile(label: String, value: String) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(label)
                .font(.system(size: 10, weight: .bold, design: .monospaced))
                .foregroundStyle(modeAccent)
            Text(value)
                .font(.system(size: 11, weight: .medium))
                .foregroundStyle(AppTheme.inkSecondary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(11)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .background(AppTheme.panel.opacity(0.92))
        .overlay(Rectangle().strokeBorder(AppTheme.hairline, lineWidth: 1))
        .skiperBracketFocus(accent: modeAccent, cornerLength: 7)
    }
}
