package photos.briansmith.solar

import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.PathEffect
import androidx.compose.ui.graphics.drawscope.Stroke
import androidx.compose.ui.text.AnnotatedString
import androidx.compose.ui.text.SpanStyle
import androidx.compose.ui.text.buildAnnotatedString
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.withStyle
import androidx.compose.ui.unit.dp
import java.time.ZoneId
import java.time.format.DateTimeFormatter
import java.time.format.FormatStyle
import kotlin.math.abs
import photos.briansmith.solar.ClockGeometry.Radius as R

/*
 * The Day clock's outer details, as in the Apple app's ClockDetails.swift:
 * sunrise/sunset lines and labels, cloud ring, temperatures, sun path,
 * sun marker and centre readout. Sizes are design units, scaled by the ring.
 */

private val sunOrange = Palette.faces.getValue("South")
/** h:mm with no am/pm, e.g. 7:18 and 4:51, as on the design. */
private val shortTime = DateTimeFormatter.ofPattern("h:mm").withZone(ZoneId.systemDefault())
private val clockTime = DateTimeFormatter.ofLocalizedTime(FormatStyle.SHORT).withZone(ZoneId.systemDefault())

fun ClockPainter.drawSunriseSunsetLines() {
    val dash = PathEffect.dashPathEffect(floatArrayOf(4 * ring.scale, 4 * ring.scale))
    for (at in listOf(day.sun.sunrise, day.sun.sunset)) {
        val hour = ClockGeometry.hour(at)
        drawLine(sunOrange.copy(alpha = 0.7f), ring.point(R.CENTRE, hour), ring.point(304.0, hour),
            strokeWidth = 1.dp.toPx(), pathEffect = dash)
    }
}

/**
 * "Sunrise 7:18" over "119° ESE", just outside the daylight wedge. The text runs
 * outward from just beyond the horizon, so it never crosses the ring or the usage
 * bars (sunrise is on the left, sunset the right).
 */
fun ClockPainter.drawSunriseSunsetLabels() {
    val sun = day.sun
    val labels = listOf(
        SunLabel("Sunrise", ClockGeometry.hour(sun.sunrise) - 0.55, shortTime.format(sun.sunrise), sun.sunriseAzimuth, sun.sunriseCompass, 1f),
        SunLabel("Sunset", ClockGeometry.hour(sun.sunset) + 0.55, shortTime.format(sun.sunset), sun.sunsetAzimuth, sun.sunsetCompass, 0f),
    )
    for (l in labels) {
        val at = ring.point(R.HORIZON + 8, l.hour)
        text("${l.name} ${l.time}", 15, Palette.text, at, l.anchorX, anchorY = 1f, halo = true)
        text("${l.azimuth.toInt()}° ${l.compass}", 13, Palette.muted, at, l.anchorX, anchorY = 0f, halo = true)
    }
}

private class SunLabel(val name: String, val hour: Double, val time: String, val azimuth: Double, val compass: String, val anchorX: Float)

/**
 * One segment per hour coloured like the sky: pale blue clear, dark slate overcast.
 * Forecast hours are a thinner band in the same colours, so colour always means cloud.
 */
fun ClockPainter.drawCloudRing() {
    val inset = (R.CLOUD_OUTER - R.CLOUD_INNER) / 4
    for ((hours, pad) in listOf(day.weather to 0.0, forecastWeather to inset)) {
        for (w in hours) {
            val cloud = w.cloudPct ?: continue
            val span = (w.hour + 0.04)..(w.hour + 0.96)
            drawPath(ring.sector(span, R.CLOUD_INNER + pad, R.CLOUD_OUTER - pad), Palette.sky(cloud))
        }
    }
}

/** Forecast hours not yet observed, today only. */
private val ClockPainter.forecastWeather: List<HourWeather>
    get() = if (isToday) day.forecast?.weather.orEmpty() else emptyList()

/** Every 3 h, half way between the hour labels so they never collide. */
fun ClockPainter.drawTemperatures() {
    for (w in (day.weather + forecastWeather).filter { it.hour % 3 == 1 }) {
        val c = w.tempC ?: continue
        text("${ClockGeometry.fahrenheit(c)}°", 18, Palette.muted, ring.point(R.TEMPERATURE, w.hour + 0.5))
    }
}

/** Today's path from horizon to horizon: a thin line, so the solar bars it crosses stay clear. */
fun ClockPainter.drawSunPath() {
    val path = day.sun.track({ it.elevation }, 0.0, 0.0).map { (hour, e) -> ClockGeometry.sunRadius(e) to hour }
    drawPath(ring.line(path), Color.White.copy(alpha = 0.8f), style = Stroke(1.dp.toPx()))
}

/** Sun-yellow dot on today's path at the current time, while the sun is up. */
fun ClockPainter.drawSunMarker() {
    if (!isToday) return
    val sun = day.sun.position(now) ?: return
    val at = ring.point(ClockGeometry.sunRadius(sun.elevation), ClockGeometry.hour(now))
    drawCircle(Palette.sun, 6 * ring.scale, at)
    drawCircle(Color.White, 6 * ring.scale, at, style = Stroke(1.5f * ring.scale))
}

/** Grid power now, the time, and where the sun is. */
fun ClockPainter.drawCentre(netKw: Double?) {
    if (!isToday) return drawDayTotal()
    if (netKw == null) return
    val exporting = netKw < 0
    val c = ring.centre
    val s = ring.scale
    val value = buildAnnotatedString {
        withStyle(SpanStyle(fontSize = (44 * s).toSp(), fontFamily = Typeface.grotesk, fontWeight = FontWeight.Medium)) { append("%.2f".format(abs(netKw))) }
        withStyle(SpanStyle(fontSize = (20 * s).toSp())) { append(" kW") }
    }
    text(if (exporting) "Export" else "Import", 36, Palette.muted, Offset(c.x, c.y - 54 * s))
    text(value, 44, gridColor(exporting), c)
    text(clockTime.format(now), 18, Palette.muted, Offset(c.x, c.y + 40 * s))
    day.sun.position(now)?.let { text(PanelText.sunNow(it), 14, Palette.sun, Offset(c.x, c.y + 66 * s)) }
}

/** A past day: its net grid energy, as the Week and Month tiles show, with a label and unit. */
private fun ClockPainter.drawDayTotal() {
    if (!day.hasData) return
    val net = day.totals.fromGridKwh - day.totals.toGridKwh
    val s = ring.scale
    val value = buildAnnotatedString {
        withStyle(SpanStyle(fontSize = (44 * s).toSp(), fontFamily = Typeface.grotesk, fontWeight = FontWeight.Medium)) { append("%.1f".format(abs(net))) }
        withStyle(SpanStyle(fontSize = (20 * s).toSp())) { append(" kWh") }
    }
    text(if (net < 0) "Net export" else "Net import", 36, Palette.muted, Offset(ring.centre.x, ring.centre.y - 54 * s))
    text(value, 44, gridColor(net < 0), ring.centre)
}

/** Week and month tiles: the day's net grid energy, kWh without the unit, as there is little room. */
fun ClockPainter.drawDayNet() {
    if (!day.hasData) return
    val net = day.totals.fromGridKwh - day.totals.toGridKwh
    val kwh = AnnotatedString("%.1f".format(abs(net)), SpanStyle(fontFamily = Typeface.grotesk, fontWeight = FontWeight.Medium))
    text(kwh, 80, gridColor(net < 0), ring.centre, halo = true)
}

/** Orange for sending solar out, the usage blue for drawing from the grid. */
private fun gridColor(exporting: Boolean) = if (exporting) sunOrange else Palette.usage
