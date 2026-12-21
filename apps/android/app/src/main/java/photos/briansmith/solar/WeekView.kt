package photos.briansmith.solar

import androidx.compose.foundation.Canvas
import androidx.compose.foundation.border
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.aspectRatio
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.Surface
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.foundation.clickable
import androidx.compose.ui.Modifier
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.geometry.Size
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.text.TextStyle
import androidx.compose.ui.text.drawText
import androidx.compose.ui.text.rememberTextMeasurer
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import photos.briansmith.solar.PanelText.kwh
import java.time.LocalDate
import java.time.format.DateTimeFormatter

/** The last seven days: small day clocks, a kWh-per-day chart and the week's totals. */
@Composable
fun WeekScreen(model: SolarModel, open: (LocalDate) -> Unit) {
    val today = LocalDate.now()
    val days = Period.week(today)
    // Keyed on the day, so a new day loads the one that just finished.
    LaunchedEffect(today) { model.loadPast(days) }
    val clocks = days.map { it to model.clockOn(it) }
    Column(verticalArrangement = Arrangement.spacedBy(16.dp)) {
        Column {
            Muted("This week")
            Text(Period.title(days), style = MaterialTheme.typography.headlineLarge, color = Palette.text)
        }
        // Four a row on a phone: 4 then 3, the gap filled so tiles keep one width.
        clocks.chunked(4).forEach { row ->
            Row(horizontalArrangement = Arrangement.spacedBy(8.dp)) {
                row.forEach { (date, clock) -> DayTile(date, clock, date == today, Modifier.weight(1f).clickable { open(date) }) }
                repeat(4 - row.size) { Spacer(Modifier.weight(1f)) }
            }
        }
        WeekChart(clocks)
        WeekTotals(PeriodSummary(clocks))
    }
}

/** One day: name, small clock, weather word, produced and used kWh. */
@Composable
private fun DayTile(date: LocalDate, clock: ClockDay?, isToday: Boolean, modifier: Modifier) {
    val shape = RoundedCornerShape(12.dp)
    val outline = if (isToday) Modifier.border(1.dp, Palette.text.copy(alpha = 0.8f), shape) else Modifier
    Surface(modifier.then(outline), shape = shape, color = MaterialTheme.colorScheme.surfaceContainerHigh) {
        Column(Modifier.padding(8.dp), verticalArrangement = Arrangement.spacedBy(4.dp)) {
            Small(date.format(DateTimeFormatter.ofPattern("EEE d")), Palette.muted)
            if (clock != null) ClockView(clock, null, compact = true) else Box(Modifier.fillMaxWidth().aspectRatio(1f))
            if (clock?.hasData == true) {
                Small(PanelText.conditions(clock.daylightCloud, null).ifEmpty { "-" }, Palette.muted)
                Small("${kwh(clock.totals.producedKwh)} kWh", Palette.faces.getValue("South"))
                Small("${kwh(clock.totals.usedKwh)} kWh", Palette.usage)
            } else {
                Small("-", Palette.muted)
            }
        }
    }
}

@Composable
private fun Small(text: String, color: Color) =
    Text(text, style = MaterialTheme.typography.labelSmall, color = color, maxLines = 1, overflow = TextOverflow.Ellipsis)

/** Each day's solar stacked by face beside its usage, on one kWh scale. */
@Composable
private fun WeekChart(clocks: List<Pair<LocalDate, ClockDay?>>) {
    val measurer = rememberTextMeasurer()
    val label = TextStyle(fontSize = 11.sp, color = Palette.muted, fontFamily = Typeface.inter, fontFeatureSettings = Typeface.TABULAR)
    val logged = clocks.map { (date, clock) -> date to clock?.takeIf { it.hasData } }
    val max = logged.maxOfOrNull { (_, c) -> c?.let { maxOf(it.totals.producedKwh, it.totals.usedKwh) } ?: 0.0 } ?: 0.0
    val top = ChartMath.top(maxOf(max, 1.0))
    val step = ChartMath.step(top)
    Card {
        Muted("kWh per day")
        Canvas(Modifier.fillMaxWidth().height(220.dp)) {
            val left = 32.dp.toPx()
            val bottom = size.height - 18.dp.toPx()
            fun y(kwh: Double) = bottom - (bottom * kwh / top).toFloat()
            for (tick in ChartMath.ticks(top)) {
                drawLine(Palette.muted.copy(alpha = 0.25f), Offset(left, y(tick)), Offset(size.width, y(tick)), 1.dp.toPx())
                val text = measurer.measure(ChartMath.label(tick, step, top), label)
                drawText(text, topLeft = Offset(0f, y(tick) - text.size.height / 2))
            }
            val slot = (size.width - left) / logged.size
            val bar = slot * 0.3f
            logged.forEachIndexed { i, (date, clock) ->
                val x = left + slot * i + slot * 0.15f
                if (clock != null) {
                    // Solar: the meter's total, South from the axis, then West, then North on top.
                    var base = 0.0
                    for ((face, kWh) in ClockDay.FACES.zip(clock.totals.meterSplit)) {
                        drawRect(Palette.faces.getValue(face), Offset(x, y(base + kWh)), Size(bar, y(base) - y(base + kWh)))
                        base += kWh
                    }
                    val used = clock.totals.usedKwh
                    drawRect(Palette.usage, Offset(x + bar + 2.dp.toPx(), y(used)), Size(bar, bottom - y(used)))
                }
                val name = measurer.measure(date.format(DateTimeFormatter.ofPattern("EEE")), label)
                drawText(name, topLeft = Offset(left + slot * i + (slot - name.size.width) / 2, bottom + 4.dp.toPx()))
            }
        }
        Row(horizontalArrangement = Arrangement.spacedBy(12.dp)) {
            ClockDay.FACES.forEach { Key(it, Palette.faces.getValue(it), null) }
            Key("Used", Palette.usage, null)
        }
    }
}

@Composable
private fun WeekTotals(summary: PeriodSummary) {
    Column(verticalArrangement = Arrangement.spacedBy(8.dp)) {
        Row(horizontalArrangement = Arrangement.spacedBy(8.dp)) {
            Stat("Produced", Palette.faces.getValue("South"), kwh(summary.producedKwh), "kWh")
            Stat("Used", Palette.usage, kwh(summary.usedKwh), "kWh")
        }
        Row(horizontalArrangement = Arrangement.spacedBy(8.dp)) {
            Stat("Self-use", Palette.text, summary.selfUsePct?.let { "%.0f".format(it) } ?: "-", "%")
            val best = summary.best
            if (best == null) {
                Stat("Best day", Palette.muted, "-", "")
            } else {
                val (date, clock) = best
                val note = listOf("${kwh(clock.totals.producedKwh)} kWh", PanelText.conditions(clock.daylightCloud, null))
                    .filter { it.isNotEmpty() }.joinToString(" · ")
                Stat("Best day", Palette.muted, date.format(DateTimeFormatter.ofPattern("EEE")), "", note = note)
            }
        }
    }
}
