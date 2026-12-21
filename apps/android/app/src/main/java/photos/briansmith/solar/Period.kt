package photos.briansmith.solar

import java.time.DayOfWeek
import java.time.LocalDate
import java.time.format.DateTimeFormatter
import java.time.format.TextStyle
import java.time.temporal.WeekFields
import java.util.Locale

/** Days and titles for the Week and Month views, kept apart from the views so they can be tested. */
object Period {
    /** The seven days ending on [end], oldest first. */
    fun week(endingOn: LocalDate): List<LocalDate> = (6L downTo 0L).map { endingOn.minusDays(it) }

    /** "December 8 – 14", or "Nov 29 – Dec 5" across a month end. */
    fun title(days: List<LocalDate>, locale: Locale = Locale.getDefault()): String {
        val first = days.first()
        val last = days.last()
        return if (first.month == last.month) {
            "${first.format(DateTimeFormatter.ofPattern("MMMM d", locale))} – ${last.dayOfMonth}"
        } else {
            val short = DateTimeFormatter.ofPattern("MMM d", locale)
            "${first.format(short)} – ${last.format(short)}"
        }
    }

    /**
     * The Day screen's date moved by [days]: null means today, so a screen left open
     * overnight follows the clock. Stepping onto or past today gives null; by 0 opens a tile's day.
     */
    fun step(day: LocalDate?, days: Int, today: LocalDate): LocalDate? =
        (day ?: today).plusDays(days.toLong()).takeIf { it < today }

    /** Days to step for a finished sideways drag of [dx] px: right is back a day, left forward. */
    fun swipeDays(dx: Float, minimum: Float): Int = when {
        dx > minimum -> -1
        dx < -minimum -> 1
        else -> 0
    }

    /**
     * Every day of the month containing [day], led by nulls so the 1st falls under its
     * weekday in a seven-column grid that starts on [firstDay].
     */
    fun monthGrid(day: LocalDate, firstDay: DayOfWeek = firstDayOfWeek()): List<LocalDate?> {
        val first = day.withDayOfMonth(1)
        val blanks = (first.dayOfWeek.value - firstDay.value + 7) % 7
        return List(blanks) { null } + (0 until first.lengthOfMonth()).map { first.plusDays(it.toLong()) }
    }

    /** "Mon", "Tue", ... from [firstDay]. */
    fun weekdayHeadings(firstDay: DayOfWeek = firstDayOfWeek(), locale: Locale = Locale.getDefault()): List<String> =
        (0L until 7L).map { firstDay.plus(it).getDisplayName(TextStyle.SHORT, locale) }

    private fun firstDayOfWeek(): DayOfWeek = WeekFields.of(Locale.getDefault()).firstDayOfWeek
}

/** Totals over the days of a Week or Month view that have logged data. */
class PeriodSummary(days: List<Pair<LocalDate, ClockDay?>>) {
    val days: List<Pair<LocalDate, ClockDay>> =
        days.mapNotNull { (date, clock) -> clock?.takeIf { it.hasData }?.let { date to it } }

    val producedKwh get() = days.sumOf { it.second.totals.producedKwh }
    val usedKwh get() = days.sumOf { it.second.totals.usedKwh }
    /** Imported less exported, as the meter counts them: negative means a net export. */
    val netFromGridKwh get() = days.sumOf { it.second.totals.fromGridKwh - it.second.totals.toGridKwh }

    /**
     * Direct solar over all usage, so a heavy-use day counts for more than a light one:
     * each day's direct solar is its self-use share of its own usage.
     */
    val selfUsePct: Double?
        get() {
            val rated = days.map { it.second.totals }.filter { it.selfUsePct != null }
            val used = rated.sumOf { it.usedKwh }
            if (used <= 0) return null
            return rated.sumOf { it.selfUsePct!! / 100 * it.usedKwh } / used * 100
        }

    /** The day that produced most. */
    val best get() = days.maxByOrNull { it.second.totals.producedKwh }
}
