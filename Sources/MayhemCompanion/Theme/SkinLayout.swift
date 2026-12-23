import SwiftUI

// MARK: - Page parts

extension View {
    /// A bar of controls. Its buttons, tabs and fields bring their own material, so the bar itself is bare; inside a panel a rule closes it.
    func skinStrip() -> some View { modifier(StripModifier()) }

    /// What folds out below a row.
    func skinDrawer() -> some View {
        skinPlate(AppTheme.canvas).padding(.horizontal, 10).padding(.top, 2).padding(.bottom, 10)
    }

    /// A card that answers the pointer.
    func skinHover(_ isHovered: Bool) -> some View { modifier(CardHover(isHovered: isHovered)) }

    /// A small area of solid colour with its lettering: a pane, a printed block, a strip of tape.
    func skinFill(_ color: Color) -> some View { modifier(FillModifier(color: color)) }
}

private struct StripModifier: ViewModifier {
    @Environment(\.skinDepth) private var depth
    func body(content: Content) -> some View {
        content.overlay(alignment: .bottom) { if depth > 0 { SkinRule() } }
    }
}

private struct FillModifier: ViewModifier {
    let color: Color
    @State private var seed = SkinSeed.next()

    func body(content: Content) -> some View {
        let craft = AppTheme.skin.craft
        content
            .foregroundStyle(AppTheme.ink(on: color))
            .background {
                Canvas { context, size in craft.tag(context, CGRect(origin: .zero, size: size).insetBy(dx: 4, dy: 4), color, filled: true, seed: seed) }
                    .padding(-4)
                    .allowsHitTesting(false)
            }
    }
}

private struct CardHover: ViewModifier {
    let isHovered: Bool
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func body(content: Content) -> some View {
        let skin = AppTheme.skin, on = isHovered && !reduceMotion
        Group {
            switch skin {
            // The sun comes round to this pane.
            case .stainedGlass: content.brightness(on ? 0.06 : 0).saturation(on ? 1.15 : 1)
            // Lifted off the cloth.
            case .arcana: content.offset(y: on ? -4 : 0).rotationEffect(.degrees(on ? -0.35 : 0)).shadow(color: .black.opacity(on ? 0.32 : 0), radius: 9, y: 7)
            // Stirs on its nail.
            case .bountyBoard: content.rotationEffect(.degrees(on ? 0.45 : 0), anchor: .top)
            case .inGame: content.brightness(on ? 0.07 : 0)
            case .mayhem: content.rotationEffect(.degrees(on ? -0.8 : 0)).scaleEffect(on ? 1.012 : 1)
            case .roster: content.offset(y: on ? -3 : 0)
            // The scroll sways, the drawing is lit, the soul looks up, the star hops, the wool is pulled.
            // Lifted off the gold, moved out of register, seen by the lantern, peeled at a corner, warmed by the fire.
            case .ionia: content.offset(y: on ? -3 : 0).shadow(color: Color(hex: 0x2A1604, alpha: on ? 0.45 : 0), radius: 6, y: 5)
            case .piltover: content.offset(x: on ? -2 : 0, y: on ? -2 : 0).shadow(color: PiltoverCraft.gold.opacity(on ? 0.9 : 0), radius: 0, x: 3, y: 3)
            case .shadowIsles: content.brightness(on ? 0.05 : 0).shadow(color: IslesCraft.soul.opacity(on ? 0.55 : 0), radius: 10)
            case .starGuardian: content.offset(y: on ? -4 : 0).rotationEffect(.degrees(on ? -0.6 : 0)).shadow(color: StarlightCraft.pink.opacity(on ? 0.45 : 0), radius: 8, y: 4)
            case .freljord: content.offset(y: on ? -2 : 0).brightness(on ? 0.04 : 0).shadow(color: FreljordCraft.ember.opacity(on ? 0.6 : 0), radius: 11)
            }
        }
        .animation(skin.touch, value: isHovered)
    }
}

/// Marks a row's result or that it is chosen: a pane, a gem, an inked bar, a lit bar, a stroke of the marker, a block.
struct SkinMark: View {
    let color: Color
    let height: CGFloat?
    @State private var seed = SkinSeed.next()

    init(_ color: Color, height: CGFloat? = nil) {
        self.color = color
        self.height = height
    }

    var body: some View {
        let skin = AppTheme.skin, color = color, seed = seed
        Canvas { context, size in
            guard color != .clear else { return }
            let r = CGRect(origin: .zero, size: size).insetBy(dx: 2, dy: 1), fill = AppTheme.fill(color)
            switch skin {
            case .stainedGlass:
                let box = r.insetBy(dx: 0.8, dy: 0.8)
                context.fill(Path(box), fill)
                context.stroke(Path(box), GlassCraft.lead, 1.5)
                if box.height > 20 { context.stroke(SkinPath.line(box.at(0, 0.5), box.at(1, 0.5)), GlassCraft.lead, 1.5) }
            case .arcana:
                let gem = SkinPath.diamond(r.center, r.width / 2, min(r.height / 2, 11))
                context.fill(gem, fill)
                context.stroke(gem, ArcanaCraft.ink, 1)
            case .bountyBoard:
                context.fill(Path(r.insetBy(dx: 1, dy: 0)), fill)
            case .inGame:
                context.fill(Path(r.insetBy(dx: 1.4, dy: 0)), fill)
                context.stroke(Path(r.insetBy(dx: 1, dy: -0.4)), HudCraft.key, 1)
            case .mayhem:
                context.worn(.marker, in: r.insetBy(dx: -4, dy: -4)) { $0.stroke(SkinPath.freehand(r.at(0.6, 0.02), r.at(0.4, 0.98), seed: seed, wobble: 1), fill, 4, cap: .round) }
            case .roster:
                context.fill(Path(r.insetBy(dx: 0.6, dy: 0)), fill)
            default:
                if let realm = skin.realm { RealmMarks.mark(context, r, fill, seed: seed, realm) }
            }
        }
        .frame(width: 8)
        .frame(height: height)
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}

// MARK: - Entrance

/// Hands out delays so the plates of a new page arrive one after another, and leaves scrolled-in rows alone.
@MainActor
enum EntranceClock {
    private static var opened = Date.distantPast
    private static var count = 0
    private static var pages: [String: String] = [:]

    /// Call with the page that is about to be drawn. Only a different page starts a new round. Tabs inside a page keep their own scope.
    static func show(_ next: String, in scope: String = "shell") {
        guard next != pages[scope] else { return }
        pages[scope] = next
        open()
    }

    static func open() {
        opened = .now
        count = 0
    }

    /// Nil when nothing has just been opened.
    static func next() -> Double? {
        guard Date.now.timeIntervalSince(opened) < 0.7 else { return nil }
        count += 1
        return min(0.05 * Double(count - 1), 0.45)
    }
}

/// Plates arrive the way the skin brings things in: lit up, dealt, nailed, switched on, slapped down or slid up.
struct PlateEntrance: ViewModifier {
    let isActive: Bool
    /// A sheet with hundreds of rows. Turned or scaled around its middle it would fly in from far away, and SwiftUI would have to
    /// lay out every row to know which ones are in sight. It only slides.
    var isLong = false
    @State private var progress: CGFloat = 1
    @State private var tilt = 0.0
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.skinIsStill) private var isStill

    func body(content: Content) -> some View {
        let skin = AppTheme.skin, away = 1 - progress
        Group {
            switch skin {
            case .stainedGlass: content.opacity(Double(min(1, progress * 1.6))).brightness(Double(away) * 0.35)
            case .arcana: content.opacity(Double(min(1, progress * 2))).offset(x: away * 60, y: away * -46).rotationEffect(.degrees(isLong ? 0 : Double(away) * 9))
            case .bountyBoard: content.opacity(Double(min(1, progress * 3))).rotationEffect(.degrees(isLong ? 0 : Double(away) * tilt), anchor: UnitPoint(x: 0.5, y: 0)).offset(y: away * -14)
            case .inGame: content.opacity(Double(progress)).scaleEffect(1 - away * 0.03, anchor: isLong ? .top : .center)
            case .mayhem: content.opacity(Double(min(1, progress * 2.4))).scaleEffect(1 + away * (isLong ? 0.04 : 0.16), anchor: isLong ? .top : .center).rotationEffect(.degrees(isLong ? 0 : Double(away) * tilt))
            case .roster: content.opacity(Double(min(1, progress * 1.8))).offset(y: away * 46)
            // Unfolded, slid in, brought up in the tray, stuck on, let down on its nail.
            case .ionia: content.opacity(Double(min(1, progress * 2))).scaleEffect(x: 1 - away * (isLong ? 0 : 0.30), y: 1, anchor: .leading).brightness(Double(away) * -0.18)
            case .piltover: content.opacity(Double(min(1, progress * 2.2))).offset(x: away * -44)
            case .shadowIsles: content.opacity(Double(min(1, progress * 1.4))).brightness(Double(away) * 0.35).blur(radius: isLong ? 0 : away * 5)
            case .starGuardian: content.opacity(Double(min(1, progress * 2))).scaleEffect(1 + away * (isLong ? 0.02 : 0.12), anchor: isLong ? .top : .center).rotationEffect(.degrees(isLong ? 0 : Double(away) * tilt * 0.5))
            case .freljord: content.opacity(Double(min(1, progress * 2.4))).offset(y: away * -46).rotationEffect(.degrees(isLong ? 0 : Double(away) * tilt * 0.3), anchor: .top)
            }
        }
        .onAppear {
            guard isActive, !reduceMotion, !isStill, let delay = EntranceClock.next() else { return }
            tilt = SkinSeed.next() % 2 == 0 ? 7 : -7
            progress = 0
            withAnimation(skin.arrive.delay(delay)) { progress = 1 }
        }
    }
}

// MARK: - Checkbox

struct SkinToggleStyle: ToggleStyle {
    func makeBody(configuration: Configuration) -> some View {
        Button {
            withAnimation(AppTheme.skin.select) { configuration.isOn.toggle() }
        } label: {
            HStack(spacing: 7) {
                SkinToggle(isOn: configuration.isOn, height: 16)
                configuration.label.font(AppTheme.font(12.5)).foregroundStyle(AppTheme.inkPrimary)
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(.isToggle)
        .accessibilityValue(configuration.isOn ? "On" : "Off")
    }
}

// MARK: - Loading

/// Waiting, in the skin's own terms: light moving round a rose window, a turning sun, a spun coin, a cooldown, a burning fuse, a loading bar.
struct SkinSpinner: View {
    var size: CGFloat = 18
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        let skin = AppTheme.skin
        SkinTicker(every: 1 / 24, isPaused: reduceMotion) { time in
            let t = reduceMotion ? 0.35 : time.timeIntervalSinceReferenceDate
            Canvas { context, box in Self.draw(context, CGRect(origin: .zero, size: box).insetBy(dx: 2, dy: 2), skin, t) }
        }
        .frame(width: size + 4, height: size + 4)
        .accessibilityLabel("Loading")
    }

    nonisolated static func draw(_ c: GraphicsContext, _ r: CGRect, _ skin: AppSkin, _ t: Double) {
        let p = r.center, R = min(r.width, r.height) / 2
        switch skin {
        case .stainedGlass:
            let glass: [UInt32] = [0x2D63C6, 0xB9252C, 0xE9AF38, 0x3E8C55, 0x7D4BC0, 0xE07A2C, 0x2FA3B8, 0xB63A7C]
            c.fill(Path(ellipseIn: r), GlassCraft.lead)
            for i in 0..<8 {
                let petal = SkinPath.petal(p, inner: R * 0.30, outer: R * 0.92, angle: Double(i) * 45, half: 22.5, gap: max(0.8, R * 0.07))
                let phase = (t * 1.3 - Double(i) / 8).truncatingRemainder(dividingBy: 1), light = max(0, 1 - abs(phase - 0.5) * 3)
                c.fill(petal, Color(hex: glass[i]).opacity(0.42 + 0.58 * light))
                c.fill(petal, Color.white.opacity(0.45 * light))
            }
            c.fill(SkinPath.circle(p, R * 0.2), Color(hex: 0xF6EDCC))
        case .arcana:
            var turn = c
            turn.translateBy(x: p.x, y: p.y)
            turn.rotate(by: .degrees(t * 60))
            ArcanaCraft.sun(turn, .zero, R * 0.92, face: false, line: max(0.8, R * 0.06))
        case .bountyBoard:
            var coin = c
            coin.translateBy(x: p.x, y: p.y)
            coin.scaleBy(x: max(0.08, abs(cos(t * 3.4))), y: 1)
            BountyCraft.coinRim(coin, .zero, R * 0.94)
            coin.fill(SkinPath.star(.zero, R * 0.5, points: 5, waist: 0.45), Color(hex: 0x6B4508))
        case .inGame:
            let slot = SkinPath.cut(r, R * 0.24), share = (t * 0.8).truncatingRemainder(dividingBy: 1)
            c.fill(slot, Color(hex: 0x2B5A78))
            var shade = c
            shade.clip(to: slot)
            var wedge = Path()
            wedge.move(to: p)
            wedge.addArc(center: p, radius: R * 2, startAngle: .degrees(-90 + share * 360), endAngle: .degrees(270), clockwise: false)
            wedge.closeSubpath()
            shade.fill(wedge, .black.opacity(0.72))
            shade.stroke(SkinPath.line(p, .dial(p, R * 2, CGFloat(-90 + share * 360))), .white.opacity(0.8), 1)
            c.stroke(slot, HudCraft.key, max(2, R * 0.2))
            c.stroke(slot, with: HudCraft.bronze(r, lit: true), lineWidth: max(1, R * 0.11))
        case .mayhem:
            let frame = Int(t * 8), ink = c.environment.colorScheme == .light ? MayhemCraft.ink : MayhemCraft.white
            let share = (t * 0.7).truncatingRemainder(dividingBy: 1)
            let ring = SkinPath.ragged(p, R * 0.74, seed: frame % 4 + 3, rough: R * 0.05, points: 22)
            c.stroke(ring.trimmedPath(from: share, to: 1), ink, max(1.6, R * 0.17), cap: .round)
            let tip = CGPoint.dial(p, R * 0.74, CGFloat(share * 360))
            c.fill(SkinPath.star(tip, R * 0.42, points: 7, waist: 0.4, turn: Double(frame) * 23), MayhemCraft.pink)
            c.fill(SkinPath.star(tip, R * 0.22, points: 5, waist: 0.4, turn: Double(frame) * 40), MayhemCraft.yellow)
        case .roster:
            let ink = AppTheme.inkPrimary
            for i in 0..<5 {
                let w = r.width / 5, phase = (t * 0.9 - Double(i) * 0.12).truncatingRemainder(dividingBy: 1), k = CGFloat(max(0.16, sin(max(0, phase) * .pi)))
                c.fill(Path(CGRect(x: r.minX + CGFloat(i) * w + w * 0.14, y: r.maxY - r.height * k, width: w * 0.72, height: r.height * k)), i == 2 ? RosterCraft.gold : ink)
            }
        default:
            if let realm = skin.realm { RealmMarks.spinner(c, r, t, realm) }
        }
    }
}

// MARK: - Limits

/// Gives its content no more room than this and takes no more itself than the content uses.
struct AtMost: Layout {
    let width, height: CGFloat

    private func offer(_ proposal: ProposedViewSize) -> ProposedViewSize {
        ProposedViewSize(width: min(proposal.width ?? width, width), height: min(proposal.height ?? height, height))
    }

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize { subviews.first?.sizeThatFits(offer(proposal)) ?? .zero }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        subviews.first?.place(at: bounds.origin, proposal: ProposedViewSize(bounds.size))
    }
}

// MARK: - Wrapping row

/// Puts its views side by side and continues on the next line when there is no room.
struct FlowRow: Layout {
    var spacing: CGFloat = 9
    var lineSpacing: CGFloat = 9
    var alignment: HorizontalAlignment = .leading

    private func lines(_ width: CGFloat, _ subviews: Subviews) -> [(range: Range<Int>, width: CGFloat, height: CGFloat)] {
        var lines: [(Range<Int>, CGFloat, CGFloat)] = [], start = 0, x: CGFloat = 0, h: CGFloat = 0
        for (i, view) in subviews.enumerated() {
            let size = view.sizeThatFits(ProposedViewSize(width: width.isFinite ? width : nil, height: nil))
            if i > start, x + spacing + size.width > width + 0.5 {
                lines.append((start..<i, x, h))
                (start, x, h) = (i, size.width, size.height)
            } else {
                x += (i > start ? spacing : 0) + size.width
                h = max(h, size.height)
            }
        }
        if start < subviews.count { lines.append((start..<subviews.count, x, h)) }
        return lines
    }

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let lines = lines(proposal.width ?? .infinity, subviews)
        return CGSize(width: lines.map(\.width).max() ?? 0, height: lines.reduce(0) { $0 + $1.height } + lineSpacing * CGFloat(max(0, lines.count - 1)))
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        var y = bounds.minY
        for line in lines(bounds.width, subviews) {
            var x = bounds.minX
            if alignment == .center { x += (bounds.width - line.width) / 2 } else if alignment == .trailing { x += bounds.width - line.width }
            for i in line.range {
                let size = subviews[i].sizeThatFits(ProposedViewSize(width: bounds.width, height: nil))
                subviews[i].place(at: CGPoint(x: x, y: y + (line.height - size.height) / 2), proposal: ProposedViewSize(size))
                x += size.width + spacing
            }
            y += line.height + lineSpacing
        }
    }
}
