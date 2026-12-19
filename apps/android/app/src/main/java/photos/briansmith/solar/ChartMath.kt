package photos.briansmith.solar

import java.time.Instant
import java.time.ZoneId
import java.time.temporal.ChronoUnit
import kotlin.math.ceil
import kotlin.math.floor
import kotlin.math.log10
import kotlin.math.max
import kotlin.math.pow

/** Axis arithmetic for the Canvas charts, kept free of Android so JVM tests can check it. */
object ChartMath {
    /** A 1, 2 or 5 x 10^n step giving at most [maxTicks] intervals up to [max]. */
    fun step(max: Double, maxTicks: Int = 5): Double {
        if (max <= 0) return 1.0
        val raw = max / maxTicks
        val magnitude = 10.0.pow(floor(log10(raw)))
        return listOf(1.0, 2.0, 5.0, 10.0).map { it * magnitude }.first { it >= raw * (1 - 1e-9) }
    }

    /** Axis top: [max] rounded up to a whole step, never zero. */
    fun top(max: Double): Double {
        val step = step(max)
        return max(ceil(max / step - 1e-9) * step, step)
    }

    /** Ticks from 0 to [top], as i * step so rounding error does not build up as it would adding steps. */
    fun ticks(max: Double): List<Double> {
        val step = step(max)
        return (0..Math.round(top(max) / step).toInt()).map { it * step }
    }

    /** Short label: no decimals for whole steps. */
    fun label(value: Double, step: Double): String = if (step >= 1) "%.0f".format(value) else "%.1f".format(value)

    /** Energy since the first row, from a lifetime counter. */
    fun soFar(rows: List<SystemRow>, row: SystemRow, counter: (SystemRow) -> Double): Double =
        counter(row) - counter(rows.first())

    /**
     * kW per kWh, so the larger of today's solar and home kWh reaches the highest kW peak.
     * The kWh lines share the kW scale this way, with their own labels on the right.
     */
    fun kwhScale(rows: List<SystemRow>): Double {
        val maxKw = rows.maxOf { max(it.pvP, it.siteLoadP) }
        val maxKwh = maxKwh(rows)
        return if (maxKwh > 0 && maxKw > 0) maxKw / maxKwh else 1.0
    }

    fun maxKwh(rows: List<SystemRow>): Double =
        max(soFar(rows, rows.last()) { it.pvEn }, soFar(rows, rows.last()) { it.siteLoadEn })

    /** Local midnight to the next midnight around [at]: the charts' time axis, as on the iPad. */
    fun day(at: Instant, zone: ZoneId = ZoneId.systemDefault()): Pair<Instant, Instant> {
        val start = at.atZone(zone).toLocalDate().atStartOfDay(zone)
        return start.toInstant() to start.plusDays(1).toInstant()
    }

    /** Compact hour label, as on the clock: 12am, 3am, noon, 3pm. Short enough for a phone's axis. */
    fun hourLabel(at: Instant, zone: ZoneId = ZoneId.systemDefault()): String {
        val hour = at.atZone(zone).hour
        return when {
            hour == 12 -> "noon"
            hour < 12 -> "${if (hour == 0) 12 else hour}am"
            else -> "${hour - 12}pm"
        }
    }

    /** Local whole hours divisible by [every] between [start] and [end]. */
    fun hourTicks(start: Instant, end: Instant, zone: ZoneId = ZoneId.systemDefault(), every: Int = 6): List<Instant> =
        generateSequence(start.atZone(zone).truncatedTo(ChronoUnit.HOURS)) { it.plusHours(1) }
            .takeWhile { !it.toInstant().isAfter(end) }
            .filter { !it.toInstant().isBefore(start) && it.hour % every == 0 }
            .map { it.toInstant() }
            .toList()

    /** One face's slice of the stack at a report time: from [low] up to [high], in watts. */
    data class Band(val timestamp: Instant, val low: Double, val high: Double)

    /** Stacks face totals at each time in [faces] order from the bottom, so the top band's high is the total. */
    fun stack(totals: List<FacePoint>, faces: List<String>): Map<String, List<Band>> {
        val bands = faces.associateWith { mutableListOf<Band>() }
        totals.groupBy { it.timestamp }.toSortedMap().forEach { (t, points) ->
            var low = 0.0
            faces.forEach { face ->
                val high = low + (points.find { it.face == face }?.watts ?: 0.0)
                bands.getValue(face).add(Band(t, low, high))
                low = high
            }
        }
        return bands
    }
}
