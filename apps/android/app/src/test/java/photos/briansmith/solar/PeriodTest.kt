package photos.briansmith.solar

import org.junit.Assert.assertEquals
import org.junit.Assert.assertNull
import org.junit.Test
import java.time.DayOfWeek
import java.time.Instant
import java.time.LocalDate
import java.util.Locale

class PeriodTest {
    private val dec14 = LocalDate.of(2026, 12, 14)

    @Test fun weekEndsOnTheDay() {
        val week = Period.week(dec14)
        assertEquals(7, week.size)
        assertEquals(LocalDate.of(2026, 12, 8), week.first())
        assertEquals(dec14, week.last())
    }

    /** Back from today gives yesterday; forward onto or past today gives null (today); by 0 opens a day. */
    @Test fun stepStopsAtToday() {
        val dec13 = LocalDate.of(2026, 12, 13)
        assertEquals(dec13, Period.step(null, -1, dec14))
        assertEquals(LocalDate.of(2026, 12, 12), Period.step(dec13, -1, dec14))
        assertNull(Period.step(dec13, 1, dec14))
        assertNull(Period.step(null, 1, dec14))
        assertEquals(dec13, Period.step(dec13, 0, dec14))
        assertNull(Period.step(dec14, 0, dec14))
    }

    @Test fun swipeDirection() {
        assertEquals(-1, Period.swipeDays(120f, 80f))
        assertEquals(1, Period.swipeDays(-120f, 80f))
        assertEquals(0, Period.swipeDays(50f, 80f))
    }

    @Test fun titles() {
        assertEquals("December 8 – 14", Period.title(Period.week(dec14), Locale.US))
        assertEquals("Nov 29 – Dec 5", Period.title(Period.week(LocalDate.of(2026, 12, 5)), Locale.US))
    }

    /** December 2026 starts on a Tuesday: two blanks when weeks start on Sunday, one on Monday. */
    @Test fun monthGridLeadsWithBlanks() {
        val sunday = Period.monthGrid(dec14, DayOfWeek.SUNDAY)
        assertEquals(listOf(null, null), sunday.take(2))
        assertEquals(LocalDate.of(2026, 12, 1), sunday[2])
        assertEquals(31, sunday.filterNotNull().size)
        assertEquals(1, Period.monthGrid(dec14, DayOfWeek.MONDAY).indexOfFirst { it != null })
        assertEquals("Mon", Period.weekdayHeadings(DayOfWeek.MONDAY, Locale.US).first())
    }
}

class PeriodSummaryTest {
    private val noon = Instant.parse("2026-12-14T20:00:00Z")
    private val sun = Sun(noon, noon, noon, 120.0, "ESE", 240.0, "WSW", 30.0, emptyList())

    private fun day(produced: Double, used: Double, selfUse: Double?, logged: Boolean = true) = ClockDay(
        date = "2026-12-14",
        usageKw = listOf(if (logged) 0.5 else null),
        solarKw = emptyMap(),
        totals = ClockTotals(produced, emptyMap(), used, fromGridKwh = 7.8, toGridKwh = 3.5, selfUsePct = selfUse),
        weather = listOf(HourWeather(3, 90.0, 5.0, 0.0), HourWeather(12, 40.0, 12.0, 500.0), HourWeather(13, 60.0, 13.0, 400.0)),
        sun = sun,
    )

    private val d1 = LocalDate.of(2026, 12, 13)
    private val d2 = LocalDate.of(2026, 12, 14)

    /** 10 kWh at 20% and 30 kWh at 40%: 14 of 40 kWh direct, 35%. */
    @Test fun selfUseIsWeightedByUsage() {
        val s = PeriodSummary(listOf(d1 to day(5.0, 10.0, 20.0), d2 to day(9.0, 30.0, 40.0)))
        assertEquals(14.0, s.producedKwh, 1e-9)
        assertEquals(35.0, s.selfUsePct!!, 1e-9)
        assertEquals(d2, s.best!!.first)
    }

    /** Missing and unlogged days are left out; 7.8 in and 3.5 out each day nets 8.6 over two. */
    @Test fun skipsDaysWithoutDataAndNetsTheGrid() {
        val s = PeriodSummary(listOf(d1 to day(1.0, 1.0, null), d2 to day(1.0, 1.0, null),
            d2 to null, d2 to day(9.0, 9.0, null, logged = false)))
        assertEquals(2, s.days.size)
        assertEquals(8.6, s.netFromGridKwh, 1e-9)
        assertNull(s.selfUsePct)
    }

    /** The 3am hour has no sunlight, so only 40% and 60% count. */
    @Test fun daylightCloudSkipsNight() {
        assertEquals(50.0, day(1.0, 1.0, null).daylightCloud!!, 1e-9)
    }
}
