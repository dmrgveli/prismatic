import SwiftUI

// MARK: - #3 Aceternity UI `Compare` — Draggable Split-Curtain Comparison Slider

public struct AceternityCompareSlider<Left: View, Right: View>: View {
    let leftLabel: String
    let rightLabel: String
    let accent: Color
    let leftContent: () -> Left
    let rightContent: () -> Right

    @State private var splitFraction: CGFloat = 0.5

    public init(
        leftLabel: String,
        rightLabel: String,
        accent: Color,
        @ViewBuilder left: @escaping () -> Left,
        @ViewBuilder right: @escaping () -> Right
    ) {
        self.leftLabel = leftLabel
        self.rightLabel = rightLabel
        self.accent = accent
        self.leftContent = left
        self.rightContent = right
    }

    public var body: some View {
        GeometryReader { geo in
            let dividerX = max(24, min(geo.size.width - 24, geo.size.width * splitFraction))

            ZStack(alignment: .leading) {
                // Full Right Side Underneath
                rightContent()
                    .frame(width: geo.size.width, height: geo.size.height)

                // Clipped Left Side On Top
                leftContent()
                    .frame(width: geo.size.width, height: geo.size.height)
                    .mask(alignment: .leading) {
                        Rectangle().frame(width: dividerX, height: geo.size.height)
                    }

                // Vertical Curtain Handle
                Rectangle()
                    .fill(accent)
                    .frame(width: 2, height: geo.size.height)
                    .offset(x: dividerX - 1)

                HStack(spacing: 3) {
                    Image(systemName: "chevron.left")
                    Image(systemName: "chevron.right")
                }
                .font(.system(size: 8.5, weight: .black))
                .foregroundStyle(AppTheme.canvas)
                .padding(.horizontal, 6)
                .padding(.vertical, 5)
                .background(accent)
                .position(x: dividerX, y: geo.size.height * 0.5)

                // Corner Labels
                VStack {
                    HStack {
                        EditorialTag(leftLabel, color: accent, filled: true)
                        Spacer()
                        EditorialTag(rightLabel, color: AppTheme.cyan, filled: true)
                    }
                    .padding(10)
                    Spacer()
                }
                .allowsHitTesting(false)
            }
            .contentShape(Rectangle())
            .gesture(
                DragGesture(minimumDistance: 0)
                    .onChanged { value in
                        splitFraction = max(0.08, min(0.92, value.location.x / max(geo.size.width, 1)))
                    }
            )
        }
        .overlay(Rectangle().strokeBorder(AppTheme.hairlineStrong, lineWidth: 1))
    }
}

// MARK: - #4 Aceternity UI `Canvas Reveal Effect` — Hover Dot-Matrix Wave Overlay

public struct AceternityCanvasRevealModifier: ViewModifier {
    let color: Color
    @State private var isHovering: Bool = false

    public func body(content: Content) -> some View {
        content
            .overlay {
                if isHovering {
                    TimelineView(.animation(minimumInterval: 1.0 / 30.0)) { timeline in
                        let t = timeline.date.timeIntervalSinceReferenceDate
                        Canvas { ctx, size in
                            let step: CGFloat = 10
                            let cols = Int(size.width / step)
                            let rows = Int(size.height / step)
                            for r in 0...rows {
                                for c in 0...cols {
                                    let wave = sin(Double(c) * 0.35 + Double(r) * 0.25 - t * 4.2)
                                    let alpha = max(0, (wave + 1.0) * 0.5) * 0.14
                                    if alpha > 0.02 {
                                        let rect = CGRect(x: CGFloat(c) * step, y: CGFloat(r) * step, width: 2.5, height: 2.5)
                                        ctx.fill(Path(rect), with: .color(color.opacity(alpha)))
                                    }
                                }
                            }
                        }
                    }
                    .allowsHitTesting(false)
                    .transition(.opacity)
                }
            }
            .onHover { hovering in
                withAnimation(.easeOut(duration: 0.2)) {
                    isHovering = hovering
                }
            }
    }
}

public extension View {
    func aceternityCanvasReveal(color: Color) -> some View {
        modifier(AceternityCanvasRevealModifier(color: color))
    }
}

// MARK: - #5 Aceternity UI `Evervault Card` — Hover Encrypted Character Matrix Backdrop

public struct AceternityEvervaultModifier: ViewModifier {
    let accent: Color
    @State private var hoverLoc: CGPoint? = nil
    @State private var seed: Int = 0

    private static let matrixChars = Array("01ABCDEFPRISMATIC#%+X79K")

    public func body(content: Content) -> some View {
        content
            .background {
                if let loc = hoverLoc {
                    Canvas { ctx, size in
                        let cellW: CGFloat = 11
                        let cellH: CGFloat = 13
                        let cols = Int(size.width / cellW)
                        let rows = Int(size.height / cellH)
                        for r in 0...rows {
                            for c in 0...cols {
                                let px = CGFloat(c) * cellW + cellW * 0.5
                                let py = CGFloat(r) * cellH + cellH * 0.5
                                let dist = hypot(px - loc.x, py - loc.y)
                                guard dist < 130 else { continue }
                                let alpha = (1.0 - dist / 130.0) * 0.22
                                let ch = Self.matrixChars[(r * 31 + c * 17 + seed) % Self.matrixChars.count]
                                let text = Text(String(ch))
                                    .font(.system(size: 9, weight: .bold, design: .monospaced))
                                    .foregroundStyle(accent.opacity(alpha))
                                ctx.draw(text, at: CGPoint(x: px, y: py))
                            }
                        }
                    }
                    .allowsHitTesting(false)
                }
            }
            .onContinuousHover { phase in
                switch phase {
                case .active(let pt):
                    hoverLoc = pt
                    seed = Int(pt.x + pt.y) / 9
                case .ended:
                    withAnimation(.easeOut(duration: 0.2)) {
                        hoverLoc = nil
                    }
                }
            }
    }
}

public extension View {
    func aceternityEvervaultMatrix(accent: Color) -> some View {
        modifier(AceternityEvervaultModifier(accent: accent))
    }
}

// MARK: - #6 Magic UI `Number Ticker` — Smooth Rolling Counter

public struct MagicNumberTicker: View {
    let text: String
    let font: Font
    let color: Color

    public init(_ text: String, font: Font = .system(size: 20, weight: .black, design: .monospaced), color: Color = AppTheme.inkPrimary) {
        self.text = text
        self.font = font
        self.color = color
    }

    public var body: some View {
        Text(text)
            .font(font)
            .monospacedDigit()
            .foregroundStyle(color)
            .contentTransition(.numericText())
            .animation(.spring(response: 0.35, dampingFraction: 0.85), value: text)
    }
}

// MARK: - #7 Magic UI / ObsidianUI `Infinite Draggable Marquee`

public struct MagicInfiniteMarquee<Item: Identifiable, Content: View>: View {
    let items: [Item]
    let speed: Double
    let content: (Item) -> Content

    @State private var dragOffset: CGFloat = 0
    @State private var isHovering: Bool = false

    public init(items: [Item], speed: Double = 26, @ViewBuilder content: @escaping (Item) -> Content) {
        self.items = items
        self.speed = speed
        self.content = content
    }

    public var body: some View {
        if items.isEmpty { EmptyView() } else {
            TimelineView(.animation(minimumInterval: 1.0 / 60.0, paused: isHovering)) { timeline in
                let t = timeline.date.timeIntervalSinceReferenceDate
                let cycleWidth = max(CGFloat(items.count) * 140, 280)
                let autoOffset = CGFloat((t * speed).truncatingRemainder(dividingBy: Double(cycleWidth)))

                HStack(spacing: 10) {
                    ForEach(0..<2, id: \.self) { _ in
                        ForEach(items) { item in
                            content(item)
                        }
                    }
                }
                .offset(x: -autoOffset + dragOffset)
            }
            .clipped()
            .onHover { hovering in
                isHovering = hovering
            }
            .gesture(
                DragGesture()
                    .onChanged { val in dragOffset = val.translation.width }
                    .onEnded { _ in
                        withAnimation(.spring(response: 0.35, dampingFraction: 0.8)) {
                            dragOffset = 0
                        }
                    }
            )
        }
    }
}

// MARK: - #9 React Bits `Glitch Text` — Chromatic Flash Badge

public struct ReactBitsGlitchText: View {
    let text: String
    let font: Font
    let color: Color
    @State private var glitchPhase: CGFloat = 0

    public init(_ text: String, font: Font = .system(size: 11, weight: .black, design: .monospaced), color: Color = AppTheme.acidLime) {
        self.text = text
        self.font = font
        self.color = color
    }

    public var body: some View {
        ZStack {
            if glitchPhase > 0.01 {
                Text(text)
                    .font(font)
                    .foregroundStyle(AppTheme.cyan.opacity(0.75))
                    .offset(x: -2.2 * glitchPhase, y: 0.6 * glitchPhase)
                Text(text)
                    .font(font)
                    .foregroundStyle(AppTheme.crimson.opacity(0.75))
                    .offset(x: 2.2 * glitchPhase, y: -0.6 * glitchPhase)
            }
            Text(text)
                .font(font)
                .foregroundStyle(color)
        }
        .onHover { hovering in
            if hovering { triggerGlitch() }
        }
    }

    private func triggerGlitch() {
        withAnimation(.easeOut(duration: 0.07)) { glitchPhase = 1.0 }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.09) {
            withAnimation(.easeOut(duration: 0.09)) { glitchPhase = 0.0 }
        }
    }
}

// MARK: - #10 React Bits `macOS Magnification Dock` — Cosine-Curve Quick Launcher

public struct ReactBitsMacOSDock: View {
    public struct DockAction: Identifiable {
        public let id: String
        public let icon: String
        public let label: String
        public let color: Color
        public let isActive: Bool
        public let action: () -> Void
    }

    let items: [DockAction]
    @State private var hoveredIndex: Int? = nil

    public init(items: [DockAction]) {
        self.items = items
    }

    public var body: some View {
        HStack(alignment: .bottom, spacing: 6) {
            ForEach(Array(items.enumerated()), id: \.element.id) { idx, item in
                let scale: CGFloat = {
                    guard let h = hoveredIndex else { return 1.0 }
                    let dist = abs(idx - h)
                    if dist == 0 { return 1.32 }
                    if dist == 1 { return 1.14 }
                    return 1.0
                }()
                let liftY: CGFloat = scale > 1.0 ? -(scale - 1.0) * 18.0 : 0

                Button(action: item.action) {
                    VStack(spacing: 3) {
                        Image(systemName: item.icon)
                            .font(.system(size: 13, weight: .bold))
                            .foregroundStyle(item.isActive ? AppTheme.canvas : item.color)
                            .frame(width: 30, height: 30)
                            .background(item.isActive ? item.color : AppTheme.surface)
                            .overlay(Rectangle().strokeBorder(item.isActive ? item.color : AppTheme.hairlineStrong, lineWidth: 1))
                        if item.isActive {
                            Rectangle()
                                .fill(item.color)
                                .frame(width: 10, height: 2)
                        }
                    }
                    .scaleEffect(scale)
                    .offset(y: liftY)
                    .animation(.spring(response: 0.22, dampingFraction: 0.72), value: scale)
                }
                .buttonStyle(.plain)
                .help(item.label)
                .onHover { hovering in
                    if hovering {
                        hoveredIndex = idx
                    } else if hoveredIndex == idx {
                        hoveredIndex = nil
                    }
                }
            }
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 6)
        .background(AppTheme.canvas.opacity(0.95))
        .overlay(Rectangle().strokeBorder(AppTheme.hairlineStrong, lineWidth: 1))
        .shadow(color: Color.black.opacity(0.55), radius: 14, y: 6)
    }
}

// MARK: - #11 Aceternity UI `3D Pin` — Perspective Tilt + Rising Glowing Pin Tag

public struct Aceternity3DPinModifier: ViewModifier {
    let pinTitle: String
    let accent: Color
    @State private var isHovered: Bool = false

    public func body(content: Content) -> some View {
        ZStack(alignment: .top) {
            content
                .rotation3DEffect(.degrees(isHovered ? 16 : 0), axis: (x: 1, y: 0, z: 0), perspective: 0.55)
                .scaleEffect(isHovered ? 0.97 : 1.0)
                .animation(.spring(response: 0.28, dampingFraction: 0.78), value: isHovered)

            if isHovered {
                VStack(spacing: 0) {
                    Text(pinTitle.uppercased())
                        .font(.system(size: 9.5, weight: .black, design: .monospaced))
                        .foregroundStyle(AppTheme.canvas)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 3)
                        .background(accent)
                    Rectangle()
                        .fill(
                            LinearGradient(
                                colors: [accent, accent.opacity(0.1)],
                                startPoint: .top,
                                endPoint: .bottom
                            )
                        )
                        .frame(width: 1.5, height: 18)
                }
                .offset(y: -22)
                .transition(.opacity.combined(with: .offset(y: 8)))
                .allowsHitTesting(false)
                .zIndex(50)
            }
        }
        .onHover { hovering in
            withAnimation(.spring(response: 0.25, dampingFraction: 0.78)) {
                isHovered = hovering
            }
        }
    }
}

public extension View {
    func aceternity3DPin(_ title: String, accent: Color) -> some View {
        modifier(Aceternity3DPinModifier(pinTitle: title, accent: accent))
    }
}

// MARK: - #12 Inferno-Style Native GPU Prismatic Shimmer Border

public struct InfernoPrismaticShimmerModifier: ViewModifier {
    let active: Bool

    public func body(content: Content) -> some View {
        content
            .overlay {
                if active {
                    TimelineView(.animation(minimumInterval: 1.0 / 45.0)) { timeline in
                        let t = timeline.date.timeIntervalSinceReferenceDate
                        let angle = Angle.degrees((t * 55.0).truncatingRemainder(dividingBy: 360.0))
                        Rectangle()
                            .strokeBorder(
                                AngularGradient(
                                    colors: [
                                        AppTheme.inkPrimary.opacity(0.9),
                                        AppTheme.riftGold.opacity(0.85),
                                        AppTheme.arenaViolet.opacity(0.95),
                                        AppTheme.cyan.opacity(0.85),
                                        AppTheme.inkPrimary.opacity(0.9)
                                    ],
                                    center: .center,
                                    angle: angle
                                ),
                                lineWidth: 1.5
                            )
                    }
                    .allowsHitTesting(false)
                }
            }
    }
}

public extension View {
    func infernoPrismaticShimmer(active: Bool = true) -> some View {
        modifier(InfernoPrismaticShimmerModifier(active: active))
    }
}

public struct Conditional3DPinModifier: ViewModifier {
    let active: Bool
    let title: String
    let accent: Color

    public func body(content: Content) -> some View {
        if active {
            content.aceternity3DPin(title, accent: accent)
        } else {
            content
        }
    }
}
