package photos.briansmith.solar

import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.PaddingValues
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.RowScope
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.text.KeyboardOptions
import androidx.compose.foundation.verticalScroll
import androidx.compose.material3.AlertDialog
import androidx.compose.material3.HorizontalDivider
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.OutlinedTextField
import androidx.compose.material3.Surface
import androidx.compose.material3.Text
import androidx.compose.material3.TextButton
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Modifier
import androidx.compose.ui.text.input.KeyboardCapitalization
import androidx.compose.ui.text.input.KeyboardType
import androidx.compose.ui.unit.dp
import java.time.Instant
import java.time.ZoneId
import java.time.format.DateTimeFormatter
import java.time.format.FormatStyle
import kotlin.math.abs

private val clock = DateTimeFormatter.ofLocalizedTime(FormatStyle.SHORT).withZone(ZoneId.systemDefault())

@Composable
fun SolarScreen(model: SolarModel, padding: PaddingValues, onServerSaved: () -> Unit) {
    Column(
        Modifier.padding(padding).verticalScroll(rememberScrollState()).padding(16.dp),
        verticalArrangement = Arrangement.spacedBy(20.dp),
    ) {
        Header(model, onServerSaved)
        model.error?.let { Text("${model.server}: $it", color = MaterialTheme.colorScheme.error) }
        model.clock?.let { ClockView(it, model.latest?.system?.netP) }
        model.latest?.system?.let { NowTiles(it) }
        model.today?.let { day ->
            TodayTotals(day)
            PowerChart(day.system)
            FaceChart(day.faceCurves, day.panelCounts)
            WeatherPanel(model.latest?.weather, day.sun)
        }
    }
}

/** Title, plus the server's hostname as a button that opens the server editor. */
@Composable
private fun Header(model: SolarModel, onServerSaved: () -> Unit) {
    var editing by remember { mutableStateOf(false) }
    Row(Modifier.fillMaxWidth(), horizontalArrangement = Arrangement.SpaceBetween) {
        Text("Solar", style = MaterialTheme.typography.headlineMedium)
        TextButton(onClick = { editing = true }) { Text(serverLabel(model.server)) }
    }
    if (editing) ServerDialog(model.server, onSave = { model.updateServer(it); editing = false; onServerSaved() }, onDismiss = { editing = false })
}

/** Short label: the first part of the hostname, so a long ts.net URL fits the header. */
fun serverLabel(server: String): String =
    server.substringAfter("://").substringBefore('/').substringBefore(':').substringBefore('.')
        .ifEmpty { "Set server" }

@Composable
private fun ServerDialog(current: String, onSave: (String) -> Unit, onDismiss: () -> Unit) {
    var draft by remember { mutableStateOf(current) }
    AlertDialog(
        onDismissRequest = onDismiss,
        title = { Text("Server") },
        text = {
            Column(verticalArrangement = Arrangement.spacedBy(8.dp)) {
                OutlinedTextField(
                    draft, { draft = it }, singleLine = true, placeholder = { Text("https://solar.tailnet.ts.net") },
                    // Explicitly no capitalization: the server path is case-sensitive.
                    keyboardOptions = KeyboardOptions(
                        capitalization = KeyboardCapitalization.None,
                        autoCorrectEnabled = false,
                        keyboardType = KeyboardType.Uri,
                    ),
                )
                Text("Base URL only; the app adds /api. Tailscale: https://<mac>.<tailnet>.ts.net. " +
                    "Home LAN: http://<mac>.local:8080.",
                    style = MaterialTheme.typography.bodySmall)
            }
        },
        confirmButton = { TextButton(onClick = { onSave(draft) }) { Text("Save") } },
        dismissButton = { TextButton(onClick = onDismiss) { Text("Cancel") } },
    )
}

@Composable
private fun NowTiles(system: SystemRow) {
    Row(horizontalArrangement = Arrangement.spacedBy(8.dp)) {
        Tile("Solar", "%.2f kW".format(system.pvP))
        Tile("Home", "%.2f kW".format(system.siteLoadP))
        Tile(if (system.netP >= 0) "From grid" else "To grid", "%.2f kW".format(abs(system.netP)))
    }
}

@Composable
private fun TodayTotals(day: Day) {
    Column(verticalArrangement = Arrangement.spacedBy(8.dp)) {
        Text("Today", style = MaterialTheme.typography.titleMedium)
        // Two rows of two: four tiles in one row are too narrow on a phone.
        Row(horizontalArrangement = Arrangement.spacedBy(8.dp)) {
            Tile("Solar", "%.1f kWh".format(day.total { it.pvEn }))
            Tile("Home", "%.1f kWh".format(day.total { it.siteLoadEn }))
        }
        Row(horizontalArrangement = Arrangement.spacedBy(8.dp)) {
            Tile("From grid", "%.1f kWh".format(day.total { it.gridImportEn }))
            Tile("To grid", "%.1f kWh".format(day.total { it.gridExportEn }))
        }
        // Proven on 2026-12-11: the grid meter posts a reading every 5 min, about 5 min late.
        Caption("Grid totals come from the meter and can lag up to 10 minutes.")
    }
}

@Composable
private fun WeatherPanel(weather: WeatherRow?, sun: Sun) {
    Panel {
        Text("Weather and sun", style = MaterialTheme.typography.titleMedium)
        weather?.let { w ->
            Line("Temperature", w.tempC?.let(::celsiusAndFahrenheit))
            Line("Cloud", w.cloudPct?.let { "${it.toInt()} %" })
            Line("Solar radiation", w.ghiWm2?.let { "${it.toInt()} W/m²" })
            Line("Rain", w.precipMm?.let { "%.1f mm".format(it) })
        }
        HorizontalDivider()
        Line("Sunrise", clock.format(sun.sunrise))
        Line("Solar noon", "${clock.format(sun.noon)}, ${sun.noonElevation.toInt()}° high")
        Line("Sunset", clock.format(sun.sunset))
        Line("Sun now", sun.position(Instant.now())?.let { "${it.elevation.toInt()}° high, bearing ${it.azimuth.toInt()}°" }
            ?: "below the horizon")
        Caption("Weather data by Open-Meteo.com (CC BY 4.0)")
    }
}

/** "14.2 °C / 58 °F": Celsius as measured, Fahrenheit rounded. */
internal fun celsiusAndFahrenheit(c: Double): String = "%.1f °C / %d °F".format(c, Math.round(c * 9 / 5 + 32))

@Composable
private fun RowScope.Tile(title: String, value: String) {
    Surface(Modifier.weight(1f), shape = MaterialTheme.shapes.medium, color = MaterialTheme.colorScheme.surfaceContainerHigh) {
        Column(Modifier.padding(12.dp)) {
            Text(title, style = MaterialTheme.typography.labelMedium, color = MaterialTheme.colorScheme.onSurfaceVariant)
            Text(value, style = MaterialTheme.typography.titleLarge)
        }
    }
}

@Composable
private fun Panel(content: @Composable () -> Unit) {
    Surface(Modifier.fillMaxWidth(), shape = MaterialTheme.shapes.medium, color = MaterialTheme.colorScheme.surfaceContainerHigh) {
        Column(Modifier.padding(16.dp), verticalArrangement = Arrangement.spacedBy(8.dp)) { content() }
    }
}

@Composable
private fun Line(label: String, value: String?) {
    Row(Modifier.fillMaxWidth(), horizontalArrangement = Arrangement.SpaceBetween) {
        Text(label, color = MaterialTheme.colorScheme.onSurfaceVariant)
        Text(value ?: "-")
    }
}

@Composable
private fun Caption(text: String) {
    Text(text, style = MaterialTheme.typography.bodySmall, color = MaterialTheme.colorScheme.onSurfaceVariant)
}
