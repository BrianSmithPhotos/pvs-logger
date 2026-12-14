import SwiftUI

/// The Day clock's outer details: sunrise/sunset lines and labels,
/// cloud ring, temperatures, sun path, sun marker and centre readout.
/// Sizes are design units (see ClockView), scaled by the ring.
extension ClockView {
    private static let sunOrange = Palette.faces["South"]!
    /// h:mm with no am/pm, e.g. 7:18 and 4:51, as on the design.
    private static let shortTime = Date.FormatStyle().hour(.defaultDigits(amPM: .omitted)).minute()

    func drawSunriseSunsetLines(_ context: GraphicsContext, _ ring: ClockRing) {
        var lines = Path()
        for date in [day.sun.sunrise, day.sun.sunset] {
            let hour = ClockGeometry.hour(of: date)
            lines.move(to: ring.point(R.centre, hour))
            lines.addLine(to: ring.point(304, hour))
        }
        let dash = StrokeStyle(lineWidth: 1, dash: [4 * ring.scale, 4 * ring.scale])
        context.stroke(lines, with: .color(Self.sunOrange.opacity(0.7)), style: dash)
    }

    /// "Sunrise 7:18" over "119° ESE", just outside the daylight wedge. The label's
    /// inner end sits just beyond the horizon and the text runs outward, so it
    /// never crosses the ring or the usage bars (sunrise is on the left, sunset the right).
    func drawSunriseSunsetLabels(_ context: GraphicsContext, _ ring: ClockRing) {
        let sun = day.sun
        let labels = [("Sunrise", sun.sunrise, sun.sunriseAzimuth, sun.sunriseCompass, -0.55, UnitPoint.trailing),
                      ("Sunset", sun.sunset, sun.sunsetAzimuth, sun.sunsetCompass, 0.55, UnitPoint.leading)]
        for (name, date, azimuth, compass, offset, side) in labels {
            let at = ring.point(R.horizon + 8, ClockGeometry.hour(of: date) + offset)
            let time = date.formatted(Self.shortTime)
            drawOutlined(context, text("\(name) \(time)", 13, Palette.text, ring), at: at, anchor: UnitPoint(x: side.x, y: 1))
            drawOutlined(context, text("\(Int(azimuth))° \(compass)", 11, Palette.muted, ring), at: at, anchor: UnitPoint(x: side.x, y: 0))
        }
    }

    /// One segment per hour, more opaque the cloudier it was.
    func drawCloudRing(_ context: GraphicsContext, _ ring: ClockRing) {
        for w in day.weather {
            guard let cloud = w.cloudPct else { continue }
            let hours = Double(w.hour) + 0.04...Double(w.hour) + 0.96
            let opacity = 0.15 + 0.75 * cloud / 100
            context.fill(ring.sector(hours, R.cloudInner, R.cloudOuter), with: .color(Palette.muted.opacity(opacity)))
        }
    }

    /// Every 3 h, half way between the hour labels so they never collide.
    func drawTemperatures(_ context: GraphicsContext, _ ring: ClockRing) {
        for w in day.weather where w.hour % 3 == 1 {
            guard let c = w.tempC else { continue }
            let at = ring.point(R.temperature, Double(w.hour) + 0.5)
            context.draw(text("\(ClockGeometry.fahrenheit(c))°", 12, Palette.muted, ring), at: at)
        }
    }

    /// Today's path from horizon to horizon: a thin line, so the solar bars it crosses stay clear.
    func drawSunPath(_ context: GraphicsContext, _ ring: ClockRing) {
        let today = sunPoints(\.elevation).map { (radius: ClockGeometry.sunRadius(elevation: $0.value), hour: $0.hour) }
        context.stroke(ring.line(today), with: .color(.white.opacity(0.8)), lineWidth: 1)

        let noon = ClockGeometry.hour(of: day.sun.noon)
        let at = ring.point(ClockGeometry.sunRadius(elevation: day.sun.noonElevation) - 17, noon)
        drawOutlined(context, text("\(Int(day.sun.noonElevation.rounded()))° high", 13, Palette.text, ring), at: at)
    }

    /// Sun-yellow dot on today's path at the current time, while the sun is up.
    func drawSunMarker(_ context: GraphicsContext, _ ring: ClockRing) {
        let hour = ClockGeometry.hour(of: now)
        guard isToday, let elevation = ClockGeometry.interpolate(sunPoints(\.elevation), at: hour), elevation > 0 else { return }
        let dot = ring.dot(at: ring.point(ClockGeometry.sunRadius(elevation: elevation), hour), radius: 6)
        context.fill(dot, with: .color(Palette.sun))
        context.stroke(dot, with: .color(.white), lineWidth: 1.5 * ring.scale)
    }

    /// Grid power now, the time, and where the sun is.
    func drawCentre(_ context: GraphicsContext, _ ring: ClockRing) {
        guard isToday, let net = netKw else { return }
        let exporting = net < 0
        let c = ring.centre, s = ring.scale
        let kw = abs(net).formatted(.number.precision(.fractionLength(2)))
        let value = Text("\(Text(kw).font(.system(size: 44 * s))) \(Text("kW").font(.system(size: 20 * s)))")
            .foregroundStyle(exporting ? Self.sunOrange : Palette.text)
        context.draw(text(exporting ? "Exporting now" : "Importing now", 14, Palette.muted, ring), at: CGPoint(x: c.x, y: c.y - 42 * s))
        context.draw(value, at: c)
        context.draw(text(now.formatted(date: .omitted, time: .shortened), 14, Palette.muted, ring), at: CGPoint(x: c.x, y: c.y + 34 * s))
        let hour = ClockGeometry.hour(of: now)
        if let elevation = ClockGeometry.interpolate(sunPoints(\.elevation), at: hour), elevation > 0,
           let azimuth = ClockGeometry.interpolate(sunPoints(\.azimuth), at: hour) {
            let line = "Sun \(Int(elevation))° up, \(Int(azimuth))° \(ClockGeometry.compass(azimuth))"
            context.draw(text(line, 13, Palette.sun, ring), at: CGPoint(x: c.x, y: c.y + 60 * s))
        }
    }

    /// Today's path as (hour, value), pinned to the horizon at sunrise and sunset.
    private func sunPoints(_ value: KeyPath<SunPoint, Double>) -> [(hour: Double, value: Double)] {
        let sun = day.sun
        let rise = (hour: ClockGeometry.hour(of: sun.sunrise), value: value == \.elevation ? 0 : sun.sunriseAzimuth)
        let set = (hour: ClockGeometry.hour(of: sun.sunset), value: value == \.elevation ? 0 : sun.sunsetAzimuth)
        return [rise] + sun.path.map { (hour: ClockGeometry.hour(of: $0.timestamp), value: $0[keyPath: value]) } + [set]
    }

    private func text(_ string: String, _ size: CGFloat, _ color: Color, _ ring: ClockRing) -> Text {
        Text(string).font(.system(size: size * ring.scale)).foregroundStyle(color)
    }

    /// Text with a dark halo, readable where it crosses bars.
    private func drawOutlined(_ context: GraphicsContext, _ label: Text, at point: CGPoint, anchor: UnitPoint = .center) {
        var halo = context
        halo.addFilter(.shadow(color: Palette.base, radius: 3))
        halo.draw(label, at: point, anchor: anchor)
    }
}
