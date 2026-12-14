import Foundation

/// Mirrors GET /api/clock/YYYY-MM-DD: everything the Day clock draws.
struct ClockDay: Decodable {
    let date: String
    let usageKw: [Double?]          // 48 half-hour averages; nil where nothing was logged
    let solarKw: [String: [Double]] // roof face -> 48 half-hour averages
    let totals: ClockTotals
    let weather: [HourWeather]
    let sun: Sun
    let junePath: [SunPoint]

    /// Faces in stacking order, from the horizon out.
    static let faces = ["South", "West", "North"]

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
}

struct HourWeather: Decodable {
    let hour: Int
    let cloudPct: Double?
    let tempC: Double?
    let ghiWm2: Double?              // solar radiation on flat ground, W/m2
}
