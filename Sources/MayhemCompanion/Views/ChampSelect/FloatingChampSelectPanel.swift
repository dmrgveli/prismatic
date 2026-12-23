import SwiftUI
import AppKit

/// The small window that stays above the League client during champ select.
@MainActor
public final class FloatingChampSelectController {
    public static let shared = FloatingChampSelectController()

    private var panel: NSPanel?

    private init() {}

    public var isVisible: Bool { panel?.isVisible == true }

    public func show(appState: AppState) {
        if let panel {
            panel.orderFrontRegardless()
            return
        }
        let size = CGSize(width: 420, height: 560), screen = NSScreen.main?.visibleFrame
        let frame = screen.map { NSRect(x: $0.maxX - size.width - 20, y: $0.midY - size.height / 2, width: size.width, height: size.height) } ?? NSRect(origin: NSPoint(x: 120, y: 120), size: size)
        let panel = NSPanel(contentRect: frame, styleMask: [.titled, .closable, .resizable, .utilityWindow, .nonactivatingPanel, .fullSizeContentView], backing: .buffered, defer: false)
        panel.contentView = NSHostingView(rootView: FloatingChampSelectView().environment(appState).environment(\.locale, InterfaceLocale.current))
        panel.title = "Prismatic Mini"
        panel.titlebarAppearsTransparent = true
        panel.titleVisibility = .hidden
        panel.isMovableByWindowBackground = true
        panel.level = .floating
        panel.isFloatingPanel = true
        panel.hidesOnDeactivate = false
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]
        panel.minSize = NSSize(width: 330, height: 380)
        panel.maxSize = NSSize(width: 560, height: 900)
        panel.backgroundColor = NSColor(hex: ThemeState.shared.palette.groundHex)
        panel.isReleasedWhenClosed = false
        panel.orderFrontRegardless()
        self.panel = panel
    }

    /// The window is built again the next time. Its pictures would otherwise stay in memory during the match.
    public func hide() {
        panel?.orderOut(nil)
        panel?.contentView = nil
        panel = nil
    }

    public func toggle(appState: AppState) { isVisible ? hide() : show(appState: appState) }
}

/// Champ select in short: the champion to take, what else lies on the bench, what the team lacks and what is in hand.
public struct FloatingChampSelectView: View {
    @Environment(AppState.self) private var app
    @AppStorage(ChampSelectView.BenchSortMode.storageKey) private var order: ChampSelectView.BenchSortMode = .best

    public init() {}

    public var body: some View {
        let skin = AppTheme.skin
        VStack(spacing: 0) {
            HStack(spacing: 8) {
                PrismMark(size: 17)
                Text(app.champSelectSession == nil ? "Prismatic" : "Champ select").font(AppTheme.label(14.5)).foregroundStyle(AppTheme.inkPrimary).lineLimit(1).minimumScaleFactor(0.8)
                Spacer(minLength: 4)
                if let session = app.champSelectSession {
                    SelectCountdown(session: session) { text, share, isLate in
                        HStack(spacing: 8) {
                            SkinMeter(share, color: isLate ? AppTheme.loss : AppTheme.accent, segments: 8).frame(width: 52, height: 7)
                            Figure(text, size: 19, color: isLate ? AppTheme.loss : AppTheme.inkPrimary).monospacedDigit()
                        }
                        .fixedSize()
                    }
                }
            }
            // The window's own buttons stand on the left.
            .padding(EdgeInsets(top: 7, leading: 66, bottom: 7, trailing: 14))
            .frame(height: 34)
            SkinRule(.strong)
            Group {
                if let session = app.champSelectSession {
                    MiniSelect(facts: SelectFacts.make(app, session, order: order)).transition(skin.reveal)
                } else {
                    waiting.transition(skin.reveal)
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .animation(skin.turnTiming, value: app.champSelectSession == nil)
        }
        .ignoresSafeArea()
        .skinGround()
        .background(PanelGround())
        .environment(\.modeAccent, app.selectedMode.accent)
        .preferredColorScheme(skin.groundScheme)
    }

    private var waiting: some View {
        VStack(spacing: 12) {
            SkinCrest(height: 0.7, color: AppTheme.accent, size: 74)
            Text("Waiting for champ select").font(AppTheme.title(22)).foregroundStyle(AppTheme.inkPrimary)
            Text("Your cards, the bench and the best champion to take will be here. This window stays above the League client.")
                .font(AppTheme.font(14))
                .foregroundStyle(AppTheme.inkSecondary)
                .lineSpacing(2)
                .fixedSize(horizontal: false, vertical: true)
            HStack(spacing: 7) {
                SkinLamp(isOn: app.isConnected, size: 12)
                Text(app.isConnected ? app.clientStatus : "The client is closed").font(AppTheme.font(13.5, .semibold)).foregroundStyle(AppTheme.inkPrimary)
            }
            .padding(.top, 4)
        }
        .multilineTextAlignment(.center)
        .padding(26)
    }
}

private struct MiniSelect: View {
    let facts: SelectFacts
    @Environment(AppState.self) private var app

    var body: some View {
        VStack(spacing: 0) {
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    if let lead = facts.lead {
                        self.lead(lead).id(lead.id).transition(AppTheme.skin.reveal)
                    } else {
                        Text(facts.sentences(app)).font(AppTheme.font(14.5)).foregroundStyle(AppTheme.inkSecondary).padding(.vertical, 24).frame(maxWidth: .infinity)
                    }
                    if !facts.others.isEmpty { bench }
                    if let coverage = facts.coverage { TeamBalance(coverage: coverage, isSmall: true).padding(13).skinPlate(AppTheme.panel) }
                }
                .padding(EdgeInsets(top: 16, leading: 16, bottom: 16, trailing: 16))
                .animation(AppTheme.skin.arrive, value: facts.lead?.id)
            }
            .scrollIndicators(.never)
            SkinRule(.strong)
            hand
        }
    }

    private func lead(_ lead: SelectFacts.Option) -> some View {
        HStack(alignment: .center, spacing: 16) {
            ChampCard(champion: app.staticData.championsById[lead.id], top: "\(lead.value)\(lead.pick.games > 0 ? " won" : "")", name: app.championName(lead.id), note: lead.note, color: lead.color, isLit: true, seed: 5) { openBuild(lead.id) }
                .frame(width: 138)
            VStack(alignment: .leading, spacing: 9) {
                Text(facts.headline(app)).font(AppTheme.title(21)).foregroundStyle(AppTheme.inkPrimary).lineLimit(3).minimumScaleFactor(0.8)
                Text(facts.sentences(app)).font(AppTheme.font(13.5)).foregroundStyle(AppTheme.inkSecondary).lineLimit(5).minimumScaleFactor(0.85)
                if lead.isTitle { EditorialTag("Counts for \(app.targetTitleName)", color: AppTheme.accent) }
                if facts.canSwap {
                    Button(app.swapInFlightChampionId != nil ? "Swapping" : "Take it") { Task { await app.benchSwap(championId: lead.id) } }
                        .buttonStyle(EditorialPrimaryButtonStyle())
                        .disabled(app.swapInFlightChampionId != nil)
                    KeepButton(facts: facts)
                } else {
                    Button("Build and runes") { openBuild(lead.id) }.buttonStyle(EditorialOutlineButtonStyle())
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding(.top, AppTheme.skin == .mayhem ? 12 : 4)
    }

    private var bench: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(facts.canSwap ? (facts.isCardPhase ? "Your cards and the bench" : "Also on the bench") : "Also good for you").font(AppTheme.font(13.5)).foregroundStyle(AppTheme.inkSecondary).padding(.leading, 6)
            EvenGrid(minimum: 158, spacing: 4) {
                ForEach(facts.others.prefix(12)) { option in
                    SelectButton(option: option, canSwap: facts.canSwap) {
                        HStack(spacing: 9) {
                            ChampionAvatarView(champion: app.staticData.championsById[option.id], size: 40, borderColor: option.fix != nil || option.isTitle ? AppTheme.accent : nil)
                            VStack(alignment: .leading, spacing: 0) {
                                Text(app.championName(option.id)).font(AppTheme.title(15.5)).foregroundStyle(AppTheme.inkPrimary)
                                HStack(alignment: .firstTextBaseline, spacing: 6) {
                                    Text(option.value).font(AppTheme.font(14, .semibold)).foregroundStyle(option.color)
                                    Text(option.isCard ? "your card" : option.note).font(AppTheme.font(12.5)).foregroundStyle(AppTheme.inkSecondary)
                                }
                            }
                            .lineLimit(1)
                            .minimumScaleFactor(0.7)
                            Spacer(minLength: 0)
                        }
                        .padding(5)
                    }
                }
            }
        }
        .padding(9)
        .skinPlate(AppTheme.panel)
    }

    /// What you hold, always in the same place.
    private var hand: some View {
        HStack(spacing: 11) {
            if let held = facts.held {
                ChampionAvatarView(champion: app.staticData.championsById[held.id], size: 42, borderColor: AppTheme.accent)
                VStack(alignment: .leading, spacing: 0) {
                    Text(facts.heldCaption).font(AppTheme.font(12.5)).foregroundStyle(AppTheme.inkSecondary)
                    Text(app.championName(held.id)).font(AppTheme.title(18)).foregroundStyle(AppTheme.inkPrimary)
                }
                .lineLimit(1)
                Text(held.value).font(AppTheme.font(15, .semibold)).foregroundStyle(held.color).help(held.note)
                Spacer(minLength: 4)
                Button("Build") { openBuild(held.id) }.buttonStyle(EditorialOutlineButtonStyle())
            } else {
                Text("Nothing in your hand yet").font(AppTheme.font(14)).foregroundStyle(AppTheme.inkSecondary)
                Spacer(minLength: 0)
            }
        }
        .padding(.horizontal, 16)
        .frame(height: 62)
    }

    private func openBuild(_ id: Int) {
        app.isShowingPlayerLookup = false
        app.openMetaChampionDetail(id)
        AppDelegate.focusMainWindow()
    }
}

/// Keeps the window behind the ground in the skin's colour.
private struct PanelGround: NSViewRepresentable {
    var ground = ThemeState.shared.palette.groundHex

    func makeNSView(context: Context) -> NSView { NSView() }

    func updateNSView(_ view: NSView, context: Context) {
        let ground = ground
        DispatchQueue.main.async { view.window?.backgroundColor = NSColor(hex: ground) }
    }
}
