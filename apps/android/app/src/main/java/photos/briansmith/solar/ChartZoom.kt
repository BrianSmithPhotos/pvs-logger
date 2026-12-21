package photos.briansmith.solar

import java.time.Duration
import java.time.Instant

/**
 * The charts' zoom levels, stepped through by tapping a chart. Both charts share
 * one level. A plain cycle suits a phone better than pinch and drag, which would
 * fight with scrolling the page.
 */
enum class ChartZoom(val label: String) {
    SIX_TO_NOW("6am to now"),
    NOW_3H("Now ± 3 h"),
    NOW_1H("Now ± 1 h"),
    FULL("Whole day");

    /** The next level; a past day has no now, so it skips 6am to now (which is the whole day there). */
    fun next(today: Boolean = true): ChartZoom {
        val following = entries[(ordinal + 1) % entries.size]
        return if (!today && following == SIX_TO_NOW) following.next() else following
    }

    /** On a past day the ± windows centre on noon, so say so. */
    fun label(today: Boolean): String = if (today) label else label.replace("Now", "Noon")

    /**
     * The slice of [day] (midnight to midnight) to show at [now]. 6am to now is the
     * iPad's opening window; it falls back to the whole day before 7am or on a past day.
     * The ± windows keep their length and slide to stay inside the day.
     */
    fun window(day: Pair<Instant, Instant>, now: Instant): Pair<Instant, Instant> {
        val (start, end) = day
        val today = covers(day, now)
        return when (this) {
            FULL -> day
            SIX_TO_NOW -> {
                val sixAM = start.plus(Duration.ofHours(6))
                if (today && Duration.between(sixAM, now) >= Duration.ofHours(1)) sixAM to now else day
            }
            NOW_3H -> around(day, if (today) now else start.plus(Duration.ofHours(12)), Duration.ofHours(3))
            NOW_1H -> around(day, if (today) now else start.plus(Duration.ofHours(12)), Duration.ofHours(1))
        }
    }

    companion object {
        /** Whether [now] falls inside [day], i.e. the charts show today. */
        fun covers(day: Pair<Instant, Instant>, now: Instant) = !now.isBefore(day.first) && now.isBefore(day.second)
    }

    private fun around(day: Pair<Instant, Instant>, centre: Instant, half: Duration): Pair<Instant, Instant> {
        val from = minOf(maxOf(centre.minus(half), day.first), day.second.minus(half.multipliedBy(2)))
        return from to from.plus(half.multipliedBy(2))
    }
}
