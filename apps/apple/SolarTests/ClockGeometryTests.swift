import CoreGraphics
import Foundation
import Testing
@testable import Solar

/// Checks the Day clock geometry against the numbers in DESIGN.md.
struct ClockGeometryTests {
    let c = CGPoint(x: 400, y: 400)

    /// Rounds away floating-point noise from sin/cos.
    func rounded(_ p: CGPoint) -> CGPoint {
        CGPoint(x: (p.x * 1000).rounded() / 1000, y: (p.y * 1000).rounded() / 1000)
    }

    @Test func noonIsTopMidnightBottom() {
        #expect(rounded(ClockGeometry.point(centre: c, radius: 100, hour: 12)) == CGPoint(x: 400, y: 300))
        #expect(rounded(ClockGeometry.point(centre: c, radius: 100, hour: 0)) == CGPoint(x: 400, y: 500))
    }

    @Test func timeRunsClockwise() {
        // 6pm is to the right of centre, 6am to the left.
        #expect(rounded(ClockGeometry.point(centre: c, radius: 100, hour: 18)) == CGPoint(x: 500, y: 400))
        #expect(rounded(ClockGeometry.point(centre: c, radius: 100, hour: 6)) == CGPoint(x: 300, y: 400))
    }

    @Test func binsAreTrimmedHalfHours() {
        #expect(ClockGeometry.binHours(0) == 0.07...0.43)
        let last = ClockGeometry.binHours(47)
        #expect(abs(last.lowerBound - 23.57) < 1e-9 && abs(last.upperBound - 23.93) < 1e-9)
    }

    @Test func usageGrowsInwardAtSharedScale() {
        let bar = ClockGeometry.usageBar(kW: 2)
        #expect(bar.outer == 218 && bar.inner == 218 - 62 && !bar.clipped)
    }

    @Test func usageAboveCapIsClippedAtCentre() {
        let bar = ClockGeometry.usageBar(kW: 5)
        #expect(bar.inner == 120 && bar.clipped)
        #expect(!ClockGeometry.usageBar(kW: 3.1).clipped)  // 3.1 kW just fits: 218 - 96.1
    }

    @Test func solarStacksOutwardFromHorizon() {
        let s = ClockGeometry.solarStack(kW: [1, 0.5, 0])
        #expect(s[0].inner == 222 && s[0].outer == 253)
        #expect(s[1].inner == 253 && s[1].outer == 268.5)
        #expect(s[2].inner == s[2].outer)
    }

    @Test func practicalSolarMaxFillsItsBand() {
        let top = ClockGeometry.solarStack(kW: [1, 1, 0.5]).last!.outer
        #expect(abs(top - 299.5) < 1e-9)  // 2.5 kW reaches the bar area's edge at 300
    }

    @Test func sunPathSpansHorizonToEdge() {
        #expect(ClockGeometry.sunRadius(elevation: -5) == 220)
        #expect(ClockGeometry.sunRadius(elevation: 45) == 260)
        #expect(ClockGeometry.sunRadius(elevation: 90) == 300)
    }

    @Test func compassNames() {
        #expect(ClockGeometry.compass(119) == "ESE")
        #expect(ClockGeometry.compass(241) == "WSW")
        #expect(ClockGeometry.compass(213) == "SSW")
        #expect(ClockGeometry.compass(355) == "N")  // wraps past 348.75
    }

    @Test func interpolatesBetweenPathPoints() {
        let pts = [(hour: 12.0, value: 28.0), (hour: 12.25, value: 29.0)]
        #expect(ClockGeometry.interpolate(pts, at: 12.125) == 28.5)
        #expect(ClockGeometry.interpolate(pts, at: 12.25) == 29)
        #expect(ClockGeometry.interpolate(pts, at: 11) == nil)
        #expect(ClockGeometry.interpolate(pts, at: 13) == nil)
    }

    @Test func fahrenheitRounds() {
        #expect(ClockGeometry.fahrenheit(12.6) == 55)
        #expect(ClockGeometry.fahrenheit(0) == 32)
    }

    /// The clock keeps the house's time. Fails only away from Pacific, so run with TEST_RUNNER_TZ=America/Chicago.
    @Test func hourIsAtHomeWhereverTheDeviceIs() throws {
        #expect(ClockGeometry.hour(of: try Date("2026-12-14T13:30:00-08:00", strategy: .iso8601)) == 13.5)
    }

    /// Labels too: 23:30 at the house is already the next day in Central time.
    @Test func labelsAreAtHomeWhereverTheDeviceIs() throws {
        let late = try Date("2026-12-14T23:30:00-08:00", strategy: .iso8601)
        #expect(late.formatted(.homeClock.locale(Locale(identifier: "en_GB"))) == "23:30")
        #expect(late.formatted(.home.day()) == "14")
        #expect(SolarModel.dayKey(late) == "2026-12-14")
    }

    @Test func hourOfDate() {
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = TimeZone(identifier: "America/Los_Angeles")!
        let date = cal.date(from: DateComponents(year: 2026, month: 12, day: 14, hour: 13, minute: 30))!
        #expect(ClockGeometry.hour(of: date, calendar: cal) == 13.5)
    }
}
