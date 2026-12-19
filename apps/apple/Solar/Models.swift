import Foundation

// Mirrors the pvs-serve JSON. Field names arrive in snake_case and are
// converted by the decoder (pv_p -> pvP), so no CodingKeys are needed.

struct SystemRow: Decodable {
    let timestamp: Date
    let pvP: Double         // solar power, kW
    let siteLoadP: Double   // home use, kW
    let netP: Double        // grid, kW: + importing, - exporting
    let pvEn: Double        // lifetime counters, kWh
    let siteLoadEn: Double
    let gridImportEn: Double
    let gridExportEn: Double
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
    let sunriseAzimuth: Double
    let sunriseCompass: String  // e.g. ESE
    let sunsetAzimuth: Double
    let sunsetCompass: String
    let noonElevation: Double
    let path: [SunPoint]

    /// The path as (hour, value), pinned to the horizon at sunrise and sunset.
    func track(_ value: KeyPath<SunPoint, Double>) -> [(hour: Double, value: Double)] {
        let rise = (hour: ClockGeometry.hour(of: sunrise), value: value == \.elevation ? 0 : sunriseAzimuth)
        let set = (hour: ClockGeometry.hour(of: sunset), value: value == \.elevation ? 0 : sunsetAzimuth)
        return [rise] + path.map { (hour: ClockGeometry.hour(of: $0.timestamp), value: $0[keyPath: value]) } + [set]
    }

    /// Elevation and azimuth at `date`, interpolated along the path; nil while the sun is down.
    func position(at date: Date) -> (elevation: Double, azimuth: Double)? {
        let hour = ClockGeometry.hour(of: date)
        guard let elevation = ClockGeometry.interpolate(track(\.elevation), at: hour), elevation > 0,
              let azimuth = ClockGeometry.interpolate(track(\.azimuth), at: hour) else { return nil }
        return (elevation, azimuth)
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
    let faces: [String: String]     // panel serial -> roof face

    /// Energy (kWh) since the first row of the day, from the lifetime counters.
    func total(_ counter: KeyPath<SystemRow, Double>) -> Double {
        guard let first = system.first, let last = system.last else { return 0 }
        return last[keyPath: counter] - first[keyPath: counter]
    }

    /// Average watts per panel for each roof face at each report time.
    /// Faces have different panel counts (North 4, others 3), so averages compare fairly.
    /// Panels on each roof face, e.g. South 3, North 4, for the chart legend.
    var panelCounts: [String: Int] {
        Dictionary(grouping: faces.values, by: { $0 }).mapValues(\.count)
    }

    var faceCurves: [FacePoint] {
        let groups = Dictionary(grouping: panels) { FaceKey(face: faces[$0.serial] ?? "Unknown", timestamp: $0.timestamp) }
        return groups.map { key, rows in
            FacePoint(face: key.face, timestamp: key.timestamp, watts: rows.map(\.pKw).reduce(0, +) * 1000 / Double(rows.count))
        }
        .sorted { $0.timestamp < $1.timestamp }
    }

    /// Total watts from each roof face at each report time, for the stacked chart.
    var faceTotals: [FacePoint] { Self.faceTotals(panels, faces: faces) }

    /// Sums each face's panels. Sorted by time, then in `ClockDay.faces` order,
    /// because Swift Charts stacks areas in data order: South ends up at the bottom.
    static func faceTotals(_ panels: [PanelRow], faces: [String: String]) -> [FacePoint] {
        let groups = Dictionary(grouping: panels) { FaceKey(face: faces[$0.serial] ?? "Unknown", timestamp: $0.timestamp) }
        let rank = { (face: String) in ClockDay.faces.firstIndex(of: face) ?? ClockDay.faces.count }
        return groups.map { key, rows in
            FacePoint(face: key.face, timestamp: key.timestamp, watts: rows.map(\.pKw).reduce(0, +) * 1000)
        }
        .sorted { ($0.timestamp, rank($0.face)) < ($1.timestamp, rank($1.face)) }
    }
}

struct FaceKey: Hashable {
    let face: String
    let timestamp: Date
}

struct FacePoint: Identifiable {
    let face: String
    let timestamp: Date
    let watts: Double
    var id: FaceKey { FaceKey(face: face, timestamp: timestamp) }  // faces share timestamps
}
