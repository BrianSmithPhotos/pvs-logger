import Charts
import SwiftUI

/// Daily kWh: the faces stacked in one bar, usage in the bar beside it.
struct WeekChart: View {
    let days: [Date]
    let clock: (Date) -> ClockDay?

    private struct Bar: Identifiable {
        let day: String, kind: String, series: String, kwh: Double
        var id: String { day + series }
    }

    private var bars: [Bar] {
        days.flatMap { date -> [Bar] in
            guard let c = clock(date), c.hasData else { return [] }
            let day = date.formatted(.dateTime.weekday(.abbreviated))
            return zip(ClockDay.faces, c.totals.meterSplit).map { Bar(day: day, kind: "Solar", series: $0, kwh: $1) }
                + [Bar(day: day, kind: "Usage", series: "Usage", kwh: c.totals.usedKwh)]
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Daily kWh: South, West and North stacked, then usage").font(.inter(.subheadline)).foregroundStyle(Palette.muted)
            Chart(bars) { bar in
                BarMark(x: .value("Day", bar.day), y: .value("kWh", bar.kwh), width: .ratio(0.8))
                    .foregroundStyle(by: .value("Series", bar.series))
                    .position(by: .value("Kind", bar.kind))
            }
            // Every weekday on the axis, so days with no data keep their place.
            .chartXScale(domain: days.map { $0.formatted(.dateTime.weekday(.abbreviated)) })
            .chartForegroundStyleScale(domain: ClockDay.faces + ["Usage"],
                                       range: ClockDay.faces.map { Palette.faces[$0]! } + [Palette.usage])
            .chartLegend(.hidden)
            .chartYAxis {
                AxisMarks(position: .leading) { value in
                    AxisGridLine()
                    AxisValueLabel { Text("\(value.as(Double.self) ?? 0, format: .number) kWh").font(ChartAxes.labelFont) }
                }
            }
            .frame(height: 260)
        }
        .card()
    }
}
