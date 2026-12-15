import SwiftUI

/// A chart legend whose keys draw a sample of their mark, so dashed kWh
/// lines read differently from solid kW lines. Swift Charts' default legend
/// shows a coloured circle for every series.
struct ChartLegend: View {
    enum Mark { case area, line, dashed }

    struct Key: Identifiable {
        let name: String
        let color: Color
        let mark: Mark
        var id: String { name }
    }

    let keys: [Key]

    var body: some View {
        HStack(spacing: 12) {
            ForEach(keys) { key in
                HStack(spacing: 4) {
                    sample(key).frame(width: 20, height: 10)
                    // Color.primary, not hierarchical .secondary: inside chartLegend that resolves
                    // against the tint and drew dark blue on black (proven by offscreen render).
                    Text(key.name).font(.inter(.caption)).foregroundStyle(Color.primary)
                }
            }
        }
    }

    @ViewBuilder
    private func sample(_ key: Key) -> some View {
        switch key.mark {
        case .area:
            Rectangle().fill(key.color.opacity(0.35))
        case .line, .dashed:
            Path { p in
                p.move(to: CGPoint(x: 0, y: 5))
                p.addLine(to: CGPoint(x: 20, y: 5))
            }
            .stroke(key.color.opacity(key.mark == .dashed ? 0.7 : 1),
                    style: StrokeStyle(lineWidth: 2, dash: key.mark == .dashed ? [5, 3] : []))
        }
    }
}
