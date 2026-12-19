import Charts
import SwiftUI

/// Solar from each roof face stacked, South at the bottom, so the top edge is the total.
/// In kW to read against the power chart above it.
struct FaceStackChart: View {
    let points: [FacePoint]     // face totals in watts, from `Day.faceTotals`
    let domain: ClosedRange<Date>
    @Binding var window: GraphWindow

    /// The highest stack: the sum of the faces at the busiest report time.
    private var peakKw: Double {
        Dictionary(grouping: points, by: \.timestamp).values.map { $0.map(\.watts).reduce(0, +) / 1000 }.max() ?? 0
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Solar by roof face (kW, all panels)").font(.grotesk(.headline))
            Chart(points) { p in
                AreaMark(x: .value("Time", p.timestamp), y: .value("kW", p.watts / 1000), stacking: .standard)
                    .foregroundStyle(by: .value("Face", p.face))
            }
            .chartYScale(domain: 0...ChartAxes.top(peakKw))
            .chartForegroundStyleScale(domain: ClockDay.faces, range: ClockDay.faces.map { Palette.faces[$0]! })
            .chartLegend(position: .top, alignment: .leading, spacing: ChartAxes.legendSpacing) {
                ChartLegend(keys: ClockDay.faces.map { .init(name: $0, color: Palette.faces[$0]!, mark: .area) })
            }
            .chartYAxis {
                AxisMarks(position: .leading) { value in
                    AxisGridLine()
                    AxisValueLabel { Text("\(value.as(Double.self) ?? 0, format: .number) kW").font(ChartAxes.labelFont).frame(width: ChartAxes.labelWidth, alignment: .trailing) }
                }
                // No right-hand axis here: blank labels of the same width as the power chart's kWh ones.
                AxisMarks(position: .trailing) { _ in
                    AxisValueLabel { Color.clear.frame(width: ChartAxes.labelWidth, height: 1) }
                }
            }
            .dayXAxis(domain, window: $window)
            .frame(height: 200)
        }
    }
}
