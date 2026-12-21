import SwiftUI

/// A calendar of small day clocks for the month so far; days to come are dashed.
struct MonthView: View {
    let model: SolarModel
    let now: Date
    let size: CGSize   // the page's size, to choose landscape or stacked
    let open: (Date) -> Void

    private var grid: [Date?] { Period.monthGrid(containing: now) }
    private var past: [Date] { grid.compactMap { $0 }.filter { $0 <= now } }

    var body: some View {
        // Landscape: the calendar fills the screen's height and all but a narrow column of title
        // and totals. Portrait and narrow windows stack, with square tiles across the full width.
        Group {
            if size.width > size.height {
                HStack(alignment: .top, spacing: 16) {
                    calendar(fill: true).frame(height: size.height - 32)   // less the page padding
                    VStack(alignment: .leading, spacing: 20) {
                        header
                        totals(vertical: true)
                    }
                    .frame(width: 280)
                }
            } else {
                VStack(alignment: .leading, spacing: 20) {
                    header
                    calendar(fill: false)
                    totals(vertical: false)
                }
            }
        }
        .foregroundStyle(Palette.text)
        .task(id: SolarModel.dayKey(now)) { await model.loadPast(past) }
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text("Month to date").font(.inter(.subheadline)).foregroundStyle(Palette.muted)
            Text(now, format: .dateTime.month(.wide).year()).font(.grotesk(.largeTitle))
        }
    }

    /// Weeks as rows of seven. `fill` stretches the tiles to share the height given;
    /// otherwise each tile is square and the width sets the height.
    private func calendar(fill: Bool) -> some View {
        let cells = grid + Array(repeating: nil, count: (7 - grid.count % 7) % 7)
        let weeks = stride(from: 0, to: cells.count, by: 7).map { Array(cells[$0 ..< $0 + 7]) }
        return Grid(horizontalSpacing: 8, verticalSpacing: 8) {
            GridRow {
                ForEach(Period.weekdayHeadings(), id: \.self) {
                    Text($0).font(.inter(.footnote)).foregroundStyle(Palette.muted)
                }
            }
            ForEach(weeks.indices, id: \.self) { w in
                GridRow {
                    ForEach(0 ..< 7, id: \.self) { d in
                        Group {
                            if let date = weeks[w][d] {
                                Button { open(date) } label: { MonthTile(date: date, clock: model.clock(on: date), now: now) }
                                    .buttonStyle(.plain)
                                    .disabled(date > now)   // days to come have nothing to show
                            } else {
                                Color.clear
                            }
                        }
                        .modifier(TileShape(fill: fill))
                    }
                }
            }
        }
    }

    /// One card each for Produced, Used and Net: a column beside the calendar, a row under it.
    private func totals(vertical: Bool) -> some View {
        let summary = WeekSummary(past.map { ($0, model.clock(on: $0)) })
        let kwh = { (v: Double) in v.formatted(.number.precision(.fractionLength(0))) }
        // AnyLayout switches stack direction while keeping the same cards.
        let layout = vertical ? AnyLayout(VStackLayout(spacing: 12)) : AnyLayout(HStackLayout(alignment: .top, spacing: 12))
        return layout {
            TotalCard(title: "Produced", color: Palette.faces["South"]!, value: kwh(summary.producedKwh), unit: "kWh")
            TotalCard(title: "Used", color: Palette.usage, value: kwh(summary.usedKwh), unit: "kWh")
            TotalCard(title: "Net from grid", color: Palette.muted, value: kwh(summary.netFromGridKwh), unit: "kWh")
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
        .overlay { if isToday { shape.stroke(Palette.text.opacity(0.8), lineWidth: 1) } }
    }
}

/// Fill: stretch to share the calendar's height. Otherwise: square, sized by the column width.
private struct TileShape: ViewModifier {
    let fill: Bool

    func body(content: Content) -> some View {
        if fill {
            content.frame(maxWidth: .infinity, maxHeight: .infinity)
        } else {
            content.frame(maxWidth: .infinity).aspectRatio(1, contentMode: .fit)
        }
    }
}
