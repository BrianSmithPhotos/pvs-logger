import Charts
import SwiftUI

/// Average watts per panel for each roof face across the day.
struct FaceChart: View {
    let points: [FacePoint]
    let panelCounts: [String: Int]
    let domain: ClosedRange<Date>
    @Binding var window: GraphWindow

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Panels by roof face (W per panel)").font(.grotesk(.headline))
            Chart(points) { p in
                LineMark(x: .value("Time", p.timestamp), y: .value("W", p.watts), series: .value("Face", p.face))
                    .foregroundStyle(by: .value("Face", p.face))
            }
            .chartYScale(domain: 0...ChartAxes.top(points.map(\.watts).max() ?? 0))
            .chartForegroundStyleScale(domain: ClockDay.faces, range: ClockDay.faces.map { Palette.faces[$0]! })
            .chartLegend(position: .top, alignment: .leading, spacing: ChartAxes.legendSpacing) {
                ChartLegend(keys: ClockDay.faces
                    .map { .init(name: "\($0) (\(panelCounts[$0] ?? 0))", color: Palette.faces[$0]!, mark: .line) })
            }
            .chartYAxis {
                AxisMarks(position: .leading) { value in
                    AxisGridLine()
                    AxisValueLabel { Text("\(value.as(Double.self) ?? 0, format: .number) W").font(ChartAxes.labelFont).frame(width: ChartAxes.labelWidth, alignment: .trailing) }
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
