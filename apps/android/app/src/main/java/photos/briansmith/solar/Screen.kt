package photos.briansmith.solar

import androidx.compose.foundation.gestures.detectHorizontalDragGestures
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.PaddingValues
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.text.KeyboardOptions
import androidx.compose.foundation.verticalScroll
import androidx.compose.material3.AlertDialog
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.OutlinedTextField
import androidx.compose.material3.SegmentedButton
import androidx.compose.material3.SegmentedButtonDefaults
import androidx.compose.material3.SingleChoiceSegmentedButtonRow
import androidx.compose.material3.Text
import androidx.compose.material3.TextButton
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.saveable.rememberSaveable
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.input.pointer.pointerInput
import androidx.compose.ui.text.input.KeyboardCapitalization
import androidx.compose.ui.text.input.KeyboardType
import androidx.compose.ui.unit.dp
import java.time.LocalDate

enum class Tab { Day, Week, Month }

@Composable
fun SolarScreen(model: SolarModel, padding: PaddingValues, onServerSaved: () -> Unit) {
    var tab by rememberSaveable { mutableStateOf(Tab.Day) }
    // The past day the Day screen shows; null is today (see Period.step).
    var pastDay by rememberSaveable { mutableStateOf<LocalDate?>(null) }
    val open = { date: LocalDate -> pastDay = Period.step(date, 0, LocalDate.now()); tab = Tab.Day }
    Column(
        Modifier.padding(padding).verticalScroll(rememberScrollState()).padding(16.dp),
        verticalArrangement = Arrangement.spacedBy(20.dp),
    ) {
        Header(model, onServerSaved)
        // Picking Day, even when it is already picked, always shows today.
        Tabs(tab) { if (it == Tab.Day) pastDay = null; tab = it }
        model.error?.let { Text("${model.server}: $it", color = MaterialTheme.colorScheme.error) }
        when (tab) {
            Tab.Day -> DayScreen(model, pastDay) { pastDay = Period.step(pastDay, it, LocalDate.now()) }
            Tab.Week -> WeekScreen(model, open)
            Tab.Month -> MonthScreen(model, open)
        }
    }
}

@Composable
private fun Tabs(selected: Tab, onSelect: (Tab) -> Unit) {
    SingleChoiceSegmentedButtonRow(Modifier.fillMaxWidth()) {
        Tab.entries.forEachIndexed { i, tab ->
            SegmentedButton(selected == tab, { onSelect(tab) }, SegmentedButtonDefaults.itemShape(i, Tab.entries.size)) {
                Text(tab.name)
            }
        }
    }
}

@Composable
private fun DayScreen(model: SolarModel, pastDay: LocalDate?, onStep: (Int) -> Unit) {
    val date = pastDay ?: LocalDate.now()
    val isToday = pastDay == null
    LaunchedEffect(pastDay) { pastDay?.let { model.loadDay(it) } }
    // Horizontal drags only, so the page still scrolls; the charts zoom by tapping, so nothing else wants them.
    val swipe = Modifier.pointerInput(Unit) {
        var dx = 0f
        detectHorizontalDragGestures(onDragStart = { dx = 0f }, onDragEnd = {
            Period.swipeDays(dx, 80.dp.toPx()).takeIf { it != 0 }?.let(onStep)
        }) { _, amount -> dx += amount }
    }
    Column(swipe, verticalArrangement = Arrangement.spacedBy(20.dp)) {
        model.clockOn(date)?.let { clock ->
            Row(verticalAlignment = Alignment.CenterVertically) {
                Box(Modifier.weight(1f)) { DayHeader(clock) }
                TextButton(onClick = { onStep(-1) }) { Text("‹", style = MaterialTheme.typography.headlineMedium) }
                TextButton(onClick = { onStep(1) }, enabled = !isToday) { Text("›", style = MaterialTheme.typography.headlineMedium) }
            }
            // Live readings belong to today only.
            ClockView(clock, if (isToday) model.latest?.system?.netP else null)
            DayCards(clock, if (isToday) model.latest?.weather else null, model.today?.panelCounts.orEmpty(), isToday)
        }
        model.dayOn(date)?.let { day ->
            // One zoom for all three charts, fresh for each day; rememberSaveable keeps it across rotation.
            var zoom by rememberSaveable(date.toString()) { mutableStateOf(if (isToday) ChartZoom.SIX_TO_NOW else ChartZoom.FULL) }
            PowerChart(day.system, zoom) { zoom = zoom.next(isToday) }
            FaceStackChart(day.faceTotals, zoom) { zoom = zoom.next(isToday) }
            FaceChart(day.faceCurves, day.panelCounts, zoom) { zoom = zoom.next(isToday) }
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
