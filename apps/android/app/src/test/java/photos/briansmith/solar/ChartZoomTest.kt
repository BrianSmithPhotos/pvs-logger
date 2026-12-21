package photos.briansmith.solar

import org.junit.Assert.assertEquals
import org.junit.Test
import java.time.Instant

/** Times are UTC; the day here runs midnight to midnight UTC for easy reading. */
class ChartZoomTest {
    private val day = Instant.parse("2026-12-14T00:00:00Z") to Instant.parse("2026-12-15T00:00:00Z")
    private fun t(hhmm: String) = Instant.parse("2026-12-14T$hhmm:00Z")

    @Test fun tapsCycleBackToTheStart() {
        val seen = generateSequence(ChartZoom.SIX_TO_NOW) { it.next() }.take(5).toList()
        assertEquals(listOf(ChartZoom.SIX_TO_NOW, ChartZoom.NOW_3H, ChartZoom.NOW_1H, ChartZoom.FULL, ChartZoom.SIX_TO_NOW), seen)
    }

    /** A past day has no now: its cycle skips 6am to now, and the ± windows say noon. */
    @Test fun pastDaySkipsSixToNow() {
        val seen = generateSequence(ChartZoom.FULL) { it.next(today = false) }.take(4).toList()
        assertEquals(listOf(ChartZoom.FULL, ChartZoom.NOW_3H, ChartZoom.NOW_1H, ChartZoom.FULL), seen)
        assertEquals("Noon ± 3 h", ChartZoom.NOW_3H.label(today = false))
        assertEquals("Now ± 3 h", ChartZoom.NOW_3H.label(today = true))
    }

    @Test fun sixToNowRunsFromSixAm() {
        assertEquals(t("06:00") to t("14:30"), ChartZoom.SIX_TO_NOW.window(day, t("14:30")))
    }

    @Test fun sixToNowIsTheWholeDayBeforeSeven() {
        assertEquals(day, ChartZoom.SIX_TO_NOW.window(day, t("06:30")))
    }

    @Test fun aroundNowCentresOnNow() {
        assertEquals(t("11:30") to t("17:30"), ChartZoom.NOW_3H.window(day, t("14:30")))
        assertEquals(t("13:30") to t("15:30"), ChartZoom.NOW_1H.window(day, t("14:30")))
    }

    @Test fun aroundNowSlidesToStayInsideTheDay() {
        assertEquals(t("00:00") to t("06:00"), ChartZoom.NOW_3H.window(day, t("01:00")))
        assertEquals(t("22:00") to day.second, ChartZoom.NOW_1H.window(day, t("23:30")))
    }
}
