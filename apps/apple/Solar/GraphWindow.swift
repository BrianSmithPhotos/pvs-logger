import Foundation

/// The slice of the day the Graph charts show: both charts use one window, so
/// they zoom and scroll together. Always kept inside the day.
struct GraphWindow: Equatable {
    static let shortest: TimeInterval = 3600   // zoom no closer than an hour

    var start: Date
    var length: TimeInterval

    /// 6 am to now, however long that is; the whole day before 7 am or on a past day.
    static func opening(day: ClosedRange<Date>, now: Date) -> GraphWindow {
        let sixAM = day.lowerBound.addingTimeInterval(6 * 3600)
        guard day.contains(now), now.timeIntervalSince(sixAM) >= shortest else { return full(day: day) }
        return GraphWindow(start: sixAM, length: now.timeIntervalSince(sixAM))
    }

    static func full(day: ClosedRange<Date>) -> GraphWindow {
        GraphWindow(start: day.lowerBound, length: day.upperBound.timeIntervalSince(day.lowerBound))
    }

    var isFull: Bool { length >= 24 * 3600 - 60 }

    /// Zoom so the time at `anchor` (0 = left edge, 1 = right edge) stays where it is,
    /// e.g. under the pointer. `factor` above 1 zooms in, below 1 out.
    func zoomed(by factor: Double, at anchor: Double = 0.5, within day: ClosedRange<Date>) -> GraphWindow {
        let fixed = start.addingTimeInterval(anchor * length)
        let newLength = length / factor
        return GraphWindow(start: fixed.addingTimeInterval(-anchor * newLength), length: newLength).clamped(to: day)
    }

    /// Length between an hour and the whole day; start so the window stays inside the day.
    func clamped(to day: ClosedRange<Date>) -> GraphWindow {
        let dayLength = day.upperBound.timeIntervalSince(day.lowerBound)
        let length = min(max(length, Self.shortest), dayLength)
        let latest = day.upperBound.addingTimeInterval(-length)
        return GraphWindow(start: min(max(start, day.lowerBound), latest), length: length)
    }
}
