import SwiftUI

/// A hub: the composed first screen, then the details on the skin's own plates below it.
struct HubPage<Below: View>: View {
    @ViewBuilder let below: () -> Below
    @Environment(AppState.self) private var app
    @Environment(\.pageMode) private var mode

    var body: some View {
        if AppTheme.skin.realm != nil { RealmPage { HubStage(facts: HubFactsStore.shared.facts(app, mode), room: $0) } below: { below() } } else { page }
    }

    private var page: some View {
        GeometryReader { geo in
            ScrollView {
                VStack(spacing: 0) {
                    HubStage(facts: HubFactsStore.shared.facts(app, mode), room: CGSize(width: geo.size.width, height: min(geo.size.height, HubStage.tallest)))
                    VStack(alignment: .leading, spacing: 22) { below() }
                        .padding(EdgeInsets(top: HubStage.detailsTop, leading: 24, bottom: 28, trailing: 24))
                }
            }
            .scrollIndicators(.never)
        }
    }
}

/// The first screen of a map: what happened, what is next, and how it has been going, composed the way the skin would compose it.
struct HubStage: View {
    let facts: HubFacts
    /// The visible part of the page.
    let room: CGSize

    static let wideFrom: CGFloat = 980
    /// On a tall screen the composition stops growing and the details come into view.
    static let tallest: CGFloat = 1000
    /// A narrow window shows the whole of champ select and of a match without scrolling, down to this height.
    static let lowest: CGFloat = 440
    /// In the match screen the details start out of sight behind the console.
    @MainActor static var detailsTop: CGFloat { AppTheme.skin == .inGame ? HudBench.height + 14 : 20 }

    var body: some View {
        switch AppTheme.skin {
        case .stainedGlass: GlassHub(facts: facts, room: room)
        case .arcana: ArcanaHub(facts: facts, room: room)
        case .bountyBoard: BountyHub(facts: facts, room: room)
        case .inGame: HudHub(facts: facts, room: room)
        case .mayhem: MayhemHub(facts: facts, room: room)
        case .roster: RosterHub(facts: facts, room: room)
        case .ionia: IoniaHub(facts: facts, room: room)
        case .piltover: PiltoverHub(facts: facts, room: room)
        case .shadowIsles: IslesHub(facts: facts, room: room)
        case .starGuardian: StarHub(facts: facts, room: room)
        case .freljord: FreljordHub(facts: facts, room: room)
        }
    }
}

// MARK: - Shared behaviour

/// Opens a champion's page. The label brings the look, the skin brings the touch.
struct HubLink<Label: View>: View {
    let champion: Int
    /// Says more than "Open Samira" where the picture alone is not enough.
    var tip: String?
    /// The part of the label that can be clicked.
    var shape = AnyShape(Rectangle())
    @ViewBuilder let label: () -> Label
    @Environment(AppState.self) private var app
    @State private var isHovered = false

    var body: some View {
        Button { app.openMetaChampionDetail(champion) } label: { label().contentShape(shape) }
            .buttonStyle(.plain)
            .contentShape(shape)
            .skinHover(isHovered)
            .onHover { isHovered = $0 }
            .help(tip ?? "Open \(app.championName(champion))")
            .accessibilityLabel(tip ?? app.championName(champion))
    }
}

/// Opens a part of the archive.
struct HubDoor<Label: View>: View {
    enum Target { case matches, rank, augments }
    let target: Target
    @ViewBuilder let label: () -> Label
    @Environment(AppState.self) private var app
    @State private var isHovered = false

    var body: some View {
        Button {
            switch target {
            case .matches: break
            case .rank: if app.selectedMode == .aram { app.requestedArchiveSubTab = "RANKED" }
            case .augments: if app.selectedMode == .aram { app.requestedArchiveSubTab = "BY AUGMENT" }
            }
            app.open(.archive)
        } label: { label().contentShape(Rectangle()) }
            .buttonStyle(.plain)
            .skinHover(isHovered)
            .onHover { isHovered = $0 }
            .help(target == .matches ? "Open your matches" : (target == .rank ? "Open your rank" : "Open your augments"))
    }
}

extension AppState {
    func championName(_ id: Int) -> String { staticData.championsById[id]?.name ?? "Unknown" }

    /// "Samira, 10/5/20, won"
    func gameLine(_ game: HubFacts.Game) -> String { "\(championName(game.championId)), \(game.line), \(game.placement > 0 ? HubFacts.ordinal(game.placement) : (game.win ? "won" : "lost"))" }
}

/// Runs a number from nought to one once, when the view appears. Compositions hang their opening animation on it.
struct OpeningClock: ViewModifier {
    @Binding var progress: CGFloat
    let animation: Animation
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.skinIsStill) private var isStill

    func body(content: Content) -> some View {
        content.onAppear {
            guard !reduceMotion, !isStill else { progress = 1; return }
            progress = 0
            withAnimation(animation) { progress = 1 }
        }
    }
}

/// A Canvas that is redrawn while one number animates.
struct ProgressCanvas: View, Animatable {
    nonisolated var progress: CGFloat
    let draw: (inout GraphicsContext, CGSize, CGFloat) -> Void
    nonisolated var animatableData: CGFloat {
        get { progress }
        set { progress = newValue }
    }

    init(_ progress: CGFloat, draw: @escaping (inout GraphicsContext, CGSize, CGFloat) -> Void) {
        self.progress = progress
        self.draw = draw
    }

    var body: some View {
        let progress = progress, draw = draw
        Canvas { context, size in draw(&context, size, progress) }
            .allowsHitTesting(false)
            .accessibilityHidden(true)
    }
}

/// Brings one of many things in, each a moment after the one before.
struct StaggerIn: ViewModifier, Animatable {
    nonisolated var progress: CGFloat
    /// Its turn, from nought to one.
    let order: CGFloat
    var offset: CGSize = .zero
    var degrees: Double = 0
    var scale: CGFloat = 1
    /// Share of the whole time one of them takes.
    var share: CGFloat = 0.34
    var anchor: UnitPoint = .center
    nonisolated var animatableData: CGFloat {
        get { progress }
        set { progress = newValue }
    }

    func body(content: Content) -> some View {
        let t = min(1, max(0, (progress - order * (1 - share)) / share)), left = pow(1 - t, 3)
        content
            .scaleEffect(1 + (scale - 1) * left, anchor: anchor)
            .rotationEffect(.degrees(degrees * Double(left)), anchor: anchor)
            .offset(x: offset.width * left, y: offset.height * left)
            .opacity(t > 0 ? Double(min(1, t * 4)) : 0)
    }
}

// MARK: - Lettering

/// One line of wood type set to the full measure, the way a printer fills a bill: every line as wide as the paper.
struct PosterLine: View {
    let text: String
    var role: SkinTextRole = .display
    /// Height of the capitals.
    let height: CGFloat
    var color: Color = BountyCraft.ink
    /// How much wider than drawn a letter may get before the line is centred instead.
    var stretch: CGFloat = 1.75
    var alignment: HorizontalAlignment = .center

    var body: some View {
        Canvas { context, size in
            let font = SkinType.ctFont(role, 100), line = context.resolve(Text(text).font(Font(font)).foregroundStyle(color))
            let natural = line.measure(in: CGSize(width: 20_000, height: 20_000)), caps = CTFontGetCapHeight(font), baseline = line.firstBaseline(in: natural)
            guard natural.width > 1, caps > 1 else { return }
            var ky = height / caps
            let kx = min(ky * stretch, size.width / natural.width)
            // Too many letters for the measure: a smaller size, not needles.
            ky = min(ky, kx / 0.60)
            let slack = size.width - natural.width * kx, x = alignment == .leading ? 0 : (alignment == .trailing ? slack : slack / 2)
            func set(_ c: inout GraphicsContext) {
                c.translateBy(x: x, y: size.height * 0.86 - baseline * ky)
                c.scaleBy(x: kx, y: ky)
                c.draw(line, in: CGRect(origin: .zero, size: natural))
            }
            context.drawLayer { layer in layer.opacity = 0.80; set(&layer) }
            context.worn(.stamp, in: CGRect(origin: .zero, size: size)) { set(&$0) }
        }
        .frame(height: height / 0.80)
        .accessibilityElement()
        .accessibilityLabel(text)
        .accessibilityAddTraits(.isStaticText)
    }
}

/// Turns a card over around its long axis. Nought shows the back, one the face.
struct FlipCard<Face: View, Back: View>: View, Animatable {
    nonisolated var turn: CGFloat
    let face: Face
    let back: Back
    nonisolated var animatableData: CGFloat {
        get { turn }
        set { turn = newValue }
    }

    init(_ turn: CGFloat, @ViewBuilder face: () -> Face, @ViewBuilder back: () -> Back) {
        self.turn = turn
        self.face = face()
        self.back = back()
    }

    var body: some View {
        let angle = Double(180 * (1 - turn))
        ZStack {
            face.opacity(angle > 90 ? 0 : 1)
            if angle > 90 { back.rotation3DEffect(.degrees(180), axis: (x: 0, y: 1, z: 0)) }
        }
        .rotation3DEffect(.degrees(angle), axis: (x: 0, y: 1, z: 0), perspective: 0.35)
    }
}

/// Heads the details of a hub: what follows, and the button that fetches new matches.
struct SyncLine: View {
    let title: String
    @Environment(AppState.self) private var app

    var body: some View {
        HStack(alignment: .center, spacing: 14) {
            SkinHeading(title, size: 18)
            Spacer(minLength: 0)
            Button(app.isSyncingHistory ? "Fetching matches" : "Fetch new matches") { Task { await app.syncHistoryFromClient() } }
                .buttonStyle(EditorialOutlineButtonStyle())
                .disabled(!app.isConnected || app.isSyncingHistory || app.isInspectingOtherPlayer)
                .help(app.isConnected ? "Reads your match history from the League client" : "Start the League client first")
        }
    }
}
