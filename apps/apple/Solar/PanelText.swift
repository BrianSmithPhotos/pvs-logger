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
}
