import SwiftUI

/// Seven small day clocks, ending today.
struct WeekView: View {
    let model: SolarModel
    let now: Date

    private var days: [Date] { Period.week(endingOn: now) }

    var body: some View {
        VStack(alignment: .leading, spacing: 20) {
            VStack(alignment: .leading, spacing: 2) {
                Text("This week").font(.inter(.subheadline)).foregroundStyle(Palette.muted)
                Text(Period.title(days)).font(.grotesk(.largeTitle))
            }
            LazyVGrid(columns: [GridItem(.adaptive(minimum: 140), spacing: 12)], spacing: 12) {
                ForEach(days, id: \.self) { DayTile(date: $0, clock: model.clock(on: $0), now: now) }
            }
        }
        .foregroundStyle(Palette.text)
        .task(id: SolarModel.dayKey(now)) { await model.loadPast(days) }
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
