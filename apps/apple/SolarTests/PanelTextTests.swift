import Foundation
import Testing
@testable import Solar

struct PanelTextTests {
    @Test func daylightIsHoursAndMinutes() {
        let rise = Date(timeIntervalSince1970: 0)
        #expect(PanelText.daylight(from: rise, to: rise.addingTimeInterval((9 * 60 + 33) * 60)) == "9 h 33 m")
    }

    @Test func conditionsFromCloudAndRain() {
        #expect(PanelText.conditions(cloudPct: 10, precipMm: 0) == "Clear")
        #expect(PanelText.conditions(cloudPct: 45, precipMm: nil) == "Partly cloudy")
        #expect(PanelText.conditions(cloudPct: 90, precipMm: 0) == "Cloudy")
        #expect(PanelText.conditions(cloudPct: 90, precipMm: 0.4) == "Rain")
        #expect(PanelText.conditions(cloudPct: nil, precipMm: nil) == "")
    }

    /// 15.3 °C is 59.5 °F, rounded to 60; 7.2 °C is 45 °F.
    @Test func tomorrowLine() {
        let estimate = DayEstimate(kwh: 7.94, cloudPct: 85, highC: 15.3, lowC: 7.2)
        #expect(PanelText.tomorrow(estimate) == "Tomorrow about 7.9 kWh · Cloudy · H 60° L 45°")
        let bare = DayEstimate(kwh: 0, cloudPct: nil, highC: nil, lowC: nil)
        #expect(PanelText.tomorrow(bare) == "Tomorrow about 0.0 kWh")
    }

    @Test func highLowSkipsMissingHours() {
        let weather = [
            HourWeather(hour: 6, cloudPct: nil, tempC: 5, ghiWm2: nil),
            HourWeather(hour: 7, cloudPct: nil, tempC: nil, ghiWm2: nil),
            HourWeather(hour: 13, cloudPct: nil, tempC: 15, ghiWm2: nil),
        ]
        let hl = PanelText.highLow(weather)
        #expect(hl?.high == 59 && hl?.low == 41)
        #expect(PanelText.highLow([]) == nil)
    }
}

struct ChartAxesTests {
    @Test func dayRunsMidnightToMidnight() throws {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "America/Los_Angeles")!
        let noon = try Date("2026-12-14T12:00:00-08:00", strategy: .iso8601)
        let day = ChartAxes.day(of: noon, calendar: calendar)
        #expect(day.lowerBound == (try Date("2026-12-14T00:00:00-08:00", strategy: .iso8601)))
        #expect(day.upperBound == (try Date("2026-12-15T00:00:00-08:00", strategy: .iso8601)))
    }
}
