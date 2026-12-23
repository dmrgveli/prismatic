import AppKit
import QuartzCore
import SwiftUI

/// Changes the skin of the app. The old interface leaves the way the new skin would take it away: it breaks like a pane, is turned over
/// card by card, torn off the wall, pushed back by sight, ripped to strips, lowered like the seats of the loading screen, painted over,
/// parted like the doors of a lift, taken by the mist, closed in a star or unravelled.
@MainActor
enum SkinSwitcher {
    private static var curtain: SwitchCurtain?

    static func select(_ skin: AppSkin) {
        let state = ThemeState.shared
        guard skin != state.skin else { return }
        if let realm = skin.realm { RealmAssets.warm(realm, state.mode) }
        // Every look introduces itself with the sound it makes when something moves.
        Soundscape.shared.play(.swap, skin: skin)
        curtain?.close()
        guard let window = NSApp?.windows.first(where: { $0.isVisible && $0.canBecomeMain && !($0 is NSPanel) && !$0.isMiniaturized }), let fresh = SwitchCurtain(over: window) else {
            curtain = nil
            state.skin = skin
            return
        }
        curtain = fresh
        state.skin = skin
        // The new interface is drawn behind the picture of the old one first. Only then does the picture go.
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.07) {
            fresh.leave(as: NSWorkspace.shared.accessibilityDisplayShouldReduceMotion ? nil : skin) { if curtain === fresh { curtain = nil } }
        }
    }
}

/// A picture of the window as it was, in a window of its own in front of it, so that its pieces may fly past the edges.
/// The movement is handed to Core Animation as a whole and stays smooth while the new interface is still being built.
@MainActor
final class SwitchCurtain {
    private let panel: NSPanel
    private let root = CALayer()
    private let picture: CGImage
    private let scale: CGFloat
    /// The window inside the panel, measured from the top left.
    private let area: CGRect
    private let focus: CGPoint
    private var random = SkinRandom(23)

    private static let margin: CGFloat = 240

    init?(over window: NSWindow) {
        // Drawn without the help of the graphics chip, so it takes as long as it has pixels. Every shadow and every clear grain of dust or snow costs
        // as much as the whole window: with them it took three seconds and more. Nobody misses them for a moment.
        guard let content = window.contentView, content.bounds.width > 60 else { return nil }
        let fine = min(window.backingScaleFactor, 1.4), size = content.bounds.size
        guard let rep = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: Int(size.width * fine), pixelsHigh: Int(size.height * fine), bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0) else { return nil }
        rep.size = size
        let scenery = Self.scenery(in: content), shadows = content.layer.map(Self.shadows) ?? []
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        scenery.forEach { $0.isHidden = true }
        shadows.forEach { $0.layer.shadowOpacity = 0 }
        content.cacheDisplay(in: content.bounds, to: rep)
        shadows.forEach { $0.layer.shadowOpacity = $0.strength }
        scenery.forEach { $0.isHidden = false }
        CATransaction.commit()
        // The three buttons of the window are not part of its content.
        if let context = NSGraphicsContext(bitmapImageRep: rep) {
            NSGraphicsContext.saveGraphicsState()
            NSGraphicsContext.current = context
            for kind in [NSWindow.ButtonType.closeButton, .miniaturizeButton, .zoomButton] {
                guard let button = window.standardWindowButton(kind), !button.isHidden, let small = button.bitmapImageRepForCachingDisplay(in: button.bounds) else { continue }
                button.cacheDisplay(in: button.bounds, to: small)
                var place = button.convert(button.bounds, to: content)
                if content.isFlipped { place.origin.y = content.bounds.height - place.maxY }
                small.draw(in: place, from: .zero, operation: .sourceOver, fraction: 1, respectFlipped: false, hints: nil)
            }
            NSGraphicsContext.restoreGraphicsState()
        }
        guard let image = rep.cgImage else { return nil }
        picture = image
        scale = CGFloat(image.width) / content.bounds.width
        let m = Self.margin, frame = window.convertToScreen(content.convert(content.bounds, to: nil))
        area = CGRect(origin: CGPoint(x: m, y: m), size: frame.size)
        let mouse = NSEvent.mouseLocation
        focus = frame.contains(mouse) ? CGPoint(x: m + mouse.x - frame.minX, y: m + frame.maxY - mouse.y) : CGPoint(x: m + frame.width / 2, y: m + frame.height / 2)

        panel = NSPanel(contentRect: frame.insetBy(dx: -m, dy: -m), styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.hasShadow = false
        panel.ignoresMouseEvents = true
        panel.isReleasedWhenClosed = false
        panel.animationBehavior = .none
        panel.collectionBehavior = [.fullScreenAuxiliary, .ignoresCycle, .transient]
        panel.level = window.level
        let host = NSView(frame: CGRect(origin: .zero, size: panel.frame.size)), base = CALayer()
        host.layer = base
        host.wantsLayer = true
        // AppKit decides about the orientation of a view's own layer, so everything is measured inside a second one.
        root.frame = host.bounds
        root.isGeometryFlipped = true
        base.addSublayer(root)
        let whole = CALayer()
        whole.contents = image
        whole.frame = area
        whole.cornerRadius = Self.corner
        whole.masksToBounds = true
        root.addSublayer(whole)
        panel.contentView = host
        window.addChildWindow(panel, ordered: .above)
        panel.orderFront(nil)
        CATransaction.flush()
    }

    private static func scenery(in view: NSView) -> [CALayer] {
        if let air = view as? AmbienceView { return air.layer.map { $0.isHidden ? [] : [$0] } ?? [] }
        return view.subviews.flatMap(scenery)
    }

    private static func shadows(in layer: CALayer) -> [(layer: CALayer, strength: Float)] {
        (layer.shadowOpacity > 0 ? [(layer, layer.shadowOpacity)] : []) + (layer.sublayers ?? []).flatMap(shadows)
    }

    private static let corner: CGFloat = 16

    /// For pictures of the movement without a screen.
    var stage: CALayer { root }

    func close() {
        panel.parent?.removeChildWindow(panel)
        panel.orderOut(nil)
    }

    func leave(as skin: AppSkin?, done: @escaping () -> Void) {
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        CATransaction.setCompletionBlock { [self] in
            close()
            done()
        }
        let whole = root.sublayers?.first
        var perspective = CATransform3DIdentity
        perspective.m34 = -1 / 1100
        root.sublayerTransform = perspective
        switch skin {
        case .stainedGlass: shatter()
        case .arcana: turnCards()
        case .bountyBoard: tearDown()
        case .inGame: openSight(whole)
        case .mayhem: ripStrips()
        case .roster: lowerSeats()
        case .ionia: foldUp()
        case .piltover: closeRays(whole)
        case .shadowIsles: overexpose(whole)
        case .starGuardian: turnLeaf(whole)
        case .freljord: blowAway()
        case nil: if let whole { run(whole, [fade(1, 0, 0, 0.22)], for: 0.22) }
        }
        if let skin, ![.inGame, .piltover, .shadowIsles, .starGuardian].contains(skin) { whole?.removeFromSuperlayer() }
        CATransaction.commit()
    }

    // MARK: The ways

    /// The old interface was a pane. It cracks where the pointer is, light falls through, and the pieces come down.
    private func shatter() {
        let spokes = 13, rings: [CGFloat] = [0, 0.07, 0.17, 0.31, 0.50, 0.76, 1.12, 1.6], far = hypot(area.width, area.height) * 0.72
        let angles = (0..<spokes).map { CGFloat($0) / CGFloat(spokes) * 360 + random.range(-9, 9) }
        var nodes: [[CGPoint]] = []
        for (k, ring) in rings.enumerated() { nodes.append(angles.map { k == 0 ? focus : CGPoint.dial(focus, far * ring * random.range(0.86, 1.14), $0 + random.range(-4, 4)) }) }
        for k in 0..<rings.count - 1 {
            for i in 0..<spokes {
                let j = (i + 1) % spokes
                guard let shard = piece(SkinPath.polyline([nodes[k][i], nodes[k][j], nodes[k + 1][j], nodes[k + 1][i]], closed: true).cgPath, finish: { context, path in
                    context.addPath(path)
                    context.setStrokeColor(CGColor(srgbRed: 1, green: 1, blue: 1, alpha: 0.55))
                    context.setLineWidth(1.6)
                    context.strokePath()
                }) else { continue }
                let away = CGPoint(x: shard.position.x - focus.x, y: shard.position.y - focus.y), distance = hypot(away.x, away.y) / far
                let start = 0.10 + Double(distance) * 0.22 + Double(random.range(0, 0.07)), time = 0.66 + Double(random.range(0, 0.18))
                run(shard, [
                    move(shard.position, CGPoint(x: shard.position.x + away.x * 0.22 + random.range(-46, 46), y: shard.position.y + area.height * 0.8 + 200), start, time, .fall),
                    spin("x", random.range(-2.4, 2.4), start, time), spin("y", random.range(-2.0, 2.0), start, time), spin("z", random.range(-0.9, 0.9), start, time),
                    fade(1, 0, start + time * 0.62, time * 0.38)
                ], for: start + time)
            }
        }
        light([CGColor(srgbRed: 1, green: 0.95, blue: 0.78, alpha: 0.95), CGColor(srgbRed: 1, green: 0.76, blue: 0.28, alpha: 0.45), CGColor(srgbRed: 1, green: 0.76, blue: 0.28, alpha: 0)], from: 0.8, for: 0.55)
    }

    /// The old interface lies on the cloth as cards. They are turned over one after another and swept off.
    private func turnCards() {
        let columns = max(4, Int((area.width / 176).rounded())), rows = max(2, Int((area.height / 280).rounded())), w = area.width / CGFloat(columns), h = area.height / CGFloat(rows)
        let renderer = ImageRenderer(content: TarotBack().padding(-18).frame(width: w - 5, height: h - 5))
        renderer.scale = scale
        let back = renderer.cgImage
        for row in 0..<rows {
            for column in 0..<columns {
                let box = CGRect(x: area.minX + CGFloat(column) * w, y: area.minY + CGFloat(row) * h, width: w, height: h).insetBy(dx: 1, dy: 1)
                guard let face = piece(CGPath(roundedRect: box, cornerWidth: 9, cornerHeight: 9, transform: nil), finish: { context, path in
                    context.addPath(path)
                    context.setStrokeColor(CGColor(srgbRed: 0.96, green: 0.92, blue: 0.81, alpha: 1))
                    context.setLineWidth(7)
                    context.strokePath()
                }) else { continue }
                let card = CATransformLayer()
                card.frame = box
                face.removeFromSuperlayer()
                face.isDoubleSided = false
                face.position = CGPoint(x: box.width / 2, y: box.height / 2)
                let reverse = CALayer()
                reverse.frame = CGRect(origin: .zero, size: box.size)
                reverse.contents = back
                reverse.isDoubleSided = false
                reverse.transform = CATransform3DMakeRotation(.pi, 0, 1, 0)
                card.addSublayer(face)
                card.addSublayer(reverse)
                root.addSublayer(card)
                let turn = Double(row + column) * 0.034 + Double(random.range(0, 0.03)), sweep = 0.56 + Double(columns - column) * 0.022 + Double(row) * 0.03
                let leaving = CGPoint(x: card.position.x + area.width * 0.9 + 260, y: card.position.y + area.height * 0.14 + random.range(-60, 60))
                run(card, [value("transform.rotation.y", 0, CGFloat.pi, turn, 0.34, .turn), move(card.position, leaving, sweep, 0.46, .fall), spin("z", random.range(0.3, 0.8), sweep, 0.46)], for: sweep + 0.46)
            }
        }
    }

    /// The old interface was a sheet of paper on the wall. It is torn in two; both halves swing on their nails for a moment and drop.
    private func tearDown() {
        let top = area.minX + area.width * 0.60, bottom = area.minX + area.width * 0.42, n = 34
        var tear: [CGPoint] = []
        for i in 0...n {
            let t = CGFloat(i) / CGFloat(n), wander = sin(t * 7) * 16
            tear.append(CGPoint(x: top + (bottom - top) * t + wander + random.range(-9, 9), y: area.minY + area.height * t))
        }
        let halves: [(points: [CGPoint], nail: CGPoint, side: CGFloat)] = [
            ([CGPoint(x: area.minX, y: area.minY)] + tear + [CGPoint(x: area.minX, y: area.maxY)], CGPoint(x: area.minX + 40, y: area.minY + 26), 1),
            ([CGPoint(x: area.maxX, y: area.minY)] + tear + [CGPoint(x: area.maxX, y: area.maxY)], CGPoint(x: area.maxX - 40, y: area.minY + 26), -1)
        ]
        for (i, half) in halves.enumerated() {
            let edge = SkinPath.polyline(tear).cgPath
            guard let sheet = piece(SkinPath.polyline(half.points, closed: true).cgPath, finish: { context, path in
                context.addPath(path)
                context.clip()
                context.addPath(edge)
                context.setStrokeColor(CGColor(srgbRed: 0.93, green: 0.87, blue: 0.72, alpha: 1))
                context.setLineWidth(15)
                context.setLineJoin(.round)
                context.strokePath()
                context.addPath(edge)
                context.setStrokeColor(CGColor(srgbRed: 0.76, green: 0.67, blue: 0.48, alpha: 0.8))
                context.setLineWidth(5)
                context.strokePath()
            }) else { continue }
            sheet.shadowOpacity = 0.55
            sheet.shadowRadius = 14
            sheet.shadowOffset = CGSize(width: 0, height: 10)
            // It hangs on the nail in its outer corner.
            let frame = sheet.frame
            sheet.anchorPoint = CGPoint(x: (half.nail.x - frame.minX) / frame.width, y: (half.nail.y - frame.minY) / frame.height)
            sheet.frame = frame
            let drop = 0.36 + Double(i) * 0.13, swing = half.side
            run(sheet, [
                values("transform.rotation.z", [0, swing * 0.15, swing * 0.085, swing * 0.12, swing * 0.36], [0, 0.26, 0.42, 0.52, 1], 0.02, drop + 0.5),
                move(sheet.position, CGPoint(x: sheet.position.x - swing * 60, y: sheet.position.y + area.height + 320), drop, 0.52, .fall)
            ], for: drop + 0.52)
        }
    }

    /// The old interface is the fog of war. A ward goes up and sight opens around it, with a ring of light at its edge.
    private func openSight(_ whole: CALayer?) {
        guard let whole else { return }
        let center = CGPoint(x: focus.x - area.minX, y: focus.y - area.minY), reach = hypot(max(center.x, area.width - center.x), max(center.y, area.height - center.y)) + 30, time = 0.82
        func hole(_ r: CGFloat) -> CGPath {
            let path = CGMutablePath()
            path.addRect(CGRect(origin: .zero, size: area.size).insetBy(dx: -40, dy: -40))
            path.addEllipse(in: CGRect(center: center, radius: r))
            return path
        }
        let fog = CALayer()
        fog.frame = CGRect(origin: .zero, size: area.size)
        fog.backgroundColor = CGColor(srgbRed: 0.01, green: 0.03, blue: 0.05, alpha: 1)
        fog.opacity = 0
        whole.addSublayer(fog)
        run(fog, [fade(0, 0.72, 0, 0.3)], for: time + 0.1)
        let mask = CAShapeLayer()
        mask.frame = CGRect(origin: .zero, size: area.size)
        mask.fillRule = .evenOdd
        mask.path = hole(1)
        whole.mask = mask
        run(mask, [value("path", hole(1), hole(reach), 0.08, time, .open)], for: time + 0.08)
        for (color, width, glow) in [(CGColor(srgbRed: 0.35, green: 0.72, blue: 1, alpha: 0.65), CGFloat(26), CGFloat(18)), (CGColor(srgbRed: 0.98, green: 0.84, blue: 0.5, alpha: 1), CGFloat(4), CGFloat(7))] {
            let ring = CAShapeLayer()
            ring.frame = whole.frame
            ring.fillColor = nil
            ring.strokeColor = color
            ring.lineWidth = width
            ring.shadowColor = color
            ring.shadowOpacity = 1
            ring.shadowRadius = glow
            ring.shadowOffset = .zero
            ring.path = CGPath(ellipseIn: CGRect(center: center, radius: 1), transform: nil)
            let bounds = CAShapeLayer()
            bounds.path = CGPath(roundedRect: CGRect(origin: .zero, size: area.size), cornerWidth: Self.corner, cornerHeight: Self.corner, transform: nil)
            ring.mask = bounds
            root.addSublayer(ring)
            run(ring, [value("path", CGPath(ellipseIn: CGRect(center: center, radius: 1), transform: nil), CGPath(ellipseIn: CGRect(center: center, radius: reach), transform: nil), 0.08, time, .open), fade(1, 0, 0.08 + time * 0.45, time * 0.5)], for: time + 0.08)
        }
    }

    /// The old interface was only paper pasted on. It comes off in strips, to the left and to the right.
    private func ripStrips() {
        let n = max(5, Int((area.height / 104).rounded())), h = area.height / CGFloat(n), steps = 30
        var seams: [[CGPoint]] = []
        for k in 0...n {
            seams.append((0...steps).map { i in
                let x = area.minX + area.width * CGFloat(i) / CGFloat(steps), y = area.minY + h * CGFloat(k)
                return CGPoint(x: x, y: k == 0 || k == n ? y : y + random.range(-9, 9) + sin(CGFloat(i) * 0.5 + CGFloat(k) * 2) * 7)
            })
        }
        for k in 0..<n {
            let upper = SkinPath.polyline(seams[k]).cgPath, lower = SkinPath.polyline(seams[k + 1]).cgPath
            guard let strip = piece(SkinPath.polyline(seams[k] + seams[k + 1].reversed(), closed: true).cgPath, finish: { context, path in
                context.addPath(path)
                context.clip()
                context.setStrokeColor(CGColor(srgbRed: 1, green: 1, blue: 0.98, alpha: 1))
                context.setLineWidth(9)
                context.setLineJoin(.round)
                if k > 0 { context.addPath(upper) }
                if k < n - 1 { context.addPath(lower) }
                context.strokePath()
            }) else { continue }
            strip.shadowOpacity = 0.4
            strip.shadowRadius = 6
            strip.shadowOffset = CGSize(width: 0, height: 4)
            let side: CGFloat = k % 2 == 0 ? 1 : -1, start = Double([0, 3, 1, 4, 2, 5, 6][k % 7]) * 0.052, p = strip.position
            let path = [p, CGPoint(x: p.x + side * 26, y: p.y - 5), CGPoint(x: p.x + side * 18, y: p.y), CGPoint(x: p.x + side * (area.width + 420), y: p.y + 90)]
            run(strip, [
                values("position", path.map { NSValue(point: $0) }, [0, 0.2, 0.32, 1], start, 0.6),
                values("transform.rotation.z", [0, side * 0.02, side * 0.012, side * 0.22], [0, 0.2, 0.32, 1], start, 0.6)
            ], for: start + 0.6)
        }
    }

    /// The old interface goes down like ten seats, one after the other.
    private func lowerSeats() {
        let n = 10, w = area.width / CGFloat(n)
        for i in 0..<n {
            let box = CGRect(x: area.minX + CGFloat(i) * w, y: area.minY, width: w + 0.5, height: area.height)
            guard let seat = piece(CGPath(rect: box, transform: nil), finish: { context, _ in
                context.setFillColor(CGColor(srgbRed: 0.88, green: 0.66, blue: 0.22, alpha: 1))
                context.fill(CGRect(x: box.minX, y: box.minY, width: box.width, height: 5))
            }) else { continue }
            let start = Double(abs(i - Int((focus.x - area.minX) / w))) * 0.045
            // Clipped by the window, so that they sink into the floor.
            let slot = CALayer()
            slot.frame = box
            slot.masksToBounds = true
            seat.removeFromSuperlayer()
            seat.position = CGPoint(x: box.width / 2, y: box.height / 2)
            slot.addSublayer(seat)
            root.addSublayer(slot)
            run(seat, [move(seat.position, CGPoint(x: seat.position.x, y: seat.position.y + area.height + 20), start, 0.56, .turn)], for: start + 0.56)
        }
    }

    /// The screen is folded together: the panels turn against each other and move to the middle.
    private func foldUp() {
        let n = 7, w = area.width / CGFloat(n)
        for i in 0..<n {
            let box = CGRect(x: area.minX + CGFloat(i) * w, y: area.minY, width: w + 0.6, height: area.height)
            guard let panel = piece(CGPath(rect: box, transform: nil)) else { continue }
            let shade = CALayer()
            shade.frame = panel.bounds
            shade.backgroundColor = CGColor(gray: 0, alpha: 1)
            panel.addSublayer(shade)
            run(shade, [value("opacity", 0, i % 2 == 0 ? 0.75 : 0.25, 0.02, 0.6, .turn)], for: 0.62)
            let thin = w * 0.10, end = CGPoint(x: area.midX + (CGFloat(i) - CGFloat(n - 1) / 2) * thin, y: panel.position.y)
            run(panel, [move(panel.position, end, 0.04, 0.60, .turn), value("transform.rotation.y", 0, i % 2 == 0 ? 1.46 : -1.46, 0.04, 0.60, .turn), fade(1, 0, 0.56, 0.20)], for: 0.76)
        }
    }

    /// The rays of the poster close, one after the other.
    private func closeRays(_ whole: CALayer?) {
        guard let whole else { return }
        let n = 24, o = CGPoint(x: focus.x - area.minX, y: focus.y - area.minY), far = hypot(area.width, area.height) * 1.1, time = 0.66
        func open(_ t: CGFloat) -> CGPath {
            let path = CGMutablePath()
            for i in 0..<n {
                let a = (CGFloat(i) + 0.5) * 360 / CGFloat(n), half = (180 / CGFloat(n) + 0.3) * t
                path.addPath(SkinPath.polyline([o, .dial(o, far, a - half), .dial(o, far, a + half)], closed: true).cgPath)
            }
            return path
        }
        let mask = CAShapeLayer()
        mask.frame = CGRect(origin: .zero, size: area.size)
        mask.path = open(0.001)
        whole.mask = mask
        run(mask, [value("path", open(1), open(0.001), 0, time, .turn)], for: time)
        run(whole, [fade(1, 0, time - 0.06, 0.06)], for: time)
    }

    /// Somebody opens the door of the darkroom: the picture goes white, then there is nothing on the paper.
    private func overexpose(_ whole: CALayer?) {
        guard let whole else { return }
        let glare = CALayer()
        glare.frame = area
        glare.cornerRadius = Self.corner
        glare.backgroundColor = CGColor(srgbRed: 0.93, green: 1, blue: 0.96, alpha: 1)
        root.addSublayer(glare)
        run(whole, [fade(1, 0, 0.20, 0.16)], for: 0.36)
        run(glare, [values("opacity", [0, 0.96, 0.9, 0], [0, 0.26, 0.42, 1], 0, 0.86)], for: 0.86)
    }

    /// The page is turned around the spine of the book.
    private func turnLeaf(_ whole: CALayer?) {
        guard let whole else { return }
        whole.anchorPoint = CGPoint(x: 0, y: 0.5)
        whole.position = CGPoint(x: area.minX, y: area.midY)
        let back = CALayer()
        back.frame = whole.bounds
        back.backgroundColor = CGColor(srgbRed: 0.42, green: 0.36, blue: 0.66, alpha: 1)
        whole.addSublayer(back)
        run(back, [value("opacity", 0, 0.45, 0, 0.6, .turn)], for: 0.6)
        run(whole, [value("transform.rotation.y", 0, -CGFloat.pi * 0.62, 0, 0.70, .turn), fade(1, 0, 0.58, 0.12)], for: 0.70)
    }

    /// The wind takes it, from the right to the left, in flakes.
    private func blowAway() {
        let columns = 16, rows = max(8, Int(area.height / area.width * 16)), w = area.width / CGFloat(columns), h = area.height / CGFloat(rows)
        for i in 0..<columns {
            for j in 0..<rows {
                let box = CGRect(x: area.minX + CGFloat(i) * w, y: area.minY + CGFloat(j) * h, width: w + 0.6, height: h + 0.6)
                guard let flake = piece(CGPath(rect: box, transform: nil)) else { continue }
                let start = 0.34 * Double(CGFloat(columns - i) / CGFloat(columns)) + Double(random.range(0, 0.12)), time = 0.44 + Double(random.range(0, 0.18)), p = flake.position
                run(flake, [
                    move(p, CGPoint(x: p.x - random.range(180, 460), y: p.y + random.range(-90, 130)), start, time, .fall),
                    spin("z", random.range(-2.2, 2.2), start, time), value("transform.scale", 1, random.range(0.12, 0.4), start, time, .fall), fade(1, 0, start + time * 0.5, time * 0.5)
                ], for: start + time)
            }
        }
        light([CGColor(srgbRed: 0.95, green: 0.98, blue: 1, alpha: 0.85), CGColor(srgbRed: 0.70, green: 0.84, blue: 1, alpha: 0.4), CGColor(srgbRed: 0.5, green: 0.7, blue: 1, alpha: 0)], from: 0.55, for: 0.8)
    }

    // MARK: Pieces and movements

    /// A piece of the picture with its own shape, already standing where it belongs.
    private func piece(_ path: CGPath, finish: (CGContext, CGPath) -> Void = { _, _ in }) -> CALayer? {
        let box = path.boundingBoxOfPath.intersection(area).integral
        guard box.width > 1, box.height > 1, let space = CGColorSpace(name: CGColorSpace.sRGB),
              let context = CGContext(data: nil, width: Int(box.width * scale), height: Int(box.height * scale), bitsPerComponent: 8, bytesPerRow: 0, space: space, bitmapInfo: CGImageAlphaInfo.premultipliedFirst.rawValue | CGBitmapInfo.byteOrder32Little.rawValue)
        else { return nil }
        context.scaleBy(x: scale, y: scale)
        context.translateBy(x: 0, y: box.height)
        context.scaleBy(x: 1, y: -1)
        context.translateBy(x: -box.minX, y: -box.minY)
        // Nothing may stick out where the window has round corners.
        context.addPath(CGPath(roundedRect: area, cornerWidth: Self.corner, cornerHeight: Self.corner, transform: nil))
        context.clip()
        context.saveGState()
        context.addPath(path)
        context.clip()
        context.translateBy(x: 0, y: area.minY * 2 + area.height)
        context.scaleBy(x: 1, y: -1)
        context.draw(picture, in: area)
        context.restoreGState()
        context.saveGState()
        finish(context, path)
        context.restoreGState()
        guard let image = context.makeImage() else { return nil }
        let layer = CALayer()
        layer.frame = box
        layer.contents = image
        layer.contentsScale = scale
        layer.allowsEdgeAntialiasing = true
        root.addSublayer(layer)
        return layer
    }

    private func light(_ colors: [CGColor], from strength: Float, for time: Double) {
        let glow = CAGradientLayer(), r = max(area.width, area.height) * 0.7
        glow.type = .radial
        glow.colors = colors
        glow.locations = [0, 0.35, 1]
        glow.startPoint = CGPoint(x: 0.5, y: 0.5)
        glow.endPoint = CGPoint(x: 1, y: 1)
        glow.frame = CGRect(center: focus, radius: r)
        let window = CALayer()
        window.frame = area
        window.cornerRadius = Self.corner
        window.masksToBounds = true
        glow.position = CGPoint(x: focus.x - area.minX, y: focus.y - area.minY)
        window.addSublayer(glow)
        root.addSublayer(window)
        run(glow, [values("opacity", [0, strength, 0], [0, 0.22, 1], 0, time), value("transform.scale", 0.35, 1.25, 0, time, .open)], for: time)
    }

    private enum Pace {
        /// Slow at first, then ever faster.
        case fall
        case turn
        /// Fast at first, then settling.
        case open

        var function: CAMediaTimingFunction {
            switch self {
            case .fall: CAMediaTimingFunction(controlPoints: 0.55, 0.02, 0.92, 0.55)
            case .turn: CAMediaTimingFunction(controlPoints: 0.6, 0, 0.3, 1)
            case .open: CAMediaTimingFunction(controlPoints: 0.2, 0.55, 0.3, 1)
            }
        }
    }

    private func value(_ key: String, _ from: Any, _ to: Any, _ start: Double, _ time: Double, _ pace: Pace) -> CAAnimation {
        let step = CABasicAnimation(keyPath: key)
        step.fromValue = from
        step.toValue = to
        step.beginTime = start
        step.duration = time
        step.timingFunction = pace.function
        step.fillMode = .both
        return step
    }

    private func values(_ key: String, _ list: [Any], _ times: [Double], _ start: Double, _ time: Double) -> CAAnimation {
        let steps = CAKeyframeAnimation(keyPath: key)
        steps.values = list
        steps.keyTimes = times.map { NSNumber(value: $0) }
        steps.beginTime = start
        steps.duration = time
        steps.timingFunctions = (1..<list.count).map { CAMediaTimingFunction(name: $0 == list.count - 1 ? .easeIn : .easeInEaseOut) }
        steps.fillMode = .both
        return steps
    }

    private func move(_ from: CGPoint, _ to: CGPoint, _ start: Double, _ time: Double, _ pace: Pace) -> CAAnimation { value("position", NSValue(point: from), NSValue(point: to), start, time, pace) }
    private func spin(_ axis: String, _ angle: CGFloat, _ start: Double, _ time: Double) -> CAAnimation { value("transform.rotation.\(axis)", 0, angle, start, time, .fall) }
    private func fade(_ from: Double, _ to: Double, _ start: Double, _ time: Double) -> CAAnimation { value("opacity", from, to, start, time, .turn) }

    private func run(_ layer: CALayer, _ steps: [CAAnimation], for time: Double) {
        let all = CAAnimationGroup()
        all.animations = steps
        all.duration = time
        all.fillMode = .both
        all.isRemovedOnCompletion = false
        layer.add(all, forKey: "leave")
    }
}
