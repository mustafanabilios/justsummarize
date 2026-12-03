import SwiftUI
import UIKit

/// The palette, built from two brand colours: Warm White `#F9F4F2` for the page and
/// Bright Blue `#0061EF` for action. Everything else is a step between them: a deep navy
/// ink, pale and deep blues, and a warm amber kept for the Golden Line.
/// Text pairs meet 4.5:1 in both appearances.
public enum Theme {
    // MARK: Surfaces

    /// The page.
    public static let background = dynamic(light: 0xF9F4F2, dark: 0x0A1024)
    /// Cards, fields and sheets that sit on the page.
    public static let surface = dynamic(light: 0xFFFFFF, dark: 0x141C35)
    /// Quiet fills inside a card: unselected chips, placeholders, tags.
    public static let surfaceMuted = dynamic(light: 0xF2EBE7, dark: 0x1F2947)
    /// Hairlines around surfaces.
    public static let line = dynamic(light: 0xEBE1DC, dark: 0x29345A)

    // MARK: Text

    public static let ink = dynamic(light: 0x0E1A38, dark: 0xF9F4F2)
    public static let inkSecondary = dynamic(light: 0x565E77, dark: 0xAAB4D2)

    // MARK: Blue

    /// Blue for text and icons. Defined in `Shared/Resources/Colors.xcassets`, which both
    /// the app and the extension include.
    public static let accent = Color("AccentColor", bundle: .main)
    /// Blue for filled surfaces that carry white text.
    public static let accentFill = dynamic(light: 0x0061EF, dark: 0x1A6BEF)
    /// The far end of blue gradients.
    public static let accentDeep = dynamic(light: 0x0047B8, dark: 0x0B47B0)
    /// A pale blue wash behind icons and selections.
    public static let accentSoft = dynamic(light: 0xE4EEFE, dark: 0x1B2C58)
    /// Text on top of a filled blue surface.
    public static let onAccent = Color.white

    // MARK: Support

    /// Amber for the Golden Line and highlights, safe as text.
    public static let gold = dynamic(light: 0x8F4E00, dark: 0xFFC56B)
    public static let goldFill = dynamic(light: 0xFFB547, dark: 0xFFC56B)
    public static let goldSoft = dynamic(light: 0xFFEFD6, dark: 0x352B20)
    /// A pale sky blue, for marks on blue surfaces.
    public static let sky = dynamic(light: 0x9CC2FF, dark: 0x9CC2FF)
    /// The darkest corner of the processing scene, in both appearances.
    public static let sceneNight = dynamic(light: 0x0A2A6B, dark: 0x0A1024)
    /// The light behind the answer.
    public static let sceneGlow = dynamic(light: 0x2A7FFF, dark: 0x1E62D6)
    /// Navy for symbols on amber and sky.
    public static let navy = dynamic(light: 0x14224A, dark: 0x0E1A38)
    public static let danger = dynamic(light: 0xC4342B, dark: 0xFF8B82)
    public static let favorite = dynamic(light: 0xD6336C, dark: 0xFF7DA6)
    public static let shadow = dynamic(light: 0x3A2A55, dark: 0x000000, lightAlpha: 0.09, darkAlpha: 0.35)

    /// The signature surface: Bright Blue falling into deep blue.
    public static let hero = LinearGradient(colors: [accentFill, accentDeep], startPoint: .topLeading, endPoint: .bottomTrailing)

    // MARK: Metrics

    public static let radius: CGFloat = 24
    public static let spacing: CGFloat = 16

    // MARK: UIKit

    /// Navigation titles are drawn by UIKit, so they get the ink and the rounded face here.
    @MainActor
    public static func applyNavigationAppearance() {
        let ink = uiColor(light: 0x0E1A38, dark: 0xF9F4F2)
        func rounded(_ style: UIFont.TextStyle, size: CGFloat, weight: UIFont.Weight) -> UIFont {
            let base = UIFont.systemFont(ofSize: size, weight: weight)
            let font = base.fontDescriptor.withDesign(.rounded).map { UIFont(descriptor: $0, size: size) } ?? base
            return UIFontMetrics(forTextStyle: style).scaledFont(for: font)
        }
        let bar = UINavigationBar.appearance()
        bar.largeTitleTextAttributes = [.foregroundColor: ink, .font: rounded(.largeTitle, size: 34, weight: .heavy)]
        bar.titleTextAttributes = [.foregroundColor: ink, .font: rounded(.headline, size: 17, weight: .bold)]
    }

    private static func dynamic(light: UInt32, dark: UInt32, lightAlpha: CGFloat = 1, darkAlpha: CGFloat = 1) -> Color {
        Color(uiColor: uiColor(light: light, dark: dark, lightAlpha: lightAlpha, darkAlpha: darkAlpha))
    }

    private static func uiColor(light: UInt32, dark: UInt32, lightAlpha: CGFloat = 1, darkAlpha: CGFloat = 1) -> UIColor {
        UIColor { traits in
            let isDark = traits.userInterfaceStyle == .dark
            let hex = isDark ? dark : light
            return UIColor(red: CGFloat((hex >> 16) & 0xFF) / 255, green: CGFloat((hex >> 8) & 0xFF) / 255,
                           blue: CGFloat(hex & 0xFF) / 255, alpha: isDark ? darkAlpha : lightAlpha)
        }
    }
}

extension WorthVerdict {
    public var tint: Color {
        switch self {
        case .skip: Theme.inkSecondary
        case .skim: Theme.gold
        case .read: Theme.accent
        }
    }
}
