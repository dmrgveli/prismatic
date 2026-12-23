import SwiftUI

// MARK: - Room

private struct PageWidthKey: EnvironmentKey { static let defaultValue: CGFloat = 1180 }

extension EnvironmentValues {
    /// How wide the page is, so rows know how many columns they can show.
    var pageWidth: CGFloat {
        get { self[PageWidthKey.self] }
        set { self[PageWidthKey.self] = newValue }
    }
}

extension AppTheme {
    /// A place in a ranking. The cards count in Roman numerals.
    static func place(_ n: Int) -> String {
        guard skin == .arcana, (1...89).contains(n) else { return "\(n)" }
        var rest = n, out = ""
        for (value, sign) in [(50, "L"), (40, "XL"), (10, "X"), (9, "IX"), (5, "V"), (4, "IV"), (1, "I")] {
            while rest >= value { out += sign; rest -= value }
        }
        return out
    }
}

// MARK: - Rows

/// One figure in a row. Rows of the same list use the same widths, so the figures stand under each other.
struct RowCell {
    var value: String
    var note = ""
    var color: Color = AppTheme.inkPrimary
    var width: CGFloat = 104

    init(_ value: String, _ note: String = "", _ color: Color = AppTheme.inkPrimary, width: CGFloat = 104) {
        self.value = value
        self.note = note
        self.color = color
        self.width = width
    }
}

/// Who or what a row is about.
enum RowFace {
    case champion(ChampionSummary?, Color?)
    case badge(URL?, Color)
    case item(URL?)
    case glyph(SkinGlyph.Kind)
    /// The crest of a rank, by the name the client uses for it.
    case rank(String?)
    case none
}

/// One line of a list: who it is about, a few words, and figures in columns. Opens a drawer when there is more to tell.
struct ListRow<Drawer: View>: View {
    var place: Int?
    var face: RowFace = .none
    let title: String
    /// The title is a player's name and offers what can be done with a player.
    var isPerson = false
    var tags: [(text: String, color: Color)] = []
    var note = ""
    var cells: [RowCell] = []
    /// Small pictures before the figures, such as the augments of a match.
    var badges: [(url: URL?, color: Color, name: String)] = []
    /// Champions before the figures.
    var faces: [Int] = []
    var mark: Color?
    /// How far something has come, drawn between the words and the figures.
    var meter: (share: Double, color: Color)?
    /// Nil when the row has no drawer.
    var isOpen: Bool?
    var isLit = false
    /// Room the page takes away from the row, next to a side list for example.
    var inset: CGFloat = 0
    var action: (() -> Void)?
    @ViewBuilder let drawer: () -> Drawer
    @Environment(\.pageWidth) private var pageWidth
    @Environment(AppState.self) private var app
    @State private var isHovered = false
    @State private var showsArt = false

    private var hasMeter: Bool { meter != nil && pageWidth - inset > 780 }

    /// Figures move apart on a wide page. Rows of one list get the same answer, whatever they show.
    private func spread(_ cells: [RowCell]) -> CGFloat {
        let sum = cells.reduce(0) { $0 + $1.width + 14 }, room = pageWidth - inset - 560 - (hasMeter ? 220 : 0) - sum
        return sum > 0 ? min(1.7, max(1, 1 + room / sum * 0.6)) : 1
    }

    private var shown: [RowCell] {
        var room = pageWidth - inset - 400, out: [RowCell] = []
        for cell in cells {
            room -= cell.width + 14
            if room < 0, !out.isEmpty { break }
            out.append(cell)
        }
        return out
    }

    var body: some View {
        VStack(spacing: 0) {
            if let action {
                Button(action: action) { line }
                    .buttonStyle(PressStyle())
                    .accessibilityHint(isOpen == nil ? "" : (isOpen == true ? "Closes the details" : "Opens the details"))
            } else {
                line
            }
            if isOpen == true { drawer().skinDrawer().transition(AppTheme.skin.reveal) }
        }
        .overlay(alignment: .bottom) { SkinRule() }
    }

    private var line: some View {
        let on = isOpen == true || isLit, shown = shown, spread = spread(shown)
        return HStack(spacing: 13) {
            if let mark { SkinMark(mark, height: 40) }
            if let place {
                Text(AppTheme.place(place)).font(AppTheme.number(20)).foregroundStyle(place <= 3 ? AppTheme.accent : AppTheme.inkSecondary).lineLimit(1).minimumScaleFactor(0.5).frame(width: 40, alignment: .trailing)
            }
            picture
            VStack(alignment: .leading, spacing: 2) {
                HStack(spacing: 9) {
                    if isPerson {
                        PlayerNameActionMenu(title, font: AppTheme.name(19, title), color: isHovered ? AppTheme.accent : AppTheme.inkPrimary)
                    } else {
                        Text(title).font(AppTheme.name(19, title)).foregroundStyle(on || (isHovered && action != nil) ? AppTheme.accent : AppTheme.inkPrimary).lineLimit(1).minimumScaleFactor(0.7).layoutPriority(1)
                    }
                    ForEach(Array(tags.enumerated()), id: \.offset) { _, tag in EditorialTag(tag.text, color: tag.color).fixedSize() }
                }
                if !note.isEmpty { Text(note).font(AppTheme.font(13.5)).foregroundStyle(AppTheme.inkSecondary).lineLimit(1).truncationMode(.tail) }
            }
            .frame(minWidth: 150, alignment: .leading)
            .layoutPriority(1)
            Color.clear.frame(maxWidth: .infinity).frame(height: 46).overlay { art }
            if hasMeter, let meter { SkinMeter(meter.share, color: meter.color, segments: 16).frame(width: 200, height: 9) }
            if pageWidth - inset > 900 {
                if !badges.isEmpty {
                    HStack(spacing: 5) { ForEach(Array(badges.enumerated()), id: \.offset) { _, badge in SkinBadge(url: badge.url, size: 29, color: badge.color).help(badge.name) } }
                }
                if !faces.isEmpty {
                    HStack(spacing: 5) { ForEach(faces, id: \.self) { ChampionAvatarView(champion: app.staticData.championsById[$0], size: 30).help(app.championName($0)) } }
                }
            }
            HStack(spacing: 14) {
                ForEach(Array(shown.enumerated()), id: \.offset) { _, cell in
                    VStack(alignment: .trailing, spacing: 1) {
                        Text(cell.value).font(AppTheme.font(16.5, .semibold)).foregroundStyle(cell.color).lineLimit(1).minimumScaleFactor(0.7)
                        if !cell.note.isEmpty { Text(cell.note).font(AppTheme.font(12.5)).foregroundStyle(AppTheme.inkSecondary).lineLimit(1).minimumScaleFactor(0.75) }
                    }
                    .frame(width: cell.width * spread, alignment: .trailing)
                }
            }
            if let isOpen {
                SkinGlyph(.down, size: 12).foregroundStyle(isOpen || isHovered ? AppTheme.accent : AppTheme.inkSecondary).rotationEffect(.degrees(isOpen ? 180 : 0)).frame(width: 16)
            }
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 8)
        .background { Rectangle().fill(AppTheme.surfaceHover.opacity(on ? 0.75 : (isHovered && action != nil ? 0.4 : 0))) }
        .contentShape(Rectangle())
        .onHover { inside in
            withAnimation(AppTheme.skin.touch) { isHovered = inside }
            if !inside { withAnimation(AppTheme.skin.touch) { showsArt = false } }
        }
        .task(id: isHovered) {
            guard isHovered, case .champion(let champion, _) = face, champion != nil else { return }
            try? await Task.sleep(for: .milliseconds(140))
            if !Task.isCancelled { withAnimation(AppTheme.skin.arrive) { showsArt = true } }
        }
    }

    @ViewBuilder private var picture: some View {
        switch face {
        case .champion(let champion, let color): ChampionAvatarView(champion: champion, size: 44, borderColor: color)
        case .badge(let url, let color): SkinBadge(url: url, size: 42, color: color)
        case .item(let url): SkinBadge(url: url, size: 42, isLineArt: false)
        case .glyph(let kind): SkinGlyph(kind, size: 20).foregroundStyle(AppTheme.accent).frame(width: 40, height: 40)
        case .rank(let level): ChallengeCrest(level: level, size: 46)
        case .none: EmptyView()
        }
    }

    /// The champion looks out of the empty middle of the row while the pointer is on it.
    @ViewBuilder private var art: some View {
        if showsArt, case .champion(let champion, _) = face, let champion {
            GeometryReader { geo in
                if geo.size.width > 110 {
                    SkinArt(champion: champion, framing: .scene)
                        .frame(width: geo.size.width, height: 60)
                        .mask { LinearGradient(stops: [.init(color: .clear, location: 0), .init(color: .black, location: 0.3), .init(color: .black, location: 0.7), .init(color: .clear, location: 1)], startPoint: .leading, endPoint: .trailing) }
                        .position(x: geo.size.width / 2, y: geo.size.height / 2)
                }
            }
            .transition(.opacity.combined(with: .move(edge: .trailing)))
            .allowsHitTesting(false)
            .accessibilityHidden(true)
        }
    }
}

extension ListRow where Drawer == EmptyView {
    init(place: Int? = nil, face: RowFace = .none, title: String, isPerson: Bool = false, tags: [(text: String, color: Color)] = [], note: String = "", cells: [RowCell] = [], badges: [(url: URL?, color: Color, name: String)] = [], faces: [Int] = [], mark: Color? = nil, meter: (share: Double, color: Color)? = nil, isLit: Bool = false, inset: CGFloat = 0, action: (() -> Void)? = nil) {
        self.init(place: place, face: face, title: title, isPerson: isPerson, tags: tags, note: note, cells: cells, badges: badges, faces: faces, mark: mark, meter: meter, isOpen: nil, isLit: isLit, inset: inset, action: action) { EmptyView() }
    }
}

/// The sheet a list is written on.
struct ListSheet<Content: View>: View {
    @ViewBuilder let content: () -> Content
    var body: some View {
        LazyVStack(spacing: 0) { content() }.padding(.vertical, 5).padding(.horizontal, 4).skinPlate(AppTheme.panel, clips: false, isLong: true)
    }
}

/// Nothing fits what was asked for.
struct NothingFound: View {
    let title: String
    let hint: String
    var action: (String, () -> Void)?

    var body: some View {
        VStack(spacing: 9) {
            SkinGlyph(.search, size: 24).foregroundStyle(AppTheme.inkSecondary)
            SkinHeading(title, size: 18)
            Text(hint).font(AppTheme.font(14)).foregroundStyle(AppTheme.inkSecondary).multilineTextAlignment(.center)
            if let action { Button(action.0) { withAnimation(AppTheme.skin.arrive) { action.1() } }.buttonStyle(EditorialOutlineButtonStyle()).padding(.top, 4) }
        }
        .padding(36)
        .frame(maxWidth: .infinity)
    }
}

// MARK: - Records

/// A best or worst of something, with whoever it happened to.
struct RecordCard: View {
    let title: String
    let value: String
    var note = ""
    var champion: ChampionSummary?
    var badge: (url: URL?, color: Color)?
    var color: Color = AppTheme.inkPrimary
    @State private var isHovered = false

    var body: some View {
        HStack(spacing: 13) {
            if let champion {
                SkinArt(champion: champion, framing: .bust).cardEdge(AppTheme.accent).frame(width: 78, height: 72)
            } else if let badge {
                SkinBadge(url: badge.url, size: 54, color: badge.color).frame(width: 60)
            }
            VStack(alignment: .leading, spacing: 2) {
                Text(title).font(AppTheme.font(13)).foregroundStyle(AppTheme.inkSecondary).lineLimit(1).minimumScaleFactor(0.8)
                Text(value).font(AppTheme.name(20, value)).foregroundStyle(color).lineLimit(2).minimumScaleFactor(0.6)
                if !note.isEmpty { Text(note).font(AppTheme.font(13)).foregroundStyle(AppTheme.inkSecondary).lineLimit(1).minimumScaleFactor(0.75) }
            }
            Spacer(minLength: 0)
        }
        .padding(12)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
        .skinPlate(AppTheme.panel)
        .skinHover(isHovered)
        .onHover { isHovered = $0 }
        .accessibilityElement(children: .combine)
    }
}

/// A small figure with its name, for the details inside drawers and cards.
struct SmallFigure: View {
    let label: String
    let value: String
    var color: Color = AppTheme.inkPrimary

    init(_ label: String, _ value: String, _ color: Color = AppTheme.inkPrimary) {
        self.label = label
        self.value = value
        self.color = color
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 1) {
            Text(AppTheme.sentenceCase(label)).font(AppTheme.font(12.5)).foregroundStyle(AppTheme.inkSecondary).lineLimit(1).minimumScaleFactor(0.8)
            Text(value).font(AppTheme.font(16, .semibold)).foregroundStyle(color).lineLimit(1).minimumScaleFactor(0.65)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .combine)
    }
}

/// A line inside a card: what it is, then its figure at the end.
struct PlainLine: View {
    var champion: ChampionSummary?
    var badge: (url: URL?, color: Color)?
    let title: String
    let value: String
    var note = ""
    var color: Color = AppTheme.inkPrimary

    var body: some View {
        HStack(spacing: 10) {
            if let champion { ChampionAvatarView(champion: champion, size: 28) }
            if let badge { SkinBadge(url: badge.url, size: 28, color: badge.color) }
            Text(title).font(AppTheme.font(14)).foregroundStyle(AppTheme.inkPrimary).lineLimit(1)
            Spacer(minLength: 8)
            if !note.isEmpty { Text(note).font(AppTheme.font(13)).foregroundStyle(AppTheme.inkSecondary).lineLimit(1) }
            Text(value).font(AppTheme.font(14.5, .semibold)).foregroundStyle(color).lineLimit(1)
        }
        .accessibilityElement(children: .combine)
    }
}
