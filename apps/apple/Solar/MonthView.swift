import SwiftUI

/// A calendar of small day clocks for the month so far; days to come are dashed.
struct MonthView: View {
    let model: SolarModel
    let now: Date

    private var grid: [Date?] { Period.monthGrid(containing: now) }
    private var past: [Date] { grid.compactMap { $0 }.filter { $0 <= now } }

    var body: some View {
        VStack(alignment: .leading, spacing: 20) {
            VStack(alignment: .leading, spacing: 2) {
                Text("Month to date").font(.inter(.subheadline)).foregroundStyle(Palette.muted)
                Text(now, format: .dateTime.month(.wide).year()).font(.grotesk(.largeTitle))
            }
            ViewThatFits(in: .horizontal) {
                HStack(alignment: .top, spacing: 16) {
                    calendar.frame(minWidth: 560)
                    totals.frame(width: 400)
                }
                VStack(spacing: 16) {
                    calendar
                    totals
                }
            }
        }
        .foregroundStyle(Palette.text)
        .task(id: SolarModel.dayKey(now)) { await model.loadPast(past) }
    }

    private var calendar: some View {
        let columns = Array(repeating: GridItem(.flexible(), spacing: 8), count: 7)
        return LazyVGrid(columns: columns, spacing: 8) {
            ForEach(Period.weekdayHeadings(), id: \.self) {
                Text($0).font(.inter(.footnote)).foregroundStyle(Palette.muted)
            }
            ForEach(Array(grid.enumerated()), id: \.offset) { _, date in
                if let date {
                    MonthTile(date: date, clock: model.clock(on: date), now: now)
                } else {
                    Color.clear.aspectRatio(1, contentMode: .fit)
                }
            }
        }
    }

    private var totals: some View {
        let summary = WeekSummary(past.map { ($0, model.clock(on: $0)) })
        let kwh = { (v: Double) in v.formatted(.number.precision(.fractionLength(0))) }
        return Grid(horizontalSpacing: 12, verticalSpacing: 12) {
            GridRow {
                TotalCard(title: "Produced", color: Palette.faces["South"]!, value: kwh(summary.producedKwh), unit: "kWh")
                TotalCard(title: "Used", color: Palette.usage, value: kwh(summary.usedKwh), unit: "kWh")
            }
            GridRow {
                TotalCard(title: "Net from grid", color: Palette.muted, value: kwh(summary.netFromGridKwh), unit: "kWh")
                    .gridCellColumns(2)
            }
        }
    }
}

/// One day of the month: its number and small clock, or a dashed box if still to come.
struct MonthTile: View {
    let date: Date
    let clock: ClockDay?
    let now: Date

    private var isToday: Bool { Calendar.current.isDate(date, inSameDayAs: now) }
    private var isFuture: Bool { !isToday && date > now }

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: 12)
        ZStack(alignment: .topLeading) {
            if isFuture {
                shape.stroke(Palette.muted.opacity(0.4), style: StrokeStyle(lineWidth: 1, dash: [4, 3]))
                Text(date, format: .dateTime.day()).font(.inter(.subheadline)).foregroundStyle(Palette.muted)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                shape.fill(.white.opacity(0.06))
                if let clock { ClockView(day: clock, now: now, compact: true).padding(14) }
                Text(date, format: .dateTime.day()).font(.inter(.caption)).foregroundStyle(Palette.muted).padding(6)
            }
        }
        .aspectRatio(1, contentMode: .fit)
        .overlay { if isToday { shape.stroke(Palette.text.opacity(0.8), lineWidth: 1) } }
    }
}
