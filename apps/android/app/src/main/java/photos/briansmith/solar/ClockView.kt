package photos.briansmith.solar

import androidx.compose.foundation.Canvas
import androidx.compose.foundation.layout.aspectRatio
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.produceState
import androidx.compose.ui.Modifier
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.Path
import androidx.compose.ui.graphics.drawscope.DrawScope
import androidx.compose.ui.graphics.drawscope.Stroke
import androidx.compose.ui.graphics.Shadow
import androidx.compose.ui.text.AnnotatedString
import androidx.compose.ui.text.TextMeasurer
import androidx.compose.ui.text.TextStyle
import androidx.compose.ui.text.drawText
import androidx.compose.ui.text.rememberTextMeasurer
import androidx.compose.ui.unit.dp
import kotlinx.coroutines.delay
import java.time.Instant
import java.time.LocalDate
import java.time.ZoneId
import photos.briansmith.solar.ClockGeometry.Radius as R

/** Design colours from DESIGN.md, the same as the Apple app's Palette. */
object Palette {
    val base = Color(0xFF0C1016)
    val text = Color(0xFFECE8DF)
    val muted = Color(0xFF9AA1AC)
    val usage = Color(0xFF3A86F7)
    /** Cloud cover coloured like the sky; pale and greyed enough not to be taken for the usage blue. */
    fun sky(cloudPct: Double): Color =
        ClockGeometry.skyRGB(cloudPct).let { (r, g, b) -> Color(r.toFloat(), g.toFloat(), b.toFloat()) }

    /** The sun itself: yellower than the South face's orange, so the two never blur. */
    val sun = Color(0xFFFFD23F)
    val faces = mapOf("South" to Color(0xFFF09343), "West" to Color(0xFFBB3FD9), "North" to Color(0xFF57C0CD))
}

/** Clock radius in design units; ClockGeometry's radii are in these units. */
private const val DESIGN_RADIUS = 380f
/** A compact clock ends just past the bars, as it has no rings or labels outside them. */
private const val COMPACT_RADIUS = 320f

/**
 * The Day clock: daylight wedge, ticks, usage and solar bars, horizon, cloud ring,
 * temperatures, sun path, labels, now hand and centre readout. [netKw] is grid
 * power now (+ importing, - exporting), shown in the centre on today's clock.
 * [compact] draws only the wedge, bars, horizon, now hand and the day's net grid kWh, for Week and Month tiles.
 */
@Composable
fun ClockView(day: ClockDay, netKw: Double?, modifier: Modifier = Modifier, compact: Boolean = false) {
    val measurer = rememberTextMeasurer()
    // Ticks so the now hand and sun marker move between data refreshes.
    val now by produceState(Instant.now()) {
        while (true) {
            delay(30_000)
            value = Instant.now()
        }
    }
    Canvas(modifier.fillMaxWidth().aspectRatio(1f)) {
        val ring = ClockRing(center, size.minDimension / 2 / if (compact) COMPACT_RADIUS else DESIGN_RADIUS)
        ClockPainter(this, ring, day, now, measurer).draw(netKw, compact)
    }
}

/** Converts design radii to canvas pixels around the clock centre. */
class ClockRing(val centre: Offset, val scale: Float) {
    fun point(radius: Double, hour: Double): Offset {
        val p = ClockGeometry.point(ClockGeometry.Point(centre.x.toDouble(), centre.y.toDouble()), radius * scale, hour)
        return Offset(p.x.toFloat(), p.y.toFloat())
    }

    /** Line through (radius, hour) points, e.g. the sun path. */
    fun line(points: List<Pair<Double, Double>>): Path = polyline(points.map { point(it.first, it.second) })

    /**
     * Ring segment between two radii over a span of hours, traced through points
     * along each arc (one per 3 minutes) so it shares the tested geometry.
     */
    fun sector(hours: ClosedFloatingPointRange<Double>, inner: Double, outer: Double): Path {
        val span = hours.endInclusive - hours.start
        val steps = maxOf(2, (span * 20).toInt())
        val along = (0..steps).map { hours.start + span * it / steps }
        return polyline(along.map { point(outer, it) } + along.reversed().map { point(inner, it) }).apply { close() }
    }

    private fun polyline(points: List<Offset>) = Path().apply {
        points.forEachIndexed { i, p -> if (i == 0) moveTo(p.x, p.y) else lineTo(p.x, p.y) }
    }
}

/** Draws one frame of the clock; DrawScope delegation gives it drawPath, dp.toPx and so on. */
class ClockPainter(
    scope: DrawScope,
    val ring: ClockRing,
    val day: ClockDay,
    val now: Instant,
    private val measurer: TextMeasurer,
) : DrawScope by scope {
    val isToday = LocalDate.parse(day.date) == LocalDate.ofInstant(now, ZoneId.systemDefault())

    fun draw(netKw: Double?, compact: Boolean = false) {
        // Back to front: wedge and guide lines, bars, rings, then paths and labels on top.
        drawDaylight()
        if (!compact) {
            drawSunriseSunsetLines()
            drawTicks()
        }
        drawUsage()
        drawSolar()
        drawForecastSolar()
        // A firm horizon: bars grow in and out of it, and the sun path starts and ends on it.
        // At least one pixel, so it still shows on a small tile.
        drawCircle(Color.White.copy(alpha = 0.45f), (R.HORIZON * ring.scale).toFloat(), ring.centre,
            style = Stroke(maxOf(1f, 2 * ring.scale)))
        if (compact) {
            drawNowHand()
            drawDayNet()
            return
        }
        drawCloudRing()
        drawTemperatures()
        drawSunPath()
        drawSunriseSunsetLabels()
        drawHourLabels()
        drawNowHand()
        drawSunMarker()
        drawCentre(netKw)
    }

    private fun drawDaylight() {
        val hours = ClockGeometry.hour(day.sun.sunrise)..ClockGeometry.hour(day.sun.sunset)
        drawPath(ring.sector(hours, R.CENTRE, R.BARS_OUTER), Color.White.copy(alpha = 0.05f))
    }

    private fun drawTicks() {
        for (h in 0 until 24) {
            drawLine(Palette.muted.copy(alpha = 0.6f), ring.point(R.TICKS_INNER, h.toDouble()),
                ring.point(R.TICKS_OUTER, h.toDouble()), strokeWidth = 1.dp.toPx())
        }
    }

    private fun drawUsage() {
        day.usageKw.forEachIndexed { i, kW ->
            if (kW == null || kW <= 0) return@forEachIndexed
            val bar = ClockGeometry.usageBar(kW)
            val hours = ClockGeometry.binHours(i)
            drawPath(ring.sector(hours, bar.inner, bar.outer), Palette.usage)
            if (bar.clipped) {  // a bright cap shows the bar ran past the scale
                drawPath(ring.sector(hours, R.CENTRE - 3, R.CENTRE), Palette.text)
            }
        }
    }

    private fun drawSolar() {
        for (i in 0 until ClockGeometry.BIN_COUNT) {
            val hours = ClockGeometry.binHours(i)
            ClockDay.FACES.zip(ClockGeometry.solarStack(day.solar(i))).forEach { (face, seg) ->
                if (seg.outer > seg.inner) drawPath(ring.sector(hours, seg.inner, seg.outer), Palette.faces.getValue(face))
            }
        }
    }

    /** Forecast solar in the half hours that start after now, faint so it reads as a guess. */
    private fun drawForecastSolar() {
        val forecast = day.forecast?.takeIf { isToday } ?: return
        val nowHour = ClockGeometry.hour(now)
        for (i in 0 until ClockGeometry.BIN_COUNT) {
            val hours = ClockGeometry.binHours(i)
            if (hours.start < nowHour) continue
            val kW = forecast.solar(i) ?: continue
            ClockDay.FACES.zip(ClockGeometry.solarStack(kW)).forEach { (face, seg) ->
                if (seg.outer > seg.inner) drawPath(ring.sector(hours, seg.inner, seg.outer), Palette.faces.getValue(face).copy(alpha = 0.18f))
            }
        }
    }

    private fun drawHourLabels() {
        // 6am and 6pm sit at the sides, so anchor them inward to stay inside the frame.
        val labels = listOf(Triple("noon", 12.0, 0.5f), Triple("6pm", 18.0, 1f), Triple("12am", 0.0, 0.5f), Triple("6am", 6.0, 0f))
        for ((label, hour, anchorX) in labels) {
            text(label, 21, Palette.muted, ring.point(R.HOUR_LABEL, hour), anchorX)
        }
    }

    private fun drawNowHand() {
        if (!isToday) return
        val hour = ClockGeometry.hour(now)
        val tip = ring.point(314.0, hour)
        drawLine(Palette.text, ring.point(R.CENTRE, hour), tip, strokeWidth = 1.5.dp.toPx())
        drawCircle(Palette.text, 4 * ring.scale, tip)
    }

    /**
     * Draws [label] with its anchor point ([anchorX], [anchorY], 0-1 of its box) at [at].
     * [size] is in design units (larger than the iPad's, as a phone's clock is small); [halo] adds a dark glow, readable where text crosses bars.
     */
    fun text(label: AnnotatedString, size: Int, color: Color, at: Offset,
             anchorX: Float = 0.5f, anchorY: Float = 0.5f, halo: Boolean = false) {
        val style = TextStyle(
            color = color,
            fontSize = (size * ring.scale).toSp(),
            fontFamily = Typeface.inter,
            fontFeatureSettings = Typeface.TABULAR,
            shadow = if (halo) Shadow(Palette.base, blurRadius = 3.dp.toPx()) else null,
        )
        val layout = measurer.measure(label, style)
        drawText(layout, topLeft = Offset(at.x - layout.size.width * anchorX, at.y - layout.size.height * anchorY))
    }

    fun text(label: String, size: Int, color: Color, at: Offset,
             anchorX: Float = 0.5f, anchorY: Float = 0.5f, halo: Boolean = false) =
        text(AnnotatedString(label), size, color, at, anchorX, anchorY, halo)
}
