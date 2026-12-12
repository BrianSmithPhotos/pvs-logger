package photos.briansmith.solar

import android.content.SharedPreferences
import androidx.compose.runtime.getValue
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
    /** Starts as solar.host from local.properties; editable, as Bonjour can rename the Mac. */
    var host by mutableStateOf(prefs.getString(HOST_KEY, null) ?: BuildConfig.SOLAR_HOST)
        private set
    var latest by mutableStateOf<Latest?>(null)
        private set
    var today by mutableStateOf<Day?>(null)
        private set
    var error by mutableStateOf<String?>(null)
        private set

    fun updateHost(value: String) {
        host = value.trim()
        prefs.edit().putString(HOST_KEY, host).apply()
    }

    suspend fun refresh() {
        try {
            latest = Api.latest(get("latest"))
            // LocalDate.now() is the phone's local day, so evenings ask for today, not tomorrow.
            today = Api.day(get("day/${LocalDate.now()}"))
            error = null
        } catch (e: IOException) {
            error = e.message ?: e.javaClass.simpleName
        } catch (e: JSONException) {
            error = "unexpected reply: ${e.message}"
        }
    }

    /** Network on the IO pool; the state above is set back on the main thread. */
    private suspend fun get(path: String): String = withContext(Dispatchers.IO) {
        val connection = URI("http://$host:8080/api/$path").toURL().openConnection() as HttpURLConnection
        connection.connectTimeout = 10_000
        connection.readTimeout = 10_000
        try {
            connection.inputStream.bufferedReader().use { it.readText() }
        } finally {
            connection.disconnect()
        }
    }

    private companion object {
        const val HOST_KEY = "host"
    }
}
