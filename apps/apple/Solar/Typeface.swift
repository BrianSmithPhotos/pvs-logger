import SwiftUI

/// The design's two typefaces, bundled in Solar/Fonts: Space Grotesk for headings
/// and big numbers, Inter for everything else. Both use tabular figures, so
/// numbers keep their width as they change.
extension Font {
    /// Space Grotesk Medium (the design's weight 500) at a text style's size.
    static func grotesk(_ style: TextStyle) -> Font {
        .custom("Space Grotesk", size: Typeface.size(of: style), relativeTo: style).weight(.medium).monospacedDigit()
    }

    /// Space Grotesk Medium at a fixed size, for the clock, which scales its own text.
    static func grotesk(size: CGFloat) -> Font {
        .custom("Space Grotesk", fixedSize: size).weight(.medium).monospacedDigit()
    }

    /// Inter at a text style's size.
    static func inter(_ style: TextStyle) -> Font {
        .custom("Inter", size: Typeface.size(of: style), relativeTo: style).monospacedDigit()
    }

    /// Inter at a fixed size, for the clock.
    static func inter(size: CGFloat) -> Font {
        .custom("Inter", fixedSize: size).monospacedDigit()
    }
}

enum Typeface {
    /// The platform's own size for a text style (smaller on the Mac than the iPad),
    /// so the custom fonts sit where the system fonts did. On the iPad this is the
    /// size at the standard text setting: `relativeTo:` then scales it with Dynamic
    /// Type, so starting from the user's setting would scale it twice.
    static func size(of style: Font.TextStyle) -> CGFloat {
        #if os(macOS)
        NSFont.preferredFont(forTextStyle: platformStyle(style)).pointSize
        #else
        UIFont.preferredFont(forTextStyle: platformStyle(style),
                             compatibleWith: UITraitCollection(preferredContentSizeCategory: .large)).pointSize
        #endif
    }

    #if os(macOS)
    private typealias PlatformStyle = NSFont.TextStyle
    #else
    private typealias PlatformStyle = UIFont.TextStyle
    #endif

    private static func platformStyle(_ style: Font.TextStyle) -> PlatformStyle {
        switch style {
        case .largeTitle: .largeTitle
        case .title: .title1
        case .title2: .title2
        case .title3: .title3
        case .headline: .headline
        case .subheadline: .subheadline
        case .callout: .callout
        case .footnote: .footnote
        case .caption: .caption1
        case .caption2: .caption2
        default: .body
        }
    }
}
