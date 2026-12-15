import SwiftUI
import Testing
@testable import Solar

/// The bundled fonts load: the tests run inside the app, so this checks the
/// Info.plist registration on each platform.
struct FontTests {
    @Test func bundledFontsAreRegistered() {
        #if os(macOS)
        let families = NSFontManager.shared.availableFontFamilies
        #else
        let families = UIFont.familyNames
        #endif
        #expect(families.contains("Space Grotesk"))
        #expect(families.contains("Inter"))
    }
}
