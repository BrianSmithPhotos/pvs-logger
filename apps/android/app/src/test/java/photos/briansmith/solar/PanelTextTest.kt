package photos.briansmith.solar

import org.junit.Assert.assertEquals
import org.junit.Assert.assertNull
import org.junit.Test
import java.time.Instant

/** Same cases as the Apple app's PanelTextTests. */
class PanelTextTest {
    @Test fun daylightIsHoursAndMinutes() {
        val rise = Instant.EPOCH
        assertEquals("9 h 33 m", PanelText.daylight(rise, rise.plusSeconds((9 * 60 + 33) * 60L)))
    }

    @Test fun conditionsFromCloudAndRain() {
        assertEquals("Clear", PanelText.conditions(10.0, 0.0))
        assertEquals("Partly cloudy", PanelText.conditions(45.0, null))
        assertEquals("Cloudy", PanelText.conditions(90.0, 0.0))
        assertEquals("Rain", PanelText.conditions(90.0, 0.4))
        assertEquals("", PanelText.conditions(null, null))
    }

    @Test fun highLowSkipsMissingHours() {
        val weather = listOf(
            HourWeather(6, null, 5.0, null),
            HourWeather(7, null, null, null),
            HourWeather(13, null, 15.0, null),
        )
        assertEquals(59 to 41, PanelText.highLow(weather))
        assertNull(PanelText.highLow(emptyList()))
    }

    @Test fun sunNowNamesTheCompassPoint() {
        assertEquals("Sun 16° up, 220° SW", PanelText.sunNow(SunPoint(Instant.EPOCH, 16.4, 220.2)))
    }
}
