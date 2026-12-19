package photos.briansmith.solar

import org.json.JSONArray
import org.json.JSONObject
import java.time.Instant
import java.time.OffsetDateTime

// Mirrors the pvs-serve JSON and the Apple app's Models.swift. Timestamps
// arrive as local time with an offset, e.g. 2026-12-11T13:32:37-08:00.

data class SystemRow(
    val timestamp: Instant,
    val pvP: Double,          // solar power, kW
    val siteLoadP: Double,    // home use, kW
    val netP: Double,         // grid, kW: + importing, - exporting
    val pvEn: Double,         // lifetime counters, kWh
    val siteLoadEn: Double,
    val gridImportEn: Double,
    val gridExportEn: Double,
)

data class PanelRow(val timestamp: Instant, val serial: String, val pKw: Double)

data class WeatherRow(
    val timestamp: Instant,
    val tempC: Double?,
    val ghiWm2: Double?,      // solar radiation on flat ground, W/m2
    val cloudPct: Double?,
    val precipMm: Double?,
)

data class SunPoint(
    val timestamp: Instant,
    val elevation: Double,    // degrees above the horizon
    val azimuth: Double,      // compass bearing: 90 E, 180 S, 270 W
)

data class Sun(
    val sunrise: Instant,
    val noon: Instant,
    val sunset: Instant,
    val sunriseAzimuth: Double,
    val sunriseCompass: String,  // e.g. ESE
    val sunsetAzimuth: Double,
    val sunsetCompass: String,
    val noonElevation: Double,
    val path: List<SunPoint>,
) {
    /** The path as (hour, value), pinned to the horizon at sunrise and sunset. */
    fun track(value: (SunPoint) -> Double, atRise: Double, atSet: Double): List<Pair<Double, Double>> =
        listOf(ClockGeometry.hour(sunrise) to atRise) +
            path.map { ClockGeometry.hour(it.timestamp) to value(it) } +
            listOf(ClockGeometry.hour(sunset) to atSet)

    /** Elevation and azimuth at [at], interpolated along the path; null while the sun is down. */
    fun position(at: Instant): SunPoint? {
        val hour = ClockGeometry.hour(at)
        val elevation = ClockGeometry.interpolate(track({ it.elevation }, 0.0, 0.0), hour) ?: return null
        if (elevation <= 0) return null
        val azimuth = ClockGeometry.interpolate(track({ it.azimuth }, sunriseAzimuth, sunsetAzimuth), hour) ?: return null
        return SunPoint(at, elevation, azimuth)
    }
}

data class Latest(val system: SystemRow?, val weather: WeatherRow?)

data class FacePoint(val face: String, val timestamp: Instant, val watts: Double)

data class Day(
    val sun: Sun,
    val system: List<SystemRow>,
    val panels: List<PanelRow>,
    val weather: List<WeatherRow>,
    val faces: Map<String, String>,   // panel serial -> roof face
) {
    /** Energy (kWh) since the first row of the day, from a lifetime counter. */
    fun total(counter: (SystemRow) -> Double): Double {
        val first = system.firstOrNull() ?: return 0.0
        return counter(system.last()) - counter(first)
    }

    /** Panels on each roof face, e.g. South 3, North 4, for the chart legend. */
    val panelCounts: Map<String, Int>
        get() = faces.values.groupingBy { it }.eachCount()

    /**
     * Average watts per panel for each roof face at each report time.
     * Faces have different panel counts (North 4, others 3), so averages compare fairly.
     */
    val faceCurves: List<FacePoint>
        get() = panels
            .groupBy { (faces[it.serial] ?: "Unknown") to it.timestamp }
            .map { (key, rows) -> FacePoint(key.first, key.second, rows.sumOf { it.pKw } * 1000 / rows.size) }
            .sortedBy { it.timestamp }

    /** Total watts from each roof face at each report time, for the stacked chart. */
    val faceTotals: List<FacePoint>
        get() = panels
            .groupBy { (faces[it.serial] ?: "Unknown") to it.timestamp }
            .map { (key, rows) -> FacePoint(key.first, key.second, rows.sumOf { it.pKw } * 1000) }
}

/** Parses pvs-serve responses with the org.json built into Android. */
object Api {
    fun latest(text: String): Latest {
        val json = JSONObject(text)
        return Latest(
            system = json.optJSONObject("system")?.let(::systemRow),
            weather = json.optJSONObject("weather")?.let(::weatherRow),
        )
    }

    fun day(text: String): Day {
        val json = JSONObject(text)
        val faces = json.getJSONObject("faces")
        return Day(
            sun = sun(json.getJSONObject("sun")),
            system = json.getJSONArray("system").objects().map(::systemRow),
            panels = json.getJSONArray("panels").objects().map(::panelRow),
            weather = json.getJSONArray("weather").objects().map(::weatherRow),
            faces = faces.keys().asSequence().associateWith { faces.getString(it) },
        )
    }

    private fun systemRow(o: JSONObject) = SystemRow(
        o.time("timestamp"), o.getDouble("pv_p"), o.getDouble("site_load_p"), o.getDouble("net_p"),
        o.getDouble("pv_en"), o.getDouble("site_load_en"), o.getDouble("grid_import_en"), o.getDouble("grid_export_en"),
    )

    private fun panelRow(o: JSONObject) = PanelRow(o.time("timestamp"), o.getString("serial"), o.getDouble("p_kw"))

    private fun weatherRow(o: JSONObject) = WeatherRow(
        o.time("timestamp"), o.number("temp_c"), o.number("ghi_wm2"), o.number("cloud_pct"), o.number("precip_mm"),
    )

    fun clock(text: String): ClockDay {
        val json = JSONObject(text)
        val solar = json.getJSONObject("solar_kw")
        val totals = json.getJSONObject("totals")
        return ClockDay(
            date = json.getString("date"),
            usageKw = json.getJSONArray("usage_kw").let { a -> (0 until a.length()).map { if (a.isNull(it)) null else a.getDouble(it) } },
            solarKw = solar.keys().asSequence().associateWith { face -> solar.getJSONArray(face).doubles() },
            totals = ClockTotals(
                totals.getDouble("produced_kwh"),
                totals.getJSONObject("face_kwh").let { f -> f.keys().asSequence().associateWith { f.getDouble(it) } },
                totals.getDouble("used_kwh"), totals.getDouble("from_grid_kwh"), totals.getDouble("to_grid_kwh"),
                totals.number("self_use_pct"),
            ),
            weather = hours(json.getJSONArray("weather")),
            sun = sun(json.getJSONObject("sun")),
            forecast = json.optJSONObject("forecast")?.let(::forecast),
        )
    }

    private fun hours(a: JSONArray) = a.objects().map {
        HourWeather(it.getInt("hour"), it.number("cloud_pct"), it.number("temp_c"), it.number("ghi_wm2"))
    }

    private fun forecast(o: JSONObject): ClockForecast {
        val solar = o.getJSONObject("solar_kw")
        val tomorrow = o.getJSONObject("tomorrow")
        return ClockForecast(
            solarKw = solar.keys().asSequence().associateWith { face ->
                solar.getJSONArray(face).let { a -> (0 until a.length()).map { if (a.isNull(it)) null else a.getDouble(it) } }
            },
            kwh = o.getDouble("kwh"),
            weather = hours(o.getJSONArray("weather")),
            highC = o.number("high_c"), lowC = o.number("low_c"),
            tomorrow = DayEstimate(tomorrow.getDouble("kwh"), tomorrow.number("cloud_pct"),
                tomorrow.number("high_c"), tomorrow.number("low_c")),
        )
    }

    private fun sun(o: JSONObject) = Sun(
        o.time("sunrise"), o.time("noon"), o.time("sunset"),
        o.getDouble("sunrise_azimuth"), o.getString("sunrise_compass"),
        o.getDouble("sunset_azimuth"), o.getString("sunset_compass"),
        o.getDouble("noon_elevation"),
        o.getJSONArray("path").objects().map { SunPoint(it.time("timestamp"), it.getDouble("elevation"), it.getDouble("azimuth")) },
    )

    private fun JSONObject.time(key: String): Instant = OffsetDateTime.parse(getString(key)).toInstant()

    /** A number, or null when the server sent null for a missing reading. */
    private fun JSONObject.number(key: String): Double? = if (isNull(key)) null else getDouble(key)

    private fun JSONArray.objects(): List<JSONObject> = (0 until length()).map(::getJSONObject)

    private fun JSONArray.doubles(): List<Double> = (0 until length()).map(::getDouble)
}
