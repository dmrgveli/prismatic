import InkEngine
import SwiftUI

/// The first page of a region. It is measured in the window, not in the page, so that figures can stand behind the menu
/// and on the ground that is painted there.
struct RealmScene<Content: View>: View {
    let room: CGSize
    @ViewBuilder let content: (RealmWorld, RealmPlan) -> Content
    @Environment(\.realmPlan) private var plan

    var body: some View {
        let plan = plan ?? RealmPlan(AppTheme.skin.realm ?? .ionia, room), world = RealmWorld(plan.window, plan.realm)
        ZStack(alignment: .topLeading) { content(world, plan) }
            .frame(width: plan.window.width, height: plan.window.height, alignment: .topLeading)
            .offset(x: -plan.stage.minX, y: -plan.stage.minY)
            .frame(width: room.width, height: room.height, alignment: .topLeading)
    }
}

/// The page around a scene: details follow below it. While the scene fills the window nothing is cut off at the menu;
/// once the page is moved, it fades out below it.
struct RealmPage<Scene: View, Below: View>: View {
    @ViewBuilder let scene: (CGSize) -> Scene
    @ViewBuilder let below: () -> Below
    @Environment(\.realmPlan) private var plan
    @State private var isMoved = false

    var body: some View {
        GeometryReader { geo in
            let insets = plan?.insets ?? EdgeInsets()
            ScrollView {
                VStack(spacing: 0) {
                    scene(geo.size)
                        .onGeometryChange(for: Bool.self) { $0.frame(in: .named("realm-hub")).minY < -3 } action: { moved in withAnimation(.easeOut(duration: 0.2)) { isMoved = moved } }
                    VStack(alignment: .leading, spacing: 22) { below() }
                        .padding(EdgeInsets(top: 26, leading: 24, bottom: 34, trailing: 24))
                }
            }
            .scrollIndicators(.never)
            .scrollClipDisabled()
            .coordinateSpace(.named("realm-hub"))
            .mask {
                ZStack {
                    // Up and to the sides the scene may go under the menu. Below it the details begin.
                    Rectangle().padding(EdgeInsets(top: -insets.top, leading: -insets.leading, bottom: 0, trailing: -insets.trailing)).opacity(isMoved ? 0 : 1)
                    VStack(spacing: 0) {
                        LinearGradient(colors: [.clear, .black], startPoint: .top, endPoint: .bottom).frame(height: 16)
                        Rectangle()
                        LinearGradient(colors: [.black, insets.bottom > 0 ? .clear : .black], startPoint: .top, endPoint: .bottom).frame(height: 12)
                    }
                }
            }
        }
    }
}

extension View {
    /// Puts the view into a box of the composition, measured from the top left.
    func inBox(_ r: CGRect, alignment: Alignment = .center) -> some View { frame(width: max(1, r.width), height: max(1, r.height), alignment: alignment).position(x: r.midX, y: r.midY) }

    /// Puts the upper left corner at a point and lets the view be as large as it wants, up to a width.
    func from(_ x: CGFloat, _ y: CGFloat, width: CGFloat, alignment: Alignment = .topLeading) -> some View {
        frame(width: max(1, width), alignment: alignment).fixedSize(horizontal: false, vertical: true).offset(x: x, y: y)
    }
}

extension CGRect {
    /// A box given in shares of the page.
    init(_ size: CGSize, x: CGFloat, y: CGFloat, w: CGFloat, h: CGFloat) { self.init(x: size.width * x, y: size.height * y, width: size.width * w, height: size.height * h) }
}

/// A name set as large as the space allows.
struct RealmName: View {
    let text: String
    let size: CGFloat
    let width: CGFloat
    var color: Color = AppTheme.inkPrimary
    var alignment: Alignment = .leading

    /// The size at which the name fits into the width.
    static func fitting(_ text: String, _ size: CGFloat, _ width: CGFloat) -> CGFloat {
        let wide = measure(text, size)
        return wide <= width ? size : size * width / wide
    }

    static func measure(_ text: String, _ size: CGFloat) -> CGFloat {
        let line = CTLineCreateWithAttributedString(NSAttributedString(string: text, attributes: [.font: SkinType.ctFont(.display, size)]))
        return CGFloat(CTLineGetTypographicBounds(line, nil, nil, nil))
    }

    var body: some View {
        Text(text).font(AppTheme.title(Self.fitting(text, size, max(40, width)))).foregroundStyle(color).lineLimit(1).fixedSize().frame(width: width, alignment: alignment)
    }
}

/// What a hub says in words. Nobody is called he or she.
struct HubWords {
    let facts: HubFacts
    let app: AppState

    @MainActor init(_ facts: HubFacts, _ app: AppState) {
        self.facts = facts
        self.app = app
    }

    @MainActor var next: String { facts.next.map { app.championName($0.id) } ?? "Prismatic" }
    @MainActor var last: String { facts.last.map { app.championName($0.game.championId) } ?? "" }

    /// "68.5% won, 37 of 54 games, 13 pentakills."
    var record: String {
        guard let next = facts.next else { return "Your matches show up here after the first game." }
        guard next.games > 0 else { return "No games with this champion yet." }
        return "\(next.percent) won, \(next.record)" + (next.pentaLine.map { ", \($0)" } ?? "") + "."
    }

    /// The same in two lines that belong together: "68.5% won, 37 of 54 games" and "13 pentakills. First in your auto-swap."
    var lines: [String] {
        guard let next = facts.next, next.games > 0 else { return [record, reason].filter { !$0.isEmpty } }
        return ["\(next.percent) won, \(next.wins) of \(next.games) \(next.games == 1 ? "game" : "games")", [next.pentaLine.map { $0 + "." }, reason.isEmpty ? nil : reason].compactMap { $0 }.joined(separator: " ")].filter { !$0.isEmpty }
    }

    /// "First in your auto-swap."
    var reason: String { facts.next.map { $0.games == 0 && $0.swapRank == nil ? "" : $0.reason + "." } ?? "" }

    var today: String { "\(facts.todayGames) today" }
    /// "2 won, 1 lost" once there is something to say.
    var todayScore: String { facts.todayGames == 0 ? facts.advice : "\(facts.todayWins) won, \(facts.todayLosses) lost. \(facts.advice)." }
    var rank: String { facts.standing?.name ?? "No rank yet" }
    var rankLine: String { facts.standing.map { "\($0.points), \($0.next)" } ?? (facts.mode == .summonersRift ? "Play your placements" : "It starts with your first match") }

    /// "Defeat, 22 minutes"
    var result: String { facts.last.map { "\($0.result), \($0.time)" } ?? "" }
    var score: String { facts.last.map { "\($0.score), \($0.damage.formatted()) damage" } ?? "" }
}

/// Opens the match behind one of the small figures: a poro, a crane, a star, a face on the contact sheet.
struct GameButton<Label: View>: View {
    let game: HubFacts.Game
    /// The part of the label that can be clicked.
    var shape = AnyShape(Rectangle())
    @ViewBuilder let label: (Bool) -> Label
    @Environment(AppState.self) private var app
    @State private var isHovered = false

    var body: some View {
        Button { app.openedMatch = app.activeArchiveMatches.first { $0.gameId == game.id } } label: { label(isHovered).contentShape(shape) }
            .buttonStyle(.plain)
            .contentShape(shape)
            .onHover { isHovered = $0 }
            .help(app.gameLine(game))
            .accessibilityLabel(app.gameLine(game))
    }
}

/// A champion that stands free can be clicked where it is, not in a box around it: beside it lie cranes, poros and rays with matches of their own.
struct FigureLink: View {
    let champion: Int
    let stand: FigureStand

    var body: some View { HubLink(champion: champion, shape: AnyShape(Silhouette(stand: stand))) { Color.clear }.inBox(stand.body) }

    /// The rough outline of the figure, row by row, inside its own box.
    private struct Silhouette: Shape {
        let stand: FigureStand
        func path(in r: CGRect) -> Path {
            let step = FigureShape.splash.height / CGFloat(FigureOutline.rowCount) * stand.scale, body = stand.body
            var path = Path()
            for i in stand.shape.outline.rows.indices {
                let y = stand.origin.y + CGFloat(i) * step
                if let row = stand.reach(y + 0.5, y + step - 0.5) { path.addRect(CGRect(x: row.lowerBound - body.minX, y: y - body.minY, width: row.upperBound - row.lowerBound, height: step)) }
            }
            return path
        }
    }
}

/// Three names with their numbers: the best augments, or the best roles on the Rift.
struct RealmRewards: View {
    let facts: HubFacts
    var size: CGFloat = 14.5
    var hasTitle = true
    var gap: CGFloat = 5

    var body: some View {
        HubDoor(target: .augments) {
            VStack(alignment: .leading, spacing: gap) {
                if hasTitle || facts.rewards.isEmpty { Text(facts.rewardsTitle).font(AppTheme.label(size + 2)).lineLimit(1).minimumScaleFactor(0.7) }
                if facts.rewards.isEmpty { Text("They show up after a few games.").font(AppTheme.font(size)) }
                ForEach(facts.rewards) { reward in
                    HStack(spacing: 8) {
                        Text(reward.name).font(AppTheme.font(size)).lineLimit(1).minimumScaleFactor(0.65)
                        Spacer(minLength: 4)
                        Text(reward.value).font(AppTheme.font(size, .semibold)).fixedSize()
                    }
                }
            }
            .foregroundStyle(AppTheme.inkPrimary)
        }
    }
}
