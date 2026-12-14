import Charts
import SwiftUI

/// A chart legend whose keys draw a sample of their mark, so dashed kWh
/// lines read differently from solid kW lines. Swift Charts' default legend
/// shows a coloured circle for every series.
/// Shared by the Graph charts so their plot areas line up: the same time range and
/// ticks, and axis labels of a fixed width on both sides (Swift Charts sizes the
/// plot area by whatever its labels need, which differs between charts).
enum ChartAxes {
    static let labelWidth: CGFloat = 56

    /// Midnight to midnight of the day that contains `date`.
    static func day(of date: Date, calendar: Calendar = .current) -> ClosedRange<Date> {
        let start = calendar.startOfDay(for: date)
        return start...calendar.date(byAdding: .day, value: 1, to: start)!
    }
}

extension View {
    /// The shared time axis: every 3 hours, labelled like "6 AM".
    func dayXAxis(_ domain: ClosedRange<Date>) -> some View {
        chartXScale(domain: domain)
            .chartXAxis {
                AxisMarks(values: .stride(by: .hour, count: 3)) {
                    AxisGridLine()
                    AxisValueLabel(format: .dateTime.hour())
                }
            }
    }
}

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
                    Text(key.name).font(.caption).foregroundStyle(Color.primary)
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
