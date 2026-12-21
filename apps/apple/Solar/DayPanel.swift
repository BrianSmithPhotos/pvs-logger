import SwiftUI

/// The cards beside the Day clock: produced, used / self-use / from grid, weather, legend.
struct DayPanel: View {
    let clock: ClockDay
    let weatherNow: WeatherRow?
    let panelCounts: [String: Int]
    let now: Date

    private var totals: ClockTotals { clock.totals }
    /// Live readings (temperature, radiation, sun now) only mean something today.
    private var isToday: Bool { Calendar.current.isDate(now, inSameDayAs: clock.sun.noon) }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            header
            produced
            HStack(spacing: 12) {
                stat("Used", Palette.usage, kwh(totals.usedKwh), "kWh")
                stat("Self-use", Palette.text, totals.selfUsePct.map { "\(Int($0.rounded()))" } ?? "-", "%")
                stat("From grid", Palette.muted, kwh(totals.fromGridKwh), "kWh",
                     note: "To grid \(kwh(totals.toGridKwh)) kWh")
            }
            weather
            legend
        }
        .foregroundStyle(Palette.text)
    }

    private var header: some View {
        // The clock's date at noon, so a time zone shift can never show the wrong day.
        let date = (try? Date("\(clock.date)T12:00:00Z", strategy: .iso8601)) ?? .now
        return VStack(alignment: .leading, spacing: 2) {
            Text(date, format: .dateTime.weekday(.wide)).font(.inter(.subheadline)).foregroundStyle(Palette.muted)
            Text(date, format: .dateTime.day().month(.wide)).font(.grotesk(.largeTitle))
        }
    }

    private var produced: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .firstTextBaseline) {
                Text("Produced").foregroundStyle(Palette.muted)
                Text(kwh(totals.producedKwh)).font(.grotesk(.title))
                Text("kWh").foregroundStyle(Palette.muted)
                Spacer()
                if let forecast = clock.forecast, forecast.kwh >= 0.05 {
                    Text("+\(kwh(forecast.kwh)) kWh forecast").font(.inter(.subheadline)).foregroundStyle(Palette.muted)
                }
            }
            splitBar
            // Percentages, not kWh: the panel counters run a little under the meter, so their
            // kWh would not add up to Produced above.
            let shares = PanelText.shares(ClockDay.faces.map { totals.faceKwh[$0] ?? 0 })
            HStack {
                ForEach(Array(ClockDay.faces.enumerated()), id: \.element) { i, face in
                    key(face, Palette.faces[face]!, shares.map { "\($0[i])%" } ?? "-")
                    if face != ClockDay.faces.last { Spacer() }
                }
            }
        }
        .card()
    }

    /// South / West / North shares of the panels' kWh, as one rounded bar.
    private var splitBar: some View {
        let total = max(ClockDay.faces.map { totals.faceKwh[$0] ?? 0 }.reduce(0, +), 0.001)
        return GeometryReader { geo in
            HStack(spacing: 2) {
                ForEach(ClockDay.faces, id: \.self) { face in
                    Palette.faces[face]!.frame(width: max(0, geo.size.width * (totals.faceKwh[face] ?? 0) / total - 2))
                }
            }
        }
        .frame(height: 10)
        .clipShape(.capsule)
    }

    private func stat(_ title: String, _ color: Color, _ value: String, _ unit: String, note: String? = nil) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            key(title, color, nil)
            HStack(alignment: .firstTextBaseline, spacing: 4) {
                Text(value).font(.grotesk(.title))
                Text(unit).foregroundStyle(Palette.muted)
            }
            if let note { Text(note).font(.inter(.caption)).foregroundStyle(Palette.muted) }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .card()
    }

    private var weather: some View {
        let sun = clock.sun
        // Today's forecast covers the whole day; without one, the hours seen so far.
        let highLow = clock.forecast.flatMap { PanelText.highLow(highC: $0.highC, lowC: $0.lowC) }
            ?? PanelText.highLow(clock.weather).map { "H \($0.high)° L \($0.low)°" }
        // Today: the latest reading. A past day: its daylight average, as the Week tiles use.
        let conditions = isToday
            ? PanelText.conditions(cloudPct: weatherNow?.cloudPct, precipMm: weatherNow?.precipMm)
            : PanelText.conditions(cloudPct: clock.daylightCloud, precipMm: nil)
        return VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .firstTextBaseline, spacing: 10) {
                if isToday {
                    Text(weatherNow?.tempC.map { "\(ClockGeometry.fahrenheit($0))°F" } ?? "-").font(.grotesk(.title))
                }
                Text([conditions, highLow ?? ""]
                    .filter { !$0.isEmpty }.joined(separator: " · "))
                    .foregroundStyle(Palette.muted)
            }
            HStack {
                Text("Daylight \(PanelText.daylight(from: sun.sunrise, to: sun.sunset))")
                Spacer()
                Text("Sun highest \(Int(sun.noonElevation.rounded()))° at \(sun.noon.formatted(date: .omitted, time: .shortened))")
            }
            .font(.inter(.subheadline))
            if isToday {
                HStack {
                    // Kept for a later panel-efficiency study: what the panels could have had.
                    Text("Solar radiation \(weatherNow?.ghiWm2.map { "\(Int($0)) W/m²" } ?? "-")")
                    Spacer()
                    Text(sun.position(at: now).map(PanelText.sunNow) ?? "Sun down")
                }
                .font(.inter(.subheadline))
            }
            if let tomorrow = clock.forecast?.tomorrow {
                Text(PanelText.tomorrow(tomorrow)).font(.inter(.subheadline))
            }
            Text("Weather data by Open-Meteo.com (CC BY 4.0)").font(.inter(.caption2)).foregroundStyle(Palette.muted)
        }
        .card()
    }

    /// Face colours with each face's nameplate (405 W panels, per the site plans), then the clock's other marks.
    private var legend: some View {
        let faceKeys = ClockDay.faces.map { face in
            (name: "\(face) \(kwh(Double(panelCounts[face] ?? 0) * 0.405)) kW", color: Palette.faces[face]!)
        }
        let others = [(name: "Home usage", color: Palette.usage), ("Sun height", Palette.sun)]
        // Cloud is a scale, not one colour, so its key is the ramp itself.
        let cloud = LinearGradient(colors: [Palette.sky(cloudPct: 0), Palette.sky(cloudPct: 100)], startPoint: .leading, endPoint: .trailing)
        return LazyVGrid(columns: Array(repeating: GridItem(.flexible(), alignment: .leading), count: 3), alignment: .leading, spacing: 8) {
            ForEach(faceKeys + others, id: \.name) { key($0.name, $0.color, nil) }
            HStack(spacing: 6) {
                RoundedRectangle(cornerRadius: 2).fill(cloud).frame(width: 22, height: 10)
                Text("Clear to cloudy").foregroundStyle(Palette.muted)
            }
        }
        .font(.inter(.footnote))
        .foregroundStyle(Palette.muted)
    }

    private func key(_ name: String, _ color: Color, _ value: String?) -> some View {
        HStack(spacing: 6) {
            RoundedRectangle(cornerRadius: 2).fill(color).frame(width: 10, height: 10)
            Text(name).foregroundStyle(Palette.muted)
            if let value { Text(value) }
        }
    }

    private func kwh(_ value: Double) -> String {
        value.formatted(.number.precision(.fractionLength(1)))
    }
}

extension View {
    /// A design glass card: Liquid Glass in an 18 pt rounded rectangle.
    func card() -> some View {
        padding(16)
            .frame(maxWidth: .infinity, alignment: .leading)
            .glassEffect(.regular, in: .rect(cornerRadius: 18))
    }
}
