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

    /// All panels at 0 W (the first report of a morning) still gets a scale.
    @Test func allZeroHasAScale() {
        #expect(ChartAxes.top(0) == 1)
    }

    @Test func topRoundsUpToAWholeStep() {
        #expect(ChartAxes.step(237) == 50)
        #expect(ChartAxes.top(237) == 250)
        #expect(ChartAxes.top(200) == 200)
        #expect(ChartAxes.top(0.4) == 0.4)
    }
}

struct PeriodTests {
    @Test func weekEndsToday() throws {
        let today = try Date("2026-12-14T15:00:00-08:00", strategy: .iso8601)
        let week = Period.week(endingOn: today)
        #expect(week.count == 7)
        #expect(SolarModel.dayKey(week.first!) == "2026-12-08")
        #expect(SolarModel.dayKey(week.last!) == "2026-12-14")
    }

    /// Back from today gives yesterday; forward from yesterday, or past today, gives nil (today).
    @Test func stepStopsAtToday() throws {
        let today = try Date("2026-12-14T15:00:00-08:00", strategy: .iso8601)
        let yesterday = try #require(Period.step(nil, by: -1, today: today))
        #expect(SolarModel.dayKey(yesterday) == "2026-12-13")
        #expect(SolarModel.dayKey(try #require(Period.step(yesterday, by: -1, today: today))) == "2026-12-12")
        #expect(Period.step(yesterday, by: 1, today: today) == nil)
        #expect(Period.step(nil, by: 1, today: today) == nil)
        // By 0 opens a tile's day: its midnight, or nil for today.
        #expect(SolarModel.dayKey(try #require(Period.step(yesterday.addingTimeInterval(3600), by: 0, today: today))) == "2026-12-13")
        #expect(Period.step(today, by: 0, today: today) == nil)
    }

    /// Right goes back, left forward; short or mostly vertical drags do nothing.
    @Test func swipeDirection() {
        #expect(Period.swipeDays(CGSize(width: 120, height: 10)) == -1)
        #expect(Period.swipeDays(CGSize(width: -120, height: 10)) == 1)
        #expect(Period.swipeDays(CGSize(width: 50, height: 0)) == 0)
        #expect(Period.swipeDays(CGSize(width: 120, height: 90)) == 0)
    }

    /// 70.6 / 20.7 / 8.7 rounds to 71 / 21 / 9 = 101; floors give 98, and the two largest remainders (.7, .7) take the last points: 70 / 21 / 9.
    @Test func sharesTotal100() {
        #expect(PanelText.shares([7.06, 2.07, 0.87]) == [70, 21, 9])
        #expect(PanelText.shares([1, 1, 1]) == [34, 33, 33])
        #expect(PanelText.shares([0, 0, 0]) == nil)
    }

    /// 9.0 kWh on the meter, faces 4.4 / 2.2 / 0.2 on the counters: same proportions, reaching 9.0.
    @Test func meterSplitReachesProduced() {
        let t = ClockTotals(producedKwh: 9.0, faceKwh: ["South": 4.4, "West": 2.2, "North": 0.2],
                            usedKwh: 0, fromGridKwh: 0, toGridKwh: 0, selfUsePct: nil)
        #expect(abs(t.meterSplit.reduce(0, +) - 9.0) < 1e-9)
        #expect(abs(t.meterSplit[0] - 2 * t.meterSplit[1]) < 1e-9)   // South twice West
        let none = ClockTotals(producedKwh: 1, faceKwh: [:], usedKwh: 0, fromGridKwh: 0, toGridKwh: 0, selfUsePct: nil)
        #expect(none.meterSplit == [0, 0, 0])
    }

    /// Clear is the pale end, overcast the dark end, half cloud half way.
    @Test func skyRamp() {
        #expect(Palette.skyRGB(cloudPct: 0) == Palette.clearSky.map { $0 / 255 })
        #expect(Palette.skyRGB(cloudPct: 100) == Palette.overcastSky.map { $0 / 255 })
        #expect(abs(Palette.skyRGB(cloudPct: 50)[0] - (0xC8 + 0x3A) / 2 / 255) < 1e-9)
        #expect(Palette.skyRGB(cloudPct: 150) == Palette.skyRGB(cloudPct: 100))
    }

    /// December 2026 starts on a Tuesday: two blanks when weeks start on Sunday, one on Monday.
    @Test func monthGridLeadsWithBlanks() throws {
        let day = try Date("2026-12-14T12:00:00-08:00", strategy: .iso8601)
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "America/Los_Angeles")!
        calendar.firstWeekday = 1
        let sunday = Period.monthGrid(containing: day, calendar: calendar)
        #expect(sunday.prefix(2).allSatisfy { $0 == nil } && sunday[2] != nil)
        #expect(sunday.compactMap { $0 }.count == 31)
        calendar.firstWeekday = 2
        #expect(Period.monthGrid(containing: day, calendar: calendar).firstIndex { $0 != nil } == 1)
        calendar.locale = Locale(identifier: "en_US")
        #expect(Period.weekdayHeadings(calendar: calendar).first == "Mon")
    }

    /// The interval style puts thin spaces (U+2009) around the en dash.
    @Test func titleAcrossMonthEnd() throws {
        let end = try Date("2026-12-04T12:00:00-08:00", strategy: .iso8601)
        let us = Locale(identifier: "en_US")
        #expect(Period.title(Period.week(endingOn: end), locale: us) == "November 28\u{2009}–\u{2009}December 4")
        let mid = try Date("2026-12-14T12:00:00-08:00", strategy: .iso8601)
        #expect(Period.title(Period.week(endingOn: mid), locale: us) == "December 8\u{2009}–\u{2009}14")
    }
}
