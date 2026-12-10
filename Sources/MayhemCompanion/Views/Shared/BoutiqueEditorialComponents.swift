import SwiftUI

// MARK: - 1. Paper Shaders (`shaders.paper.design`) — Ordered Halftone / Dithering Optical Backdrop

/// Subtle editorial Bayer-style halftone wave backdrop inspired by Paper Shaders.
/// Zero visual clutter: renders ultra-low-opacity geometric dots that breathe slowly in the active mode accent.
public struct PaperHalftoneShaderBackdrop: View {
    let accent: Color
    let spacing: CGFloat
    let opacity: Double

    public init(accent: Color = AppTheme.acidLime, spacing: CGFloat = 14, opacity: Double = 0.22) {
        self.accent = accent
        self.spacing = spacing
        self.opacity = opacity
    }

    public var body: some View {
        TimelineView(.animation(minimumInterval: 1.0 / 30.0)) { timeline in
            let t = timeline.date.timeIntervalSinceReferenceDate * 0.85
            Canvas { context, size in
                let cols = Int(ceil(size.width / spacing))
                let rows = Int(ceil(size.height / spacing))
                guard cols > 0, rows > 0 else { return }

                for row in 0...rows {
                    let y = CGFloat(row) * spacing + spacing * 0.5
                    for col in 0...cols {
                        let x = CGFloat(col) * spacing + spacing * 0.5
                        let nx = Double(x / max(size.width, 1))
                        let ny = Double(y / max(size.height, 1))

                        // Interference wave reminiscent of Paper Shaders' Dithering / Halftone preset
                        let wave1 = sin(nx * 5.2 + t)
                        let wave2 = cos(ny * 4.4 - t * 0.7)
                        let wave3 = sin((nx + ny) * 3.8 + t * 0.5)
                        let intensity = max(0.0, (wave1 + wave2 + wave3 + 3.0) / 6.0)

                        // Edge vignette so center/left text stays crystal clear
                        let rightBias = 0.35 + 0.65 * nx
                        let dotRadius = CGFloat(intensity * rightBias) * 2.1
                        if dotRadius < 0.35 { continue }

                        let rect = CGRect(
                            x: x - dotRadius,
                            y: y - dotRadius,
                            width: dotRadius * 2,
                            height: dotRadius * 2
                        )
                        context.fill(
                            Path(rect),
                            with: .color(accent.opacity(opacity * intensity * rightBias))
                        )
                    }
                }
            }
        }
        .allowsHitTesting(false)
    }
}

// MARK: - 2. Skiper UI (`skiper-ui.com`) — Architectural Corner Bracket Focus Frame

/// Precision L-shaped crosshair brackets that snap inward onto all 4 corners on hover.
/// At rest: invisible. On hover: razor-sharp Saville editorial targeting frame.
public struct SkiperBracketFocusModifier: ViewModifier {
    let accent: Color
    let cornerLength: CGFloat
    @State private var isHovered: Bool = false

    public func body(content: Content) -> some View {
        content
            .overlay {
                GeometryReader { geo in
                    let w = geo.size.width
                    let h = geo.size.height
                    let inset: CGFloat = isHovered ? 0 : 4
                    let len = min(cornerLength, min(w, h) * 0.35)

                    Path { path in
                        // Top-left
                        path.move(to: CGPoint(x: inset, y: inset + len))
                        path.addLine(to: CGPoint(x: inset, y: inset))
                        path.addLine(to: CGPoint(x: inset + len, y: inset))
                        // Top-right
                        path.move(to: CGPoint(x: w - inset - len, y: inset))
                        path.addLine(to: CGPoint(x: w - inset, y: inset))
                        path.addLine(to: CGPoint(x: w - inset, y: inset + len))
                        // Bottom-right
                        path.move(to: CGPoint(x: w - inset, y: h - inset - len))
                        path.addLine(to: CGPoint(x: w - inset, y: h - inset))
                        path.addLine(to: CGPoint(x: w - inset - len, y: h - inset))
                        // Bottom-left
                        path.move(to: CGPoint(x: inset + len, y: h - inset))
                        path.addLine(to: CGPoint(x: inset, y: h - inset))
                        path.addLine(to: CGPoint(x: inset, y: h - inset - len))
                    }
                    .stroke(accent.opacity(isHovered ? 0.95 : 0.0), lineWidth: 1.5)
                    .animation(.spring(response: 0.22, dampingFraction: 0.78), value: isHovered)
                }
                .allowsHitTesting(false)
            }
            .onHover { hovering in
                isHovered = hovering
            }
    }
}

public extension View {
    func skiperBracketFocus(accent: Color = AppTheme.acidLime, cornerLength: CGFloat = 8) -> some View {
        modifier(SkiperBracketFocusModifier(accent: accent, cornerLength: cornerLength))
    }
}

// MARK: - 3. Motion Primitives (`motion-primitives.com`) — Split-Flap Character Text Roll

/// Staggered per-character vertical roll animation on hover (Swiss split-flap editorial wordmark).
public struct MotionPrimitivesTextRoll: View {
    let text: String
    let font: Font
    let tracking: CGFloat
    let color: Color
    let hoverColor: Color

    @State private var isHovered: Bool = false

    public init(
        _ text: String,
        font: Font = .system(size: 11.5, weight: .bold, design: .monospaced),
        tracking: CGFloat = 1.6,
        color: Color = AppTheme.inkPrimary,
        hoverColor: Color = AppTheme.acidLime
    ) {
        self.text = text
        self.font = font
        self.tracking = tracking
        self.color = color
        self.hoverColor = hoverColor
    }

    public var body: some View {
        let chars = Array(text)
        HStack(spacing: tracking * 0.55) {
            ForEach(Array(chars.enumerated()), id: \.offset) { idx, ch in
                let delay = Double(idx) * 0.022
                ZStack {
                    Text(String(ch))
                        .font(font)
                        .foregroundStyle(color)
                        .offset(y: isHovered ? -14 : 0)
                        .opacity(isHovered ? 0 : 1)

                    Text(String(ch))
                        .font(font)
                        .foregroundStyle(hoverColor)
                        .offset(y: isHovered ? 0 : 14)
                        .opacity(isHovered ? 1 : 0)
                }
                .animation(
                    .spring(response: 0.28, dampingFraction: 0.82).delay(delay),
                    value: isHovered
                )
            }
        }
        .frame(height: 16)
        .clipped()
        .contentShape(Rectangle())
        .onHover { hovering in
            isHovered = hovering
        }
    }
}

// MARK: - 4. Fancy Components (`fancycomponents.dev`) — Kinetic Hover Underline Sweep

/// Left-to-right kinetic hairline underline sweep on hover.
public struct FancyUnderlineSweepModifier: ViewModifier {
    let accent: Color
    let isActive: Bool
    @State private var isHovered: Bool = false

    public func body(content: Content) -> some View {
        content
            .overlay(alignment: .bottomLeading) {
                GeometryReader { geo in
                    Rectangle()
                        .fill(accent)
                        .frame(
                            width: (isHovered && !isActive) ? geo.size.width : 0,
                            height: 1.5
                        )
                        .animation(.spring(response: 0.24, dampingFraction: 0.85), value: isHovered)
                }
                .frame(height: 1.5)
                .allowsHitTesting(false)
            }
            .onHover { hovering in
                isHovered = hovering
            }
    }
}

public extension View {
    func fancyUnderlineSweep(accent: Color = AppTheme.acidLime, isActive: Bool = false) -> some View {
        modifier(FancyUnderlineSweepModifier(accent: accent, isActive: isActive))
    }
}

// MARK: - 5. Animata (`animata.design`) — Live Sonar Pulse Beacon

/// Crisp square sonar radar pulse beacon for live LCU / telemetry connection states.
public struct AnimataPulseBeacon: View {
    let color: Color
    let active: Bool
    @State private var pulsing: Bool = false

    public init(color: Color = AppTheme.acidLime, active: Bool = true) {
        self.color = color
        self.active = active
    }

    public var body: some View {
        ZStack {
            if active {
                Rectangle()
                    .stroke(color.opacity(pulsing ? 0.0 : 0.7), lineWidth: 1)
                    .frame(width: pulsing ? 14 : 6, height: pulsing ? 14 : 6)
            }
            Rectangle()
                .fill(active ? color : AppTheme.inkMuted.opacity(0.45))
                .frame(width: 6, height: 6)
        }
        .frame(width: 14, height: 14)
        .onAppear {
            guard active else { return }
            withAnimation(.easeOut(duration: 1.6).repeatForever(autoreverses: false)) {
                pulsing = true
            }
        }
        .onChange(of: active) { _, nowActive in
            if nowActive {
                pulsing = false
                withAnimation(.easeOut(duration: 1.6).repeatForever(autoreverses: false)) {
                    pulsing = true
                }
            } else {
                pulsing = false
            }
        }
    }
}

// MARK: - 6. Animata (`animata.design`) + Animate UI — Interactive DPM Momentum Sparkline

/// Interactive match-by-match Damage-Per-Minute sparkline with magnetic hover crosshair readout.
public struct AnimataTelemetrySparkline: View {
    public struct Point: Identifiable {
        public let id: String
        public let dpm: Double
        public let win: Bool
        public let championName: String
        public let kdaText: String

        public init(id: String, dpm: Double, win: Bool, championName: String, kdaText: String) {
            self.id = id
            self.dpm = dpm
            self.win = win
            self.championName = championName
            self.kdaText = kdaText
        }
    }

    let title: String
    let points: [Point]
    let accent: Color

    @State private var hoveredIndex: Int? = nil

    public init(title: String = "DPM MOMENTUM (LAST 20)", points: [Point], accent: Color = AppTheme.acidLime) {
        self.title = title
        self.points = points
        self.accent = accent
    }

    public var body: some View {
        let avgDPM = points.isEmpty ? 0 : points.map(\.dpm).reduce(0, +) / Double(points.count)
        let activePoint = hoveredIndex.flatMap { idx in
            (idx >= 0 && idx < points.count) ? points[idx] : nil
        }

        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 8) {
                EditorialLabel(title, color: accent)
                Spacer()
                if let p = activePoint {
                    HStack(spacing: 6) {
                        Text(p.win ? "WIN" : "LOSS")
                            .font(.system(size: 9, weight: .black, design: .monospaced))
                            .foregroundStyle(p.win ? accent : AppTheme.crimson)
                        Text(p.championName.uppercased())
                            .font(.system(size: 10, weight: .bold))
                            .foregroundStyle(AppTheme.inkPrimary)
                        Text("\(Int(p.dpm).formatted()) DPM · \(p.kdaText)")
                            .font(.system(size: 10, weight: .bold, design: .monospaced))
                            .foregroundStyle(AppTheme.inkSecondary)
                    }
                    .transition(.opacity)
                } else {
                    Text("AVG \(Int(avgDPM).formatted()) DPM")
                        .font(.system(size: 9.5, weight: .semibold, design: .monospaced))
                        .foregroundStyle(AppTheme.inkMuted)
                }
            }

            if points.count >= 2 {
                GeometryReader { geo in
                    let w = max(geo.size.width, 1)
                    let h = max(geo.size.height, 1)
                    let minV = (points.map(\.dpm).min() ?? 0) * 0.85
                    let maxV = max((points.map(\.dpm).max() ?? 1000) * 1.08, minV + 100)
                    let stepX = w / CGFloat(max(points.count - 1, 1))

                    let coords: [CGPoint] = points.enumerated().map { idx, p in
                        let x = CGFloat(idx) * stepX
                        let norm = (p.dpm - minV) / (maxV - minV)
                        let y = h - CGFloat(norm) * (h - 10) - 5
                        return CGPoint(x: x, y: y)
                    }

                    ZStack {
                        // Subtle baseline dashed average line
                        let avgNorm = (avgDPM - minV) / (maxV - minV)
                        let avgY = h - CGFloat(avgNorm) * (h - 10) - 5
                        Path { path in
                            path.move(to: CGPoint(x: 0, y: avgY))
                            path.addLine(to: CGPoint(x: w, y: avgY))
                        }
                        .stroke(AppTheme.hairlineStrong, style: StrokeStyle(lineWidth: 1, dash: [3, 3]))

                        // Gradient area fill under curve
                        Path { path in
                            guard let first = coords.first, let last = coords.last else { return }
                            path.move(to: CGPoint(x: first.x, y: h))
                            for pt in coords {
                                path.addLine(to: pt)
                            }
                            path.addLine(to: CGPoint(x: last.x, y: h))
                            path.closeSubpath()
                        }
                        .fill(
                            LinearGradient(
                                colors: [accent.opacity(0.22), accent.opacity(0.0)],
                                startPoint: .top,
                                endPoint: .bottom
                            )
                        )

                        // Crisp polyline
                        Path { path in
                            guard let first = coords.first else { return }
                            path.move(to: first)
                            for pt in coords.dropFirst() {
                                path.addLine(to: pt)
                            }
                        }
                        .stroke(accent, lineWidth: 1.5)

                        // Win / Loss nodes
                        ForEach(Array(coords.enumerated()), id: \.offset) { idx, pt in
                            let isHover = hoveredIndex == idx
                            let nodeColor = points[idx].win ? accent : AppTheme.crimson
                            Rectangle()
                                .fill(isHover ? AppTheme.inkPrimary : nodeColor)
                                .frame(width: isHover ? 7 : 4, height: isHover ? 7 : 4)
                                .position(pt)
                        }

                        // Vertical crosshair line on hover
                        if let idx = hoveredIndex, idx >= 0, idx < coords.count {
                            let pt = coords[idx]
                            Rectangle()
                                .fill(AppTheme.inkPrimary.opacity(0.45))
                                .frame(width: 1, height: h)
                                .position(x: pt.x, y: h / 2)
                        }
                    }
                    .contentShape(Rectangle())
                    .onContinuousHover { phase in
                        switch phase {
                        case .active(let loc):
                            let rawIdx = Int(round(loc.x / max(stepX, 1)))
                            let clamped = max(0, min(points.count - 1, rawIdx))
                            if hoveredIndex != clamped {
                                hoveredIndex = clamped
                            }
                        case .ended:
                            hoveredIndex = nil
                        }
                    }
                }
                .frame(height: 54)
            } else {
                Text("Play at least 2 matches to populate DPM momentum curve.")
                    .font(.system(size: 10, design: .monospaced))
                    .foregroundStyle(AppTheme.inkMuted)
                    .frame(height: 36, alignment: .leading)
            }
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 11)
        .background(AppTheme.panel)
        .overlay(Rectangle().strokeBorder(AppTheme.hairline, lineWidth: 1))
    }
}
