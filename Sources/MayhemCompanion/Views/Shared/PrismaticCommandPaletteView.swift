import SwiftUI

/// Global `⌘K` Command Palette (`cmdk` / `shadcn/ui` style):
/// Instant jump to any Champion Meta, Augment Codex, Player Lookup (`Name#Tag`), Mode, or Action.
public struct PrismaticCommandPaletteView: View {
    @Environment(AppState.self) private var appState
    @Environment(\.modeAccent) private var modeAccent
    let onDismiss: () -> Void

    @State private var query: String = ""
    @FocusState private var isSearchFocused: Bool

    public init(onDismiss: @escaping () -> Void) {
        self.onDismiss = onDismiss
    }

    private struct CommandItem: Identifiable {
        let id: String
        let icon: String
        let title: String
        let subtitle: String
        let badge: String
        let accent: Color
        let run: () -> Void
    }

    private var trimmed: String {
        query.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private var matchingChampions: [ChampionSummary] {
        guard !trimmed.isEmpty else { return Array(appState.staticData.allChampionsSorted.prefix(5)) }
        return Array(
            appState.staticData.allChampionsSorted
                .filter { $0.name.localizedCaseInsensitiveContains(trimmed) || $0.alias.localizedCaseInsensitiveContains(trimmed) }
                .prefix(6)
        )
    }

    private var matchingAugments: [MayhemAugment] {
        guard !trimmed.isEmpty else { return [] }
        return Array(
            appState.staticData.augmentsById.values
                .filter { $0.name.localizedCaseInsensitiveContains(trimmed) || $0.description.localizedCaseInsensitiveContains(trimmed) }
                .sorted { $0.name < $1.name }
                .prefix(5)
        )
    }

    private var quickActions: [CommandItem] {
        var list: [CommandItem] = [
            CommandItem(id: "mode-aram", icon: "flame.fill", title: "Switch Mode → ARAM & Mayhem", subtitle: "Howling Abyss Meta, Hub & Archive", badge: "ARAM", accent: AppTheme.acidLime) {
                appState.selectedMode = .aram
                onDismiss()
            },
            CommandItem(id: "mode-rift", icon: "map.fill", title: "Switch Mode → Summoner's Rift", subtitle: "Ranked Solo/Duo Meta & Role Archive", badge: "RIFT", accent: AppTheme.riftGold) {
                appState.selectedMode = .summonersRift
                onDismiss()
            },
            CommandItem(id: "mode-arena", icon: "crown.fill", title: "Switch Mode → Arena 2v2v2v2", subtitle: "Arena Placements, Synergies & Augments", badge: "ARENA", accent: AppTheme.arenaViolet) {
                appState.selectedMode = .arena
                onDismiss()
            },
            CommandItem(id: "act-mini", icon: "macwindow.on.rectangle", title: "Toggle Mini Champ Select HUD", subtitle: "Always-on-top zero-scroll bench swapper", badge: "HUD", accent: AppTheme.cyan) {
                appState.toggleFloatingChampSelect()
                onDismiss()
            },
            CommandItem(id: "act-offline", icon: "eye.slash.fill", title: appState.appearOfflineEnabled ? "Go Online (Disable Appear Offline)" : "Appear Offline in League Chat", subtitle: "Instant LCU chat availability toggle", badge: "CHAT", accent: AppTheme.crimson) {
                Task { await appState.setAppearOffline(!appState.appearOfflineEnabled) }
                onDismiss()
            },
            CommandItem(id: "act-sync", icon: "arrow.triangle.2.circlepath", title: "Sync Full Match History (SGP)", subtitle: "Import ARAM, Rift & Arena matches", badge: "SYNC", accent: modeAccent) {
                Task { await appState.syncHistoryFromClient() }
                onDismiss()
            },
            CommandItem(id: "nav-squad", icon: "trophy.fill", title: "Open Private Squad League", subtitle: "Head-to-Head DNA comparison & leaderboard", badge: "SQUAD", accent: modeAccent) {
                appState.isShowingPlayerLookup = false
                appState.selectedSection = .squad
                onDismiss()
            },
            CommandItem(id: "nav-profile", icon: "person.crop.rectangle.fill", title: "Open Profile & Skin Showcase", subtitle: "Equip Challenge Tokens, Titles & Backgrounds", badge: "PROFILE", accent: modeAccent) {
                appState.isShowingPlayerLookup = false
                appState.selectedSection = .profile
                onDismiss()
            }
        ]
        if appState.isInspectingOtherPlayer {
            list.insert(
                CommandItem(id: "act-home", icon: "house.fill", title: "Go Home (Exit Player Inspection)", subtitle: "Return to your own Hub & Archive stats", badge: "HOME", accent: modeAccent) {
                    appState.exitPlayerInspection()
                    onDismiss()
                },
                at: 0
            )
        }
        if trimmed.isEmpty { return list }
        return list.filter { $0.title.localizedCaseInsensitiveContains(trimmed) || $0.subtitle.localizedCaseInsensitiveContains(trimmed) || $0.badge.localizedCaseInsensitiveContains(trimmed) }
    }

    public var body: some View {
        VStack(spacing: 0) {
            // Search Bar
            HStack(spacing: 10) {
                Image(systemName: "magnifyingglass")
                    .font(.system(size: 14, weight: .bold))
                    .foregroundStyle(modeAccent)
                TextField("Jump to champion, augment, Name#Tag, or command...", text: $query)
                    .textFieldStyle(.plain)
                    .font(.system(size: 14, weight: .medium))
                    .foregroundStyle(AppTheme.inkPrimary)
                    .focused($isSearchFocused)
                    .onSubmit {
                        if trimmed.contains("#") {
                            appState.openGlobalPlayerLookup(trimmed)
                            onDismiss()
                        } else if let firstChamp = matchingChampions.first {
                            appState.openMetaChampionDetail(firstChamp.id)
                            onDismiss()
                        } else if let firstAct = quickActions.first {
                            firstAct.run()
                        }
                    }
                Button {
                    onDismiss()
                } label: {
                    EditorialTag("ESC", color: AppTheme.inkMuted)
                }
                .buttonStyle(.plain)
                .keyboardShortcut(.escape, modifiers: [])
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 13)
            .background(AppTheme.panel)

            Rectangle().fill(AppTheme.hairlineStrong).frame(height: 1)

            ScrollView {
                VStack(alignment: .leading, spacing: 12) {
                    // Direct Player Lookup Suggestion if query contains #
                    if trimmed.contains("#") {
                        Button {
                            appState.openGlobalPlayerLookup(trimmed)
                            onDismiss()
                        } label: {
                            HStack(spacing: 10) {
                                Image(systemName: "person.text.rectangle.fill")
                                    .font(.system(size: 14, weight: .bold))
                                    .foregroundStyle(modeAccent)
                                VStack(alignment: .leading, spacing: 2) {
                                    Text("Inspect Player \"\(trimmed)\"")
                                        .font(.system(size: 12.5, weight: .bold))
                                        .foregroundStyle(AppTheme.inkPrimary)
                                    Text("Opens mode-aware Hub & full Archive (including Playstyle DNA)")
                                        .font(.system(size: 11))
                                        .foregroundStyle(AppTheme.inkSecondary)
                                }
                                Spacer()
                                EditorialTag("ENTER ↵", color: modeAccent, filled: true)
                            }
                            .padding(11)
                            .background(AppTheme.surface)
                            .overlay(Rectangle().strokeBorder(modeAccent.opacity(0.65), lineWidth: 1))
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                    }

                    // Champions
                    if !matchingChampions.isEmpty {
                        VStack(alignment: .leading, spacing: 6) {
                            EditorialLabel("CHAMPIONS · OPEN OP.GG META", color: modeAccent)
                            ForEach(matchingChampions) { champ in
                                Button {
                                    appState.openMetaChampionDetail(champ.id)
                                    onDismiss()
                                } label: {
                                    HStack(spacing: 10) {
                                        ChampionAvatarView(champion: champ, size: 28)
                                        Text(champ.name)
                                            .font(.system(size: 12.5, weight: .bold))
                                            .foregroundStyle(AppTheme.inkPrimary)
                                        Spacer()
                                        if let mayhem = appState.opggMayhemById[champ.id] {
                                            EditorialTag("MAYHEM \(mayhem.tierLabel)", color: AppTheme.color(forOPGGTier: mayhem.tier))
                                        }
                                    }
                                    .padding(.horizontal, 10)
                                    .padding(.vertical, 6)
                                    .background(AppTheme.panel)
                                    .overlay(Rectangle().strokeBorder(AppTheme.hairline, lineWidth: 1))
                                    .contentShape(Rectangle())
                                }
                                .buttonStyle(.plain)
                            }
                        }
                    }

                    // Augments
                    if !matchingAugments.isEmpty {
                        VStack(alignment: .leading, spacing: 6) {
                            EditorialLabel("AUGMENTS", color: AppTheme.arenaViolet)
                            ForEach(matchingAugments) { aug in
                                let rColor = AppTheme.color(for: aug.rarity)
                                Button {
                                    appState.isShowingPlayerLookup = false
                                    appState.selectedSection = .meta
                                    appState.requestedMetaSubTab = "AUGMENTS"
                                    onDismiss()
                                } label: {
                                    HStack(spacing: 10) {
                                        MetaRemoteIcon(url: aug.iconURL, size: 26, borderColor: rColor, fallbackText: "AU")
                                        VStack(alignment: .leading, spacing: 2) {
                                            Text(aug.name)
                                                .font(.system(size: 12, weight: .bold))
                                                .foregroundStyle(rColor)
                                            if !aug.description.isEmpty {
                                                Text(aug.description)
                                                    .font(.system(size: 10.5))
                                                    .foregroundStyle(AppTheme.inkSecondary)
                                                    .lineLimit(1)
                                            }
                                        }
                                        Spacer()
                                        EditorialTag(aug.rarity.rawValue.uppercased(), color: rColor)
                                    }
                                    .padding(.horizontal, 10)
                                    .padding(.vertical, 6)
                                    .background(AppTheme.panel)
                                    .overlay(Rectangle().strokeBorder(AppTheme.hairline, lineWidth: 1))
                                    .contentShape(Rectangle())
                                }
                                .buttonStyle(.plain)
                            }
                        }
                    }

                    // Quick Commands
                    if !quickActions.isEmpty {
                        VStack(alignment: .leading, spacing: 6) {
                            EditorialLabel("COMMANDS & NAVIGATION", color: AppTheme.inkSecondary)
                            ForEach(quickActions) { act in
                                Button(action: act.run) {
                                    HStack(spacing: 10) {
                                        Image(systemName: act.icon)
                                            .font(.system(size: 12, weight: .bold))
                                            .foregroundStyle(act.accent)
                                            .frame(width: 24, height: 24)
                                            .background(AppTheme.surface)
                                            .overlay(Rectangle().strokeBorder(AppTheme.hairline, lineWidth: 1))
                                        VStack(alignment: .leading, spacing: 1) {
                                            Text(act.title)
                                                .font(.system(size: 12, weight: .bold))
                                                .foregroundStyle(AppTheme.inkPrimary)
                                            Text(act.subtitle)
                                                .font(.system(size: 10.5))
                                                .foregroundStyle(AppTheme.inkSecondary)
                                        }
                                        Spacer()
                                        EditorialTag(act.badge, color: act.accent)
                                    }
                                    .padding(.horizontal, 10)
                                    .padding(.vertical, 7)
                                    .background(AppTheme.panel)
                                    .overlay(Rectangle().strokeBorder(AppTheme.hairline, lineWidth: 1))
                                    .contentShape(Rectangle())
                                }
                                .buttonStyle(.plain)
                            }
                        }
                    }
                }
                .padding(14)
            }
        }
        .frame(width: 580, height: 460)
        .background(AppTheme.canvas)
        .overlay(Rectangle().strokeBorder(AppTheme.hairlineStrong, lineWidth: 1))
        .onAppear {
            isSearchFocused = true
        }
    }
}
