import SwiftUI

// MARK: - 1. React Bits `Chroma Grid` — Calm Rest, Full-Color Hover Bloom

public struct ChromaGridCardModifier: ViewModifier {
    @State private var isHovered: Bool = false

    public func body(content: Content) -> some View {
        content
            .saturation(isHovered ? 1.12 : 0.78)
            .brightness(isHovered ? 0.03 : 0.0)
            .animation(.easeOut(duration: 0.18), value: isHovered)
            .onHover { hovering in
                isHovered = hovering
            }
    }
}

public extension View {
    func reactBitsChromaGrid() -> some View {
        modifier(ChromaGridCardModifier())
    }
}

// MARK: - 2. React Bits `Reflective / Holographic Profile Card`

public struct ReflectiveProfileCardModifier: ViewModifier {
    let accent: Color
    @State private var pointerUnit: CGPoint = CGPoint(x: 0.5, y: 0.5)
    @State private var isHovered: Bool = false

    public func body(content: Content) -> some View {
        content
            .overlay {
                GeometryReader { geo in
                    let w = max(geo.size.width, 1)
                    let h = max(geo.size.height, 1)
                    let angle = Angle.degrees(Double(pointerUnit.x - 0.5) * 40.0 + 125.0)
                    LinearGradient(
                        stops: [
                            .init(color: .clear, location: 0.0),
                            .init(color: Color.white.opacity(isHovered ? 0.07 : 0.0), location: max(0.05, pointerUnit.x - 0.18)),
                            .init(color: accent.opacity(isHovered ? 0.11 : 0.0), location: pointerUnit.x),
                            .init(color: Color.white.opacity(isHovered ? 0.06 : 0.0), location: min(0.95, pointerUnit.x + 0.18)),
                            .init(color: .clear, location: 1.0)
                        ],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                    .rotationEffect(angle * 0.12)
                    .frame(width: w, height: h)
                    .clipped()
                    .allowsHitTesting(false)
                    .animation(.easeOut(duration: 0.16), value: isHovered)
                }
            }
            .onContinuousHover { phase in
                switch phase {
                case .active(let loc):
                    isHovered = true
                    // Normalize roughly to 0...1 range
                    pointerUnit = CGPoint(
                        x: min(max(loc.x / 520.0, 0.05), 0.95),
                        y: min(max(loc.y / 180.0, 0.05), 0.95)
                    )
                case .ended:
                    isHovered = false
                }
            }
    }
}

public extension View {
    func reactBitsReflectiveCard(accent: Color = AppTheme.acidLime) -> some View {
        modifier(ReflectiveProfileCardModifier(accent: accent))
    }
}

// MARK: - 3. React Bits `Pixel Card` — Micro-Pixel Matrix Twinkle on Hover

public struct PixelCardModifier: ViewModifier {
    let color: Color
    let active: Bool
    @State private var isHovered: Bool = false

    public func body(content: Content) -> some View {
        content
            .overlay {
                if active && isHovered {
                    TimelineView(.animation(minimumInterval: 1.0 / 24.0)) { timeline in
                        let t = timeline.date.timeIntervalSinceReferenceDate * 2.4
                        Canvas { ctx, size in
                            let step: CGFloat = 10
                            let cols = Int(size.width / step)
                            let rows = Int(size.height / step)
                            let cx = Double(cols) * 0.5
                            let cy = Double(rows) * 0.5

                            for r in 0...rows {
                                for c in 0...cols {
                                    let dist = hypot(Double(c) - cx, Double(r) - cy)
                                    let wave = sin(dist * 0.65 - t * 2.1 + Double((c * 7 + r * 13) % 11))
                                    if wave > 0.45 {
                                        let alpha = (wave - 0.45) * 0.28
                                        let rect = CGRect(x: CGFloat(c) * step, y: CGFloat(r) * step, width: 3, height: 3)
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
                withAnimation(.easeOut(duration: 0.18)) {
                    isHovered = hovering
                }
            }
    }
}

public extension View {
    func reactBitsPixelCard(color: Color = AppTheme.arenaViolet, active: Bool = true) -> some View {
        modifier(PixelCardModifier(color: color, active: active))
    }
}

// MARK: - 4. SmoothUI `Switchboard Card` — Live Automation LED Telemetry Matrix

public struct SwitchboardLEDMatrix: View {
    let states: [Bool]
    let accent: Color

    public init(states: [Bool], accent: Color = AppTheme.acidLime) {
        self.states = states
        self.accent = accent
    }

    public var body: some View {
        let columns = Array(repeating: GridItem(.fixed(6), spacing: 4), count: min(max(states.count, 1), 8))
        HStack(spacing: 10) {
            LazyVGrid(columns: columns, spacing: 4) {
                ForEach(Array(states.enumerated()), id: \.offset) { _, isOn in
                    Rectangle()
                        .fill(isOn ? accent : AppTheme.hairlineStrong)
                        .frame(width: 6, height: 6)
                        .animation(.easeOut(duration: 0.2), value: isOn)
                }
            }
            let activeCount = states.filter { $0 }.count
            Text("\(activeCount)/\(states.count) ACTIVE")
                .font(.system(size: 9.5, weight: .bold, design: .monospaced))
                .foregroundStyle(activeCount > 0 ? accent : AppTheme.inkMuted)
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 6)
        .background(AppTheme.surface)
        .overlay(Rectangle().strokeBorder(AppTheme.hairline, lineWidth: 1))
    }
}

// MARK: - 5. SmoothUI `Dot Morph Button`

public struct DotMorphButtonStyle: ButtonStyle {
    let accent: Color
    @State private var isHovered: Bool = false

    public init(accent: Color = AppTheme.acidLime) {
        self.accent = accent
    }

    public func makeBody(configuration: Configuration) -> some View {
        DotMorphButtonInner(configuration: configuration, accent: accent)
    }

    private struct DotMorphButtonInner: View {
        let configuration: Configuration
        let accent: Color
        @State private var isHovered: Bool = false

        var body: some View {
            HStack(spacing: 7) {
                Rectangle()
                    .fill(isHovered ? AppTheme.canvas : accent)
                    .frame(width: isHovered ? 8 : 5, height: isHovered ? 8 : 5)
                    .animation(.spring(response: 0.22, dampingFraction: 0.8), value: isHovered)

                configuration.label
                    .font(.system(size: 11, weight: .bold, design: .monospaced))
                    .foregroundStyle(isHovered ? AppTheme.canvas : AppTheme.inkPrimary)
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 6.5)
            .background(isHovered ? accent : AppTheme.panel)
            .overlay(Rectangle().strokeBorder(isHovered ? accent : AppTheme.hairlineStrong, lineWidth: 1))
            .scaleEffect(configuration.isPressed ? 0.97 : 1.0)
            .animation(.easeOut(duration: 0.14), value: isHovered)
            .animation(.easeOut(duration: 0.10), value: configuration.isPressed)
            .onHover { hovering in
                isHovered = hovering
            }
        }
    }
}

// MARK: - 6. SmoothUI `Clip Corners Button` (45-Degree Chamfered Tactical Cut)

private struct ChamferedRectangle: Shape {
    let cut: CGFloat
    func path(in rect: CGRect) -> Path {
        let c = min(cut, min(rect.width, rect.height) * 0.4)
        var p = Path()
        p.move(to: CGPoint(x: rect.minX + c, y: rect.minY))
        p.addLine(to: CGPoint(x: rect.maxX, y: rect.minY))
        p.addLine(to: CGPoint(x: rect.maxX, y: rect.maxY - c))
        p.addLine(to: CGPoint(x: rect.maxX - c, y: rect.maxY))
        p.addLine(to: CGPoint(x: rect.minX, y: rect.maxY))
        p.addLine(to: CGPoint(x: rect.minX, y: rect.minY + c))
        p.closeSubpath()
        return p
    }
}

public struct ClipCornersButtonStyle: ButtonStyle {
    let accent: Color

    public init(accent: Color = AppTheme.acidLime) {
        self.accent = accent
    }

    public func makeBody(configuration: Configuration) -> some View {
        ClipCornersButtonInner(configuration: configuration, accent: accent)
    }

    private struct ClipCornersButtonInner: View {
        let configuration: Configuration
        let accent: Color
        @State private var isHovered: Bool = false

        var body: some View {
            configuration.label
                .font(.system(size: 11, weight: .bold, design: .monospaced))
                .foregroundStyle(isHovered ? AppTheme.canvas : accent)
                .padding(.horizontal, 12)
                .padding(.vertical, 6.5)
                .background(isHovered ? accent : AppTheme.panel)
                .clipShape(ChamferedRectangle(cut: 6))
                .overlay(
                    ChamferedRectangle(cut: 6)
                        .stroke(isHovered ? accent : accent.opacity(0.65), lineWidth: 1)
                )
                .scaleEffect(configuration.isPressed ? 0.97 : 1.0)
                .animation(.easeOut(duration: 0.14), value: isHovered)
                .onHover { hovering in
                    isHovered = hovering
                }
        }
    }
}

// MARK: - 7. Cult UI `Shift Card` — Compact at Rest, Slides Up to Reveal Extra Detail on Hover

public struct CultShiftCard<MainContent: View, RevealContent: View>: View {
    let accent: Color
    let mainContent: () -> MainContent
    let revealContent: () -> RevealContent
    @State private var isHovered: Bool = false

    public init(
        accent: Color = AppTheme.acidLime,
        @ViewBuilder main: @escaping () -> MainContent,
        @ViewBuilder reveal: @escaping () -> RevealContent
    ) {
        self.accent = accent
        self.mainContent = main
        self.revealContent = reveal
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            mainContent()
                .offset(y: isHovered ? -2 : 0)

            if isHovered {
                Rectangle().fill(AppTheme.hairline).frame(height: 1)
                    .padding(.vertical, 6)
                revealContent()
                    .transition(.move(edge: .bottom).combined(with: .opacity))
            }
        }
        .animation(.spring(response: 0.24, dampingFraction: 0.84), value: isHovered)
        .onHover { hovering in
            isHovered = hovering
        }
    }
}

// MARK: - 8. Cult UI `Cutout Card` — Editorial Corner Notch Accent

public struct CutoutCardModifier: ViewModifier {
    let accent: Color
    @State private var isHovered: Bool = false

    public func body(content: Content) -> some View {
        content
            .clipShape(ChamferedRectangle(cut: 8))
            .overlay(
                ChamferedRectangle(cut: 8)
                    .stroke(isHovered ? accent.opacity(0.75) : AppTheme.hairline, lineWidth: 1)
            )
            .overlay(alignment: .bottomTrailing) {
                Path { p in
                    p.move(to: CGPoint(x: 8, y: 0))
                    p.addLine(to: CGPoint(x: 8, y: 8))
                    p.addLine(to: CGPoint(x: 0, y: 8))
                    p.closeSubpath()
                }
                .fill(isHovered ? accent : AppTheme.hairlineStrong)
                .frame(width: 8, height: 8)
                .allowsHitTesting(false)
            }
            .animation(.easeOut(duration: 0.16), value: isHovered)
            .onHover { hovering in
                isHovered = hovering
            }
    }
}

public extension View {
    func cultCutoutCard(accent: Color = AppTheme.acidLime) -> some View {
        modifier(CutoutCardModifier(accent: accent))
    }
}

// MARK: - 9. Motion Primitives `Morphing Dialog` — Spring Scale-In Backdrop Overlay

public struct MorphingDialogModifier<DialogContent: View>: ViewModifier {
    @Binding var isPresented: Bool
    let dialogContent: () -> DialogContent

    public func body(content: Content) -> some View {
        ZStack {
            content
            if isPresented {
                Color.black.opacity(0.62)
                    .ignoresSafeArea()
                    .transition(.opacity)
                    .onTapGesture {
                        withAnimation(.spring(response: 0.26, dampingFraction: 0.86)) {
                            isPresented = false
                        }
                    }
                    .zIndex(90)

                dialogContent()
                    .transition(.scale(scale: 0.93).combined(with: .opacity))
                    .zIndex(95)
            }
        }
        .animation(.spring(response: 0.26, dampingFraction: 0.86), value: isPresented)
    }
}

public extension View {
    func motionMorphingDialog<DialogContent: View>(
        isPresented: Binding<Bool>,
        @ViewBuilder content: @escaping () -> DialogContent
    ) -> some View {
        modifier(MorphingDialogModifier(isPresented: isPresented, dialogContent: content))
    }
}

// MARK: - 10. Motion Primitives `Glow Effect` — Subtle Breathing Ambient Halo

public struct PrismaticGlowEffectModifier: ViewModifier {
    let accent: Color
    let active: Bool
    @State private var breathe: Bool = false

    public func body(content: Content) -> some View {
        content
            .background {
                if active {
                    Rectangle()
                        .fill(
                            LinearGradient(
                                colors: [
                                    accent.opacity(breathe ? 0.16 : 0.08),
                                    AppTheme.arenaViolet.opacity(breathe ? 0.12 : 0.05)
                                ],
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                            )
                        )
                        .blur(radius: 14)
                        .allowsHitTesting(false)
                }
            }
            .onAppear {
                guard active else { return }
                withAnimation(.easeInOut(duration: 3.2).repeatForever(autoreverses: true)) {
                    breathe = true
                }
            }
    }
}

public extension View {
    func motionPrismaticGlow(accent: Color = AppTheme.acidLime, active: Bool = true) -> some View {
        modifier(PrismaticGlowEffectModifier(accent: accent, active: active))
    }
}

// MARK: - 11. Fancy Components `Text Highlighter` — Kinetic Marker Sweep

public struct FancyTextHighlighter: View {
    let text: String
    let accent: Color
    let font: Font
    @State private var revealed: Bool = false

    public init(
        _ text: String,
        accent: Color = AppTheme.acidLime,
        font: Font = .system(size: 12, weight: .black)
    ) {
        self.text = text
        self.accent = accent
        self.font = font
    }

    public var body: some View {
        Text(text)
            .font(font)
            .foregroundStyle(AppTheme.inkPrimary)
            .padding(.horizontal, 4)
            .padding(.vertical, 1)
            .background(alignment: .leading) {
                GeometryReader { geo in
                    Rectangle()
                        .fill(accent.opacity(0.22))
                        .frame(width: revealed ? geo.size.width : 0)
                        .overlay(alignment: .bottom) {
                            Rectangle()
                                .fill(accent.opacity(0.75))
                                .frame(width: revealed ? geo.size.width : 0, height: 1.5)
                        }
                        .animation(.spring(response: 0.45, dampingFraction: 0.85), value: revealed)
                }
            }
            .onAppear {
                revealed = true
            }
    }
}

// MARK: - 12. Paper Shaders `Liquid Metal` — Subtle Dark Brushed Chrome Wave

public struct PaperLiquidMetalBackdrop: View {
    let accent: Color

    public init(accent: Color = AppTheme.acidLime) {
        self.accent = accent
    }

    public var body: some View {
        TimelineView(.animation(minimumInterval: 1.0 / 30.0)) { timeline in
            let t = timeline.date.timeIntervalSinceReferenceDate * 0.45
            Canvas { ctx, size in
                let w = size.width
                let h = size.height
                guard w > 0, h > 0 else { return }

                // Flowing dark metallic sheen bands
                for i in 0..<4 {
                    let phase = t + Double(i) * 1.45
                    let xCenter = w * (0.2 + 0.6 * CGFloat((sin(phase) + 1.0) * 0.5))
                    let bandW = w * 0.34
                    let rect = CGRect(x: xCenter - bandW * 0.5, y: 0, width: bandW, height: h)
                    let tint = (i % 2 == 0) ? Color.white.opacity(0.032) : accent.opacity(0.038)
                    ctx.fill(
                        Path(rect),
                        with: .linearGradient(
                            Gradient(colors: [.clear, tint, .clear]),
                            startPoint: CGPoint(x: rect.minX, y: 0),
                            endPoint: CGPoint(x: rect.maxX, y: h)
                        )
                    )
                }
            }
        }
        .allowsHitTesting(false)
    }
}
