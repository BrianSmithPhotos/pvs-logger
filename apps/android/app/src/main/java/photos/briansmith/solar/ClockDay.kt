package photos.briansmith.solar

/** Mirrors GET /api/clock/YYYY-MM-DD: everything the Day clock draws. */
data class ClockDay(
    val date: String,
    val usageKw: List<Double?>,            // 48 half-hour averages; null where nothing was logged
    val solarKw: Map<String, List<Double>>, // roof face -> 48 half-hour averages
    val totals: ClockTotals,
    val weather: List<HourWeather>,
    val sun: Sun,
    val forecast: ClockForecast? = null,    // today only
) {
    /** False for a day the logger did not run: no usage in any half hour. */
    val hasData get() = usageKw.any { it != null }

    /** Mean cloud cover over the hours with sunlight, for the day's weather word. */
    val daylightCloud: Double?
        get() = weather.filter { (it.ghiWm2 ?: 0.0) > 0 }.mapNotNull { it.cloudPct }.takeIf { it.isNotEmpty() }?.average()

    /** kW of each face in bin [index], in stacking order. */
    fun solar(bin: Int): List<Double> = FACES.map { solarKw[it]?.getOrNull(bin) ?: 0.0 }

    companion object {
        /** Faces in stacking order, from the horizon out. */
        val FACES = listOf("South", "West", "North")
    }
}

data class ClockTotals(
    val producedKwh: Double,           // the system meter, as billed
    val faceKwh: Map<String, Double>,  // panel counters, for the South/West/North split
    val usedKwh: Double,
    val fromGridKwh: Double,
    val toGridKwh: Double,
    val selfUsePct: Double?,
) {
    /**
     * The meter's kWh shared over the faces (in [ClockDay.FACES] order) by their counters'
     * proportions, so stacked face bars reach Produced. All zero if the panels reported nothing.
     */
    val meterSplit: List<Double>
        get() {
            val face = ClockDay.FACES.map { faceKwh[it] ?: 0.0 }
            val total = face.sum()
            return face.map { if (total > 0) producedKwh * it / total else 0.0 }
        }
}

/** The rest of today and tomorrow, from the Open-Meteo forecast and each face's fitted factor. */
data class ClockForecast(
    val solarKw: Map<String, List<Double?>>, // roof face -> 48 half hours; null where nothing is forecast
    val kwh: Double,                         // still to come today
    val weather: List<HourWeather>,          // hours not yet observed
    val highC: Double?,
    val lowC: Double?,
    val tomorrow: DayEstimate,
) {
    /** Forecast kW of each face in bin [index], in stacking order; null if none. */
    fun solar(index: Int): List<Double>? {
        val kws = ClockDay.FACES.map { solarKw[it]?.getOrNull(index) }
        return if (kws.any { it == null }) null else kws.map { it!! }
    }
}

data class DayEstimate(
    val kwh: Double,
    val cloudPct: Double?,                   // mean while the sun is up
    val highC: Double?,
    val lowC: Double?,
)

data class HourWeather(
    val hour: Int,
    val cloudPct: Double?,
    val tempC: Double?,
    val ghiWm2: Double?,               // solar radiation on flat ground, W/m2
)
