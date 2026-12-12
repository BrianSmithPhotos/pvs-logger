import Foundation

// Mirrors the pvs-serve JSON. Field names arrive in snake_case and are
// converted by the decoder (pv_p -> pvP), so no CodingKeys are needed.

struct SystemRow: Decodable {
    let timestamp: Date
    let pvP: Double         // solar power, kW
    let siteLoadP: Double   // home use, kW
    let netP: Double        // grid, kW: + importing, - exporting
}

struct PanelRow: Decodable {
    let timestamp: Date
    let serial: String
    let pKw: Double
}

struct WeatherRow: Decodable {
    let timestamp: Date
    let tempC: Double?
    let ghiWm2: Double?     // solar radiation on flat ground, W/m2
    let cloudPct: Double?
    let precipMm: Double?
}

struct SunPoint: Decodable {
    let timestamp: Date
    let elevation: Double   // degrees above the horizon
    let azimuth: Double     // compass bearing: 90 E, 180 S, 270 W
}

struct Sun: Decodable {
    let sunrise: Date
    let noon: Date
    let sunset: Date
    let noonElevation: Double
    let path: [SunPoint]

    /// The 15-min path point nearest to `date`, if the sun is up.
    func position(at date: Date) -> SunPoint? {
        guard date > sunrise, date < sunset else { return nil }
        return path.min { abs($0.timestamp.timeIntervalSince(date)) < abs($1.timestamp.timeIntervalSince(date)) }
    }
}

struct Latest: Decodable {
    let system: SystemRow?
    let weather: WeatherRow?
}

struct Day: Decodable {
    let sun: Sun
    let system: [SystemRow]
    let panels: [PanelRow]
    let weather: [WeatherRow]
    let faces: [String: String]
}
