import SwiftUI

/// Seven small day clocks, ending today.
struct WeekView: View {
    let model: SolarModel
    let now: Date
    let open: (Date) -> Void

    private var days: [Date] { Period.week(endingOn: now) }

    var body: some View {
        VStack(alignment: .leading, spacing: 20) {
            VStack(alignment: .leading, spacing: 2) {
                Text("This week").font(.inter(.subheadline)).foregroundStyle(Palette.muted)
                Text(Period.title(days)).font(.grotesk(.largeTitle))
            }
            LazyVGrid(columns: [GridItem(.adaptive(minimum: 140), spacing: 12)], spacing: 12) {
                ForEach(days, id: \.self) { date in
                    Button { open(date) } label: { DayTile(date: date, clock: model.clock(on: date), now: now) }
                        .buttonStyle(.plain)
                }
            }
            // Side by side when there is room (iPad landscape, Mac), else stacked.
            ViewThatFits(in: .horizontal) {
                HStack(alignment: .top, spacing: 16) {
                    WeekChart(days: days, clock: model.clock(on:)).frame(minWidth: 480)
                    totals.frame(width: 400)
                }
                VStack(spacing: 16) {
                    WeekChart(days: days, clock: model.clock(on:))
                    totals
                }
            }
        }
        .foregroundStyle(Palette.text)
        .task(id: SolarModel.dayKey(now)) { await model.loadPast(days) }
    }
}

extension WeekView {
    private var totals: some View {
        let summary = WeekSummary(days.map { ($0, model.clock(on: $0)) })
        let kwh = { (v: Double) in v.formatted(.number.precision(.fractionLength(1))) }
        return Grid(horizontalSpacing: 12, verticalSpacing: 12) {
            GridRow {
                TotalCard(title: "Produced", color: Palette.faces["South"]!, value: kwh(summary.producedKwh), unit: "kWh")
                TotalCard(title: "Used", color: Palette.usage, value: kwh(summary.usedKwh), unit: "kWh")
            }
            GridRow {
                TotalCard(title: "Self-use", color: Palette.text, value: summary.selfUsePct.map { "\(Int($0.rounded()))" } ?? "-", unit: "%")
                if let best = summary.best {
                    TotalCard(title: "Best day", color: Palette.muted, value: best.date.formatted(.dateTime.weekday(.abbreviated)), unit: "",
                              note: ["\(kwh(best.clock.totals.producedKwh)) kWh",
                                     PanelText.conditions(cloudPct: best.clock.daylightCloud, precipMm: nil)]
                                .filter { !$0.isEmpty }.joined(separator: " · "))
                } else {
                    TotalCard(title: "Best day", color: Palette.muted, value: "-", unit: "")
                }
            }
        }
    }
}

/// A titled total: colour key, big number and unit, and an optional note under it.
struct TotalCard: View {
    let title: String
    let color: Color
    let value: String
    let unit: String
    var note: String? = nil

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack(spacing: 6) {
                RoundedRectangle(cornerRadius: 2).fill(color).frame(width: 10, height: 10)
                Text(title).foregroundStyle(Palette.muted)
            }
            HStack(alignment: .firstTextBaseline, spacing: 4) {
                Text(value).font(.grotesk(.title))
                Text(unit).foregroundStyle(Palette.muted)
            }
            if let note { Text(note).font(.inter(.caption)).foregroundStyle(Palette.muted) }
        }
        .card()
    }
}

/// One day of the week: name, small clock, weather, produced and used kWh.
struct DayTile: View {
    let date: Date
    let clock: ClockDay?
    let now: Date

    private var isToday: Bool { Calendar.current.isDate(date, inSameDayAs: now) }

    var body: some View {
        VStack(spacing: 10) {
            Text(isToday ? "Today \(date.formatted(.dateTime.day()))" : date.formatted(.dateTime.weekday(.abbreviated).day()))
                .font(.inter(.subheadline)).foregroundStyle(isToday ? Palette.text : Palette.muted)
            if let clock {
                ClockView(day: clock, now: now, compact: true)
                weather(clock)
                totals(clock)
            } else {
                ProgressView().frame(maxWidth: .infinity, minHeight: 120)
            }
        }
        .card()
        .overlay {
            if isToday { RoundedRectangle(cornerRadius: 18).stroke(Palette.text.opacity(0.8), lineWidth: 1) }
        }
    }

    private func weather(_ clock: ClockDay) -> some View {
        // Today's forecast covers the whole day; earlier days have every hour logged.
        let highLow = clock.forecast.flatMap { PanelText.highLow(highC: $0.highC, lowC: $0.lowC) }
            ?? PanelText.highLow(clock.weather).map { "H \($0.high)° L \($0.low)°" }
        return HStack(spacing: 6) {
            Image(systemName: Period.weatherSymbol(cloudPct: clock.daylightCloud))
            Text(highLow ?? "-")
        }
        .font(.inter(.footnote)).foregroundStyle(Palette.muted)
    }

    private func totals(_ clock: ClockDay) -> some View {
        let kwh = { (v: Double) in clock.hasData ? v.formatted(.number.precision(.fractionLength(1))) : "-" }
        return HStack(spacing: 10) {
            Text(kwh(clock.totals.producedKwh)).foregroundStyle(Palette.faces["South"]!)
            Text(kwh(clock.totals.usedKwh)).foregroundStyle(Palette.usage)
        }
        .font(.grotesk(.headline))
    }
}
