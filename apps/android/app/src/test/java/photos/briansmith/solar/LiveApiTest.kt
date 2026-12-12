package photos.briansmith.solar

import org.junit.Assert.assertTrue
import org.junit.Assume.assumeTrue
import org.junit.Test
import java.io.File

/** Parses real responses saved from pvs-serve, which never go in git (panel serials). */
class LiveApiTest {
    private val dir = System.getProperty("solar.apiDir")?.let(::File)

    @Test fun parsesSavedResponses() {
        assumeTrue("set SOLAR_API_DIR to run", dir != null)
        val latest = Api.latest(File(dir, "latest.json").readText())
        val day = Api.day(File(dir, "day.json").readText())
        assertTrue(latest.system != null)
        assertTrue(day.system.size > 100)
        assertTrue(day.panelCounts == mapOf("South" to 3, "West" to 3, "North" to 4))
        assertTrue(day.faceCurves.map { it.face }.toSet() == setOf("North", "South", "West"))
        println("live: ${day.system.size} system rows, ${day.panels.size} panel reports, " +
            "solar today %.2f kWh, faces at 13:45: %s".format(day.total { it.pvEn },
            day.faceCurves.filter { it.timestamp.toString().startsWith("2026-12-11T21:45") }
                .joinToString { "${it.face} %.0f W".format(it.watts) }))
    }
}
