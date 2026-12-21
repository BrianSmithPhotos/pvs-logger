package photos.briansmith.solar

import androidx.compose.foundation.background
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.ColumnScope
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.RowScope
import androidx.compose.foundation.layout.fillMaxHeight
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.Surface
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.graphics.Brush
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.unit.dp
import photos.briansmith.solar.PanelText.kwh
import java.time.Instant
import java.time.LocalDate
import java.time.ZoneId
import java.time.format.DateTimeFormatter
import java.time.format.FormatStyle

/*
 * The Day cards, as the Apple app's DayPanel: produced, used / self-use / from grid,
 * weather and legend. On a phone they stack under the clock, with the date above it.
 */

private val clockTime = DateTimeFormatter.ofLocalizedTime(FormatStyle.SHORT).withZone(ZoneId.systemDefault())

/** Weekday over the date, e.g. "Monday" / "December 14". */
@Composable
fun DayHeader(clock: ClockDay) {
    val date = LocalDate.parse(clock.date)
    Column {
        Text(date.format(DateTimeFormatter.ofPattern("EEEE")), style = MaterialTheme.typography.bodyMedium, color = Palette.muted)
        Text(date.format(DateTimeFormatter.ofPattern("MMMM d")), style = MaterialTheme.typography.headlineLarge, color = Palette.text)
    }
}

@Composable
fun DayCards(clock: ClockDay, weatherNow: WeatherRow?, panelCounts: Map<String, Int>, isToday: Boolean) {
    val totals = clock.totals
    Column(verticalArrangement = Arrangement.spacedBy(12.dp)) {
        Produced(totals, clock.forecast?.kwh)
        Row(horizontalArrangement = Arrangement.spacedBy(8.dp)) {
            Stat("Used", Palette.usage, kwh(totals.usedKwh), "kWh")
            Stat("Self-use", Palette.text, totals.selfUsePct?.let { "%.0f".format(it) } ?: "-", "%")
            Stat("From grid", Palette.muted, kwh(totals.fromGridKwh), "kWh", note = "To grid ${kwh(totals.toGridKwh)} kWh")
        }
        Weather(clock, weatherNow, isToday)
        Legend(panelCounts)
    }
}

@Composable
private fun Produced(totals: ClockTotals, forecastKwh: Double?) {
    Card {
        Row(Modifier.fillMaxWidth(), horizontalArrangement = Arrangement.spacedBy(8.dp)) {
            Muted("Produced", Modifier.alignByBaseline())
            Big(kwh(totals.producedKwh), Modifier.alignByBaseline())
            Muted("kWh", Modifier.alignByBaseline().weight(1f))
            if (forecastKwh != null && forecastKwh >= 0.05) {
                Muted("+${kwh(forecastKwh)} kWh forecast", Modifier.alignByBaseline())
            }
        }
        SplitBar(totals.faceKwh)
        // Percentages, not kWh: the panel counters run a little under the meter, so their
        // kWh would not add up to Produced above.
        val shares = PanelText.shares(ClockDay.FACES.map { totals.faceKwh[it] ?: 0.0 })
        Row(Modifier.fillMaxWidth(), horizontalArrangement = Arrangement.SpaceBetween) {
            ClockDay.FACES.forEachIndexed { i, face -> Key(face, Palette.faces.getValue(face), shares?.let { "${it[i]}%" } ?: "-") }
        }
    }
}

/** South / West / North shares of the panels' kWh, as one rounded bar. */
@Composable
private fun SplitBar(faceKwh: Map<String, Double>) {
    Row(Modifier.fillMaxWidth().height(10.dp).clip(CircleShape), horizontalArrangement = Arrangement.spacedBy(2.dp)) {
        for (face in ClockDay.FACES) {
            val kWh = faceKwh[face] ?: 0.0
            // weight() must be positive; a face with nothing yet takes no room.
            if (kWh > 0) Box(Modifier.weight(kWh.toFloat()).fillMaxHeight().background(Palette.faces.getValue(face)))
        }
    }
}

@Composable
fun RowScope.Stat(title: String, color: Color, value: String, unit: String, note: String? = null) {
    Card(Modifier.weight(1f), padding = 12) {
        Key(title, color, null)
        Row(horizontalArrangement = Arrangement.spacedBy(4.dp)) {
            Big(value, Modifier.alignByBaseline())
            Muted(unit, Modifier.alignByBaseline())
        }
        note?.let { Text(it, style = MaterialTheme.typography.labelSmall, color = Palette.muted) }
    }
}

@Composable
private fun Weather(clock: ClockDay, now: WeatherRow?, isToday: Boolean) {
    val sun = clock.sun
    // Today's forecast covers the whole day; without one, the hours seen so far.
    val highLow = clock.forecast?.let { PanelText.highLow(it.highC, it.lowC) }
        ?: PanelText.highLow(clock.weather)?.let { (h, l) -> "H $h° L $l°" }
    // Today: the latest reading. A past day: its daylight average, as the Week tiles use.
    val conditions = if (isToday) PanelText.conditions(now?.cloudPct, now?.precipMm)
        else PanelText.conditions(clock.daylightCloud, null)
    val summary = listOfNotNull(conditions, highLow)
        .filter { it.isNotEmpty() }.joinToString(" · ")
    Card {
        Row(horizontalArrangement = Arrangement.spacedBy(10.dp)) {
            if (isToday) Big(now?.tempC?.let { "${ClockGeometry.fahrenheit(it)}°F" } ?: "-", Modifier.alignByBaseline())
            Muted(summary, Modifier.alignByBaseline())
        }
        Pair("Daylight ${PanelText.daylight(sun.sunrise, sun.sunset)}",
            "Sun highest ${sun.noonElevation.toInt()}° at ${clockTime.format(sun.noon)}").let { SmallRow(it) }
        // Kept for a later panel-efficiency study: what the panels could have had. Live, so today only.
        if (isToday) Pair("Solar radiation ${now?.ghiWm2?.let { "${it.toInt()} W/m²" } ?: "-"}",
            sun.position(Instant.now())?.let(PanelText::sunNow) ?: "Sun down").let { SmallRow(it) }
        clock.forecast?.let { Text(PanelText.tomorrow(it.tomorrow), style = MaterialTheme.typography.bodyMedium) }
        Text("Weather data by Open-Meteo.com (CC BY 4.0)", style = MaterialTheme.typography.labelSmall, color = Palette.muted)
    }
}

/** Face colours with each face's nameplate (405 W panels, per the site plans), then the clock's other marks; three a row. */
@Composable
private fun Legend(panelCounts: Map<String, Int>) {
    val faces = ClockDay.FACES.map { "$it ${kwh((panelCounts[it] ?: 0) * 0.405)} kW" to Palette.faces.getValue(it) }
    val others = listOf("Home usage" to Palette.usage, "Sun height" to Palette.sun)
    Column(verticalArrangement = Arrangement.spacedBy(8.dp)) {
        Row {
            faces.forEach { (name, color) -> Box(Modifier.weight(1f)) { Key(name, color, null) } }
        }
        Row {
            others.forEach { (name, color) -> Box(Modifier.weight(1f)) { Key(name, color, null) } }
            // Cloud is a scale, not one colour, so its key is the ramp itself.
            Row(Modifier.weight(1f), verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(6.dp)) {
                Box(Modifier.size(width = 22.dp, height = 10.dp)
                    .background(Brush.horizontalGradient(listOf(Palette.sky(0.0), Palette.sky(100.0))), RoundedCornerShape(2.dp)))
                Text("Clear to cloudy", style = MaterialTheme.typography.bodySmall, color = Palette.muted)
            }
        }
    }
}

@Composable
private fun SmallRow(texts: Pair<String, String>) {
    Row(Modifier.fillMaxWidth(), horizontalArrangement = Arrangement.SpaceBetween) {
        Text(texts.first, style = MaterialTheme.typography.bodySmall, color = Palette.text)
        Text(texts.second, style = MaterialTheme.typography.bodySmall, color = Palette.text)
    }
}

/** Colour square, name, and an optional value. */
@Composable
fun Key(name: String, color: Color, value: String?) {
    Row(verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(6.dp)) {
        Box(Modifier.size(10.dp).background(color, RoundedCornerShape(2.dp)))
        Text(name, style = MaterialTheme.typography.bodySmall, color = Palette.muted)
        value?.let { Text(it, style = MaterialTheme.typography.bodySmall, color = Palette.text) }
    }
}

@Composable
fun Big(text: String, modifier: Modifier = Modifier) =
    Text(text, modifier, style = MaterialTheme.typography.titleLarge, color = Palette.text)

@Composable
fun Muted(text: String, modifier: Modifier = Modifier) =
    Text(text, modifier, style = MaterialTheme.typography.bodyMedium, color = Palette.muted)

/** A design card: 18 dp rounded, on the theme's raised surface (Android has no Liquid Glass). */
@Composable
fun Card(modifier: Modifier = Modifier, padding: Int = 16, content: @Composable ColumnScope.() -> Unit) {
    Surface(modifier.fillMaxWidth(), shape = RoundedCornerShape(18.dp), color = MaterialTheme.colorScheme.surfaceContainerHigh) {
        Column(Modifier.padding(padding.dp), verticalArrangement = Arrangement.spacedBy(10.dp), content = content)
    }
}
