package photos.briansmith.solar

import org.junit.Assert.assertEquals
import org.junit.Test

class TemperatureTest {
    @Test fun showsCelsiusAndRoundedFahrenheit() {
        assertEquals("14.2 °C / 58 °F", celsiusAndFahrenheit(14.2))   // 57.56 rounds up
        assertEquals("-40.0 °C / -40 °F", celsiusAndFahrenheit(-40.0)) // the scales meet
        assertEquals("0.0 °C / 32 °F", celsiusAndFahrenheit(0.0))
    }
}
