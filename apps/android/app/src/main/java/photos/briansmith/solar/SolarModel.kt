package photos.briansmith.solar

import android.content.SharedPreferences
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateMapOf
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.setValue
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.withContext
import org.json.JSONException
import java.io.IOException
import java.net.HttpURLConnection
import java.net.URI
import java.time.LocalDate

/**
 * Fetches from the Mac's pvs-serve and keeps the latest results as Compose
 * state, so the screen redraws when they change.
 */
class SolarModel(private val prefs: SharedPreferences) {
    /**
     * Base URL of pvs-serve, e.g. https://solar.tailnet.ts.net (Tailscale) or
     * http://Your-Mac.local:8080 (home LAN). Starts as solar.server from
     * local.properties; editable in the app.
     */
    var server by mutableStateOf(prefs.getString(SERVER_KEY, null) ?: BuildConfig.SOLAR_SERVER)
        private set
    var latest by mutableStateOf<Latest?>(null)
        private set
    var today by mutableStateOf<Day?>(null)
        private set
    var clock by mutableStateOf<ClockDay?>(null)
        private set
    var error by mutableStateOf<String?>(null)
        private set

    /** Finished days never change, so Week and Month fetch each one only once. */
    private val pastClocks = mutableStateMapOf<LocalDate, ClockDay>()
    /** Past days' full rows for the Day charts; also fixed once the day is over. */
    private val pastDays = mutableStateMapOf<LocalDate, Day>()

    /** The clock for [date]: today's from the regular refresh, past days from the cache. */
    fun clockOn(date: LocalDate): ClockDay? =
        if (date == LocalDate.now()) clock?.takeIf { it.date == date.toString() } else pastClocks[date]

    /** The rows for [date]: today's from the regular refresh, past days from the cache. */
    fun dayOn(date: LocalDate): Day? = if (date == LocalDate.now()) today else pastDays[date]

    /** One past day for the Day screen: its clock and rows, each fetched once. */
    suspend fun loadDay(date: LocalDate) {
        if (date >= LocalDate.now()) return
        loadPast(listOf(date))
        if (date in pastDays) return
        try {
            pastDays[date] = Api.day(get("day/$date"))
        } catch (e: IOException) {
            error = e.message ?: e.javaClass.simpleName
        } catch (e: JSONException) {
            error = "unexpected reply: ${e.message}"
        }
    }

    /** Fetches past days not yet cached, one at a time to stay gentle on the server. */
    suspend fun loadPast(dates: List<LocalDate>) {
        val today = LocalDate.now()
        for (date in dates.filter { it < today && it !in pastClocks }) {
            try {
                pastClocks[date] = Api.clock(get("clock/$date"))
            } catch (e: IOException) {
                error = e.message ?: e.javaClass.simpleName
                return
            } catch (e: JSONException) {
                error = "unexpected reply: ${e.message}"
                return
            }
        }
    }

    fun updateServer(value: String) {
        server = value.trim()
        prefs.edit().putString(SERVER_KEY, server).apply()
    }

    suspend fun refresh() {
        try {
            latest = Api.latest(get("latest"))
            // LocalDate.now() is the phone's local day, so evenings ask for today, not tomorrow.
            val date = LocalDate.now()
            today = Api.day(get("day/$date"))
            clock = Api.clock(get("clock/$date"))
            error = null
        } catch (e: IOException) {
            error = e.message ?: e.javaClass.simpleName
        } catch (e: JSONException) {
            error = "unexpected reply: ${e.message}"
        }
    }

    /** Network on the IO pool; the state above is set back on the main thread. */
    private suspend fun get(path: String): String = withContext(Dispatchers.IO) {
        val connection = URI(apiUrl(server, path)).toURL().openConnection() as HttpURLConnection
        connection.connectTimeout = 10_000
        connection.readTimeout = 10_000
        try {
            connection.inputStream.bufferedReader().use { it.readText() }
        } finally {
            connection.disconnect()
        }
    }

    private companion object {
        // A new key: the old "host" key held a bare hostname, not a URL.
        const val SERVER_KEY = "server"
    }
}

/** The API path under a base URL; a trailing slash on the base is allowed. */
fun apiUrl(server: String, path: String): String = "${server.trimEnd('/')}/api/$path"
