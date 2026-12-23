import SwiftUI

/// The small symbols of the interface, drawn in the skin's own line instead of the system's.
struct SkinGlyph: View {
    enum Kind: String, CaseIterable {
        case search, close, left, right, up, down, check, refresh, back, spark, star, question, plus, person, addPerson, window, handle, house
        case copy, export, trash, play, pause, eye, sword, chart, gear, book, trophy, bell, bolt, moon, crown, list, link, heart, flag, lock
        case pulse, cards, sliders, map, flame, monitor, warning, swap

        /// The system names used across the views.
        init?(systemName: String) {
            switch systemName {
            case "magnifyingglass": self = .search
            case "xmark", "xmark.circle", "xmark.circle.fill": self = .close
            case "chevron.left": self = .left
            case "chevron.right": self = .right
            case "chevron.up": self = .up
            case "chevron.down": self = .down
            case "checkmark", "checkmark.circle", "checkmark.circle.fill": self = .check
            case "arrow.clockwise", "arrow.triangle.2.circlepath": self = .refresh
            case "arrow.counterclockwise": self = .back
            case "sparkles", "wand.and.stars": self = .spark
            case "star.fill", "star": self = .star
            case "questionmark", "questionmark.circle": self = .question
            case "plus": self = .plus
            case "waveform.path.ecg": self = .pulse
            case "sparkles.rectangle.stack", "sparkles.rectangle.stack.fill": self = .cards
            case "slider.horizontal.3": self = .sliders
            case "map", "map.fill": self = .map
            case "flame", "flame.fill": self = .flame
            case "desktopcomputer": self = .monitor
            case "exclamationmark.triangle", "exclamationmark.triangle.fill", "bolt.trianglebadge.exclamationmark.fill": self = .warning
            case "arrow.left.arrow.right": self = .swap
            case "person", "person.fill", "person.crop.rectangle", "person.crop.rectangle.fill", "person.text.rectangle", "person.text.rectangle.fill", "person.crop.circle": self = .person
            case "person.badge.plus": self = .addPerson
            case "person.2", "person.2.fill", "person.3", "person.3.fill": self = .addPerson
            case "macwindow.on.rectangle", "macwindow", "pip", "rectangle.on.rectangle", "menubar.rectangle": self = .window
            case "line.3.horizontal": self = .handle
            case "house", "house.fill": self = .house
            case "doc.on.doc", "doc.on.clipboard": self = .copy
            case "square.and.arrow.up", "square.and.arrow.down": self = .export
            case "trash", "trash.fill": self = .trash
            case "play.fill", "play": self = .play
            case "pause.fill", "pause": self = .pause
            case "eye", "eye.fill", "eye.slash", "eye.slash.fill": self = .eye
            case "chart.bar", "chart.bar.fill", "chart.line.uptrend.xyaxis", "chart.xyaxis.line", "chart.bar.xaxis": self = .chart
            case "gearshape", "gearshape.fill", "gear": self = .gear
            case "book", "book.fill", "books.vertical", "books.vertical.fill", "archivebox", "archivebox.fill", "clock.arrow.circlepath": self = .book
            case "trophy", "trophy.fill", "rosette", "medal", "medal.fill": self = .trophy
            case "bell", "bell.fill": self = .bell
            case "bolt", "bolt.fill": self = .bolt
            case "moon", "moon.fill", "circle.slash", "wifi.slash": self = .moon
            case "crown", "crown.fill": self = .crown
            case "list.bullet", "list.star", "square.grid.2x2", "square.grid.2x2.fill": self = .list
            case "link", "externaldrive.connected.to.line.below", "antenna.radiowaves.left.and.right": self = .link
            case "heart", "heart.fill": self = .heart
            case "flag", "flag.fill", "flag.checkered": self = .flag
            case "lock", "lock.fill": self = .lock
            default: return nil
            }
        }

        /// Lines and filled parts on a 24 by 24 grid.
        var drawing: (lines: [[CGPoint]], curves: Path, fills: Path) {
            func p(_ v: CGFloat...) -> [CGPoint] { stride(from: 0, to: v.count - 1, by: 2).map { CGPoint(x: v[$0], y: v[$0 + 1]) } }
            var curves = Path(), fills = Path(), lines: [[CGPoint]] = []
            func arc(_ x: CGFloat, _ y: CGFloat, _ r: CGFloat, _ a: Double, _ b: Double) {
                var part = Path()
                part.addArc(center: CGPoint(x: x, y: y), radius: r, startAngle: .degrees(a), endAngle: .degrees(b), clockwise: false)
                curves.addPath(part)
            }
            func dot(_ x: CGFloat, _ y: CGFloat, _ r: CGFloat) { fills.addEllipse(in: CGRect(center: CGPoint(x: x, y: y), radius: r)) }
            switch self {
            case .search: arc(10, 10, 6.5, 0, 360); lines = [p(15, 15, 21, 21)]
            case .close: lines = [p(5, 5, 19, 19), p(19, 5, 5, 19)]
            case .left: lines = [p(15, 4, 7, 12, 15, 20)]
            case .right: lines = [p(9, 4, 17, 12, 9, 20)]
            case .up: lines = [p(4, 15, 12, 7, 20, 15)]
            case .down: lines = [p(4, 9, 12, 17, 20, 9)]
            case .check: lines = [p(4, 13, 9.5, 19, 20, 5)]
            case .refresh: arc(12, 12, 7.5, -40, 250); lines = [p(17, 2.5, 18.2, 7.6, 13, 8.6)]
            case .back: arc(12, 12, 7.5, -70, 220); lines = [p(7, 2.5, 5.8, 7.6, 11, 8.6)]
            case .spark: fills.addPath(SkinPath.star(CGPoint(x: 10, y: 13), 9, waist: 0.28)); fills.addPath(SkinPath.star(CGPoint(x: 19, y: 5), 4.4, waist: 0.3))
            case .star: fills.addPath(SkinPath.star(CGPoint(x: 12, y: 12.8), 10.5, points: 5, waist: 0.44))
            case .question: arc(12, 8.4, 4.8, -180, 60); lines = [p(14.6, 12.4, 12, 14.6, 12, 16.6)]; dot(12, 20.6, 1.5)
            case .plus: lines = [p(12, 4, 12, 20), p(4, 12, 20, 12)]
            case .person: arc(12, 7.6, 4.2, 0, 360); arc(12, 21, 8, 180, 360)
            case .addPerson: arc(9.5, 7.6, 4, 0, 360); arc(9.5, 21, 7.4, 180, 360); lines = [p(19.5, 8, 19.5, 16), p(15.5, 12, 23.5, 12)]
            case .window: lines = [p(3, 8, 3, 21, 17, 21, 17, 8, 3, 8), p(7, 8, 7, 3, 21, 3, 21, 16, 17, 16)]
            case .handle: lines = [p(4, 7, 20, 7), p(4, 12, 20, 12), p(4, 17, 20, 17)]
            case .house: lines = [p(3, 12, 12, 4, 21, 12), p(6, 11, 6, 20.5, 18, 20.5, 18, 11), p(10.4, 20.5, 10.4, 15, 13.6, 15, 13.6, 20.5)]
            case .copy: lines = [p(4, 8, 4, 21, 15, 21, 15, 8, 4, 8), p(8.5, 8, 8.5, 3, 20, 3, 20, 16.5, 15, 16.5)]
            case .export: lines = [p(12, 15, 12, 3), p(7, 8, 12, 3, 17, 8), p(4, 13, 4, 21, 20, 21, 20, 13)]
            case .trash: lines = [p(4, 6.5, 20, 6.5), p(9, 6.5, 9.6, 3, 14.4, 3, 15, 6.5), p(6, 6.5, 7.2, 21, 16.8, 21, 18, 6.5), p(10.2, 10.5, 10.6, 17), p(13.8, 10.5, 13.4, 17)]
            case .play: fills.addPath(SkinPath.polyline(p(7, 4, 20, 12, 7, 20), closed: true))
            case .pause: fills.addRect(CGRect(x: 6, y: 4, width: 4.4, height: 16)); fills.addRect(CGRect(x: 13.6, y: 4, width: 4.4, height: 16))
            case .eye:
                curves.move(to: CGPoint(x: 2, y: 12)); curves.addQuadCurve(to: CGPoint(x: 22, y: 12), control: CGPoint(x: 12, y: 1.5))
                curves.addQuadCurve(to: CGPoint(x: 2, y: 12), control: CGPoint(x: 12, y: 22.5)); dot(12, 12, 3.4)
            case .sword: lines = [p(20, 3.5, 8.5, 15), p(5, 12, 12, 19), p(8, 16, 3.5, 20.5)]
            case .chart: lines = [p(5, 21, 5, 13), p(12, 21, 12, 4), p(19, 21, 19, 9)]
            case .gear: arc(12, 12, 5.8, 0, 360); dot(12, 12, 1.8); lines = (0..<8).map { [CGPoint.dial(CGPoint(x: 12, y: 12), 6.6, CGFloat($0) * 45), .dial(CGPoint(x: 12, y: 12), 10, CGFloat($0) * 45)] }
            case .book: lines = [p(12, 6, 12, 20), p(12, 6, 8, 4, 3, 4, 3, 18, 8, 18, 12, 20, 16, 18, 21, 18, 21, 4, 16, 4, 12, 6)]
            case .trophy: lines = [p(7, 3, 7, 9, 9.6, 13, 14.4, 13, 17, 9, 17, 3, 7, 3), p(12, 13, 12, 18), p(7.6, 20.6, 16.4, 20.6), p(7, 5, 3, 5, 4, 9.5, 7.6, 10.4), p(17, 5, 21, 5, 20, 9.5, 16.4, 10.4)]
            case .bell: lines = [p(4, 18, 6, 15, 6.6, 9, 9, 5.4, 12, 4.6, 15, 5.4, 17.4, 9, 18, 15, 20, 18, 4, 18)]; dot(12, 21, 1.8)
            case .bolt: fills.addPath(SkinPath.polyline(p(14, 2, 5, 13.5, 11, 13.5, 9, 22, 19, 9.6, 12.6, 9.6), closed: true))
            case .moon: fills.addPath(SkinPath.crescent(CGPoint(x: 13.5, y: 12), 9.5))
            case .crown: lines = [p(4, 19, 3, 7, 8, 12, 12, 4, 16, 12, 21, 7, 20, 19, 4, 19)]
            case .list: lines = [p(8.5, 6, 21, 6), p(8.5, 12, 21, 12), p(8.5, 18, 21, 18)]; dot(4, 6, 1.6); dot(4, 12, 1.6); dot(4, 18, 1.6)
            case .link: arc(8.4, 12, 5, 60, 300); arc(15.6, 12, 5, -120, 120); lines = [p(8.4, 12, 15.6, 12)]
            case .heart: fills.addPath(SkinPath.polyline(p(12, 21, 3, 12, 2.6, 7.6, 5.4, 4.4, 9, 4.6, 12, 8, 15, 4.6, 18.6, 4.4, 21.4, 7.6, 21, 12), closed: true))
            case .flag: lines = [p(5, 22, 5, 3, 19, 3, 15.4, 8, 19, 13, 5, 13)]
            case .lock: lines = [p(5, 11, 5, 21, 19, 21, 19, 11, 5, 11)]; arc(12, 10.6, 4.4, 180, 360); dot(12, 16, 1.8)
            case .pulse: lines = [p(2, 13, 7, 13, 10, 5, 14, 20, 17, 13, 22, 13)]
            case .cards: lines = [p(3, 6, 3, 21, 13, 21, 13, 6, 3, 6), p(8, 6, 9, 3, 20.5, 5, 18, 18, 13, 17.4)]; fills.addPath(SkinPath.star(CGPoint(x: 8, y: 13.5), 3.6))
            case .sliders: lines = [p(3, 6, 21, 6), p(3, 12, 21, 12), p(3, 18, 21, 18)]; dot(8, 6, 2.8); dot(16, 12, 2.8); dot(10, 18, 2.8)
            case .map: lines = [p(3, 6, 9, 3.4, 15, 6, 21, 3.4, 21, 18, 15, 20.6, 9, 18, 3, 20.6, 3, 6), p(9, 3.4, 9, 18), p(15, 6, 15, 20.6)]
            case .flame:
                fills.move(to: CGPoint(x: 12, y: 2)); fills.addCurve(to: CGPoint(x: 19, y: 15), control1: CGPoint(x: 12.6, y: 7), control2: CGPoint(x: 19, y: 9))
                fills.addCurve(to: CGPoint(x: 5, y: 15), control1: CGPoint(x: 19, y: 24.4), control2: CGPoint(x: 5, y: 24.4))
                fills.addCurve(to: CGPoint(x: 9, y: 9), control1: CGPoint(x: 5, y: 12), control2: CGPoint(x: 7, y: 11)); fills.addCurve(to: CGPoint(x: 12, y: 2), control1: CGPoint(x: 11, y: 7), control2: CGPoint(x: 12, y: 5))
            case .monitor: lines = [p(2.5, 4, 2.5, 16.4, 21.5, 16.4, 21.5, 4, 2.5, 4), p(12, 16.4, 12, 20.6), p(7, 20.6, 17, 20.6)]
            case .warning: lines = [p(12, 3, 22, 20.6, 2, 20.6, 12, 3, 13, 4.8), p(12, 9.4, 12, 14.4)]; dot(12, 17.6, 1.3)
            case .swap: lines = [p(4, 8, 20, 8), p(16, 4, 20, 8, 16, 12), p(20, 16, 4, 16), p(8, 12, 4, 16, 8, 20)]
            }
            return (lines, curves, fills)
        }
    }

    private let kind: Kind?
    private let systemName: String?
    private let size: CGFloat

    init(_ kind: Kind, size: CGFloat = 12) {
        self.kind = kind
        systemName = nil
        self.size = size
    }

    init(systemName: String, size: CGFloat = 12) {
        kind = Kind(systemName: systemName)
        self.systemName = systemName
        self.size = size
    }

    var body: some View {
        if let kind {
            let skin = AppTheme.skin
            Canvas { context, box in Self.draw(kind, skin, in: CGRect(origin: .zero, size: box).insetBy(dx: 1.5, dy: 1.5), context) }
                .frame(width: size + 3, height: size + 3)
                .accessibilityHidden(true)
        } else if let systemName {
            Image(systemName: systemName).font(.system(size: size, weight: .semibold))
        }
    }

    nonisolated static func draw(_ kind: Kind, _ skin: AppSkin, in r: CGRect, _ context: GraphicsContext, ink: GraphicsContext.Shading = .foreground) {
        let d = kind.drawing, k = min(r.width, r.height) / 24
        let fit = CGAffineTransform(translationX: r.midX - 12 * k, y: r.midY - 12 * k).scaledBy(x: k, y: k)
        let weight: CGFloat, cap: CGLineCap, join: CGLineJoin
        switch skin {
        case .stainedGlass: (weight, cap, join) = (3.0, .butt, .round)
        case .arcana: (weight, cap, join) = (2.4, .round, .round)
        case .bountyBoard: (weight, cap, join) = (3.8, .butt, .miter)
        case .inGame: (weight, cap, join) = (3.0, .butt, .miter)
        case .mayhem: (weight, cap, join) = (3.2, .round, .round)
        case .roster: (weight, cap, join) = (2.8, .butt, .miter)
        default: (weight, cap, join) = skin.realm.map(RealmMarks.pen) ?? (2.8, .round, .round)
        }
        let style = StrokeStyle(lineWidth: max(1.1, weight * k), lineCap: cap, lineJoin: join)
        var random = SkinRandom(kind.rawValue.count * 7 + 3)
        for line in d.lines {
            let points = skin == .mayhem ? SkinPath.jitter(line, 1.1, &random) : line
            context.stroke(SkinPath.polyline(points).applying(fit), with: ink, style: style)
        }
        if !d.curves.isEmpty { context.stroke(d.curves.applying(fit), with: ink, style: style) }
        if !d.fills.isEmpty { context.fill(d.fills.applying(fit), with: ink) }
    }
}
