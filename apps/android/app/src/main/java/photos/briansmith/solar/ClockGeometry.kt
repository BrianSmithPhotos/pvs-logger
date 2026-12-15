package photos.briansmith.solar

import java.time.Instant
import java.time.ZoneId
import kotlin.math.PI
import kotlin.math.cos
import kotlin.math.roundToInt
import kotlin.math.sin

/**
 * Pure geometry for the Day clock (docs/dashboard-design/DESIGN.md), ported from
 * the Apple app's ClockGeometry.swift. Free of Compose so it can be unit tested;
 * radii are in design points for a clock of radius 380, and the view scales them.
 */
object ClockGeometry {
    /** Ring radii, from the centre out. */
    object Radius {
        const val CENTRE = 120.0       // centre readout, and where clipped usage stops
        const val TICKS_INNER = 128.0
        const val TICKS_OUTER = 134.0
        const val USAGE_OUTER = 218.0  // usage bars grow inward from here
        const val HORIZON = 220.0
        const val SOLAR_INNER = 222.0  // solar bars grow outward from here
        const val BARS_OUTER = 300.0   // end of the bar area and daylight wedge
        const val CLOUD_INNER = 318.0
        const val CLOUD_OUTER = 326.0
        const val TEMPERATURE = 342.0
        const val HOUR_LABEL = 368.0
    }

    /** Cloud ring ends as RGB 0-255: a pale sky for clear, a dull slate for overcast. */
    val CLEAR_SKY = listOf(0xC8, 0xE0, 0xF4).map(Int::toDouble)
    val OVERCAST_SKY = listOf(0x3A, 0x41, 0x4C).map(Int::toDouble)

    /** Sky colour (RGB 0-1) for a cloud cover, mixed straight between the two ends. */
    fun skyRGB(cloudPct: Double): List<Double> {
        val t = (cloudPct / 100).coerceIn(0.0, 1.0)
        return CLEAR_SKY.zip(OVERCAST_SKY) { clear, overcast -> (clear + (overcast - clear) * t) / 255 }
    }

    /** One shared scale for usage and solar, so equal bar lengths mean equal kW. */
    const val POINTS_PER_KW = 31.0
    /** Half-hour bins in a day, as /api/clock sends them. */
    const val BIN_COUNT = 48
    /** Gap trimmed from each side of a half-hour bar, in hours. */
    const val BIN_GAP = 0.07

    data class Point(val x: Double, val y: Double)
    data class Span(val inner: Double, val outer: Double)
    data class UsageBar(val inner: Double, val outer: Double, val clipped: Boolean)

    /** Degrees clockwise from the top: noon at the top, midnight at the bottom. */
    fun angle(hour: Double): Double = hour / 24 * 360 + 180

    /** Point at [radius] from [centre] at the given hour of the day (y grows downward). */
    fun point(centre: Point, radius: Double, hour: Double): Point {
        val a = angle(hour) * PI / 180
        return Point(centre.x + radius * sin(a), centre.y - radius * cos(a))
    }

    /** Hours covered by half-hour bin [index] (0-47), trimmed by the gap. */
    fun binHours(index: Int): ClosedFloatingPointRange<Double> {
        val start = index / 2.0
        return (start + BIN_GAP)..(start + 0.5 - BIN_GAP)
    }

    /** Usage bar: from the horizon side inward, stopping at the centre circle; clipped if too long. */
    fun usageBar(kW: Double): UsageBar {
        val inner = Radius.USAGE_OUTER - kW * POINTS_PER_KW
        return UsageBar(maxOf(inner, Radius.CENTRE), Radius.USAGE_OUTER, inner < Radius.CENTRE)
    }

    /** Solar segments stacked outward in the order given (South, West, North). */
    fun solarStack(kW: List<Double>): List<Span> {
        var r = Radius.SOLAR_INNER
        return kW.map { kw -> Span(r, r + kw * POINTS_PER_KW).also { r = it.outer } }
    }

    /** Sun path: on the horizon at sunrise and sunset, 90 degrees at the bar area's edge. */
    fun sunRadius(elevation: Double): Double =
        Radius.HORIZON + maxOf(0.0, elevation) / 90 * (Radius.BARS_OUTER - Radius.HORIZON)

    private val compassPoints = listOf(
        "N", "NNE", "NE", "ENE", "E", "ESE", "SE", "SSE",
        "S", "SSW", "SW", "WSW", "W", "WNW", "NW", "NNW",
    )

    /** 16-point compass name, e.g. 119 -> ESE; matches the server's sun compass. */
    fun compass(degrees: Double): String = compassPoints[(degrees / 22.5).roundToInt() % 16]

    /**
     * Linear interpolation of a value at [hour] from (hour, value) points sorted by hour.
     * The sun path comes in 15-min steps; this places the sun between them. null outside.
     */
    fun interpolate(points: List<Pair<Double, Double>>, hour: Double): Double? {
        val i = points.indexOfFirst { it.first >= hour }
        if (i < 0) return null
        if (points[i].first == hour) return points[i].second
        if (i == 0) return null
        val (h0, v0) = points[i - 1]
        val (h1, v1) = points[i]
        return v0 + (v1 - v0) * (hour - h0) / (h1 - h0)
    }

    fun fahrenheit(celsius: Double): Int = (celsius * 9 / 5 + 32).roundToInt()

    /** Hours since local midnight, e.g. 13:30 -> 13.5. */
    fun hour(of: Instant, zone: ZoneId = ZoneId.systemDefault()): Double {
        val t = of.atZone(zone).toLocalTime()
        return t.hour + t.minute / 60.0 + t.second / 3600.0
    }
}
