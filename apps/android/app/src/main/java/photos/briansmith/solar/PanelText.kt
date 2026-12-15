package photos.briansmith.solar

import java.time.Duration
import java.time.Instant

/** Words and numbers for the day cards, kept apart from the views so they can be tested. */
object PanelText {
    /** "9 h 33 m" between sunrise and sunset. */
    fun daylight(sunrise: Instant, sunset: Instant): String {
        val minutes = Duration.between(sunrise, sunset).toMinutes()
        return "${minutes / 60} h ${minutes % 60} m"
    }

    /** A plain description from cloud cover; rain wins over cloud. */
    fun conditions(cloudPct: Double?, precipMm: Double?): String = when {
        precipMm != null && precipMm > 0 -> "Rain"
        cloudPct == null -> ""
        cloudPct < 20 -> "Clear"
        cloudPct < 70 -> "Partly cloudy"
        else -> "Cloudy"
    }

    /** "Sun 16° up, 220° SW", for the clock centre and the weather card. */
    fun sunNow(sun: SunPoint): String =
        "Sun ${sun.elevation.toInt()}° up, ${sun.azimuth.toInt()}° ${ClockGeometry.compass(sun.azimuth)}"

    /** Highest and lowest hourly temperature so far today, in °F. */
    fun highLow(weather: List<HourWeather>): Pair<Int, Int>? {
        val temps = weather.mapNotNull { it.tempC }
        if (temps.isEmpty()) return null
        return ClockGeometry.fahrenheit(temps.max()) to ClockGeometry.fahrenheit(temps.min())
    }

    /** "H 60° L 45°" from a forecast's °C high and low. */
    fun highLow(highC: Double?, lowC: Double?): String? =
        if (highC == null || lowC == null) null
        else "H ${ClockGeometry.fahrenheit(highC)}° L ${ClockGeometry.fahrenheit(lowC)}°"

    /** "Tomorrow about 7.9 kWh · Cloudy · H 60° L 45°". */
    fun tomorrow(estimate: DayEstimate): String =
        listOf("Tomorrow about ${kwh(estimate.kwh)} kWh", conditions(estimate.cloudPct, null),
            highLow(estimate.highC, estimate.lowC) ?: "")
            .filter { it.isNotEmpty() }.joinToString(" · ")

    /**
     * Whole percentages of [values] that total exactly 100: round down, then give the
     * leftover points to the largest remainders. Null when there is nothing to share.
     */
    fun shares(values: List<Double>): List<Int>? {
        val total = values.sum()
        if (total <= 0) return null
        val exact = values.map { it / total * 100 }
        val out = exact.map { it.toInt() }.toMutableList()
        val byRemainder = exact.indices.sortedByDescending { exact[it] - out[it] }
        byRemainder.take(100 - out.sum()).forEach { out[it] += 1 }
        return out
    }

    /** One decimal place, as every kWh on the cards. */
    fun kwh(value: Double): String = "%.1f".format(value)
}
