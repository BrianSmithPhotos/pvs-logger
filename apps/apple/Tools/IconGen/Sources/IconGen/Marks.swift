import CoreGraphics
import IconForge

// Candidate marks for Solar. Drawn in white at different strengths so the
// tile's gradient tints them; seams are inked in the palette's dark end so
// they read as the tile showing through. All sizes are fractions of `rect`
// (y up), so one description serves 1024 and 16.

private func point(_ rect: CGRect, _ x: CGFloat, _ y: CGFloat) -> CGPoint {
    CGPoint(x: rect.minX + rect.width * x, y: rect.minY + rect.height * y)
}

private func disc(_ ctx: CGContext, _ rect: CGRect, _ x: CGFloat, _ y: CGFloat, _ r: CGFloat) {
    let c = point(rect, x, y), radius = rect.width * r
    ctx.fillEllipse(in: CGRect(x: c.x - radius, y: c.y - radius, width: radius * 2, height: radius * 2))
}

/// A tilted 3 x 2 panel with the sun in front of its top-right corner.
let sunOverPanel: Artwork = { ctx, rect, palette in
    let corners = [point(rect, 0.14, 0.18), point(rect, 0.80, 0.18), point(rect, 0.70, 0.54), point(rect, 0.24, 0.54)]
    let panel = CGMutablePath()
    panel.addLines(between: corners)
    panel.closeSubpath()
    ctx.setFillColor(white(0.84))
    ctx.addPath(panel)
    ctx.fillPath()
    // Cell seams: two verticals following the perspective, one horizontal.
    ctx.setStrokeColor(palette.bottom)
    ctx.setLineWidth(rect.width * 0.022)
    for t: CGFloat in [1.0 / 3, 2.0 / 3] {
        ctx.move(to: CGPoint(x: corners[0].x + (corners[1].x - corners[0].x) * t, y: corners[0].y))
        ctx.addLine(to: CGPoint(x: corners[3].x + (corners[2].x - corners[3].x) * t, y: corners[3].y))
    }
    ctx.move(to: point(rect, 0.19, 0.36))
    ctx.addLine(to: point(rect, 0.75, 0.36))
    ctx.strokePath()
    // The sun in front. A gap of tile colour separates it from the panel,
    // clipped to the panel so no dark ring shows against the sky; the same
    // fill backs the translucent white so the seams do not show through.
    ctx.saveGState()
    ctx.addPath(panel)
    ctx.clip()
    ctx.setFillColor(palette.bottom)
    disc(ctx, rect, 0.70, 0.62, 0.19)
    ctx.restoreGState()
    ctx.setFillColor(palette.bottom)
    disc(ctx, rect, 0.70, 0.62, 0.165)
    ctx.setFillColor(white(0.95))
    disc(ctx, rect, 0.70, 0.62, 0.165)
}

/// The sun's arc across the sky from horizon to horizon, the sun near noon.
let sunPath: Artwork = { ctx, rect, _ in
    ctx.setStrokeColor(white(0.55))
    ctx.setLineWidth(rect.width * 0.035)
    ctx.setLineCap(.round)
    ctx.setLineDash(phase: 0, lengths: [rect.width * 0.001, rect.width * 0.075])
    ctx.addArc(center: point(rect, 0.5, 0.30), radius: rect.width * 0.34, startAngle: 0, endAngle: .pi, clockwise: false)
    ctx.strokePath()
    ctx.setLineDash(phase: 0, lengths: [])
    ctx.setStrokeColor(white(0.84))
    ctx.setLineWidth(rect.width * 0.04)
    ctx.move(to: point(rect, 0.12, 0.30))
    ctx.addLine(to: point(rect, 0.88, 0.30))
    ctx.strokePath()
    ctx.setFillColor(white(0.95))
    disc(ctx, rect, 0.62, 0.62, 0.11)
}

/// A day's generation curve, filled, with the sun above its peak.
let dayCurve: Artwork = { ctx, rect, _ in
    let curve = CGMutablePath()
    curve.move(to: point(rect, 0.12, 0.22))
    curve.addCurve(to: point(rect, 0.5, 0.58), control1: point(rect, 0.30, 0.22), control2: point(rect, 0.36, 0.58))
    curve.addCurve(to: point(rect, 0.88, 0.22), control1: point(rect, 0.64, 0.58), control2: point(rect, 0.70, 0.22))
    curve.closeSubpath()
    ctx.setFillColor(white(0.84))
    ctx.addPath(curve)
    ctx.fillPath()
    ctx.setFillColor(white(0.95))
    disc(ctx, rect, 0.5, 0.76, 0.09)
}

/// A plain sun: disc and eight rays. The most legible at 16.
let sunRays: Artwork = { ctx, rect, _ in
    let c = point(rect, 0.5, 0.5)
    ctx.setStrokeColor(white(0.84))
    ctx.setLineWidth(rect.width * 0.06)
    ctx.setLineCap(.round)
    for i in 0..<8 {
        let a = CGFloat(i) * .pi / 4
        ctx.move(to: CGPoint(x: c.x + cos(a) * rect.width * 0.27, y: c.y + sin(a) * rect.width * 0.27))
        ctx.addLine(to: CGPoint(x: c.x + cos(a) * rect.width * 0.38, y: c.y + sin(a) * rect.width * 0.38))
    }
    ctx.strokePath()
    ctx.setFillColor(white(0.95))
    disc(ctx, rect, 0.5, 0.5, 0.19)
}
