import SwiftUI

public struct OnboardingTutorialView: View {
    @Environment(\.modeAccent) private var modeAccent
    let onDismiss: () -> Void

    @State private var currentPage: Int = 0
    private let totalPages: Int = 4

    public init(onDismiss: @escaping () -> Void) {
        self.onDismiss = onDismiss
    }

    public var body: some View {
        VStack(spacing: 0) {
            // Top Header
            HStack(spacing: 12) {
                HStack(spacing: 8) {
                    SavilleSpectrumStrip.brandMark(activeAccent: modeAccent)
                    Text("PRISMATIC GUIDE")
                        .font(.system(size: 13, weight: .black))
                        .tracking(0.8)
                        .foregroundStyle(AppTheme.inkPrimary)
                    EditorialTag("STEP \(currentPage + 1) / \(totalPages)", color: modeAccent)
                }
                Spacer()
                Button("Skip") {
                    onDismiss()
                }
                .buttonStyle(EditorialOutlineButtonStyle())
            }
            .padding(.horizontal, 20)
            .padding(.vertical, 12)
            .background(AppTheme.panel)

            Rectangle().fill(AppTheme.hairline).frame(height: 1)

            // Progress Bar
            SavilleSignalReadout(
                fraction: Double(currentPage + 1) / Double(totalPages),
                segments: totalPages,
                activeColor: modeAccent,
                cellHeight: 3
            )
            .padding(.horizontal, 20)
            .padding(.top, 10)
            .background(AppTheme.canvas)

            // Slide Content (Full-bleed, zero wasted vertical space)
            Group {
                switch currentPage {
                case 0:
                    slideModesOverview
                case 1:
                    slideSignalBarsLegend
                case 2:
                    slideLiveAutomation
                default:
                    slideArchiveSquadProfile
                }
            }
            .id(currentPage)
            .transition(.opacity)
            .animation(.easeOut(duration: 0.16), value: currentPage)
            .padding(.horizontal, 20)
            .padding(.vertical, 14)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            .background(AppTheme.canvas)

            Rectangle().fill(AppTheme.hairline).frame(height: 1)

            // Bottom Footer Controls
            HStack(spacing: 10) {
                if currentPage > 0 {
                    Button("Back") {
                        withAnimation(.easeOut(duration: 0.16)) {
                            currentPage = max(0, currentPage - 1)
                        }
                    }
                    .buttonStyle(EditorialOutlineButtonStyle())
                } else {
                    Text("Reopen this guide anytime from the ? button in the top bar.")
                        .font(.system(size: 11))
                        .foregroundStyle(AppTheme.inkMuted)
                }

                Spacer()

                if currentPage < totalPages - 1 {
                    Button("Next") {
                        withAnimation(.easeOut(duration: 0.16)) {
                            currentPage = min(totalPages - 1, currentPage + 1)
                        }
                    }
                    .buttonStyle(EditorialPrimaryButtonStyle())
                } else {
                    Button("Start Using Prismatic") {
                        onDismiss()
                    }
                    .buttonStyle(EditorialPrimaryButtonStyle())
                }
            }
            .padding(.horizontal, 20)
            .padding(.vertical, 12)
            .background(AppTheme.panel)
        }
        .frame(width: 680, height: 470)
        .background(AppTheme.canvas)
        .overlay(Rectangle().strokeBorder(AppTheme.hairlineStrong, lineWidth: 1))
    }

    // MARK: - Slide 1: Modes Overview

    private var slideModesOverview: some View {
        VStack(alignment: .leading, spacing: 14) {
            VStack(alignment: .leading, spacing: 5) {
                Text("Three Modes. One Companion Console.")
                    .font(.system(size: 20, weight: .bold))
                    .foregroundStyle(AppTheme.inkPrimary)
                Text("Prismatic connects directly to your local League Client (LCU) and Riot SGP to deliver live OP.GG meta, deep personal analytics, and safe quality-of-life tools across ARAM, Summoner's Rift, and Arena.")
                    .font(.system(size: 11.5))
                    .foregroundStyle(AppTheme.inkSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            }

            HStack(spacing: 10) {
                modeLegendCard(
                    code: "ARAM",
                    title: "ARAM & Mayhem",
                    accent: AppTheme.acidLime,
                    bullets: [
                        "OP.GG Mayhem & Classic builds",
                        "5-patch trends & duration WR",
                        "Bench auto-swap & title alerts"
                    ]
                )
                modeLegendCard(
                    code: "RIFT",
                    title: "Summoner's Rift",
                    accent: AppTheme.riftGold,
                    bullets: [
                        "Lane Ranked meta & full builds",
                        "5-patch trends & duration WR",
                        "CS/min, Vision & role archive"
                    ]
                )
                modeLegendCard(
                    code: "ARENA",
                    title: "Arena 2v2v2v2",
                    accent: AppTheme.arenaViolet,
                    bullets: [
                        "Top-4 rate, Avg Place & Crowns",
                        "Prismatic items & duo synergies",
                        "Arena DNA & augment codex"
                    ]
                )
            }
            .frame(maxHeight: .infinity)

            infoCallout(
                title: "INSPECT ANY PLAYER ACROSS HUB & ARCHIVE",
                body: "Search any Name#Tag in the top bar (or click any player name) to view their Hub summary and full Archive, including Playstyle DNA, across ARAM, Rift, and Arena. Click Go Home anytime to return to your own stats."
            )
        }
    }

    // MARK: - Slide 2: Signal Meter & Augment Brand Legend

    private var slideSignalBarsLegend: some View {
        VStack(alignment: .leading, spacing: 14) {
            VStack(alignment: .leading, spacing: 5) {
                Text("Reading the Signal Meter & Color Language")
                    .font(.system(size: 20, weight: .bold))
                    .foregroundStyle(AppTheme.inkPrimary)
                Text("Champion cards and challenge trackers use a 10-cell rectangular signal meter so you can judge strength or completion at a glance.")
                    .font(.system(size: 11.5))
                    .foregroundStyle(AppTheme.inkSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            }

            HStack(alignment: .top, spacing: 14) {
                // Live Sample Card
                VStack(alignment: .leading, spacing: 10) {
                    HStack(spacing: 10) {
                        ZStack {
                            Rectangle().fill(AppTheme.surface)
                            Text("TK")
                                .font(.system(size: 14, weight: .black, design: .monospaced))
                                .foregroundStyle(AppTheme.inkPrimary)
                        }
                        .frame(width: 40, height: 40)
                        .overlay(Rectangle().strokeBorder(AppTheme.inkPrimary, lineWidth: 1))

                        VStack(alignment: .leading, spacing: 3) {
                            Text("Tahm Kench")
                                .font(.system(size: 13, weight: .bold))
                                .foregroundStyle(AppTheme.inkPrimary)
                            HStack(spacing: 6) {
                                Text("#4")
                                    .font(.system(size: 11.5, weight: .bold, design: .monospaced))
                                    .foregroundStyle(AppTheme.cyan)
                                Text("51.2%")
                                    .font(.system(size: 11.5, weight: .bold, design: .monospaced))
                                    .foregroundStyle(AppTheme.inkPrimary)
                                Text("41.1k")
                                    .font(.system(size: 11, design: .monospaced))
                                    .foregroundStyle(AppTheme.inkMuted)
                            }
                            Text("tank")
                                .font(.system(size: 11))
                                .foregroundStyle(AppTheme.inkMuted)
                        }
                    }

                    SavilleSignalReadout(
                        fraction: 0.58,
                        segments: 10,
                        activeColor: AppTheme.inkPrimary,
                        cellHeight: 4
                    )

                    Text("Hover any meter in the app to see its exact range.")
                        .font(.system(size: 10.5))
                        .foregroundStyle(AppTheme.inkMuted)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .padding(12)
                .frame(minWidth: 205, maxWidth: 205, maxHeight: .infinity, alignment: .topLeading)
                .background(AppTheme.panel)
                .overlay(Rectangle().strokeBorder(AppTheme.inkPrimary.opacity(0.75), lineWidth: 1))

                VStack(alignment: .leading, spacing: 10) {
                    VStack(alignment: .leading, spacing: 6) {
                        HStack(spacing: 8) {
                            SavilleSignalReadout(fraction: 0.6, segments: 10, activeColor: AppTheme.inkPrimary, cellHeight: 4)
                                .frame(width: 82)
                            Text("10-CELL SIGNAL METER")
                                .font(.system(size: 11, weight: .bold, design: .monospaced))
                                .foregroundStyle(AppTheme.inkPrimary)
                        }
                        Text("On champion cards, cells map Win Rate from 42% (1 cell) up to 58%+ (10 cells). Half-filled (5 cells) = 50% WR. White = balanced, Mode Color = strong (≥52%), Red = weak (<48.5%). On Challenges, it tracks progress toward the next tier.")
                            .font(.system(size: 11))
                            .foregroundStyle(AppTheme.inkSecondary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    .padding(12)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(AppTheme.panel)
                    .overlay(Rectangle().strokeBorder(AppTheme.hairline, lineWidth: 1))

                    VStack(alignment: .leading, spacing: 6) {
                        HStack(spacing: 8) {
                            SavilleSpectrumStrip.brandMark(activeAccent: modeAccent)
                            Text("AUGMENT RARITY SPECTRUM")
                                .font(.system(size: 11, weight: .bold, design: .monospaced))
                                .foregroundStyle(AppTheme.inkPrimary)
                        }
                        HStack(spacing: 14) {
                            swatchMeaning(color: AppTheme.inkPrimary, label: "Silver")
                            swatchMeaning(color: AppTheme.riftGold, label: "Gold")
                            swatchMeaning(color: AppTheme.arenaViolet, label: "Prismatic")
                        }
                        Text("Used across the Prismatic mark, Augment Codex, and match history badges so rarity tiers are instantly recognizable.")
                            .font(.system(size: 11))
                            .foregroundStyle(AppTheme.inkSecondary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    .padding(12)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(AppTheme.panel)
                    .overlay(Rectangle().strokeBorder(AppTheme.hairline, lineWidth: 1))
                }
            }
            .frame(maxHeight: .infinity)
        }
    }

    // MARK: - Slide 3: Live Champ Select & Automation

    private var slideLiveAutomation: some View {
        VStack(alignment: .leading, spacing: 12) {
            VStack(alignment: .leading, spacing: 5) {
                Text("Live Champ Select, Mini HUD & Automation")
                    .font(.system(size: 20, weight: .bold))
                    .foregroundStyle(AppTheme.inkPrimary)
                Text("All live features use Riot's official local client API with zero game-memory access or injection.")
                    .font(.system(size: 11.5))
                    .foregroundStyle(AppTheme.inkSecondary)
            }

            VStack(spacing: 10) {
                featureRow(
                    icon: "macwindow.on.rectangle",
                    title: "Zero-Scroll Mini Champ Select HUD",
                    detail: "Click Mini in the top bar for an always-on-top compact grid showing your Champion Cards, Shared Bench, OP.GG Tier & Win Rate, ARAM Balance %, pinned Target Title stars, and 1-click instant swaps."
                )
                featureRow(
                    icon: "person.2.fill",
                    title: "Premade Party Popover & Premade-Only Auto-Honor",
                    detail: "When you queue with friends, the top-right Premade tag lights up (click to inspect your party). After each match, Auto-Honor automatically honors your premades and skips solo games."
                )
                featureRow(
                    icon: "bolt.fill",
                    title: "Auto-Accept, Favorite Auto-Swap & Appear Offline",
                    detail: "Enable Auto-Accept Ready Check, rank your Favorite Champions for automatic bench swaps, or toggle Appear Offline right from the masthead."
                )
            }
            .frame(maxHeight: .infinity, alignment: .top)
        }
    }

    // MARK: - Slide 4: Archive, Squad, Profile & More

    private var slideArchiveSquadProfile: some View {
        VStack(alignment: .leading, spacing: 12) {
            VStack(alignment: .leading, spacing: 5) {
                Text("Archive, Squad League, Profile & Much More")
                    .font(.system(size: 20, weight: .bold))
                    .foregroundStyle(AppTheme.inkPrimary)
                Text("Account management, title tracking, and full match analytics beyond Champ Select.")
                    .font(.system(size: 11.5))
                    .foregroundStyle(AppTheme.inkSecondary)
            }

            LazyVGrid(columns: [GridItem(.flexible(), spacing: 10), GridItem(.flexible(), spacing: 10)], spacing: 10) {
                compactFeatureTile(
                    icon: "waveform.path.ecg",
                    title: "Playstyle DNA & Momentum",
                    detail: "Sync full SGP match history across ARAM, Rift & Arena to inspect your DNA archetype, Session Momentum, Champion Deep-Dive, and Kryptonite matchups."
                )
                compactFeatureTile(
                    icon: "trophy.fill",
                    title: "Private Squad League",
                    detail: "Add friends once (cached locally to save API calls), compare Head-to-Head DNA stats with proportional split bars, and export leaderboards as PNG."
                )
                compactFeatureTile(
                    icon: "person.crop.rectangle.fill",
                    title: "Profile, Tokens & Titles",
                    detail: "Equip or clear Challenge Tokens & Titles, pin a Target Title to track champion progress directly in Hub, and set any skin splash as your League Profile Background."
                )
                compactFeatureTile(
                    icon: "sparkles",
                    title: "Challenges Matrix & More",
                    detail: "Filter missing champion challenges, inspect full Augment descriptions & 2-Augment combos, view 5-patch OP.GG trends & duration win rates, and more."
                )
            }
            .frame(maxHeight: .infinity, alignment: .top)
        }
    }

    // MARK: - Helpers

    private func modeLegendCard(code: String, title: String, accent: Color, bullets: [String]) -> some View {
        VStack(alignment: .leading, spacing: 7) {
            HStack(spacing: 6) {
                Rectangle().fill(accent).frame(width: 4, height: 13)
                Text(code)
                    .font(.system(size: 11, weight: .black, design: .monospaced))
                    .foregroundStyle(accent)
            }
            Text(title)
                .font(.system(size: 12.5, weight: .bold))
                .foregroundStyle(AppTheme.inkPrimary)
            VStack(alignment: .leading, spacing: 4) {
                ForEach(bullets, id: \.self) { b in
                    Text("• \(b)")
                        .font(.system(size: 11))
                        .foregroundStyle(AppTheme.inkSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            Spacer(minLength: 0)
        }
        .padding(11)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .background(AppTheme.panel)
        .overlay(Rectangle().strokeBorder(AppTheme.hairline, lineWidth: 1))
    }

    private func featureRow(icon: String, title: String, detail: String) -> some View {
        HStack(alignment: .top, spacing: 12) {
            Image(systemName: icon)
                .font(.system(size: 13.5, weight: .bold))
                .foregroundStyle(modeAccent)
                .frame(width: 28, height: 28)
                .background(AppTheme.surface)
                .overlay(Rectangle().strokeBorder(AppTheme.hairlineStrong, lineWidth: 1))

            VStack(alignment: .leading, spacing: 3) {
                Text(title)
                    .font(.system(size: 12.5, weight: .bold))
                    .foregroundStyle(AppTheme.inkPrimary)
                Text(detail)
                    .font(.system(size: 11.5))
                    .foregroundStyle(AppTheme.inkSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: 0)
        }
        .padding(11)
        .background(AppTheme.panel)
        .overlay(Rectangle().strokeBorder(AppTheme.hairline, lineWidth: 1))
    }

    private func compactFeatureTile(icon: String, title: String, detail: String) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 8) {
                Image(systemName: icon)
                    .font(.system(size: 12.5, weight: .bold))
                    .foregroundStyle(modeAccent)
                Text(title)
                    .font(.system(size: 12.5, weight: .bold))
                    .foregroundStyle(AppTheme.inkPrimary)
                    .lineLimit(1)
            }
            Text(detail)
                .font(.system(size: 11))
                .foregroundStyle(AppTheme.inkSecondary)
                .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 0)
        }
        .padding(12)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .background(AppTheme.panel)
        .overlay(Rectangle().strokeBorder(AppTheme.hairline, lineWidth: 1))
    }

    private func infoCallout(title: String, body: String) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title)
                .font(.system(size: 10.5, weight: .bold, design: .monospaced))
                .foregroundStyle(modeAccent)
            Text(body)
                .font(.system(size: 11))
                .foregroundStyle(AppTheme.inkSecondary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(11)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(AppTheme.surface)
        .overlay(Rectangle().strokeBorder(AppTheme.hairlineStrong, lineWidth: 1))
    }

    private func swatchMeaning(color: Color, label: String) -> some View {
        HStack(spacing: 5) {
            Rectangle().fill(color).frame(width: 8, height: 10)
            Text(label)
                .font(.system(size: 11, weight: .semibold, design: .monospaced))
                .foregroundStyle(AppTheme.inkPrimary)
        }
    }
}
