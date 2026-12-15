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

    /** 15.3 C is 59.5 F, rounded to 60; 7.2 C is 45 F. */
    @Test fun tomorrowLine() {
        assertEquals("Tomorrow about 7.9 kWh · Cloudy · H 60° L 45°", PanelText.tomorrow(DayEstimate(7.94, 85.0, 15.3, 7.2)))
        assertEquals("Tomorrow about 0.0 kWh", PanelText.tomorrow(DayEstimate(0.0, null, null, null)))
    }

    @Test fun sunNowNamesTheCompassPoint() {
        assertEquals("Sun 16° up, 220° SW", PanelText.sunNow(SunPoint(Instant.EPOCH, 16.4, 220.2)))
    }
}
