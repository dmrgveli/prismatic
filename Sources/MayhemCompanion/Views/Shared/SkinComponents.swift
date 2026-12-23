import SwiftUI

// MARK: - Tabs and fields

/// A row of choices in the skin's own tabs.
struct SkinTabs<Item: Hashable>: View {
    let items: [Item]
    @Binding var selection: Item
    var padding: CGFloat = 9
    /// Shows a pop-up list instead where the tabs have no room.
    var folds = false
    let title: (Item) -> String
    @Namespace private var namespace

    init(_ items: [Item], selection: Binding<Item>, padding: CGFloat = 9, folds: Bool = false, title: @escaping (Item) -> String) {
        self.items = items
        _selection = selection
        self.padding = padding
        self.folds = folds
        self.title = title
    }

    var body: some View {
        if folds {
            ViewThatFits(in: .horizontal) {
                strip
                Menu { ForEach(items, id: \.self) { item in Button(AppTheme.sentenceCase(title(item))) { choose(item) } } } label: { SkinMenuLabel(text: AppTheme.sentenceCase(title(selection))) }.skinMenu()
            }
        } else {
            strip
        }
    }

    private func choose(_ item: Item) { withAnimation(AppTheme.skin.select) { selection = item } }

    private var strip: some View {
        let skin = AppTheme.skin
        return HStack(spacing: skin == .mayhem || skin == .arcana ? 3 : 0) {
            ForEach(items, id: \.self) { item in
                SkinTabButton(title: title(item), isSelected: selection == item, horizontalPadding: padding, namespace: namespace) { choose(item) }
                    .fixedSize()
            }
        }
        .skinTabStrip()
        .fixedSize()
    }
}

/// What a list is sorted by. Choosing the same thing again turns the order around.
struct SkinSort<Item: Hashable>: View {
    let items: [Item]
    @Binding var selection: Item
    @Binding var isAscending: Bool
    /// The ones that start with the smallest, such as names.
    var startsAscending: (Item) -> Bool = { _ in false }
    let title: (Item) -> String

    init(_ items: [Item], selection: Binding<Item>, ascending: Binding<Bool>, startsAscending: @escaping (Item) -> Bool = { _ in false }, title: @escaping (Item) -> String) {
        self.items = items
        _selection = selection
        _isAscending = ascending
        self.startsAscending = startsAscending
        self.title = title
    }

    var body: some View {
        HStack(spacing: 6) {
            SkinTabs(items, selection: Binding(get: { selection }, set: { item in
                if item == selection { isAscending.toggle() } else { selection = item; isAscending = startsAscending(item) }
            }), padding: 8, folds: true, title: title)
            SkinIconButton(isAscending ? .up : .down, isAscending ? "Smallest first" : "Largest first", size: 25) { withAnimation(AppTheme.skin.select) { isAscending.toggle() } }
        }
        .help("Sorts the list")
    }
}

/// A place to type: a pane of dark glass, a ruled line, a slot. Lights up while it has the keyboard.
struct SkinField: View {
    let placeholder: String
    @Binding var text: String
    var glyph: SkinGlyph.Kind? = .search
    var size: CGFloat = 13
    var onSubmit: () -> Void = {}
    @FocusState private var isFocused: Bool

    init(_ placeholder: String, text: Binding<String>, glyph: SkinGlyph.Kind? = .search, size: CGFloat = 13, onSubmit: @escaping () -> Void = {}) {
        self.placeholder = placeholder
        _text = text
        self.glyph = glyph
        self.size = size
        self.onSubmit = onSubmit
    }

    var body: some View {
        HStack(spacing: 7) {
            if let glyph { SkinGlyph(glyph, size: size).foregroundStyle(isFocused ? AppTheme.accent : AppTheme.inkSecondary) }
            TextField("", text: $text, prompt: Text(placeholder).foregroundStyle(AppTheme.inkMuted))
                .textFieldStyle(.plain)
                .font(AppTheme.font(size))
                .foregroundStyle(AppTheme.inkPrimary)
                .focused($isFocused)
                .onSubmit(onSubmit)
                .accessibilityLabel(placeholder)
            if !text.isEmpty {
                Button { text = "" } label: { SkinGlyph(.close, size: size - 2).foregroundStyle(AppTheme.inkSecondary).padding(3).contentShape(Rectangle()) }
                    .buttonStyle(.plain)
                    .accessibilityLabel("Clear")
            }
        }
        .padding(.horizontal, size * 0.8)
        .padding(.vertical, size * 0.48)
        .skinPlate(AppTheme.surface, isFocused ? AppTheme.accent : .clear)
        .contentShape(Rectangle())
        .onTapGesture { isFocused = true }
        .animation(AppTheme.skin.touch, value: isFocused)
    }
}

/// The closed state of a pop-up list.
struct SkinMenuLabel: View {
    let text: String
    var champion: ChampionSummary?
    @State private var isHovered = false

    var body: some View {
        HStack(spacing: 8) {
            if let champion { ChampionAvatarView(champion: champion, size: 22) }
            Text(text).font(AppTheme.label(13)).foregroundStyle(AppTheme.inkPrimary).lineLimit(1)
            SkinGlyph(.down, size: 10).foregroundStyle(isHovered ? AppTheme.accent : AppTheme.inkSecondary)
        }
        .padding(.horizontal, 11)
        .padding(.vertical, 6)
        .skinPlate(AppTheme.surface, isHovered ? AppTheme.accent : .clear)
        .contentShape(Rectangle())
        .onHover { inside in withAnimation(AppTheme.skin.touch) { isHovered = inside } }
    }
}

extension View {
    /// For `Menu`: the skin draws the closed list, macOS the open one.
    func skinMenu() -> some View { menuStyle(.button).buttonStyle(.plain).menuIndicator(.hidden).fixedSize() }
}

/// A small square button with a drawing on it.
struct SkinIconButton: View {
    let kind: SkinGlyph.Kind
    let label: String
    var size: CGFloat = 28
    var isOn = false
    let action: () -> Void
    @State private var isHovered = false

    init(_ kind: SkinGlyph.Kind, _ label: String, size: CGFloat = 28, isOn: Bool = false, action: @escaping () -> Void) {
        self.kind = kind
        self.label = label
        self.size = size
        self.isOn = isOn
        self.action = action
    }

    var body: some View {
        Button(action: action) {
            SkinGlyph(kind, size: size * 0.46)
                .foregroundStyle(isOn || isHovered ? AppTheme.accent : AppTheme.inkPrimary)
                .frame(width: size, height: size)
                .skinPlate(AppTheme.surface, isOn ? AppTheme.accent : .clear)
                .contentShape(Rectangle())
        }
        .buttonStyle(PressStyle())
        .onHover { inside in withAnimation(AppTheme.skin.touch) { isHovered = inside } }
        .help(label)
        .accessibilityLabel(label)
    }
}

/// Gives under the pointer in the skin's way, without a look of its own.
struct PressStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .modifier(TouchMotion(skin: AppTheme.skin, isHovered: false, isPressed: configuration.isPressed))
            .animation(AppTheme.skin.touch, value: configuration.isPressed)
    }
}

/// A key of the keyboard: a pane, a small card, a boxed letter, an ability key, a scribbled box, a block.
struct KeyCap: View {
    let label: String
    var color: Color?
    @State private var seed = SkinSeed.next()
    @Environment(\.colorScheme) private var scheme

    init(_ label: String, color: Color? = nil) {
        self.label = label
        self.color = color
    }

    var body: some View {
        let skin = AppTheme.skin, seed = seed, ink = color ?? AppTheme.inkPrimary
        Text(label)
            .font(AppTheme.label(11.5))
            .foregroundStyle(skin == .arcana ? ArcanaCraft.ink : (skin == .roster ? Color(hex: 0xFBF7EC) : (skin == .inGame ? Color(hex: 0xF0E6C8) : ink)))
            .padding(.horizontal, 7)
            .padding(.vertical, 3)
            .frame(minWidth: 22)
            .background {
                Canvas { context, size in
                    let r = CGRect(origin: .zero, size: size).insetBy(dx: 3, dy: 3), box = Path(r)
                    switch skin {
                    case .stainedGlass:
                        context.fill(box, AppTheme.inkPrimary.opacity(0.10))
                        context.stroke(box, GlassCraft.lead, 2)
                        context.stroke(box, GlassCraft.stoneLight.opacity(0.5), 0.7)
                    case .arcana:
                        let card = RoundedRectangle(cornerRadius: 3).path(in: r)
                        context.shadow(card, .black.opacity(0.3), blur: 1.5, y: 1.2)
                        context.fill(card, ArcanaCraft.cream)
                        context.stroke(card, ArcanaCraft.ink, 1)
                    case .bountyBoard:
                        context.stroke(box, ink, 1.3)
                        context.fill(Path(CGRect(x: r.minX, y: r.maxY - 1.6, width: r.width, height: 2.4)), ink)
                    case .inGame:
                        let slot = SkinPath.cut(r, 3)
                        context.fill(slot, Color(hex: 0x05090B))
                        context.stroke(slot, HudCraft.key, 2.4)
                        context.stroke(slot, with: HudCraft.bronze(r, lit: color != nil), lineWidth: 1.2)
                    case .mayhem:
                        context.stroke(SkinPath.freehandBox(r, seed: seed, wobble: 0.8), ink, 1.8, cap: .round)
                    case .roster:
                        context.fill(box, RosterCraft.navy)
                        context.fill(Path(CGRect(x: r.minX, y: r.maxY - 2, width: r.width, height: 2)), RosterCraft.gold)
                    default:
                        if let realm = skin.realm { RealmMarks.key(context, r, ink: ink, isColored: color != nil, seed: seed, realm) }
                    }
                }
                .padding(-3)
            }
            .fixedSize()
    }
}

// MARK: - Numbers

/// A figure that rolls to its new value.
struct Figure: View {
    let text: String
    var size: CGFloat = 26
    var color: Color = AppTheme.inkPrimary

    init(_ text: String, size: CGFloat = 26, color: Color = AppTheme.inkPrimary) {
        self.text = text
        self.size = size
        self.color = color
    }

    var body: some View {
        Text(text)
            // The loud marker is for words. Its digits are hard to tell apart.
            .font(AppTheme.skin == .mayhem ? AppTheme.font(size, .bold) : AppTheme.number(size))
            .foregroundStyle(color)
            .lineLimit(1)
            .minimumScaleFactor(0.55)
            .contentTransition(.numericText())
            .animation(AppTheme.skin.select, value: text)
    }
}

/// One figure with what it means above and what belongs to it below.
struct FigureCell: View {
    let label: String
    let value: String
    var note = ""
    var color: Color = AppTheme.inkPrimary
    var size: CGFloat = 26

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(AppTheme.sentenceCase(label)).font(AppTheme.font(13)).foregroundStyle(AppTheme.inkSecondary).lineLimit(1).minimumScaleFactor(0.8)
            // A figure that has to shrink keeps the height of its neighbours.
            Figure(value, size: size, color: color).frame(height: size * 1.25, alignment: .leading)
            if !note.isEmpty { Text(AppTheme.sentenceCase(note)).font(AppTheme.font(12.5)).foregroundStyle(AppTheme.inkSecondary).lineLimit(1).minimumScaleFactor(0.75) }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, 14)
        .padding(.vertical, 11)
        .accessibilityElement(children: .combine)
    }
}

/// Figures side by side on one sheet, with the skin's rule between them. Wraps into rows that end together.
struct FigureStrip<Content: View>: View {
    var minimum: CGFloat = 150
    @ViewBuilder let content: () -> Content
    var body: some View {
        EvenGrid(minimum: minimum, spacing: 0) { content() }.padding(.vertical, 3).skinPlate(AppTheme.panel)
    }
}

// MARK: - Form

/// The last twenty games as a row of the skin's own marks for won and lost, oldest first.
struct FormStrip: View {
    let title: String
    /// Newest first.
    let matches: [ArchivedMatch]
    var isArena = false
    @Environment(AppState.self) private var app
    @State private var pointed: Int64?

    private func place(_ m: ArchivedMatch) -> Int { m.placement > 0 ? m.placement : (m.win ? 4 : 5) }
    private func color(_ m: ArchivedMatch) -> Color {
        guard isArena else { return m.win ? AppTheme.win : AppTheme.loss }
        return place(m) == 1 ? AppTheme.gold : (m.win ? AppTheme.win : AppTheme.loss)
    }

    var body: some View {
        let games = Array(matches.prefix(20)), wins = games.filter(\.win).count
        VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .firstTextBaseline, spacing: 10) {
                SkinHeading(title)
                Spacer(minLength: 4)
                if !games.isEmpty {
                    (Text("\(wins)").foregroundColor(AppTheme.win) + Text(isArena ? " in the \(ArenaFormat.half(games)), " : " won, ") + Text("\(games.count - wins)").foregroundColor(AppTheme.loss) + Text(isArena ? " below" : " lost"))
                        .font(AppTheme.font(14, .semibold)).foregroundStyle(AppTheme.inkPrimary).lineLimit(1).fixedSize()
                }
            }
            if games.isEmpty {
                Text("Your next games line up here.").font(AppTheme.font(14)).foregroundStyle(AppTheme.inkSecondary)
            } else {
                let line = Array(games.reversed()), half = (line.count + 1) / 2
                ViewThatFits(in: .horizontal) {
                    rows([line], 32, 5)
                    rows([Array(line.prefix(half)), Array(line.dropFirst(half))], 45, 9)
                    rows([Array(line.prefix(half)), Array(line.dropFirst(half))], 37, 7)
                    rows([Array(line.prefix(half)), Array(line.dropFirst(half))], 28, 5)
                    FlowRow(spacing: 5, lineSpacing: 5) { ForEach(line, id: \.gameId) { mark($0, 26) } }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                Text(pointed.flatMap { id in games.first { $0.gameId == id } }.map(caption) ?? "Oldest on the left, latest on the right")
                    .font(AppTheme.font(13)).foregroundStyle(AppTheme.inkSecondary).lineLimit(1).minimumScaleFactor(0.8)
            }
            Spacer(minLength: 0)
        }
        .padding(16)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .skinPlate(AppTheme.panel)
    }

    private func rows(_ lines: [[ArchivedMatch]], _ size: CGFloat, _ gap: CGFloat) -> some View {
        VStack(alignment: .leading, spacing: gap + 2) {
            ForEach(Array(lines.enumerated()), id: \.offset) { _, line in
                HStack(spacing: gap) { ForEach(line, id: \.gameId) { mark($0, size) } }
            }
        }
        .fixedSize()
    }

    private func mark(_ m: ArchivedMatch, _ size: CGFloat) -> some View {
        ChampionAvatarView(champion: app.staticData.championsById[m.championId], size: size, borderColor: color(m))
            .overlay(alignment: .bottomTrailing) {
                if isArena, m.placement > 0 {
                    Text("\(m.placement)").font(AppTheme.label(size * 0.38)).foregroundStyle(.white).padding(.horizontal, 3).background(.black.opacity(0.75)).offset(x: 2, y: 2)
                }
            }
            .scaleEffect(pointed == m.gameId ? 1.22 : 1)
            .zIndex(pointed == m.gameId ? 1 : 0)
            .onHover { inside in withAnimation(AppTheme.skin.touch) { pointed = inside ? m.gameId : (pointed == m.gameId ? nil : pointed) } }
    }

    private func caption(_ m: ArchivedMatch) -> String {
        let result = isArena && m.placement > 0 ? HubFacts.ordinal(m.placement) : (m.win ? "won" : "lost")
        return "\(app.championName(m.championId)), \(m.kills)/\(m.deaths)/\(m.assists), \(result), \(m.playedAt.formatted(.relative(presentation: .named)))"
    }
}

// MARK: - Charts

/// One figure over the last games, with won and lost games marked and the average as a line.
struct TrendChart: View {
    struct Point: Identifiable {
        let id: String
        let value: Double
        let isWin: Bool
        let name: String
        let note: String
    }

    let title: String
    let unit: String
    /// Oldest first.
    let points: [Point]
    var color: Color = AppTheme.accent
    var height: CGFloat = 108
    /// Shows the change instead of the average, over the range the values really use.
    var isRating = false
    /// Takes the place of the average.
    var summary: String?
    @State private var pointed: Int?

    var body: some View {
        let isRating = isRating, change = Int((points.last?.value ?? 0) - (points.first?.value ?? 0))
        let mean = points.isEmpty ? 0 : points.map(\.value).reduce(0, +) / Double(points.count)
        VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .firstTextBaseline, spacing: 10) {
                SkinHeading(title)
                Spacer(minLength: 4)
                Text(pointed.flatMap { points.indices.contains($0) ? points[$0] : nil }.map { "\($0.name), \($0.note)" } ?? summary ?? (points.isEmpty ? "" : (isRating ? "\(abs(change)) \(change >= 0 ? "up" : "down") over \(points.count) games" : "\(Int(mean).formatted()) \(unit) on average")))
                    .font(AppTheme.font(13, .semibold)).foregroundStyle(AppTheme.inkSecondary).lineLimit(1).minimumScaleFactor(0.7)
            }
            if points.count < 2 {
                Text("Two games make a line. Play a little more.").font(AppTheme.font(14)).foregroundStyle(AppTheme.inkSecondary).frame(maxWidth: .infinity, minHeight: height * 0.7)
            } else {
                GeometryReader { geo in
                    let points = points, pointed = pointed, color = color
                    Canvas { context, size in Self.draw(context, size, points, pointed: pointed, mean: isRating ? nil : mean, color: color) }
                        .contentShape(Rectangle())
                        .onContinuousHover { phase in
                            if case .active(let p) = phase {
                                let step = (geo.size.width - 20) / CGFloat(max(1, points.count - 1))
                                self.pointed = min(points.count - 1, max(0, Int(((p.x - 10) / step).rounded())))
                            } else { self.pointed = nil }
                        }
                }
                .frame(height: height)
                .accessibilityLabel(isRating ? "\(title): \(change) over \(points.count) games" : "\(title): \(Int(mean)) \(unit) on average over \(points.count) games")
            }
            Spacer(minLength: 0)
        }
        .padding(16)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .skinPlate(AppTheme.panel)
    }

    private static func draw(_ c: GraphicsContext, _ size: CGSize, _ points: [Point], pointed: Int?, mean: Double?, color: Color) {
        let r = CGRect(origin: .zero, size: size).insetBy(dx: 10, dy: 8), values = points.map(\.value)
        let least = values.min() ?? 0, most = values.max() ?? 1, room = max(12, (most - least) * 0.12)
        let low = mean == nil ? least - room : least * 0.86, high = mean == nil ? most + room : max(most * 1.04, low + 1), scale: (Double) -> CGFloat = { r.maxY - r.height * CGFloat(($0 - low) / (high - low)) }
        SkinChart.grid(c, r, rows: 3, seed: 5)
        let line = values.enumerated().map { CGPoint(x: r.minX + r.width * CGFloat($0) / CGFloat(values.count - 1), y: scale($1)) }
        SkinChart.line(c, line, base: r.maxY, color: color, width: 2.2)
        if let mean { c.stroke(SkinPath.line(CGPoint(x: r.minX, y: scale(mean)), CGPoint(x: r.maxX, y: scale(mean))), AppTheme.inkPrimary.opacity(0.65), 1.2, dash: [6, 4]) }
        for (i, p) in line.enumerated() {
            let isOn = i == pointed
            if isOn { c.stroke(SkinPath.line(CGPoint(x: p.x, y: r.minY), CGPoint(x: p.x, y: r.maxY)), AppTheme.inkPrimary.opacity(0.7), 1.2) }
            SkinChart.dot(c, p, isOn ? 6 : 3.6, points[i].isWin ? AppTheme.win : AppTheme.loss, seed: i + 1)
        }
    }
}

/// Shares side by side, measured against a line that means average.
struct ColumnChart: View {
    struct Bar: Identifiable {
        let id: String
        let label: String
        var note = ""
        let value: Double
        let text: String
        var color: Color = AppTheme.accent
        var isPeak = false
    }

    let bars: [Bar]
    var baseline: Double? = 50
    var height: CGFloat = 128
    /// Joins the tops, for values that follow each other in time.
    var joins = false
    @State private var pointed: Int?

    var body: some View {
        VStack(spacing: 5) {
            GeometryReader { geo in
                let bars = bars, baseline = baseline, joins = joins, pointed = pointed
                ZStack(alignment: .topLeading) {
                    Canvas { context, size in Self.draw(context, size, bars, baseline: baseline, joins: joins, pointed: pointed) }
                    ForEach(Array(bars.enumerated()), id: \.element.id) { i, bar in
                        let step = geo.size.width / CGFloat(max(1, bars.count))
                        Text(bar.text).font(AppTheme.label(bar.isPeak || pointed == i ? 15 : 13)).foregroundStyle(bar.isPeak ? bar.color : AppTheme.inkPrimary).lineLimit(1).minimumScaleFactor(0.6)
                            .frame(width: step)
                            .position(x: step * (CGFloat(i) + 0.5), y: Self.labelY(bar, bars, baseline, geo.size.height, joins: joins))
                    }
                }
                .contentShape(Rectangle())
                .onContinuousHover { phase in
                    if case .active(let p) = phase { self.pointed = min(bars.count - 1, max(0, Int(p.x / (geo.size.width / CGFloat(max(1, bars.count)))))) } else { self.pointed = nil }
                }
            }
            .frame(height: height)
            HStack(alignment: .top, spacing: 0) {
                ForEach(bars) { bar in
                    VStack(spacing: 0) {
                        Text(bar.label).font(AppTheme.font(13, .semibold)).foregroundStyle(AppTheme.inkPrimary)
                        if !bar.note.isEmpty { Text(bar.note).font(AppTheme.font(12)).foregroundStyle(AppTheme.inkSecondary) }
                    }
                    .multilineTextAlignment(.center)
                    .lineLimit(2)
                    .minimumScaleFactor(0.7)
                    .frame(maxWidth: .infinity)
                }
            }
        }
        .accessibilityElement()
        .accessibilityLabel(bars.map { "\($0.label): \($0.text)" }.joined(separator: ", "))
    }

    private static func range(_ bars: [Bar], _ baseline: Double?) -> (low: Double, high: Double) {
        let values = bars.map(\.value).filter { $0 > 0 } + (baseline.map { [$0] } ?? [])
        guard let low = values.min(), let high = values.max() else { return (0, 1) }
        if baseline == nil { return (0, max(high, 0.001)) }
        return (max(0, min(low - 8, low * 0.86)), high + max(2, (high - low) * 0.05))
    }

    private static func top(_ bar: Bar, _ bars: [Bar], _ baseline: Double?, _ height: CGFloat) -> CGFloat {
        let range = range(bars, baseline), room = height - 30, share = CGFloat((bar.value - range.low) / max(0.001, range.high - range.low))
        return height - max(bar.value > 0 ? 4 : 0, room * min(1, max(0, share))) - 1
    }

    private static func labelY(_ bar: Bar, _ bars: [Bar], _ baseline: Double?, _ height: CGFloat, joins: Bool) -> CGFloat {
        max(9, top(bar, bars, baseline, height) - (joins ? 19 : (bar.isPeak && (AppTheme.skin == .arcana || AppTheme.skin.realm != nil) ? 24 : 11)))
    }

    private static func draw(_ c: GraphicsContext, _ size: CGSize, _ bars: [Bar], baseline: Double?, joins: Bool, pointed: Int?) {
        let step = size.width / CGFloat(max(1, bars.count)), w = min(step * 0.62, 74)
        c.stroke(SkinPath.line(CGPoint(x: 0, y: size.height - 1), CGPoint(x: size.width, y: size.height - 1)), AppTheme.inkPrimary.opacity(0.8), 1.6)
        for (i, bar) in bars.enumerated() where bar.value > 0 {
            let y = top(bar, bars, baseline, size.height)
            SkinChart.column(c, CGRect(x: step * (CGFloat(i) + 0.5) - w / 2, y: y, width: w, height: size.height - 1 - y), bar.color, isLit: bar.isPeak || i == pointed, seed: i + 1)
        }
        if let baseline {
            // The line stops short of the figures it would run through.
            let y = top(Bar(id: "", label: "", value: baseline, text: ""), bars, baseline, size.height)
            var x: CGFloat = 0
            for (i, bar) in bars.enumerated() where !bar.text.isEmpty && abs(labelY(bar, bars, baseline, size.height, joins: joins) - y) < 11 {
                let middle = step * (CGFloat(i) + 0.5)
                c.stroke(SkinPath.line(CGPoint(x: x, y: y), CGPoint(x: middle - 23, y: y)), AppTheme.inkPrimary.opacity(0.6), 1.2, dash: [5, 4])
                x = middle + 23
            }
            c.stroke(SkinPath.line(CGPoint(x: x, y: y), CGPoint(x: size.width, y: y)), AppTheme.inkPrimary.opacity(0.6), 1.2, dash: [5, 4])
        }
        if joins, bars.count > 1 {
            let tops = bars.enumerated().map { CGPoint(x: step * (CGFloat($0) + 0.5), y: top($1, bars, baseline, size.height)) }
            SkinChart.line(c, tops, base: size.height, color: AppTheme.accent, width: 2, isFilled: false)
            for (i, p) in tops.enumerated() { SkinChart.dot(c, p, 3.6, bars[i].color, seed: i) }
        }
    }
}

/// Every day of the last weeks as a square, stronger the more was played.
struct ActivityCalendar: View {
    /// Weeks, each from Monday to Sunday.
    let counts: [[Int]]
    let dates: [[Date]]
    let months: [Int: String]
    let activeDays: Int
    let span: Int
    var color: Color = AppTheme.win
    @State private var pointed: (week: Int, day: Int)?

    private static let names = ["Mon", "", "Wed", "", "Fri", "", "Sun"]
    private func strength(_ n: Int) -> Double { n == 0 ? 0 : min(1, 0.22 + Double(n) * 0.11) }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .firstTextBaseline) {
                SkinHeading("Days you played")
                Spacer(minLength: 6)
                Text(reading).font(AppTheme.font(13, .semibold)).foregroundStyle(AppTheme.inkSecondary).lineLimit(1).minimumScaleFactor(0.7)
            }
            GeometryReader { geo in
                let weeks = max(1, counts.count), left: CGFloat = 32, head: CGFloat = 18, step = min((geo.size.width - left) / CGFloat(weeks), (geo.size.height - head) / 7), cell = step - 3
                let counts = counts, months = months, color = color, spot = pointed
                Canvas { context, _ in
                    for (d, name) in Self.names.enumerated() where !name.isEmpty {
                        context.draw(Text(name).font(AppTheme.font(11.5)).foregroundStyle(AppTheme.inkSecondary), at: CGPoint(x: 0, y: head + step * (CGFloat(d) + 0.5) - 1.5), anchor: .leading)
                    }
                    for w in 0..<weeks {
                        if let month = months[w] { context.draw(Text(month).font(AppTheme.font(12, .semibold)).foregroundStyle(AppTheme.inkPrimary), at: CGPoint(x: left + step * CGFloat(w), y: 6), anchor: .leading) }
                        for d in 0..<7 where counts[w].indices.contains(d) {
                            let r = CGRect(x: left + step * CGFloat(w), y: head + step * CGFloat(d), width: cell, height: cell), n = counts[w][d]
                            SkinChart.cell(context, r, color, strength: n == 0 ? 0 : min(1, 0.22 + Double(n) * 0.11), seed: w * 7 + d)
                            if let spot, spot.week == w, spot.day == d { context.stroke(Path(r.insetBy(dx: -1.5, dy: -1.5)), AppTheme.inkPrimary, 2) }
                        }
                    }
                }
                .contentShape(Rectangle())
                .onContinuousHover { phase in
                    if case .active(let p) = phase {
                        let w = Int((p.x - left) / step), d = Int((p.y - head) / step)
                        pointed = p.x > left && p.y > head && counts.indices.contains(w) && counts[w].indices.contains(d) ? (w, d) : nil
                    } else { pointed = nil }
                }
            }
            .frame(height: 176)
            HStack(spacing: 5) {
                Text("Less").font(AppTheme.font(12)).foregroundStyle(AppTheme.inkSecondary)
                ForEach([0, 2, 4, 6, 8], id: \.self) { n in
                    let k = strength(n), color = color
                    Canvas { context, size in SkinChart.cell(context, CGRect(origin: .zero, size: size).insetBy(dx: 1, dy: 1), color, strength: k, seed: n + 1) }.frame(width: 15, height: 15)
                }
                Text("More").font(AppTheme.font(12)).foregroundStyle(AppTheme.inkSecondary)
            }
        }
        .accessibilityElement(children: .combine)
    }

    private var reading: String {
        guard let pointed, dates.indices.contains(pointed.week), dates[pointed.week].indices.contains(pointed.day) else { return "\(activeDays) of \(span) days" }
        let n = counts[pointed.week][pointed.day]
        return "\(dates[pointed.week][pointed.day].formatted(.dateTime.weekday(.wide).day().month(.wide))): \(n == 0 ? "no games" : (n == 1 ? "1 game" : "\(n) games"))"
    }
}

// MARK: - Matches to leaf through

/// The latest matches as a small pile. The one on top is told in full.
struct MatchDeck: View {
    let matches: [ArchivedMatch]
    @Environment(AppState.self) private var app
    @State private var index = 0
    @State private var seed = SkinSeed.next()

    var body: some View {
        let games = Array(matches.prefix(8))
        if !games.isEmpty {
            let at = min(index, games.count - 1), m = games[at]
            VStack(alignment: .leading, spacing: 12) {
                HStack(spacing: 10) {
                    SkinHeading("Latest matches", size: 17)
                    Spacer(minLength: 6)
                    Text("\(at + 1) of \(games.count)").font(AppTheme.font(13)).foregroundStyle(AppTheme.inkSecondary)
                    SkinIconButton(.left, "Newer match") { move(-1, games.count) }.disabled(at == 0).opacity(at == 0 ? 0.4 : 1)
                    SkinIconButton(.right, "Older match") { move(1, games.count) }.disabled(at == games.count - 1).opacity(at == games.count - 1 ? 0.4 : 1)
                }
                ZStack {
                    ForEach([2, 1], id: \.self) { k in
                        if at + k < games.count { SkinMaterial(spec: PlateSpec(kind: .panel, seed: seed + at + k)).environment(\.colorScheme, AppTheme.skin.panelScheme).modifier(Under(depth: k)) }
                    }
                    card(m).id(m.gameId).transition(AppTheme.skin.reveal)
                }
                .padding(.trailing, 12)
                .padding(.bottom, 12)
            }
        }
    }

    private func move(_ step: Int, _ count: Int) { withAnimation(AppTheme.skin.arrive) { index = min(count - 1, max(0, index + step)) } }

    /// How the ones below peek out.
    private struct Under: ViewModifier {
        let depth: Int
        func body(content: Content) -> some View {
            let k = CGFloat(depth)
            switch AppTheme.skin {
            case .arcana: content.rotationEffect(.degrees(Double(depth) * 0.8), anchor: .bottomLeading).offset(x: k * 5, y: k * 3)
            case .bountyBoard: content.rotationEffect(.degrees(depth == 1 ? 0.7 : -0.6)).offset(y: k * 4)
            case .mayhem: content.rotationEffect(.degrees(depth == 1 ? -0.9 : 1.1)).offset(x: k * 3, y: k * 2)
            case .ionia: content.offset(x: k * 4, y: k * 5).opacity(1 - Double(depth) * 0.25)
            case .starGuardian: content.rotationEffect(.degrees(Double(depth) * 1.1), anchor: .bottomLeading).offset(y: k * 4)
            default: content.offset(x: k * 6, y: k * 6).opacity(1 - Double(depth) * 0.3)
            }
        }
    }

    private func card(_ m: ArchivedMatch) -> some View {
        let result = m.placement > 0 ? HubFacts.ordinal(m.placement) : (m.win ? "Victory" : "Defeat"), color = m.win ? AppTheme.win : AppTheme.loss
        let pace = Int(Double(m.damageToChampions) / max(1, Double(m.durationSeconds) / 60))
        return HStack(spacing: 0) {
            SkinArt(champion: app.staticData.championsById[m.championId], framing: .bust)
                .saturation(m.win ? 1 : 0.35)
                .cardEdge(color)
                .frame(width: 168, height: 132)
                .padding(12)
            VStack(alignment: .leading, spacing: 5) {
                Text(result).font(AppTheme.font(14, .semibold)).foregroundStyle(color)
                Text(app.championName(m.championId)).font(AppTheme.title(27)).foregroundStyle(AppTheme.inkPrimary).lineLimit(1).minimumScaleFactor(0.6)
                Text("\(m.kills) / \(m.deaths) / \(m.assists)").font(AppTheme.number(19)).foregroundStyle(AppTheme.inkPrimary)
                Text("\(m.damageToChampions.formatted()) damage, \(pace.formatted()) a minute").font(AppTheme.font(13.5)).foregroundStyle(AppTheme.inkSecondary).lineLimit(1).minimumScaleFactor(0.7)
            }
            Spacer(minLength: 12)
            VStack(alignment: .trailing, spacing: 9) {
                HStack(spacing: 7) {
                    ForEach(m.augmentIds.prefix(4), id: \.self) { id in
                        let augment = app.staticData.augmentsById[id]
                        SkinBadge(url: augment?.iconURL, size: 38, color: SkinBadgeColor.fill(augment?.rarity)).help(augment?.name ?? "Unknown augment")
                    }
                }
                Text("\(m.durationSeconds / 60) minutes, \(m.playedAt.formatted(.relative(presentation: .named)))").font(AppTheme.font(13.5)).foregroundStyle(AppTheme.inkSecondary).lineLimit(1)
            }
            .padding(.trailing, 18)
        }
        .frame(maxWidth: .infinity)
        .skinPlate(AppTheme.panel)
    }
}

/// A picture that can be looked at closely.
struct ZoomablePicture: View {
    let image: NSImage
    var width: CGFloat = 840
    @State private var zoom: CGFloat = 1

    var body: some View {
        GeometryReader { geo in
            ScrollView([.vertical, .horizontal]) {
                Image(nsImage: image).resizable().interpolation(.high).aspectRatio(contentMode: .fit)
                    .frame(width: width * zoom)
                    .padding(18)
                    // In the middle as long as it is narrower than the window.
                    .frame(minWidth: geo.size.width)
                    .contentShape(Rectangle())
                    .onTapGesture { withAnimation(AppTheme.skin.arrive) { zoom = zoom > 1.05 ? 1 : 1.6 } }
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .overlay(alignment: .bottomTrailing) {
            SkinTabs([1, 1.5, 2], selection: Binding(get: { [1, 1.5, 2].min { abs($0 - zoom) < abs($1 - zoom) } ?? 1 }, set: { zoom = $0 })) { String(format: "%.0f%%", $0 * 100) }
                .padding(6)
                .skinPlate(AppTheme.panel)
                .padding(16)
        }
    }
}

// MARK: - Settings rows

/// A sentence with a switch. The whole row is the target.
struct SwitchRow: View {
    let title: String
    var note: String?
    @Binding var isOn: Bool
    @State private var isHovered = false

    init(_ title: String, note: String? = nil, isOn: Binding<Bool>) {
        self.title = title
        self.note = note
        _isOn = isOn
    }

    var body: some View {
        Button { withAnimation(AppTheme.skin.select) { isOn.toggle() } } label: {
            HStack(alignment: .center, spacing: 16) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(title).font(AppTheme.font(15, .semibold)).foregroundStyle(isHovered ? AppTheme.accent : AppTheme.inkPrimary)
                    if let note { Text(note).font(AppTheme.font(13)).foregroundStyle(AppTheme.inkSecondary) }
                }
                .multilineTextAlignment(.leading)
                .fixedSize(horizontal: false, vertical: true)
                Spacer(minLength: 0)
                SkinToggle(isOn: isOn, height: 24)
            }
            .padding(.vertical, 9)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .onHover { inside in withAnimation(AppTheme.skin.touch) { isHovered = inside } }
        .accessibilityLabel(title)
        .accessibilityAddTraits(.isToggle)
        .accessibilityValue(isOn ? "On" : "Off")
    }
}

/// Champions in an order you set by dragging or with the arrows.
struct OrderList: View {
    let championIds: [Int]
    let onMove: (Int, Int) -> Void
    let onUp: (Int) -> Void
    let onDown: (Int) -> Void
    let onRemove: (Int) -> Void
    @Environment(AppState.self) private var app
    @State private var target: Int?
    @State private var hovered: Int?

    var body: some View {
        VStack(spacing: 0) {
            ForEach(Array(championIds.enumerated()), id: \.element) { i, id in
                HStack(spacing: 13) {
                    Text(AppTheme.place(i + 1)).font(AppTheme.number(21)).foregroundStyle(i == 0 ? AppTheme.accent : AppTheme.inkSecondary).lineLimit(1).minimumScaleFactor(0.6).frame(width: 30, alignment: .trailing)
                    ChampionAvatarView(champion: app.staticData.championsById[id], size: 38, borderColor: i == 0 ? AppTheme.accent : nil)
                    Text(app.championName(id)).font(AppTheme.font(15.5, .semibold)).foregroundStyle(AppTheme.inkPrimary)
                    Spacer(minLength: 8)
                    HStack(spacing: 6) {
                        SkinIconButton(.up, "Move \(app.championName(id)) up", size: 26) { withAnimation(AppTheme.skin.select) { onUp(id) } }.disabled(i == 0).opacity(i == 0 ? 0.35 : 1)
                        SkinIconButton(.down, "Move \(app.championName(id)) down", size: 26) { withAnimation(AppTheme.skin.select) { onDown(id) } }.disabled(i == championIds.count - 1).opacity(i == championIds.count - 1 ? 0.35 : 1)
                        SkinIconButton(.close, "Remove \(app.championName(id))", size: 26) { withAnimation(AppTheme.skin.select) { onRemove(id) } }
                    }
                    .opacity(hovered == id ? 1 : 0.55)
                    SkinGlyph(.handle, size: 14).foregroundStyle(AppTheme.inkMuted).padding(.trailing, 4)
                }
                .padding(.vertical, 7)
                .padding(.horizontal, 10)
                .contentShape(Rectangle())
                .overlay(alignment: .top) { if target == id { SkinRule(.strong, color: AppTheme.accent) } }
                .skinRow(hovered == id ? AppTheme.surfaceHover : .clear, line: i < championIds.count - 1)
                .onHover { inside in hovered = inside ? id : (hovered == id ? nil : hovered) }
                .draggable(String(id)) { ChampionAvatarView(champion: app.staticData.championsById[id], size: 46, borderColor: AppTheme.accent) }
                .dropDestination(for: String.self) { items, _ in
                    guard let from = items.first.flatMap(Int.init), from != id else { return false }
                    withAnimation(AppTheme.skin.select) { onMove(from, id) }
                    return true
                } isTargeted: { over in target = over ? id : (target == id ? nil : target) }
                .transition(AppTheme.skin.reveal)
            }
        }
    }
}

// MARK: - Dialogs

/// The darkened page and the window over it, brought in and taken away in the skin's manner.
private struct DialogFrame<Dialog: View>: View {
    let isPresented: Bool
    /// How far below the top of the window. Nil centres it.
    let top: CGFloat?
    let close: () -> Void
    @ViewBuilder let dialog: () -> Dialog

    var body: some View {
        let skin = AppTheme.skin
        ZStack(alignment: top == nil ? .center : .top) {
            if isPresented {
                Rectangle().fill(skin.groundIsDark ? Color.black.opacity(0.62) : (skin == .mayhem ? Color(hex: 0x111111, alpha: 0.55) : RosterCraft.navy.opacity(0.55)))
                    .ignoresSafeArea()
                    .contentShape(Rectangle())
                    .onTapGesture(perform: close)
                    .transition(.opacity)
                    .accessibilityAddTraits(.isButton)
                    .accessibilityLabel("Close")
                dialog()
                    // The ice is translucent on the page, but nobody wants to read through a window.
                    .background { if skin == .roster { Rectangle().fill(AppTheme.canvas) } }
                    .environment(\.skinGroundIsPainted, true)
                    .environment(\.skinDepth, 0)
                    .padding(.top, top ?? 0)
                    .padding(top == nil ? 26 : 0)
                    .transition(skin.reveal)
                Button("Close", action: close).keyboardShortcut(.cancelAction).opacity(0).frame(width: 0, height: 0).accessibilityHidden(true)
            }
        }
        .animation(skin.arrive, value: isPresented)
        // While it fades away it no longer stands between the pointer and the page.
        .allowsHitTesting(isPresented)
    }
}

/// A window that a page asks the shell to show, so that it covers the bar and the console too.
struct PageDialog {
    let close: () -> Void
    let view: AnyView

    struct Key: PreferenceKey {
        static var defaultValue: PageDialog? { nil }
        static func reduce(value: inout PageDialog?, nextValue: () -> PageDialog?) { value = value ?? nextValue() }
    }
}

extension View {
    /// A small window over everything. Only the shell uses this one.
    func skinDialog<Dialog: View>(isPresented: Binding<Bool>, top: CGFloat? = nil, @ViewBuilder content: @escaping () -> Dialog) -> some View {
        overlay { DialogFrame(isPresented: isPresented.wrappedValue, top: top, close: { isPresented.wrappedValue = false }, dialog: content) }
    }

    /// The same, asked for by a page.
    func pageDialog<Dialog: View>(isPresented: Binding<Bool>, @ViewBuilder content: () -> Dialog) -> some View {
        preference(key: PageDialog.Key.self, value: isPresented.wrappedValue ? PageDialog(close: { isPresented.wrappedValue = false }, view: AnyView(content())) : nil)
    }

    /// Shows what the pages ask for.
    func showsPageDialogs() -> some View {
        overlayPreferenceValue(PageDialog.Key.self) { asked in
            DialogFrame(isPresented: asked != nil, top: nil, close: { asked?.close() }) { asked?.view }
        }
    }
}
