package photos.briansmith.solar

import androidx.compose.foundation.Canvas
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.FlowRow
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.size
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.geometry.Rect
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.Path
import androidx.compose.ui.graphics.PathEffect
import androidx.compose.ui.graphics.drawscope.DrawScope
import androidx.compose.ui.graphics.drawscope.clipRect
import androidx.compose.ui.graphics.drawscope.Stroke
import androidx.compose.ui.text.TextMeasurer
import androidx.compose.ui.text.TextStyle
import androidx.compose.ui.text.drawText
import androidx.compose.ui.text.rememberTextMeasurer
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import java.time.Instant
import kotlin.math.max

// The clock's colours: solar in the South face's orange, home in the usage blue; one colour per roof face.
private val SolarColor = Palette.faces.getValue("South")
private val HomeColor = Palette.usage
private val FaceColors = Palette.faces
/** Inter with tabular figures, as the iPad's chart labels. */
private fun labelStyle(ink: Color) = TextStyle(fontSize = 11.sp, color = ink, fontFamily = Typeface.inter, fontFeatureSettings = Typeface.TABULAR)
/** Both charts keep this much room on the right, so their plot areas line up. */
private val RightAxis = 52.dp

/**
 * Power now (kW, left axis) with energy so far today (kWh, right axis, dashed).
 * Solar is a pale area under the home line so usage peaks stay visible.
 */
@Composable
fun PowerChart(rows: List<SystemRow>, zoom: ChartZoom, onTap: () -> Unit) {
    if (rows.size < 2) return
    val text = rememberTextMeasurer()
    val ink = MaterialTheme.colorScheme.onSurfaceVariant
    ChartCard("Power now (kW) and energy so far (kWh)", zoom, rows.first().timestamp) {
        Legend(listOf(
            Key("Solar kW", SolarColor, Mark.Area), Key("Home kW", HomeColor, Mark.Line),
            Key("Solar kWh", SolarColor, Mark.Dashed), Key("Home kWh", HomeColor, Mark.Dashed),
        ))
        Canvas(Modifier.fillMaxWidth().height(260.dp).clickable(onClickLabel = "Zoom", onClick = onTap)) {
            val maxKw = rows.maxOf { max(it.pvP, it.siteLoadP) }
            val (start, end) = zoom.window(ChartMath.day(rows.first().timestamp), Instant.now())
            val plot = Plot(plotArea(right = RightAxis.toPx()), start, end, ChartMath.top(maxKw))
            axes(plot, ChartMath.ticks(maxKw), { "$it kW" }, text, ink)

            // kWh shares the kW scale; the right labels divide the scale back out.
            val scale = ChartMath.kwhScale(rows)
            val kwhTicks = ChartMath.ticks(ChartMath.maxKwh(rows)).filter { it * scale <= plot.yTop }
            val kwhStep = ChartMath.step(ChartMath.maxKwh(rows))
            kwhTicks.forEach { kwh ->
                val m = text.measure("${ChartMath.label(kwh, kwhStep, ChartMath.top(ChartMath.maxKwh(rows)))} kWh", labelStyle(ink))
                drawText(m, topLeft = Offset(plot.area.right + 6, plot.y(kwh * scale) - m.size.height / 2))
            }

            clipRect(plot.area.left, plot.area.top, plot.area.right, plot.area.bottom) {
                area(rows.map { Offset(plot.x(it.timestamp), plot.y(it.pvP)) }, plot.area.bottom, SolarColor.copy(alpha = 0.35f))
                line(rows.map { Offset(plot.x(it.timestamp), plot.y(it.siteLoadP)) }, HomeColor)
                line(rows.map { Offset(plot.x(it.timestamp), plot.y(ChartMath.soFar(rows, it) { r -> r.pvEn } * scale)) },
                    SolarColor.copy(alpha = 0.7f), dashed = true)
                line(rows.map { Offset(plot.x(it.timestamp), plot.y(ChartMath.soFar(rows, it) { r -> r.siteLoadEn } * scale)) },
                    HomeColor.copy(alpha = 0.7f), dashed = true)
            }
        }
        // Proven on 2026-12-11: the grid meter posts a reading every 5 min, about 5 min late.
        Text("Grid totals come from the meter and can lag up to 10 minutes.",
            style = MaterialTheme.typography.labelSmall, color = Palette.muted)
    }
}

/** Solar from each roof face stacked, South at the bottom, so the top edge is the total. In kW, like the power chart. */
@Composable
fun FaceStackChart(totals: List<FacePoint>, zoom: ChartZoom, onTap: () -> Unit) {
    if (totals.size < 2) return
    val text = rememberTextMeasurer()
    val ink = MaterialTheme.colorScheme.onSurfaceVariant
    val bands = ChartMath.stack(totals, ClockDay.FACES)
    ChartCard("Solar by roof face (kW, all panels)", zoom, totals.first().timestamp) {
        Legend(ClockDay.FACES.map { Key(it, FaceColors.getValue(it), Mark.Area) })
        Canvas(Modifier.fillMaxWidth().height(200.dp).clickable(onClickLabel = "Zoom", onClick = onTap)) {
            val maxKw = bands.getValue(ClockDay.FACES.last()).maxOf { it.high } / 1000
            val (start, end) = zoom.window(ChartMath.day(totals.first().timestamp), Instant.now())
            val plot = Plot(plotArea(right = RightAxis.toPx()), start, end, ChartMath.top(maxKw))
            axes(plot, ChartMath.ticks(maxKw), { "$it kW" }, text, ink)
            clipRect(plot.area.left, plot.area.top, plot.area.right, plot.area.bottom) {
                bands.forEach { (face, faceBands) ->
                    band(faceBands.map { Offset(plot.x(it.timestamp), plot.y(it.high / 1000)) },
                        faceBands.map { Offset(plot.x(it.timestamp), plot.y(it.low / 1000)) }, FaceColors.getValue(face))
                }
            }
        }
    }
}

/** Average watts per panel for each roof face across the day. */
@Composable
fun FaceChart(points: List<FacePoint>, panelCounts: Map<String, Int>, zoom: ChartZoom, onTap: () -> Unit) {
    if (points.size < 2) return
    val text = rememberTextMeasurer()
    val ink = MaterialTheme.colorScheme.onSurfaceVariant
    val byFace = points.groupBy { it.face }
    ChartCard("Panels by roof face (W per panel)", zoom, points.first().timestamp) {
        // Same order as the Apple app: South, West, North, then any unmapped face.
        val order = FaceColors.keys.toList()
        Legend(byFace.keys.sortedBy { order.indexOf(it).takeIf { i -> i >= 0 } ?: order.size }
            .map { Key("$it (${panelCounts[it] ?: 0})", FaceColors[it] ?: ink, Mark.Line) })
        Canvas(Modifier.fillMaxWidth().height(200.dp).clickable(onClickLabel = "Zoom", onClick = onTap)) {
            val maxW = points.maxOf { it.watts }
            val (start, end) = zoom.window(ChartMath.day(points.first().timestamp), Instant.now())
            val plot = Plot(plotArea(right = RightAxis.toPx()), start, end, ChartMath.top(maxW))
            axes(plot, ChartMath.ticks(maxW), { "$it W" }, text, ink)
            clipRect(plot.area.left, plot.area.top, plot.area.right, plot.area.bottom) {
                byFace.forEach { (face, facePoints) ->
                    line(facePoints.map { Offset(plot.x(it.timestamp), plot.y(it.watts)) }, FaceColors[face] ?: ink)
                }
            }
        }
    }
}

/** Maps time to x and value to y within the plot rectangle. */
private class Plot(val area: Rect, val t0: Instant, val t1: Instant, val yTop: Double) {
    fun x(t: Instant): Float =
        area.left + area.width * (t.epochSecond - t0.epochSecond).toFloat() / max(1L, t1.epochSecond - t0.epochSecond)
    fun y(v: Double): Float = area.bottom - area.height * (v / yTop).toFloat()
}

/** Leaves room for value labels on the left and time labels below. */
private fun DrawScope.plotArea(right: Float) =
    Rect(left = 48.dp.toPx(), top = 8.dp.toPx(), right = size.width - right, bottom = size.height - 20.dp.toPx())

/** Horizontal grid lines with value labels, and local-time labels along the bottom. */
private fun DrawScope.axes(plot: Plot, ticks: List<Double>, unit: (String) -> String, text: TextMeasurer, ink: Color) {
    val style = labelStyle(ink)
    val step = ticks.getOrElse(1) { 1.0 }
    ticks.forEach { v ->
        val y = plot.y(v)
        drawLine(ink.copy(alpha = 0.25f), Offset(plot.area.left, y), Offset(plot.area.right, y), strokeWidth = 1f)
        val m = text.measure(unit(ChartMath.label(v, step, ticks.last())), style)
        drawText(m, topLeft = Offset(plot.area.left - m.size.width - 6, y - m.size.height / 2))
    }
    // Fewer ticks the more of the day is shown, as on the iPad; none at the right edge, where the label would hang off.
    val hours = (plot.t1.epochSecond - plot.t0.epochSecond) / 3600
    val every = when { hours >= 12 -> 3; hours >= 6 -> 2; else -> 1 }
    ChartMath.hourTicks(plot.t0, plot.t1, every = every).filter { it < plot.t1 }.forEach { t ->
        val m = text.measure(ChartMath.hourLabel(t), style)
        drawText(m, topLeft = Offset(plot.x(t) - m.size.width / 2, plot.area.bottom + 4))
    }
}

private fun path(points: List<Offset>) = Path().apply {
    points.forEachIndexed { i, p -> if (i == 0) moveTo(p.x, p.y) else lineTo(p.x, p.y) }
}

private fun DrawScope.line(points: List<Offset>, color: Color, dashed: Boolean = false) {
    val dash = if (dashed) PathEffect.dashPathEffect(floatArrayOf(5.dp.toPx(), 3.dp.toPx())) else null
    drawPath(path(points), color, style = Stroke(width = 2.dp.toPx(), pathEffect = dash))
}

/** Fills between the points and the bottom of the plot. */
private fun DrawScope.area(points: List<Offset>, bottom: Float, color: Color) {
    val shape = path(points).apply {
        lineTo(points.last().x, bottom)
        lineTo(points.first().x, bottom)
        close()
    }
    drawPath(shape, color)
}

/** Fills between two edges: along [top], then back along [bottom]. */
private fun DrawScope.band(top: List<Offset>, bottom: List<Offset>, color: Color) {
    drawPath(path(top + bottom.reversed()).apply { close() }, color)
}

@Composable
private fun ChartCard(title: String, zoom: ChartZoom, firstRow: Instant, content: @Composable () -> Unit) {
    val today = ChartZoom.covers(ChartMath.day(firstRow), Instant.now())
    Card {
        Text(title, style = MaterialTheme.typography.titleMedium, color = Palette.text)
        Text("${zoom.label(today)} · tap a chart to zoom", style = MaterialTheme.typography.labelSmall, color = Palette.muted)
        content()
    }
}

private enum class Mark { Area, Line, Dashed }

private data class Key(val name: String, val color: Color, val mark: Mark)

/** Each key draws a sample of its mark, so dashed kWh lines read differently from solid kW. */
@Composable
private fun Legend(keys: List<Key>) {
    FlowRow(horizontalArrangement = Arrangement.spacedBy(12.dp)) {
        keys.forEach { key ->
            Row(verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(4.dp)) {
                Canvas(Modifier.size(width = 20.dp, height = 10.dp)) {
                    val mid = Offset(0f, size.height / 2)
                    when (key.mark) {
                        Mark.Area -> drawRect(key.color.copy(alpha = 0.35f))
                        Mark.Line -> line(listOf(mid, mid.copy(x = size.width)), key.color)
                        Mark.Dashed -> line(listOf(mid, mid.copy(x = size.width)), key.color.copy(alpha = 0.7f), dashed = true)
                    }
                }
                Text(key.name, style = MaterialTheme.typography.labelSmall, color = Palette.text)
            }
        }
    }
}
