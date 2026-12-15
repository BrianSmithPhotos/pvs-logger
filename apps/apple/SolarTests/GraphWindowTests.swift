import Foundation
import Testing
@testable import Solar

struct GraphWindowTests {
    let day = try! Date("2026-12-14T00:00:00-08:00", strategy: .iso8601)...Date("2026-12-15T00:00:00-08:00", strategy: .iso8601)

    func at(_ hour: Double) -> Date { day.lowerBound.addingTimeInterval(hour * 3600) }

    @Test func opensAtSixToNow() {
        let w = GraphWindow.opening(day: day, now: at(14.5))
        #expect(w.start == at(6) && w.length == 8.5 * 3600)
    }

    @Test func opensFullBeforeSevenAndOnPastDays() {
        #expect(GraphWindow.opening(day: day, now: at(6.5)).isFull)
        #expect(GraphWindow.opening(day: day, now: at(30)).isFull)
    }

    @Test func zoomKeepsTheCentre() {
        let w = GraphWindow(start: at(8), length: 4 * 3600).zoomed(by: 2, within: day)
        #expect(w.start == at(9) && w.length == 2 * 3600)
    }

    @Test func zoomKeepsTheTimeUnderThePointer() {
        // 8:00-12:00 with the pointer a quarter of the way in, at 9:00: 9:00 stays a quarter in.
        let w = GraphWindow(start: at(8), length: 4 * 3600).zoomed(by: 2, at: 0.25, within: day)
        #expect(w.start == at(8.5) && w.length == 2 * 3600)
    }

    @Test func zoomStopsAtAnHourAndTheWholeDay() {
        #expect(GraphWindow(start: at(8), length: 2 * 3600).zoomed(by: 10, within: day).length == 3600)
        #expect(GraphWindow(start: at(8), length: 2 * 3600).zoomed(by: 0.01, within: day).isFull)
    }

    @Test func zoomOutNearMidnightStaysInsideTheDay() {
        let w = GraphWindow(start: at(22), length: 2 * 3600).zoomed(by: 0.5, within: day)
        #expect(w.start == at(20) && w.length == 4 * 3600)
    }
}

struct ChartAxesTickTests {
    @Test func fewerTicksForLongerWindows() {
        #expect(ChartAxes.tickHours(for: 24 * 3600) == 3)
        #expect(ChartAxes.tickHours(for: 8 * 3600) == 2)
        #expect(ChartAxes.tickHours(for: 2 * 3600) == 1)
    }
}
