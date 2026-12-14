package photos.briansmith.solar

import org.junit.Assert.assertEquals
import org.junit.Test

class ServerTest {
    @Test fun appendsApiPathToBaseUrl() {
        assertEquals("https://solar.tailnet.ts.net/api/latest", apiUrl("https://solar.tailnet.ts.net", "latest"))
        assertEquals("https://solar.tailnet.ts.net/api/latest", apiUrl("https://solar.tailnet.ts.net/", "latest"))
        assertEquals("http://Mac.local:8080/api/day/2026-12-13", apiUrl("http://Mac.local:8080", "day/2026-12-13"))
    }

    @Test fun labelIsFirstPartOfHostname() {
        assertEquals("solar", serverLabel("https://solar.tailnet.ts.net"))
        assertEquals("Mac", serverLabel("http://Mac.local:8080"))
        assertEquals("Set server", serverLabel(""))
    }
}
