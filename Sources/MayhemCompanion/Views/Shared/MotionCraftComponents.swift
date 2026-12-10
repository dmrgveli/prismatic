import SwiftUI

// MARK: - 1) Magic UI `BorderBeam` — Razor-Sharp Orbiting Light Beam Along Perimeter

public struct MagicBorderBeamModifier: ViewModifier {
    let color: Color
    let secondaryColor: Color
    let duration: Double
    let lineWidth: CGFloat
    let active: Bool

    public func body(content: Content) -> some View {
        content
            .overlay {
                if active {
                    TimelineView(.animation(minimumInterval: 1.0 / 60.0)) { timeline in
                        let t = timeline.date.timeIntervalSinceReferenceDate
                        let angle = Angle.degrees((t.truncatingRemainder(dividingBy: duration) / duration) * 360.0)
                        Rectangle()
                            .strokeBorder(
                                AngularGradient(
                                    gradient: Gradient(stops: [
                                        .init(color: .clear, location: 0.0),
                                        .init(color: .clear, location: 0.72),
                                        .init(color: secondaryColor.opacity(0.65), location: 0.86),
                                        .init(color: color, location: 0.96),
                                        .init(color: .white.opacity(0.9), location: 1.0)
                                    ]),
                                    center: .center,
                                    angle: angle
                                ),
                                lineWidth: lineWidth
                            )
                    }
                    .allowsHitTesting(false)
                }
            }
    }
}

public extension View {
    func magicBorderBeam(
        color: Color,
        secondaryColor: Color = AppTheme.cyan,
        duration: Double = 3.2,
        lineWidth: CGFloat = 1.6,
        active: Bool = true
    ) -> some View {
        modifier(MagicBorderBeamModifier(color: color, secondaryColor: secondaryColor, duration: duration, lineWidth: lineWidth, active: active))
    }
}

// MARK: - 2) React Bits `SpotlightCard` — Cursor-Following Radial Metallic Sheen

public struct ReactBitsSpotlightModifier: ViewModifier {
    let color: Color
    let radius: CGFloat

    @State private var hoverPoint: CGPoint? = nil

    public func body(content: Content) -> some View {
        content
            .overlay {
                if let pt = hoverPoint {
                    RadialGradient(
                        gradient: Gradient(colors: [
                            color.opacity(0.14),
                            color.opacity(0.04),
                            Color.clear
                        ]),
                        center: UnitPoint(x: 0.5, y: 0.5),
                        startRadius: 0,
                        endRadius: radius
                    )
                    .frame(width: radius * 2, height: radius * 2)
                    .position(pt)
                    .allowsHitTesting(false)
                }
            }
            .clipped()
            .onContinuousHover { phase in
                switch phase {
                case .active(let loc):
                    hoverPoint = loc
                case .ended:
                    withAnimation(.easeOut(duration: 0.2)) {
                        hoverPoint = nil
                    }
                }
            }
    }
}

public extension View {
    func reactBitsSpotlight(color: Color, radius: CGFloat = 150) -> some View {
        modifier(ReactBitsSpotlightModifier(color: color, radius: radius))
    }
}

// MARK: - 3) React Bits / Aceternity `TiltedCard` — Live 3D Perspective Tilt + Specular Glare

public struct Tilted3DCardModifier: ViewModifier {
    let maxAngle: Double
    let glareColor: Color

    @State private var tiltX: Double = 0
    @State private var tiltY: Double = 0
    @State private var isHovering: Bool = false

    public func body(content: Content) -> some View {
        GeometryReader { geo in
            content
                .overlay {
                    if isHovering {
                        LinearGradient(
                            colors: [
                                glareColor.opacity(0.09),
                                Color.clear,
                                Color.clear
                            ],
                            startPoint: UnitPoint(x: 0.5 - tiltY / (maxAngle * 2), y: 0.5 + tiltX / (maxAngle * 2)),
                            endPoint: UnitPoint(x: 0.5 + tiltY / (maxAngle * 2), y: 0.5 - tiltX / (maxAngle * 2))
                        )
                        .allowsHitTesting(false)
                    }
                }
                .rotation3DEffect(.degrees(tiltX), axis: (x: 1, y: 0, z: 0), perspective: 0.65)
                .rotation3DEffect(.degrees(tiltY), axis: (x: 0, y: 1, z: 0), perspective: 0.65)
                .animation(.spring(response: 0.24, dampingFraction: 0.78), value: tiltX)
                .animation(.spring(response: 0.24, dampingFraction: 0.78), value: tiltY)
                .onContinuousHover { phase in
                    switch phase {
                    case .active(let loc):
                        isHovering = true
                        let nx = (loc.x / max(geo.size.width, 1)) - 0.5
                        let ny = (loc.y / max(geo.size.height, 1)) - 0.5
                        tiltY = Double(nx) * maxAngle * 2.0
                        tiltX = Double(-ny) * maxAngle * 2.0
                    case .ended:
                        isHovering = false
                        tiltX = 0
                        tiltY = 0
                    }
                }
        }
    }
}

public extension View {
    /// Applies interactive 3D cursor tilt (best on fixed-height hero/inspector cards).
    func tilted3DCard(maxAngle: Double = 5.0, glareColor: Color = .white) -> some View {
        modifier(Tilted3DCardModifier(maxAngle: maxAngle, glareColor: glareColor))
    }
}

// MARK: - 4) Motion Primitives `TextScramble` — Character-Decryption Reveal

public struct MotionTextScramble: View {
    let target: String
    let font: Font
    let color: Color
    let tracking: CGFloat

    @State private var displayed: String = ""
    @State private var scrambleTask: Task<Void, Never>? = nil

    private static let glyphPool = Array("ABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789#%+-")

    public init(
        _ target: String,
        font: Font = .system(size: 20, weight: .bold),
        color: Color = AppTheme.inkPrimary,
        tracking: CGFloat = 0
    ) {
        self.target = target
        self.font = font
        self.color = color
        self.tracking = tracking
    }

    public var body: some View {
        Text(displayed.isEmpty ? target : displayed)
            .font(font)
            .tracking(tracking)
            .foregroundStyle(color)
            .onAppear { runScramble(to: target) }
            .onChange(of: target) { _, newValue in
                runScramble(to: newValue)
            }
            .onDisappear {
                scrambleTask?.cancel()
            }
    }

    private func runScramble(to finalString: String) {
        scrambleTask?.cancel()
        let chars = Array(finalString)
        guard !chars.isEmpty else {
            displayed = ""
            return
        }
        scrambleTask = Task { @MainActor in
            let totalSteps = min(max(chars.count, 8), 16)
            for step in 0...totalSteps {
                if Task.isCancelled { return }
                let lockedCount = Int((Double(step) / Double(totalSteps)) * Double(chars.count))
                var buf: [Character] = []
                buf.reserveCapacity(chars.count)
                for (i, ch) in chars.enumerated() {
                    if i < lockedCount || ch == " " || ch == "#" || ch == ":" {
                        buf.append(ch)
                    } else {
                        buf.append(Self.glyphPool[(i * 7 + step * 13) % Self.glyphPool.count])
                    }
                }
                displayed = String(buf)
                if step < totalSteps {
                    try? await Task.sleep(for: .milliseconds(24))
                }
            }
            displayed = finalString
        }
    }
}

// MARK: - 5) Magic UI `AnimatedBeam` — Luminous Synergy Connection Beam

public struct MagicSynergyBeam: View {
    let accent: Color
    let width: CGFloat

    public init(accent: Color, width: CGFloat = 34) {
        self.accent = accent
        self.width = width
    }

    public var body: some View {
        TimelineView(.animation(minimumInterval: 1.0 / 30.0)) { timeline in
            let t = timeline.date.timeIntervalSinceReferenceDate
            let phase = CGFloat((t * 0.75).truncatingRemainder(dividingBy: 1.0))

            ZStack(alignment: .leading) {
                Rectangle()
                    .fill(AppTheme.hairlineStrong)
                    .frame(width: width, height: 1.5)

                Rectangle()
                    .fill(
                        LinearGradient(
                            colors: [.clear, accent, .white, .clear],
                            startPoint: .leading,
                            endPoint: .trailing
                        )
                    )
                    .frame(width: width * 0.55, height: 2.5)
                    .offset(x: (phase * 1.6 - 0.3) * width)
            }
            .frame(width: width, height: 6)
            .clipped()
        }
    }
}

// MARK: - 6) Motion Primitives `Magnetic` — Subtle Cursor Pull on Interactive Controls

public struct MagneticHoverModifier: ViewModifier {
    let strength: CGFloat
    @State private var offset: CGSize = .zero

    public func body(content: Content) -> some View {
        GeometryReader { geo in
            content
                .offset(offset)
                .animation(.spring(response: 0.22, dampingFraction: 0.72), value: offset)
                .onContinuousHover { phase in
                    switch phase {
                    case .active(let loc):
                        let nx = (loc.x / max(geo.size.width, 1)) - 0.5
                        let ny = (loc.y / max(geo.size.height, 1)) - 0.5
                        offset = CGSize(width: nx * strength, height: ny * strength)
                    case .ended:
                        offset = .zero
                    }
                }
        }
    }
}
