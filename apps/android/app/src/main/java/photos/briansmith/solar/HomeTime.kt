package photos.briansmith.solar

import java.time.LocalDate
import java.time.ZoneId

/**
 * The house's time zone. The server's bars and weather are by the hour at the house, so
 * every time in the app uses this, not the phone's zone, which changes when travelling.
 */
val HOME_ZONE: ZoneId = ZoneId.of("America/Los_Angeles")

/** Today's date at the house. */
fun homeToday(): LocalDate = LocalDate.now(HOME_ZONE)
