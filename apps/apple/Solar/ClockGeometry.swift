import CoreGraphics
import Foundation

/// Pure geometry for the Day clock (docs/dashboard-design/DESIGN.md).
/// Kept free of SwiftUI so it can be unit tested; radii are in design points
/// for a clock of radius 380, and the view scales them to fit.
enum ClockGeometry {
    /// Ring radii, from the centre out.
    enum Radius {
        static let centre: CGFloat = 120     // centre readout, and where clipped usage stops
        static let ticksInner: CGFloat = 128
        static let ticksOuter: CGFloat = 134
        static let usageOuter: CGFloat = 218 // usage bars grow inward from here
        static let horizon: CGFloat = 220
        static let solarInner: CGFloat = 222 // solar bars grow outward from here
        static let barsOuter: CGFloat = 300  // end of the bar area and daylight wedge
        static let cloudInner: CGFloat = 318
        static let cloudOuter: CGFloat = 326
        static let temperature: CGFloat = 342
        static let hourLabel: CGFloat = 368
    }

    /// One shared scale for usage and solar, so equal bar lengths mean equal kW.
    static let pointsPerKW: CGFloat = 31
    /// Half-hour bins in a day, as /api/clock sends them.
    static let binCount = 48
    /// Gap trimmed from each side of a half-hour bar, in hours.
    static let binGap = 0.07

    /// Degrees clockwise from the top: noon at the top, midnight at the bottom.
    static func angle(hour: Double) -> Double {
        hour / 24 * 360 + 180
    }

    /// Point at `radius` from `centre` at the given hour of the day.
    static func point(centre: CGPoint, radius: CGFloat, hour: Double) -> CGPoint {
        let a = angle(hour: hour) * .pi / 180
        return CGPoint(x: centre.x + radius * sin(a), y: centre.y - radius * cos(a))
    }

    /// Hours covered by half-hour bin `index` (0-47), trimmed by the gap.
    static func binHours(_ index: Int) -> ClosedRange<Double> {
        let start = Double(index) / 2
        return (start + binGap)...(start + 0.5 - binGap)
    }

    /// Usage bar: from the horizon side inward, stopping at the centre circle.
    /// `clipped` marks a bar too long to fit, so the view can draw a marker.
    static func usageBar(kW: Double) -> (inner: CGFloat, outer: CGFloat, clipped: Bool) {
        let inner = Radius.usageOuter - CGFloat(kW) * pointsPerKW
        return (max(inner, Radius.centre), Radius.usageOuter, inner < Radius.centre)
    }

    /// Solar segments stacked outward in the order given (South, West, North).
    static func solarStack(kW: [Double]) -> [(inner: CGFloat, outer: CGFloat)] {
        var r = Radius.solarInner
        return kW.map { kw in
            defer { r += CGFloat(kw) * pointsPerKW }
            return (r, r + CGFloat(kw) * pointsPerKW)
        }
    }

    /// Sun path: on the horizon at sunrise and sunset, 90 degrees at the bar area's edge.
    static func sunRadius(elevation: Double) -> CGFloat {
        Radius.horizon + CGFloat(max(0, elevation) / 90) * (Radius.barsOuter - Radius.horizon)
    }

    /// 16-point compass name, e.g. 119 -> ESE; matches the server's sun.compass.
    static func compass(_ degrees: Double) -> String {
        let points = ["N", "NNE", "NE", "ENE", "E", "ESE", "SE", "SSE",
                      "S", "SSW", "SW", "WSW", "W", "WNW", "NW", "NNW"]
        return points[Int((degrees / 22.5).rounded()) % 16]
    }

    /// Linear interpolation of a value at `hour` from points sorted by hour.
    /// The sun path comes in 15-min steps; this places the sun between them,
    /// so the sun marker sits on the now hand. nil outside the points.
    static func interpolate(_ points: [(hour: Double, value: Double)], at hour: Double) -> Double? {
        guard let i = points.firstIndex(where: { $0.hour >= hour }) else { return nil }
        if points[i].hour == hour { return points[i].value }
        guard i > 0 else { return nil }
        let (a, b) = (points[i - 1], points[i])
        return a.value + (b.value - a.value) * (hour - a.hour) / (b.hour - a.hour)
    }

    static func fahrenheit(_ celsius: Double) -> Int {
        Int((celsius * 9 / 5 + 32).rounded())
    }

    /// Hours since local midnight, e.g. 13:30 -> 13.5.
    static func hour(of date: Date, calendar: Calendar = .current) -> Double {
        let c = calendar.dateComponents([.hour, .minute, .second], from: date)
        return Double(c.hour!) + Double(c.minute!) / 60 + Double(c.second!) / 3600
    }
}
