import Foundation
import Testing
@testable import Solar

/// Decodes /api/clock JSON with the app's own decoder. Keys copied from the
/// live server; values are made up (real sun times would reveal the location).
struct ClockDayTests {
    static let json = """
    {
      "date": "2026-12-14",
      "usage_kw": [0.5, null],
      "solar_kw": {"North": [0.0, 0.1], "South": [0.0, 0.8], "West": [0.0, 0.4]},
      "totals": {"produced_kwh": 5.9, "face_kwh": {"North": 0.2, "South": 3.9, "West": 1.5},
                 "used_kwh": 10.2, "from_grid_kwh": 7.8, "to_grid_kwh": 3.5, "self_use_pct": 23.1},
      "weather": [{"hour": 12, "cloud_pct": 40.0, "temp_c": 12.6, "ghi_wm2": 501}],
      "sun": {"sunrise": "2026-12-14T07:00:00-08:00", "noon": "2026-12-14T12:00:00-08:00",
              "sunset": "2026-12-14T17:00:00-08:00", "sunrise_azimuth": 120, "sunrise_compass": "ESE",
              "sunset_azimuth": 240, "sunset_compass": "WSW", "noon_elevation": 30.0,
              "path": [{"timestamp": "2026-12-14T12:00:00-08:00", "elevation": 30.0, "azimuth": 180.0}]}
    }
    """

    let day = try! SolarModel.makeDecoder().decode(ClockDay.self, from: Data(json.utf8))

    @Test func decodesTotals() {
        #expect(day.totals.producedKwh == 5.9)
        #expect(day.totals.faceKwh["South"] == 3.9)
        #expect(day.totals.selfUsePct == 23.1)
    }

    @Test func missingUsageIsNil() {
        #expect(day.usageKw == [0.5, nil])
    }

    @Test func solarBinIsInStackingOrder() {
        #expect(day.solar(bin: 1) == [0.8, 0.4, 0.1])  // South, West, North
    }

    @Test func decodesWeatherAndSun() {
        #expect(day.weather[0].ghiWm2 == 501)
        #expect(day.sun.noonElevation == 30)
    }

    /// 9:30 is half way from sunrise (7:00, 0°, 120°) to the noon point (30°, 180°).
    @Test func sunPositionInterpolatesFromSunrise() throws {
        let at = try Date("2026-12-14T09:30:00-08:00", strategy: .iso8601)
        let sun = try #require(day.sun.position(at: at))
        #expect(sun.elevation == 15 && sun.azimuth == 150)
        #expect(day.sun.position(at: day.sun.sunset.addingTimeInterval(60)) == nil)
    }
}
