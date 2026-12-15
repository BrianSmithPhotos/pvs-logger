import Charts
import SwiftUI

/// Power now (kW, left axis) with energy so far today (kWh, right axis) behind it.
///
/// Swift Charts has one y scale, so the kWh lines are multiplied by `scale`
/// to fill the same height as the kW data, and the right axis labels divide
/// it back out. Solar is a pale area under the home-use line so usage peaks
/// stay visible where generation covers them.
struct PowerChart: View {
    let rows: [SystemRow]
    /// The clock's colours: solar in the South face's orange, home in the usage blue.
    private static let solar = Palette.faces["South"]!
    let domain: ClosedRange<Date>
    @Binding var window: GraphWindow

    var body: some View {
        let scale = kwhScale
        VStack(alignment: .leading, spacing: 10) {
            Text("Power now (kW) and energy so far (kWh)").font(.grotesk(.headline))
            Chart(rows, id: \.timestamp) { row in
                AreaMark(x: .value("Time", row.timestamp), y: .value("kW", row.pvP))
                    .foregroundStyle(by: .value("Series", "Solar kW"))
                    .opacity(0.35)
                LineMark(x: .value("Time", row.timestamp), y: .value("kW", row.siteLoadP))
                    .foregroundStyle(by: .value("Series", "Home kW"))
                LineMark(x: .value("Time", row.timestamp), y: .value("kW", soFar(row, \.pvEn) * scale))
                    .foregroundStyle(by: .value("Series", "Solar kWh"))
                    .lineStyle(StrokeStyle(lineWidth: 1.5, dash: [5, 3]))
                LineMark(x: .value("Time", row.timestamp), y: .value("kW", soFar(row, \.siteLoadEn) * scale))
                    .foregroundStyle(by: .value("Series", "Home kWh"))
                    .lineStyle(StrokeStyle(lineWidth: 1.5, dash: [5, 3]))
            }
            .chartForegroundStyleScale([
                "Solar kW": Self.solar, "Home kW": Palette.usage,
                "Solar kWh": Self.solar.opacity(0.7), "Home kWh": Palette.usage.opacity(0.7),
            ])
            .chartLegend(position: .top, alignment: .leading, spacing: ChartAxes.legendSpacing) {
                ChartLegend(keys: [
                    .init(name: "Solar kW", color: Self.solar, mark: .area),
                    .init(name: "Home kW", color: Palette.usage, mark: .line),
                    .init(name: "Solar kWh", color: Self.solar, mark: .dashed),
                    .init(name: "Home kWh", color: Palette.usage, mark: .dashed),
                ])
            }
            .chartYAxis {
                AxisMarks(position: .leading) { value in
                    AxisGridLine()
                    AxisValueLabel { Text("\(value.as(Double.self) ?? 0, format: .number) kW").font(ChartAxes.labelFont).frame(width: ChartAxes.labelWidth, alignment: .trailing) }
                }
                AxisMarks(position: .trailing, values: kwhTicks.map { $0 * scale }) { value in
                    AxisTick()
                    AxisValueLabel { Text("\((value.as(Double.self) ?? 0) / scale, format: .number) kWh").font(ChartAxes.labelFont).frame(width: ChartAxes.labelWidth, alignment: .leading) }
                }
            }
            .dayXAxis(domain, window: $window)
            .frame(height: 260)
        }
    }

    private func soFar(_ row: SystemRow, _ counter: KeyPath<SystemRow, Double>) -> Double {
        row[keyPath: counter] - (rows.first?[keyPath: counter] ?? 0)
    }

    private var maxKwh: Double {
        guard let last = rows.last else { return 0 }
        return max(soFar(last, \.pvEn), soFar(last, \.siteLoadEn))
    }

    /// kW per kWh, so the largest kWh total reaches the highest kW peak.
    private var kwhScale: Double {
        let maxKw = rows.map { max($0.pvP, $0.siteLoadP) }.max() ?? 0
        return maxKwh > 0 ? maxKw / maxKwh : 1
    }

    /// Round-number kWh ticks for the right axis.
    private var kwhTicks: [Double] {
        let step: Double = maxKwh > 20 ? 5 : maxKwh > 8 ? 2 : maxKwh > 3 ? 1 : 0.5
        return Array(stride(from: 0, through: maxKwh, by: step))
    }
}
