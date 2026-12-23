import SwiftUI

/// The first start, and whenever somebody asks for it: choose a look, meet the maps, switch the helpers on, learn the ways around.
public struct OnboardingTutorialView: View {
    @Environment(AppState.self) private var app
    @State private var step: Int
    let onDismiss: () -> Void

    private static let titles = ["Choose your look", "Three maps", "What Prismatic may do for you", "Ways around"]

    public init(onDismiss: @escaping () -> Void) { self.init(step: 0, onDismiss: onDismiss) }

    init(step: Int, onDismiss: @escaping () -> Void) {
        _step = State(initialValue: step)
        self.onDismiss = onDismiss
    }

    public var body: some View {
        let skin = AppTheme.skin, last = Self.titles.count - 1
        let _ = EntranceClock.show("guide\(step)", in: "guide")
        VStack(spacing: 0) {
            HStack(spacing: 13) {
                PrismMark(size: 27)
                Text(Self.titles[step]).font(AppTheme.title(29)).foregroundStyle(AppTheme.inkPrimary).lineLimit(1).minimumScaleFactor(0.6).id(step).transition(skin.reveal)
                Spacer(minLength: 12)
                SkinIconButton(.close, "Close the guide", action: onDismiss)
            }
            .padding(EdgeInsets(top: 16, leading: 24, bottom: 14, trailing: 18))
            SkinRule(.strong)
            ZStack {
                ScrollView {
                    page.padding(EdgeInsets(top: 20, leading: 24, bottom: 22, trailing: 24)).frame(maxWidth: .infinity, alignment: .topLeading)
                }
                .scrollIndicators(.never)
                .id(step)
                .transition(skin.turn)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .clipShape(Rectangle())
            SkinRule()
            HStack(spacing: 12) {
                SkinMeter(Double(step + 1) / Double(last + 1), color: AppTheme.accent, segments: last + 1).frame(width: 128, height: 11)
                Text("\(step + 1) of \(last + 1)").font(AppTheme.font(14)).foregroundStyle(AppTheme.inkSecondary)
                Spacer(minLength: 12)
                if step > 0 { Button("Back") { go(step - 1) }.buttonStyle(EditorialOutlineButtonStyle()) }
                Button(step == last ? "Start" : "Next") { if step == last { onDismiss() } else { go(step + 1) } }
                    .buttonStyle(EditorialPrimaryButtonStyle())
                    .keyboardShortcut(.defaultAction)
            }
            .controlSize(.large)
            .padding(EdgeInsets(top: 13, leading: 24, bottom: 15, trailing: 22))
        }
        .frame(maxWidth: 940, maxHeight: 650)
        .skinPlate(AppTheme.panel)
    }

    private func go(_ next: Int) { withAnimation(AppTheme.skin.turnTiming) { step = next } }

    @ViewBuilder private var page: some View {
        switch step {
        case 0: ThemePicker(minimum: 205, spacing: 20, isCompact: true)
        case 1: maps
        case 2: helpers
        default: ways
        }
    }

    // MARK: Maps

    private var maps: some View {
        let known = app.staticData.championsById
        let faces: [(AppGameMode, Int, String)] = [
            (.aram, 115, "The bench in champion select, augments and pentakills"),
            (.summonersRift, 64, "Lanes, matchups and builds for your role"),
            (.arena, 875, "Places, partners and augments that go together")
        ]
        return VStack(alignment: .leading, spacing: 20) {
            HStack(alignment: .top, spacing: 26) {
                ForEach(Array(faces.enumerated()), id: \.offset) { i, face in
                    VStack(spacing: 12) {
                        ChampCard(champion: known[face.1], top: face.0.displayName == face.0.tabTitle ? "" : face.0.displayName, name: face.0.tabTitle, isLit: app.selectedMode == face.0, seed: i + 2) { app.open(face.0) }
                            .frame(maxWidth: 216)
                        Text(face.2).font(AppTheme.font(15)).foregroundStyle(AppTheme.inkPrimary).multilineTextAlignment(.center).fixedSize(horizontal: false, vertical: true)
                    }
                    .frame(maxWidth: .infinity)
                }
            }
            Text(AppTheme.skin == .inGame ? "Hub, Meta and Archive always show one map. Change it on the minimap in the lower right corner." : "Hub, Meta and Archive always show one map. Change it at the top of the window.")
                .font(AppTheme.font(15.5))
                .foregroundStyle(AppTheme.inkSecondary)
                .frame(maxWidth: .infinity)
        }
    }

    // MARK: Helpers

    private var helpers: some View {
        @Bindable var app = app
        return VStack(alignment: .leading, spacing: 0) {
            SwitchRow("Accept the match", note: "Presses Accept for you when a match is found.", isOn: $app.autoReadyCheckEnabled)
            SkinRule()
            SwitchRow("Swap by itself", note: "In ARAM, takes the highest champion of your swap order as soon as it lies on the bench.", isOn: $app.autoSwapFavoritesEnabled)
            SkinRule()
            SwitchRow("Open the mini panel", note: "A small window above the client with the bench and your best pick.", isOn: $app.autoOpenFloatingChampSelectEnabled)
            SkinRule()
            SwitchRow("Notch island", note: "Queue timer, accept and swap at the top of the screen. Click the notch to open or close it.", isOn: $app.notchDynamicIslandEnabled)
            SkinRule()
            SwitchRow("Honor a premade", note: "Gives your vote to somebody from your party, never to a stranger.", isOn: $app.autoHonorPremadesEnabled)
            Text("Nothing here touches the game itself. All of it can be changed in Settings.").font(AppTheme.font(14)).foregroundStyle(AppTheme.inkSecondary).padding(.top, 14)
        }
    }

    // MARK: Ways around

    private var ways: some View {
        let best = HubFactsStore.shared.facts(app).next?.id ?? 222
        return HStack(alignment: .top, spacing: 34) {
            VStack(alignment: .leading, spacing: 20) {
                way(.search, "Search with ⌘K", "Champions, augments, pages, switches, and any player as Name#Tag.")
                if AppTheme.skin == .inGame {
                    VStack(alignment: .leading, spacing: 9) {
                        way(.house, "Pages are abilities", "Press a key, as you would in a match.")
                        HStack(spacing: 6) { ForEach(HudKeys.pages, id: \.key) { KeyCap($0.key.uppercased()) } }.padding(.leading, 38)
                    }
                }
                way(.crown, "Click a champion", "Every portrait opens that champion: win rate, build, augments and your own games.")
                way(.person, "Click a player", "Look at their matches, or see how often you met.")
                way(.monitor, "The light at the top", "Shows whether the League client runs, and opens its switches.")
                way(.gear, "Settings", "Theme, helpers, swap order and a copy of your archive.")
            }
            .frame(maxWidth: .infinity, alignment: .topLeading)
            ChampCard(champion: app.staticData.championsById[best], top: "Click to open", name: app.championName(best), isLit: true, seed: 4) {
                onDismiss()
                app.openMetaChampionDetail(best)
            }
            .frame(width: 236)
            .padding(.trailing, 8)
        }
    }

    private func way(_ glyph: SkinGlyph.Kind, _ title: String, _ text: String) -> some View {
        HStack(alignment: .top, spacing: 16) {
            SkinGlyph(glyph, size: 22).foregroundStyle(AppTheme.accent).padding(.top, 2)
            VStack(alignment: .leading, spacing: 2) {
                Text(title).font(AppTheme.title(19)).foregroundStyle(AppTheme.inkPrimary)
                Text(text).font(AppTheme.font(15)).foregroundStyle(AppTheme.inkSecondary).fixedSize(horizontal: false, vertical: true)
            }
        }
    }
}
