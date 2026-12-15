import Foundation

/// Words and numbers for the day panel, kept apart from the views so they can be tested.
enum PanelText {
    /// "9 h 33 m" between sunrise and sunset.
    static func daylight(from sunrise: Date, to sunset: Date) -> String {
        let minutes = Int(sunset.timeIntervalSince(sunrise) / 60)
        return "\(minutes / 60) h \(minutes % 60) m"
    }

    /// A plain description from cloud cover; rain wins over cloud.
    static func conditions(cloudPct: Double?, precipMm: Double?) -> String {
        if let rain = precipMm, rain > 0 { return "Rain" }
        guard let cloud = cloudPct else { return "" }
        switch cloud {
        case ..<20: return "Clear"
        case ..<70: return "Partly cloudy"
        default: return "Cloudy"
        }
    }

    /// "Sun 16° up, 220° SW", for the clock centre and the weather card.
    static func sunNow(_ sun: (elevation: Double, azimuth: Double)) -> String {
        "Sun \(Int(sun.elevation))° up, \(Int(sun.azimuth))° \(ClockGeometry.compass(sun.azimuth))"
    }

    /// Highest and lowest hourly temperature so far today, in °F.
    static func highLow(_ weather: [HourWeather]) -> (high: Int, low: Int)? {
        let temps = weather.compactMap(\.tempC)
        guard let high = temps.max(), let low = temps.min() else { return nil }
        return (ClockGeometry.fahrenheit(high), ClockGeometry.fahrenheit(low))
    }

    /// "H 60° L 45°" from a forecast's °C high and low.
    static func highLow(highC: Double?, lowC: Double?) -> String? {
        guard let highC, let lowC else { return nil }
        return "H \(ClockGeometry.fahrenheit(highC))° L \(ClockGeometry.fahrenheit(lowC))°"
    }

    /// "Tomorrow about 7.9 kWh · Cloudy · H 60° L 45°".
    static func tomorrow(_ estimate: DayEstimate) -> String {
        let kwh = estimate.kwh.formatted(.number.precision(.fractionLength(1)))
        return ["Tomorrow about \(kwh) kWh", conditions(cloudPct: estimate.cloudPct, precipMm: nil),
                highLow(highC: estimate.highC, lowC: estimate.lowC) ?? ""]
            .filter { !$0.isEmpty }.joined(separator: " · ")
    }

    /// Whole percentages of [values] that total exactly 100: round down, then give the
    /// leftover points to the largest remainders. Nil when there is nothing to share.
    static func shares(_ values: [Double]) -> [Int]? {
        let total = values.reduce(0, +)
        guard total > 0 else { return nil }
        let exact = values.map { $0 / total * 100 }
        var out = exact.map { Int($0) }
        let byRemainder = exact.indices.sorted { exact[$0] - Double(out[$0]) > exact[$1] - Double(out[$1]) }
        for i in byRemainder.prefix(100 - out.reduce(0, +)) { out[i] += 1 }
        return out
    }
}
