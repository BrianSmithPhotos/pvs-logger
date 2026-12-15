package photos.briansmith.solar

/** Mirrors GET /api/clock/YYYY-MM-DD: everything the Day clock draws. */
data class ClockDay(
    val date: String,
    val usageKw: List<Double?>,            // 48 half-hour averages; null where nothing was logged
    val solarKw: Map<String, List<Double>>, // roof face -> 48 half-hour averages
    val totals: ClockTotals,
    val weather: List<HourWeather>,
    val sun: Sun,
) {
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
)

data class HourWeather(
    val hour: Int,
    val cloudPct: Double?,
    val tempC: Double?,
    val ghiWm2: Double?,               // solar radiation on flat ground, W/m2
)
