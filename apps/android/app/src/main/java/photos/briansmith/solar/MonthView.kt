package photos.briansmith.solar

import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.aspectRatio
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.ui.Alignment
import androidx.compose.foundation.clickable
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.drawBehind
import androidx.compose.ui.geometry.CornerRadius
import androidx.compose.ui.graphics.PathEffect
import androidx.compose.ui.graphics.drawscope.Stroke
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.unit.dp
import java.time.LocalDate
import java.time.format.DateTimeFormatter

/** The month so far: a calendar of small day clocks, days to come dashed, and the month's totals. */
@Composable
fun MonthScreen(model: SolarModel, open: (LocalDate) -> Unit) {
    val today = LocalDate.now()
    val grid = Period.monthGrid(today)
    val past = grid.filterNotNull().filter { it <= today }
    LaunchedEffect(today) { model.loadPast(past) }
    Column(verticalArrangement = Arrangement.spacedBy(16.dp)) {
        Column {
            Muted("Month to date")
            Text(today.format(DateTimeFormatter.ofPattern("MMMM yyyy")), style = MaterialTheme.typography.headlineLarge, color = Palette.text)
        }
        Column(verticalArrangement = Arrangement.spacedBy(4.dp)) {
            Row {
                Period.weekdayHeadings().forEach {
                    Text(it, Modifier.weight(1f), style = MaterialTheme.typography.labelSmall, color = Palette.muted, textAlign = TextAlign.Center)
                }
            }
            grid.chunked(7).forEach { week ->
                Row(horizontalArrangement = Arrangement.spacedBy(4.dp)) {
                    week.forEach { date ->
                        if (date == null) Spacer(Modifier.weight(1f))
                        // Days to come have nothing to show, so only past days and today open.
                        else MonthTile(date, model.clockOn(date), today, Modifier.weight(1f).clickable(enabled = date <= today) { open(date) })
                    }
                    repeat(7 - week.size) { Spacer(Modifier.weight(1f)) }
                }
            }
        }
        MonthTotals(PeriodSummary(past.map { it to model.clockOn(it) }))
    }
}

/** One day of the month: its number and small clock, or a dashed box if still to come. */
@Composable
private fun MonthTile(date: LocalDate, clock: ClockDay?, today: LocalDate, modifier: Modifier) {
    val shape = RoundedCornerShape(8.dp)
    val number = @Composable {
        Text("${date.dayOfMonth}", Modifier.padding(3.dp), style = MaterialTheme.typography.labelSmall, color = Palette.muted)
    }
    when {
        date > today -> Box(
            modifier.aspectRatio(1f).drawBehind {
                drawRoundRect(Palette.muted.copy(alpha = 0.4f), cornerRadius = CornerRadius(8.dp.toPx()),
                    style = Stroke(1.dp.toPx(), pathEffect = PathEffect.dashPathEffect(floatArrayOf(4.dp.toPx(), 3.dp.toPx()))))
            },
            contentAlignment = Alignment.Center,
        ) { number() }
        else -> Box(
            modifier.aspectRatio(1f).background(Palette.text.copy(alpha = 0.06f), shape)
                .then(if (date == today) Modifier.border(1.dp, Palette.text.copy(alpha = 0.8f), shape) else Modifier),
        ) {
            clock?.let { ClockView(it, null, Modifier.padding(7.dp), compact = true) }
            number()
        }
    }
}

@Composable
private fun MonthTotals(summary: PeriodSummary) {
    val kwh = { v: Double -> "%.0f".format(v) }
    Column(verticalArrangement = Arrangement.spacedBy(8.dp)) {
        Row(horizontalArrangement = Arrangement.spacedBy(8.dp)) {
            Stat("Produced", Palette.faces.getValue("South"), kwh(summary.producedKwh), "kWh")
            Stat("Used", Palette.usage, kwh(summary.usedKwh), "kWh")
        }
        Row {
            Stat("Net from grid", Palette.muted, kwh(summary.netFromGridKwh), "kWh",
                note = "Imported less exported; negative is a net export")
        }
    }
}
