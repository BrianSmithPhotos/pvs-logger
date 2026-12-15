package photos.briansmith.solar

import org.junit.Assert.assertEquals
import org.junit.Assert.assertNull
import org.junit.Test
import java.time.Instant

/** A hand-made day in the pvs-serve format. Serials are made up: real ones stay off GitHub. */
internal const val FIXTURE_DAY = """
{
  "date": "2026-12-11",
  "faces": {"S1": "South", "S2": "South", "N1": "North"},
  "sun": {
    "sunrise": "2026-12-11T07:16:08-08:00", "noon": "2026-12-11T12:03:00-08:00",
    "sunset": "2026-12-11T16:50:12-08:00", "noon_elevation": 28.6,
    "sunrise_azimuth": 119.0, "sunrise_compass": "ESE", "sunset_azimuth": 241.0, "sunset_compass": "WSW",
    "path": [
      {"timestamp": "2026-12-11T12:00:00-08:00", "elevation": 28.6, "azimuth": 179.0},
      {"timestamp": "2026-12-11T12:15:00-08:00", "elevation": 28.5, "azimuth": 183.1}
    ]
  },
  "system": [
    {"timestamp": "2026-12-11T12:00:00-08:00", "pv_p": 2.0, "site_load_p": 1.0, "net_p": -1.0,
     "pv_en": 100.0, "site_load_en": 50.0, "net_en": 0.0, "grid_import_en": 10.0, "grid_export_en": 20.0},
    {"timestamp": "2026-12-11T13:00:00-08:00", "pv_p": 1.5, "site_load_p": 2.5, "net_p": 1.0,
     "pv_en": 101.75, "site_load_en": 51.75, "net_en": 0.0, "grid_import_en": 10.5, "grid_export_en": 21.0}
  ],
  "panels": [
    {"timestamp": "2026-12-11T12:00:00-08:00", "serial": "S1", "p_kw": 0.3, "lte_kwh": 1.0, "temp_c": 20.0, "mppt_v": 40.0, "mppt_a": 7.0},
    {"timestamp": "2026-12-11T12:00:00-08:00", "serial": "S2", "p_kw": 0.2, "lte_kwh": 1.0, "temp_c": 20.0, "mppt_v": 40.0, "mppt_a": 5.0},
    {"timestamp": "2026-12-11T12:00:00-08:00", "serial": "N1", "p_kw": 0.012, "lte_kwh": 1.0, "temp_c": 18.0, "mppt_v": 35.0, "mppt_a": 0.3}
  ],
  "weather": [
    {"timestamp": "2026-12-11T12:00:00-08:00", "temp_c": 14.2, "ghi_wm2": 420.0, "direct_wm2": 300.0,
     "diffuse_wm2": 120.0, "precip_mm": 0.0, "sunshine_s": 900.0, "cloud_pct": null}
  ]
}
"""

class ApiTest {
    private val day = Api.day(FIXTURE_DAY)
    private val noon = Instant.parse("2026-12-11T20:00:00Z")

    @Test fun parsesOffsetTimestampsToInstants() {
        assertEquals(noon, day.system.first().timestamp)
        assertEquals(Instant.parse("2026-12-11T15:16:08Z"), day.sun.sunrise)
    }

    @Test fun totalIsLastMinusFirst() {
        assertEquals(1.75, day.total { it.pvEn }, 1e-9)
        assertEquals(0.5, day.total { it.gridImportEn }, 1e-9)
    }

    @Test fun totalOfEmptyDayIsZero() {
        assertEquals(0.0, day.copy(system = emptyList()).total { it.pvEn }, 0.0)
    }

    @Test fun faceCurvesAverageWattsPerPanel() {
        val byFace = day.faceCurves.associate { it.face to it.watts }
        assertEquals(250.0, byFace.getValue("South"), 1e-9)   // (300 + 200) / 2
        assertEquals(12.0, byFace.getValue("North"), 1e-9)
    }

    @Test fun panelCountsPerFace() {
        assertEquals(mapOf("South" to 2, "North" to 1), day.panelCounts)
    }

    @Test fun nullWeatherReadingStaysNull() {
        val w = day.weather.single()
        assertNull(w.cloudPct)
        assertEquals(14.2, w.tempC!!, 1e-9)
    }

    @Test fun sunPositionInterpolatesWhileUp() {
        // 12:10 local is two thirds of the way from 12:00 (179.0) to 12:15 (183.1).
        assertEquals(181.7333, day.sun.position(Instant.parse("2026-12-11T20:10:00Z"))!!.azimuth, 1e-4)
        assertNull(day.sun.position(Instant.parse("2026-12-12T02:00:00Z")))   // 18:00 local, after sunset
    }

    @Test fun latestAllowsMissingSections() {
        val latest = Api.latest("""{"system": null, "weather": null, "panels": [], "faces": {}}""")
        assertNull(latest.system)
        assertNull(latest.weather)
    }
}
