import SwiftUI

/// Design colours from DESIGN.md.
enum Palette {
    static let base = Color(red: 0x0C / 255, green: 0x10 / 255, blue: 0x16 / 255)
    static let text = Color(red: 0xEC / 255, green: 0xE8 / 255, blue: 0xDF / 255)
    static let muted = Color(red: 0x9A / 255, green: 0xA1 / 255, blue: 0xAC / 255)
    static let usage = Color(red: 0x3A / 255, green: 0x86 / 255, blue: 0xF7 / 255)
    /// Cloud ring ends: a pale sky for clear, a dull slate for overcast, so it reads like the sky itself.
    /// Pale and greyed enough not to be taken for the saturated usage blue.
    static let clearSky: [Double] = [0xC8, 0xE0, 0xF4]
    static let overcastSky: [Double] = [0x3A, 0x41, 0x4C]

    /// Sky colour for a cloud cover, mixed straight between the two ends.
    static func skyRGB(cloudPct: Double) -> [Double] {
        let t = min(max(cloudPct / 100, 0), 1)
        return zip(clearSky, overcastSky).map { ($0 + ($1 - $0) * t) / 255 }
    }

    static func sky(cloudPct: Double) -> Color {
        let c = skyRGB(cloudPct: cloudPct)
        return Color(red: c[0], green: c[1], blue: c[2])
    }

    /// The sun itself: yellower than the South face's orange, so the two never blur.
    static let sun = Color(red: 0xFF / 255, green: 0xD2 / 255, blue: 0x3F / 255)
    static let faces: [String: Color] = [
        "South": Color(red: 0xF0 / 255, green: 0x93 / 255, blue: 0x43 / 255),
        "West": Color(red: 0xBB / 255, green: 0x3F / 255, blue: 0xD9 / 255),
        "North": Color(red: 0x57 / 255, green: 0xC0 / 255, blue: 0xCD / 255),
    ]
}

/// The Day clock core: daylight wedge, hour ticks, usage and solar bars,
/// horizon, hour labels and the now hand. Drawn in design units (clock
/// radius 380) scaled to fit, so the geometry matches DESIGN.md exactly.
struct ClockView: View {
    let day: ClockDay
    var now: Date = .now
    /// Week and month: bars, horizon, now hand and the day's net grid kWh, scaled to fill the frame.
    var compact = false
    /// Grid power now, kW: + importing, - exporting. Shown in the centre on today's clock.
    var netKw: Double?

    typealias R = ClockGeometry.Radius
    private static let designRadius: CGFloat = 380
    private static let compactRadius: CGFloat = 320  // just past the now hand's tip

    var body: some View {
        Canvas { context, size in
            let scale = min(size.width, size.height) / 2 / (compact ? Self.compactRadius : Self.designRadius)
            let centre = CGPoint(x: size.width / 2, y: size.height / 2)
            let ring = ClockRing(centre: centre, scale: scale)
            // Back to front: wedge and guide lines, bars, rings, then paths and labels on top.
            drawDaylight(context, ring)
            if !compact {
                drawSunriseSunsetLines(context, ring)
                drawTicks(context, ring)
            }
            drawUsage(context, ring)
            drawSolar(context, ring)
            drawForecastSolar(context, ring)
            // A firm horizon: bars grow in and out of it, and the sun path starts and ends on it.
            context.stroke(ring.circle(R.horizon), with: .color(.white.opacity(0.45)), lineWidth: max(1, 2 * scale))
            if !compact {
                drawCloudRing(context, ring)
                drawTemperatures(context, ring)
                drawSunPath(context, ring)
                drawSunriseSunsetLabels(context, ring)
                drawHourLabels(context, ring)
            }
            drawNowHand(context, ring)
            if compact {
                drawDayNet(context, ring)
            } else {
                drawSunMarker(context, ring)
                drawCentre(context, ring)
            }
        }
        .aspectRatio(1, contentMode: .fit)
    }

    var isToday: Bool { Calendar.current.isDate(now, inSameDayAs: day.sun.noon) }

    private func drawDaylight(_ context: GraphicsContext, _ ring: ClockRing) {
        let hours = ClockGeometry.hour(of: day.sun.sunrise)...ClockGeometry.hour(of: day.sun.sunset)
        context.fill(ring.sector(hours, R.centre, R.barsOuter), with: .color(.white.opacity(0.05)))
    }

    private func drawTicks(_ context: GraphicsContext, _ ring: ClockRing) {
        var ticks = Path()
        for h in 0..<24 {
            ticks.move(to: ring.point(R.ticksInner, Double(h)))
            ticks.addLine(to: ring.point(R.ticksOuter, Double(h)))
        }
        context.stroke(ticks, with: .color(Palette.muted.opacity(0.6)), lineWidth: 1)
    }

    private func drawUsage(_ context: GraphicsContext, _ ring: ClockRing) {
        for (i, kW) in day.usageKw.enumerated() {
            guard let kW, kW > 0 else { continue }
            let bar = ClockGeometry.usageBar(kW: kW)
            let hours = ClockGeometry.binHours(i)
            context.fill(ring.sector(hours, bar.inner, bar.outer), with: .color(Palette.usage))
            if bar.clipped {  // a bright cap shows the bar ran past the scale
                context.fill(ring.sector(hours, R.centre - 3, R.centre), with: .color(Palette.text))
            }
        }
    }

    private func drawSolar(_ context: GraphicsContext, _ ring: ClockRing) {
        for i in 0..<ClockGeometry.binCount {
            let hours = ClockGeometry.binHours(i)
            for (face, seg) in zip(ClockDay.faces, ClockGeometry.solarStack(kW: day.solar(bin: i)))
            where seg.outer > seg.inner {
                context.fill(ring.sector(hours, seg.inner, seg.outer), with: .color(Palette.faces[face]!))
            }
        }
    }

    /// Forecast solar in the half hours that start after now, faint so it reads as a guess.
    private func drawForecastSolar(_ context: GraphicsContext, _ ring: ClockRing) {
        guard isToday, let forecast = day.forecast else { return }
        let nowHour = ClockGeometry.hour(of: now)
        for i in 0..<ClockGeometry.binCount where ClockGeometry.binHours(i).lowerBound >= nowHour {
            guard let kW = forecast.solar(bin: i) else { continue }
            for (face, seg) in zip(ClockDay.faces, ClockGeometry.solarStack(kW: kW)) where seg.outer > seg.inner {
                context.fill(ring.sector(ClockGeometry.binHours(i), seg.inner, seg.outer),
                             with: .color(Palette.faces[face]!.opacity(0.18)))
            }
        }
    }

    private func drawHourLabels(_ context: GraphicsContext, _ ring: ClockRing) {
        // 6am and 6pm sit at the sides, so anchor them inward to stay inside the frame.
        let labels: [(String, Double, UnitPoint)] = [
            ("noon", 12, .center), ("6pm", 18, .trailing), ("12am", 0, .center), ("6am", 6, .leading),
        ]
        for (text, hour, anchor) in labels {
            let label = Text(text).font(.inter(size: 14 * ring.scale)).foregroundStyle(Palette.muted)
            context.draw(label, at: ring.point(R.hourLabel, hour), anchor: anchor)
        }
    }

    private func drawNowHand(_ context: GraphicsContext, _ ring: ClockRing) {
        guard isToday else { return }
        let hour = ClockGeometry.hour(of: now)
        var hand = Path()
        hand.move(to: ring.point(R.centre, hour))
        hand.addLine(to: ring.point(314, hour))
        context.stroke(hand, with: .color(Palette.text), lineWidth: 1.5)
        context.fill(ring.dot(at: ring.point(314, hour), radius: 4), with: .color(Palette.text))
    }
}

/// Converts design radii to view points around the clock centre.
struct ClockRing {
    let centre: CGPoint
    let scale: CGFloat

    func point(_ radius: CGFloat, _ hour: Double) -> CGPoint {
        ClockGeometry.point(centre: centre, radius: radius * scale, hour: hour)
    }

    /// Line through (radius, hour) points, e.g. the sun path.
    func line(_ points: [(radius: CGFloat, hour: Double)]) -> Path {
        var path = Path()
        path.addLines(points.map { point($0.radius, $0.hour) })
        return path
    }

    /// Filled circle of a design-unit radius around a view point.
    func dot(at p: CGPoint, radius: CGFloat) -> Path {
        let r = radius * scale
        return Path(ellipseIn: CGRect(x: p.x - r, y: p.y - r, width: 2 * r, height: 2 * r))
    }

    func circle(_ radius: CGFloat) -> Path {
        let r = radius * scale
        return Path(ellipseIn: CGRect(x: centre.x - r, y: centre.y - r, width: 2 * r, height: 2 * r))
    }

    /// Ring segment between two radii over a span of hours, traced through
    /// points along each arc (one per 3 minutes) so it shares the tested geometry.
    func sector(_ hours: ClosedRange<Double>, _ inner: CGFloat, _ outer: CGFloat) -> Path {
        let steps = max(2, Int((hours.upperBound - hours.lowerBound) * 20))
        let along = (0...steps).map { hours.lowerBound + (hours.upperBound - hours.lowerBound) * Double($0) / Double(steps) }
        var path = Path()
        path.addLines(along.map { point(outer, $0) } + along.reversed().map { point(inner, $0) })
        path.closeSubpath()
        return path
    }
}
