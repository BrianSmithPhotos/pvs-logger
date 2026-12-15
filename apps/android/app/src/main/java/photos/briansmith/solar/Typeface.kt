package photos.briansmith.solar

import androidx.compose.material3.Typography
import androidx.compose.ui.text.TextStyle
import androidx.compose.ui.text.font.Font
import androidx.compose.ui.text.font.FontFamily
import androidx.compose.ui.text.font.FontVariation
import androidx.compose.ui.text.font.FontWeight

/**
 * The design's two typefaces, bundled in res/font (SIL OFL, licences in assets):
 * Space Grotesk for headings and big numbers, Inter for everything else.
 * Both are variable fonts, so each weight sets the font's weight axis.
 */
object Typeface {
    /** Space Grotesk Medium, the design's weight 500 (the font's own default is Light). */
    val grotesk = FontFamily(variable(R.font.space_grotesk, FontWeight.Medium))

    val inter = FontFamily(
        variable(R.font.inter, FontWeight.Normal),
        variable(R.font.inter, FontWeight.Medium),
        variable(R.font.inter, FontWeight.SemiBold),
    )

    /** Tabular figures, so numbers keep their width as they change. */
    const val TABULAR = "tnum"

    private fun variable(resource: Int, weight: FontWeight) =
        Font(resource, weight, variationSettings = FontVariation.Settings(FontVariation.weight(weight.weight)))
}

/** Material type scale in the design's fonts: Grotesk for display, headline and title; Inter below. */
fun solarTypography(): Typography {
    val base = Typography()
    fun TextStyle.grotesk() = copy(fontFamily = Typeface.grotesk, fontWeight = FontWeight.Medium, fontFeatureSettings = Typeface.TABULAR)
    fun TextStyle.inter() = copy(fontFamily = Typeface.inter, fontFeatureSettings = Typeface.TABULAR)
    return base.copy(
        displayLarge = base.displayLarge.grotesk(), displayMedium = base.displayMedium.grotesk(),
        displaySmall = base.displaySmall.grotesk(), headlineLarge = base.headlineLarge.grotesk(),
        headlineMedium = base.headlineMedium.grotesk(), headlineSmall = base.headlineSmall.grotesk(),
        titleLarge = base.titleLarge.grotesk(), titleMedium = base.titleMedium.grotesk(),
        titleSmall = base.titleSmall.grotesk(),
        bodyLarge = base.bodyLarge.inter(), bodyMedium = base.bodyMedium.inter(), bodySmall = base.bodySmall.inter(),
        labelLarge = base.labelLarge.inter(), labelMedium = base.labelMedium.inter(), labelSmall = base.labelSmall.inter(),
    )
}
