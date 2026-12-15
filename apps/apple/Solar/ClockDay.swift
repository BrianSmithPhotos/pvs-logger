import Foundation

/// Mirrors GET /api/clock/YYYY-MM-DD: everything the Day clock draws.
struct ClockDay: Decodable {
    let date: String
    let usageKw: [Double?]          // 48 half-hour averages; nil where nothing was logged
    let solarKw: [String: [Double]] // roof face -> 48 half-hour averages
    let totals: ClockTotals
    let weather: [HourWeather]
    let sun: Sun
    let forecast: ClockForecast?    // today only

    /// Faces in stacking order, from the horizon out.
    static let faces = ["South", "West", "North"]

    /// Anything logged, so an empty day can show dashes instead of zeros.
    var hasData: Bool { usageKw.contains { $0 != nil } }

    /// Mean cloud cover over the hours with sunlight, for the day's weather icon.
    var daylightCloud: Double? {
        let clouds = weather.filter { ($0.ghiWm2 ?? 0) > 0 }.compactMap(\.cloudPct)
        return clouds.isEmpty ? nil : clouds.reduce(0, +) / Double(clouds.count)
    }

    /// kW of each face in bin `index`, in stacking order.
    func solar(bin index: Int) -> [Double] {
        Self.faces.map { solarKw[$0]?[index] ?? 0 }
    }
}

struct ClockTotals: Decodable {
    let producedKwh: Double          // the system meter, as billed
    let faceKwh: [String: Double]    // panel counters, for the South/West/North split
    let usedKwh: Double
    let fromGridKwh: Double
    let toGridKwh: Double
    let selfUsePct: Double?

    /// The meter's kWh shared over the faces (in `ClockDay.faces` order) by their counters'
    /// proportions, so stacked face bars reach Produced. All zero if the panels reported nothing.
    var meterSplit: [Double] {
        let face = ClockDay.faces.map { faceKwh[$0] ?? 0 }
        let total = face.reduce(0, +)
        return face.map { total > 0 ? producedKwh * $0 / total : 0 }
    }
}

/// The rest of today and tomorrow, from the Open-Meteo forecast and each face's fitted factor.
struct ClockForecast: Decodable {
    let solarKw: [String: [Double?]] // roof face -> 48 half hours; nil where nothing is forecast
    let kwh: Double                  // still to come today
    let weather: [HourWeather]       // hours not yet observed
    let highC: Double?
    let lowC: Double?
    let tomorrow: DayEstimate

    /// Forecast kW of each face in bin `index`, in stacking order; nil if none.
    func solar(bin index: Int) -> [Double]? {
        let kws = ClockDay.faces.map { solarKw[$0]?[index] ?? nil }
        return kws.contains(nil) ? nil : kws.map { $0! }
    }
}

struct DayEstimate: Decodable {
    let kwh: Double
    let cloudPct: Double?            // mean while the sun is up
    let highC: Double?
    let lowC: Double?
}

struct HourWeather: Decodable {
    let hour: Int
    let cloudPct: Double?
    let tempC: Double?
    let ghiWm2: Double?              // solar radiation on flat ground, W/m2
}
