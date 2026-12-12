import SwiftUI

/// Latest 15-min weather slot plus today's sun times and current sun position.
struct WeatherPanel: View {
    let weather: WeatherRow?
    let sun: Sun

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Weather and sun").font(.headline)
            if let w = weather {
                row("Temperature", w.tempC.map(Self.celsiusAndFahrenheit))
                row("Cloud", w.cloudPct.map { "\(Int($0)) %" })
                row("Solar radiation", w.ghiWm2.map { "\(Int($0)) W/m²" })
                row("Rain", w.precipMm.map { "\($0.formatted()) mm" })
            }
            Divider()
            row("Sunrise", sun.sunrise.formatted(date: .omitted, time: .shortened))
            row("Solar noon", "\(sun.noon.formatted(date: .omitted, time: .shortened)), \(Int(sun.noonElevation))° high")
            row("Sunset", sun.sunset.formatted(date: .omitted, time: .shortened))
            row("Sun now", sunNow)
            Text("Weather data by Open-Meteo.com (CC BY 4.0)").font(.caption2).foregroundStyle(.secondary)
        }
        .padding()
        .background(.quaternary, in: .rect(cornerRadius: 12))
    }

    /// "14.2 °C / 58 °F": Celsius as measured, Fahrenheit rounded.
    static func celsiusAndFahrenheit(_ c: Double) -> String {
        "\(c.formatted(.number.precision(.fractionLength(1)))) °C / \(Int((c * 9 / 5 + 32).rounded())) °F"
    }

    private var sunNow: String {
        guard let p = sun.position(at: .now) else { return "below the horizon" }
        return "\(Int(p.elevation))° high, bearing \(Int(p.azimuth))°"
    }

    private func row(_ label: String, _ value: String?) -> some View {
        HStack {
            Text(label).foregroundStyle(.secondary)
            Spacer()
            Text(value ?? "-").monospacedDigit()
        }
    }
}
