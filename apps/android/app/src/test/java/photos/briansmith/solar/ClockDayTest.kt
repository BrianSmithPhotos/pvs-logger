package photos.briansmith.solar

import org.junit.Assert.assertEquals
import org.junit.Assert.assertNull
import org.junit.Test
import java.time.Instant

/** Parses /api/clock JSON. Keys copied from the live server; values made up (real sun times reveal the location). */
class ClockDayTest {
    private val day = Api.clock(
        """
        {
          "date": "2026-12-14",
          "usage_kw": [0.5, null],
          "solar_kw": {"North": [0.0, 0.1], "South": [0.0, 0.8], "West": [0.0, 0.4]},
          "totals": {"produced_kwh": 5.9, "face_kwh": {"North": 0.2, "South": 3.9, "West": 1.5},
                     "used_kwh": 10.2, "from_grid_kwh": 7.8, "to_grid_kwh": 3.5, "self_use_pct": 23.1},
          "weather": [{"hour": 12, "cloud_pct": 40.0, "temp_c": 12.6, "ghi_wm2": 501}],
          "sun": {"sunrise": "2026-12-14T07:00:00-08:00", "noon": "2026-12-14T12:00:00-08:00",
                  "sunset": "2026-12-14T17:00:00-08:00", "sunrise_azimuth": 120, "sunrise_compass": "ESE",
                  "sunset_azimuth": 240, "sunset_compass": "WSW", "noon_elevation": 30.0,
                  "path": [{"timestamp": "2026-12-14T12:00:00-08:00", "elevation": 30.0, "azimuth": 180.0}]},
          "forecast": {"solar_kw": {"North": [null, 0.05], "South": [null, 0.9], "West": [null, 0.3]},
                       "kwh": 2.4, "weather": [{"hour": 13, "cloud_pct": 80.0, "temp_c": 13.0, "ghi_wm2": 300}],
                       "high_c": 14.0, "low_c": 3.0,
                       "tomorrow": {"kwh": 7.9, "cloud_pct": 60, "high_c": 15.3, "low_c": 7.2}}
        }
        """,
    )

    @Test fun decodesTotals() {
        assertEquals(5.9, day.totals.producedKwh, 0.0)
        assertEquals(3.9, day.totals.faceKwh["South"]!!, 0.0)
        assertEquals(23.1, day.totals.selfUsePct!!, 0.0)
    }

    @Test fun missingUsageIsNull() {
        assertEquals(listOf(0.5, null), day.usageKw)
    }

    @Test fun solarBinIsInStackingOrder() {
        assertEquals(listOf(0.8, 0.4, 0.1), day.solar(1))   // South, West, North
    }

    @Test fun decodesForecast() {
        val forecast = day.forecast!!
        assertNull(forecast.solar(0))
        assertEquals(listOf(0.9, 0.3, 0.05), forecast.solar(1))
        assertEquals(2.4, forecast.kwh, 0.0)
        assertEquals(13, forecast.weather[0].hour)
        assertEquals(7.9, forecast.tomorrow.kwh, 0.0)
        assertEquals(60.0, forecast.tomorrow.cloudPct!!, 0.0)
    }

    @Test fun decodesWeatherAndSun() {
        assertEquals(501.0, day.weather[0].ghiWm2!!, 0.0)
        assertEquals(30.0, day.sun.noonElevation, 0.0)
        assertEquals("WSW", day.sun.sunsetCompass)
    }

    /** 9:30 is half way from sunrise (7:00, 0 deg, 120 deg) to the noon point (30 deg, 180 deg). */
    @Test fun sunPositionInterpolatesFromSunrise() {
        val sun = day.sun.position(Instant.parse("2026-12-14T17:30:00Z"))!!
        assertEquals(15.0, sun.elevation, 1e-9)
        assertEquals(150.0, sun.azimuth, 1e-9)
        assertNull(day.sun.position(Instant.parse("2026-12-15T01:01:00Z")))   // 17:01, after sunset
    }
}
