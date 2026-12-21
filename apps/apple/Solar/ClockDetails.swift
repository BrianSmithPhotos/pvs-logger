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

    /// Observed hours, then forecast hours (today only).
    private var forecastWeather: [HourWeather] { isToday ? day.forecast?.weather ?? [] : [] }

    /// One segment per hour coloured like the sky: pale blue clear, dark slate overcast.
    /// Forecast hours are a thinner band in the same colours, so colour always means cloud.
    func drawCloudRing(_ context: GraphicsContext, _ ring: ClockRing) {
        let inset = (R.cloudOuter - R.cloudInner) / 4
        for (hours, pad) in [(day.weather, 0.0), (forecastWeather, inset)] {
            for w in hours {
                guard let cloud = w.cloudPct else { continue }
                let span = Double(w.hour) + 0.04...Double(w.hour) + 0.96
                context.fill(ring.sector(span, R.cloudInner + pad, R.cloudOuter - pad), with: .color(Palette.sky(cloudPct: cloud)))
            }
        }
    }

    /// Every 3 h, half way between the hour labels so they never collide.
    func drawTemperatures(_ context: GraphicsContext, _ ring: ClockRing) {
        for w in day.weather + forecastWeather where w.hour % 3 == 1 {
            guard let c = w.tempC else { continue }
            let at = ring.point(R.temperature, Double(w.hour) + 0.5)
            context.draw(text("\(ClockGeometry.fahrenheit(c))°", 12, Palette.muted, ring), at: at)
        }
    }

    /// Today's path from horizon to horizon: a thin line, so the solar bars it crosses stay clear.
    func drawSunPath(_ context: GraphicsContext, _ ring: ClockRing) {
        let today = day.sun.track(\.elevation).map { (radius: ClockGeometry.sunRadius(elevation: $0.value), hour: $0.hour) }
        context.stroke(ring.line(today), with: .color(.white.opacity(0.8)), lineWidth: 1)
    }

    /// Sun-yellow dot on today's path at the current time, while the sun is up.
    func drawSunMarker(_ context: GraphicsContext, _ ring: ClockRing) {
        guard isToday, let sun = day.sun.position(at: now) else { return }
        let point = ring.point(ClockGeometry.sunRadius(elevation: sun.elevation), ClockGeometry.hour(of: now))
        let dot = ring.dot(at: point, radius: 6)
        context.fill(dot, with: .color(Palette.sun))
        context.stroke(dot, with: .color(.white), lineWidth: 1.5 * ring.scale)
    }

    /// Grid power now, the time, and where the sun is.
    func drawCentre(_ context: GraphicsContext, _ ring: ClockRing) {
        guard isToday else { return drawDayTotal(context, ring) }
        guard let net = netKw else { return }
        let exporting = net < 0
        let c = ring.centre, s = ring.scale
        let kw = abs(net).formatted(.number.precision(.fractionLength(2)))
        let value = Text("\(Text(kw).font(.grotesk(size: 44 * s))) \(Text("kW").font(.inter(size: 20 * s)))")
            .foregroundStyle(Self.gridColor(exporting: exporting))
        context.draw(text(exporting ? "Export" : "Import", 28, Palette.muted, ring), at: CGPoint(x: c.x, y: c.y - 50 * s))
        context.draw(value, at: c)
        context.draw(text(now.formatted(date: .omitted, time: .shortened), 14, Palette.muted, ring), at: CGPoint(x: c.x, y: c.y + 34 * s))
        if let sun = day.sun.position(at: now) {
            let line = PanelText.sunNow(sun)
            context.draw(text(line, 13, Palette.sun, ring), at: CGPoint(x: c.x, y: c.y + 60 * s))
        }
    }

    /// A past day: its net grid energy, as the Week and Month tiles show, with a label and unit.
    func drawDayTotal(_ context: GraphicsContext, _ ring: ClockRing) {
        guard day.hasData else { return }
        let net = day.totals.fromGridKwh - day.totals.toGridKwh
        let c = ring.centre, s = ring.scale
        let kwh = abs(net).formatted(.number.precision(.fractionLength(1)))
        let value = Text("\(Text(kwh).font(.grotesk(size: 44 * s))) \(Text("kWh").font(.inter(size: 20 * s)))")
            .foregroundStyle(Self.gridColor(exporting: net < 0))
        context.draw(text(net < 0 ? "Net export" : "Net import", 28, Palette.muted, ring), at: CGPoint(x: c.x, y: c.y - 50 * s))
        context.draw(value, at: c)
    }

    /// Week and month tiles: the day's net grid energy, kWh without the unit, as there is little room.
    func drawDayNet(_ context: GraphicsContext, _ ring: ClockRing) {
        guard day.hasData else { return }
        let net = day.totals.fromGridKwh - day.totals.toGridKwh
        let kwh = abs(net).formatted(.number.precision(.fractionLength(1)))
        let label = Text(kwh).font(.grotesk(size: 80 * ring.scale)).foregroundStyle(Self.gridColor(exporting: net < 0))
        drawOutlined(context, label, at: ring.centre)
    }

    /// Orange for sending solar out, the usage blue for drawing from the grid.
    private static func gridColor(exporting: Bool) -> Color { exporting ? sunOrange : Palette.usage }

    private func text(_ string: String, _ size: CGFloat, _ color: Color, _ ring: ClockRing) -> Text {
        Text(string).font(.inter(size: size * ring.scale)).foregroundStyle(color)
    }

    /// Text with a dark halo, readable where it crosses bars.
    private func drawOutlined(_ context: GraphicsContext, _ label: Text, at point: CGPoint, anchor: UnitPoint = .center) {
        var halo = context
        halo.addFilter(.shadow(color: Palette.base, radius: 3))
        halo.draw(label, at: point, anchor: anchor)
    }
}
