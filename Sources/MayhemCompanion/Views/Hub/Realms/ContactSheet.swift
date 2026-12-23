import SwiftUI

/// One sheet of paper with a likeness from each of the last matches. Lost ones have been scratched out.
/// Below them a strip of test exposures shows how far it is to the next rank, with the notes of the photographer.
struct ContactSheet: View {
    /// Nought takes the number at which the prints get largest.
    var columns = 0
    var hasNotes = true
    @Environment(AppState.self) private var app
    @Environment(\.pageMode) private var mode

    var body: some View {
        let facts = HubFactsStore.shared.facts(app, mode), words = HubWords(facts, app)
        GeometryReader { geo in
            let pad: CGFloat = 14, w = geo.size.width - pad * 2, noteRoom: CGFloat = hasNotes ? 150 : 40, gap: CGFloat = 4, room = CGSize(width: w, height: geo.size.height - pad * 2 - noteRoom)
            let columns = self.columns > 0 ? self.columns : ([6, 4, 8, 3].max { Self.cell($0, room, gap) < Self.cell($1, room, gap) } ?? 6), rowCount = 24 / columns
            // The prints are a little higher than wide.
            let cell = Self.cell(columns, room, gap), grid = cell * CGFloat(columns) + gap * CGFloat(columns - 1)
            VStack(alignment: .leading, spacing: 10) {
                VStack(spacing: gap) {
                    ForEach(0..<rowCount, id: \.self) { r in
                        HStack(spacing: gap) {
                            ForEach(0..<columns, id: \.self) { c in
                                let i = r * columns + c
                                if facts.recent.indices.contains(i) { sitting(facts.recent[i], i, cell) } else { Rectangle().strokeBorder(IslesCraft.sepia.opacity(0.28), style: StrokeStyle(lineWidth: 1, dash: [3, 3])).frame(width: cell, height: cell * 1.10) }
                            }
                        }
                    }
                }
                .frame(width: grid)
                .frame(maxWidth: .infinity)
                HubDoor(target: .rank) { ExposureStrip(share: facts.standing?.fraction ?? 0).frame(height: 21) }
                if hasNotes {
                    VStack(alignment: .leading, spacing: 4) {
                        HubDoor(target: .rank) { note(facts.standing.map { "\($0.name), \($0.points), \($0.next)" } ?? words.rankLine) }
                        HubDoor(target: .augments) { note(facts.rewards.isEmpty ? "Your best augments show up here after a few games" : facts.rewards.map { "\($0.name) \($0.value)" }.joined(separator: ", ")) }
                        note("Today: \(facts.todayGames == 0 ? "no sitting. \(facts.advice)" : "\(facts.todayWins) won, \(facts.todayLosses) lost. \(facts.advice)")")
                    }
                    .padding(.leading, 2)
                }
                Spacer(minLength: 0)
            }
            .padding(EdgeInsets(top: pad, leading: pad, bottom: 8, trailing: pad))
        }
        .background {
            Canvas { c, size in
                let r = CGRect(origin: .zero, size: size).insetBy(dx: 16, dy: 16), path = SkinPath.torn(r, seed: 8, rough: 0.6, step: 14)
                c.shadow(path, .black.opacity(0.85), blur: 9, x: 2, y: 7)
                IslesCraft.sheet(c, path, r, seed: 8)
            }
            .padding(-16)
            .allowsHitTesting(false)
        }
        .environment(\.colorScheme, .light)
        .environment(\.skinDepth, 1)
        .rotationEffect(.degrees(-0.5))
    }

    /// How wide a print can be when so many lie side by side.
    private static func cell(_ n: Int, _ room: CGSize, _ gap: CGFloat) -> CGFloat { min((room.width - gap * CGFloat(n - 1)) / CGFloat(n), (room.height - gap * CGFloat(24 / n - 1)) / CGFloat(24 / n) / 1.10) }

    private func note(_ text: String) -> some View {
        Text(text).font(AppTheme.font(14.5)).foregroundStyle(AppTheme.inkPrimary).lineLimit(2).minimumScaleFactor(0.8).fixedSize(horizontal: false, vertical: true)
    }

    private func sitting(_ game: HubFacts.Game, _ i: Int, _ cell: CGFloat) -> some View {
        GameButton(game: game) { isHovered in
            SkinIconArt(url: app.staticData.championsById[game.championId]?.iconURL)
                .frame(width: cell * 1.10, height: cell * 1.10).frame(width: cell, height: cell * 1.10).clipped()
                .overlay {
                    Canvas { c, box in
                        let r = CGRect(origin: .zero, size: box)
                        if !game.win { IslesCraft.scratches(c, r.insetBy(dx: 2, dy: 2), seed: i * 5 + 2) }
                        c.stroke(Path(r), IslesCraft.sepia.opacity(0.75), 1)
                    }
                }
                .overlay { if isHovered { Canvas { c, box in IslesCraft.ring(c, CGRect(origin: .zero, size: box).insetBy(dx: 5, dy: 5), seed: i) }.padding(-6) } }
        }
        .frame(width: cell, height: cell * 1.10)
        .zIndex(0)
    }
}

/// Ten fields, each printed a little lighter than the one before. The red frame is where you are.
private struct ExposureStrip: View {
    let share: Double

    var body: some View {
        let share = share
        Canvas { c, size in
            let n = 10, w = size.width / CGFloat(n), at = min(n - 1, max(0, Int(share * Double(n))))
            for i in 0..<n {
                let t = Double(i) / Double(n - 1), dark = (r: 0.13, g: 0.08, b: 0.06), light = (r: 0.86, g: 0.75, b: 0.58)
                c.fill(Path(CGRect(x: CGFloat(i) * w + 0.5, y: 2, width: w - 1, height: size.height - 4)), Color(.sRGB, red: dark.r + (light.r - dark.r) * t, green: dark.g + (light.g - dark.g) * t, blue: dark.b + (light.b - dark.b) * t))
            }
            c.stroke(SkinPath.freehandBox(CGRect(x: CGFloat(at) * w - 1, y: 1, width: w + 2, height: size.height - 2), seed: 4, wobble: 0.6), IslesCraft.pencil, 2.2, cap: .round)
        }
        .accessibilityElement()
        .accessibilityLabel("\(Int((share * 100).rounded())) percent of the way to the next rank")
    }
}
