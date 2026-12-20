package photos.briansmith.solar

import org.junit.Assert.assertEquals
import org.junit.Test
import java.time.Instant
import java.time.ZoneId

class ChartMathTest {
    private val pacific = ZoneId.of("America/Los_Angeles")

    @Test fun stepsAreOneTwoFive() {
        assertEquals(1.0, ChartMath.step(3.2), 1e-12)     // 0.64 per tick -> 1
        assertEquals(0.5, ChartMath.step(2.5), 1e-12)     // exactly 0.5 per tick
        assertEquals(50.0, ChartMath.step(240.0), 1e-12)  // 48 per tick -> 50
        assertEquals(0.01, ChartMath.step(0.031), 1e-12)
    }

    @Test fun ticksRunToRoundedTopWithoutDrift() {
        assertEquals(listOf(0.0, 1.0, 2.0, 3.0, 4.0), ChartMath.ticks(3.2))
        assertEquals("0.3", ChartMath.label(ChartMath.ticks(0.45)[3], 0.1, 0.5))
    }

    /** Early morning: small steps once rounded to repeats such as 0.1 0.1 0.2 0.2 or 0.0 0.0 0.0. */
    @Test fun labelsNeverRepeat() {
        for (max in listOf(0.004, 0.031, 0.18, 0.45, 2.5, 3.2, 4.1, 23.0)) {
            val labels = ChartMath.ticks(max).map { ChartMath.label(it, ChartMath.step(max), ChartMath.top(max)) }
            assertEquals("max $max: $labels", labels.size, labels.toSet().size)
        }
        assertEquals(listOf("0.00", "0.05", "0.10", "0.15", "0.20"), ChartMath.ticks(0.18).map { ChartMath.label(it, 0.05, 0.2) })
        assertEquals(listOf("0.0", "1.0", "2.0", "3.0", "4.0"), ChartMath.ticks(3.2).map { ChartMath.label(it, 1.0, 4.0) })
        assertEquals(listOf("0", "1", "2", "3", "4", "5"), ChartMath.ticks(4.1).map { ChartMath.label(it, 1.0, 5.0) })
    }

    @Test fun topIsNeverZero() {
        assertEquals(1.0, ChartMath.top(0.0), 1e-12)
    }

    @Test fun kwhScaleMatchesPeakKwToLargestTotal() {
        val day = Api.day(FIXTURE_DAY)
        // Peak 2.5 kW (home at 13:00); both totals 1.75 kWh.
        assertEquals(2.5 / 1.75, ChartMath.kwhScale(day.system), 1e-12)
    }

    @Test fun dayRunsMidnightToMidnight() {
        val (start, end) = ChartMath.day(Instant.parse("2026-12-14T20:00:00Z"), pacific)   // noon local
        assertEquals(Instant.parse("2026-12-14T08:00:00Z"), start)
        assertEquals(Instant.parse("2026-12-15T08:00:00Z"), end)
    }

    @Test fun dayIs23HoursWhenClocksGoForward() {
        val (start, end) = ChartMath.day(Instant.parse("2027-03-14T20:00:00Z"), pacific)
        assertEquals(23 * 3600L, end.epochSecond - start.epochSecond)
    }

    @Test fun hourLabelsMatchTheClock() {
        val labels = listOf(8, 11, 20, 23).map { ChartMath.hourLabel(Instant.parse("2026-12-14T%02d:00:00Z".format(it)), pacific) }
        assertEquals(listOf("12am", "3am", "noon", "3pm"), labels)
    }

    @Test fun hourTicksAreLocalSixHourMarks() {
        val ticks = ChartMath.hourTicks(
            Instant.parse("2026-12-11T08:00:05Z"),   // 00:00:05 local
            Instant.parse("2026-12-11T22:30:00Z"),   // 14:30 local
            pacific,
        ).map { it.atZone(pacific).hour }
        assertEquals(listOf(6, 12), ticks)
    }

    /** South at the bottom; a face missing at a time adds nothing, so the bands stay aligned. */
    @Test fun stackRunsSouthWestNorthFromTheBottom() {
        val t0 = Instant.ofEpochSecond(0)
        val t1 = Instant.ofEpochSecond(300)
        val totals = listOf(
            FacePoint("North", t1, 30.0), FacePoint("South", t1, 100.0), FacePoint("West", t1, 50.0),
            FacePoint("North", t0, 10.0), FacePoint("South", t0, 20.0),
        )
        val bands = ChartMath.stack(totals, listOf("South", "West", "North"))
        assertEquals(listOf(ChartMath.Band(t0, 0.0, 20.0), ChartMath.Band(t1, 0.0, 100.0)), bands["South"])
        assertEquals(listOf(ChartMath.Band(t0, 20.0, 20.0), ChartMath.Band(t1, 100.0, 150.0)), bands["West"])
        assertEquals(listOf(ChartMath.Band(t0, 20.0, 30.0), ChartMath.Band(t1, 150.0, 180.0)), bands["North"])
    }
}
