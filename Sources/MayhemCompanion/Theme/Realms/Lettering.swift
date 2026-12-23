import CoreText
import SwiftUI

/// Letters as outlines, for lettering that is more than one colour: a sticker, a poster.
enum Lettering {
    /// The outline of a line of text, its first letter at nought, the baseline at nought, and how wide it is set.
    static func outline(_ text: String, _ font: CTFont, tracking: CGFloat = 0) -> (path: Path, width: CGFloat) {
        let line = CTLineCreateWithAttributedString(NSAttributedString(string: text, attributes: [.font: font, .kern: tracking]))
        let path = CGMutablePath()
        for run in (CTLineGetGlyphRuns(line) as? [CTRun]) ?? [] {
            let count = CTRunGetGlyphCount(run)
            guard count > 0, let used = (CTRunGetAttributes(run) as? [CFString: Any])?[kCTFontAttributeName] else { continue }
            let face = used as! CTFont
            var glyphs = [CGGlyph](repeating: 0, count: count), places = [CGPoint](repeating: .zero, count: count)
            CTRunGetGlyphs(run, CFRange(), &glyphs)
            CTRunGetPositions(run, CFRange(), &places)
            for (glyph, place) in zip(glyphs, places) {
                guard let letter = CTFontCreatePathForGlyph(face, glyph, nil) else { continue }
                path.addPath(letter, transform: CGAffineTransform(a: 1, b: 0, c: 0, d: -1, tx: place.x, ty: -place.y))
            }
        }
        return (Path(path), CGFloat(CTLineGetTypographicBounds(line, nil, nil, nil)))
    }
}

/// A name as a sticker of fat round letters: white border, ink outline, dots on a shaded colour.
struct BubbleName: View {
    let text: String
    let size: CGFloat
    var colors: [Color] = [Color(hex: 0xF77FBE), Color(hex: 0x9C6CF0)]

    var body: some View {
        let (path, width) = Lettering.outline(text, SkinType.ctFont(.display, size), tracking: size * 0.02), m = size * 0.20, colors = colors, size = size
        Canvas { c, box in
            var c = c
            c.translateBy(x: m, y: m + size * 0.80)
            let r = path.boundingRect
            c.fill(path.strokedPath(StrokeStyle(lineWidth: size * 0.26, lineCap: .round, lineJoin: .round)).offsetBy(dx: size * 0.02, dy: size * 0.045), Color(hex: 0x3A2F6E, alpha: 0.28))
            c.stroke(path, .white, size * 0.26, cap: .round, join: .round)
            c.stroke(path, StarlightCraft.ink, size * 0.10, cap: .round, join: .round)
            c.stroke(path, with: .linearGradient(Gradient(colors: colors), startPoint: r.origin, endPoint: r.at(0, 1)), style: StrokeStyle(lineWidth: size * 0.035, lineJoin: .round))
            c.fill(path, with: .linearGradient(Gradient(colors: colors), startPoint: r.origin, endPoint: r.at(0, 1)))
            var dots = c, y = r.minY, row = 0
            dots.clip(to: path)
            let step = size * 0.115
            while y < r.maxY { var x = r.minX + (row % 2 == 0 ? 0 : step / 2); while x < r.maxX { dots.fill(SkinPath.circle(CGPoint(x: x, y: y), size * 0.018), .white.opacity(0.65)); x += step }; y += step * 0.6; row += 1 }
            dots.stroke(path.offsetBy(dx: size * 0.018, dy: size * 0.03), .white.opacity(0.55), size * 0.03)
        }
        .frame(width: width + m * 2, height: size * 1.05 + m * 2)
        .accessibilityElement()
        .accessibilityLabel(text)
        .accessibilityAddTraits(.isStaticText)
    }
}

/// A name in the inks of the poster, printed a little beside its own shadow.
struct PosterName: View {
    let text: String
    let size: CGFloat

    var body: some View {
        let (path, width) = Lettering.outline(text.uppercased(), SkinType.ctFont(.display, size), tracking: size * 0.015), size = size, shift = max(2, size * 0.036)
        Canvas { c, box in
            var c = c
            c.translateBy(x: 1, y: size * 0.80)
            let r = path.boundingRect
            c.fill(path.offsetBy(dx: shift, dy: shift), PiltoverCraft.rust)
            c.fill(path, with: .linearGradient(Gradient(stops: [.init(color: PiltoverCraft.cream, location: 0.20), .init(color: PiltoverCraft.gold, location: 0.88)]), startPoint: r.origin, endPoint: r.at(0, 1)))
        }
        .frame(width: width + shift + 2, height: size * 0.92)
        .accessibilityElement()
        .accessibilityLabel(text)
        .accessibilityAddTraits(.isStaticText)
    }
}
