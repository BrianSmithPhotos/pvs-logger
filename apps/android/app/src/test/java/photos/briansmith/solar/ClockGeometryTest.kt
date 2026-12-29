package photos.briansmith.solar

import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Test
import java.time.ZoneId
import java.time.ZonedDateTime
import photos.briansmith.solar.ClockGeometry as G

/** Checks the Day clock geometry against the numbers in DESIGN.md (same cases as the Apple tests). */
class ClockGeometryTest {
    private val c = G.Point(400.0, 400.0)

    private fun assertPoint(x: Double, y: Double, p: G.Point) {
        assertEquals(x, p.x, 1e-9)
        assertEquals(y, p.y, 1e-9)
    }

    @Test fun noonIsTopMidnightBottom() {
        assertPoint(400.0, 300.0, G.point(c, 100.0, 12.0))
        assertPoint(400.0, 500.0, G.point(c, 100.0, 0.0))
    }

    @Test fun timeRunsClockwise() {
        assertPoint(500.0, 400.0, G.point(c, 100.0, 18.0))   // 6pm right of centre
        assertPoint(300.0, 400.0, G.point(c, 100.0, 6.0))    // 6am left
    }

    @Test fun binsAreTrimmedHalfHours() {
        assertEquals(0.07, G.binHours(0).start, 1e-9)
        assertEquals(0.43, G.binHours(0).endInclusive, 1e-9)
        assertEquals(23.57, G.binHours(47).start, 1e-9)
        assertEquals(23.93, G.binHours(47).endInclusive, 1e-9)
    }

    @Test fun usageGrowsInwardAtSharedScale() {
        assertEquals(G.UsageBar(156.0, 218.0, false), G.usageBar(2.0))
    }

    @Test fun usageAboveCapIsClippedAtCentre() {
        assertEquals(G.UsageBar(120.0, 218.0, true), G.usageBar(5.0))
        assertFalse(G.usageBar(3.1).clipped)   // 3.1 kW just fits: 218 - 96.1
    }

    @Test fun solarStacksOutwardFromHorizon() {
        val s = G.solarStack(listOf(1.0, 0.5, 0.0))
        assertEquals(G.Span(222.0, 253.0), s[0])
        assertEquals(G.Span(253.0, 268.5), s[1])
        assertEquals(s[2].inner, s[2].outer, 0.0)
    }

    @Test fun practicalSolarMaxFillsItsBand() {
        assertEquals(299.5, G.solarStack(listOf(1.0, 1.0, 0.5)).last().outer, 1e-9)
    }

    @Test fun sunPathSpansHorizonToEdge() {
        assertEquals(220.0, G.sunRadius(-5.0), 0.0)
        assertEquals(260.0, G.sunRadius(45.0), 0.0)
        assertEquals(300.0, G.sunRadius(90.0), 0.0)
    }

    @Test fun compassNames() {
        assertEquals("ESE", G.compass(119.0))
        assertEquals("WSW", G.compass(241.0))
        assertEquals("SSW", G.compass(213.0))
        assertEquals("N", G.compass(355.0))   // wraps past 348.75
    }

    @Test fun interpolatesBetweenPathPoints() {
        val pts = listOf(12.0 to 28.0, 12.25 to 29.0)
        assertEquals(28.5, G.interpolate(pts, 12.125)!!, 1e-9)
        assertEquals(29.0, G.interpolate(pts, 12.25)!!, 0.0)
        assertNull(G.interpolate(pts, 11.0))
        assertNull(G.interpolate(pts, 13.0))
    }

    @Test fun fahrenheitRounds() {
        assertEquals(55, G.fahrenheit(12.6))
        assertEquals(32, G.fahrenheit(0.0))
    }

    /** The tests run in Central time (build.gradle.kts), but the clock keeps the house's time. */
    @Test fun hourIsAtHomeWhereverThePhoneIs() {
        assertEquals("America/Chicago", ZoneId.systemDefault().id)
        assertEquals(13.5, G.hour(java.time.Instant.parse("2026-12-14T21:30:00Z")), 1e-9)
    }

    @Test fun hourOfInstant() {
        val zone = ZoneId.of("America/Los_Angeles")
        val at = ZonedDateTime.of(2026, 12, 14, 13, 30, 0, 0, zone).toInstant()
        assertEquals(13.5, G.hour(at, zone), 0.0)
        assertTrue(G.hour(at, ZoneId.of("UTC")) > 13.5)   // the zone matters
    }

    /** Clear is the pale end, overcast the dark end, half cloud half way. */
    @Test fun skyRamp() {
        assertEquals(G.CLEAR_SKY.map { it / 255 }, G.skyRGB(0.0))
        assertEquals(G.OVERCAST_SKY.map { it / 255 }, G.skyRGB(100.0))
        assertEquals((0xC8 + 0x3A) / 2.0 / 255, G.skyRGB(50.0)[0], 1e-9)
        assertEquals(G.skyRGB(100.0), G.skyRGB(150.0))
    }
}
