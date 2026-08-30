import SwiftUI
#if canImport(UIKit)
import UIKit
#elseif canImport(AppKit)
import AppKit
#endif

/// The design tokens, ported from `src/styles/tokens.css`.
///
/// Two rules from the handoff carry the whole look and are easy to lose:
/// **no borders and no shadows anywhere** — separation is by fill colour only —
/// and **the two module accents are never mixed inside one screen**. Orange is
/// Body, blue is Face, and a screen outside either module inherits Body.
///
/// The accent set is an environment value rather than a global, so one
/// component tree serves both modules: a component reads `theme.accent` and the
/// screen decides which module it belongs to.
enum Tokens {
    // Surface
#if canImport(UIKit)
    static let bg = Color(uiColor: .systemBackground)
    static let ink = Color(uiColor: .label)
    static let surface = Color(uiColor: .secondarySystemBackground)
    static let surfaceRaised = Color(uiColor: .tertiarySystemBackground)
    static let hairline = Color(uiColor: .separator)

    // Text
    // These functional text colours all clear WCAG AA for normal text on the
    // surfaces where they are used. Keep lighter greys for decoration only.
    static let textMuted = Color(uiColor: .secondaryLabel)
    static let textMuted2 = Color(uiColor: .secondaryLabel)
    static let textFaint = Color(uiColor: .tertiaryLabel)
    static let tabInactive = Color(uiColor: .tertiaryLabel)
#elseif canImport(AppKit)
    static let bg = Color(nsColor: .windowBackgroundColor)
    static let ink = Color(nsColor: .labelColor)
    static let surface = Color(nsColor: .controlBackgroundColor)
    static let surfaceRaised = Color(nsColor: .textBackgroundColor)
    static let hairline = Color(nsColor: .separatorColor)

    // macOS equivalents keep the host-side SwiftUI check meaningful while the
    // shipped iOS app continues to use UIKit's dynamic semantic colours above.
    static let textMuted = Color(nsColor: .secondaryLabelColor)
    static let textMuted2 = Color(nsColor: .secondaryLabelColor)
    static let textFaint = Color(nsColor: .tertiaryLabelColor)
    static let tabInactive = Color(nsColor: .tertiaryLabelColor)
#endif

    // A deliberate high-contrast surface for camera-adjacent and editorial
    // moments. Unlike `ink`, this remains dark in both appearances.
    static let contrastSurface = Color(light: 0x1C1C1E, dark: 0x2C2C2E)
    static let onInk = Color(hex: 0xF2F2F7)

    // Status
    static let warn = Color(hex: 0xFFD84C)
    static let cameraBg = Color(hex: 0x1C1C1E)
    static let cameraChip = Color(hex: 0x2A2A2E)

    // Shape. Halved from the original scale in 2026-08; the handoff's radii
    // read as softer than the type, and the display face is tight and heavy.
    static let rHero: CGFloat = 14
    static let rCard: CGFloat = 13
    static let rCardSm: CGFloat = 11
    static let rTile: CGFloat = 12
    static let rRow: CGFloat = 9
    static let rPill: CGFloat = 99
    static let rThumb: CGFloat = 4

    // Layout
    static let screenPad: CGFloat = 18
    static let readableMaxWidth: CGFloat = 680
    static let actionMaxWidth: CGFloat = 320
}

/// Which module a screen belongs to. Drives the accent, nothing else.
enum Module {
    case body, face

    var accent: AccentSet {
        switch self {
        case .body:
            return AccentSet(
                accent: Color(light: 0xFF5A3D, dark: 0xFF7A66),
                tint: Color(light: 0xFFE7E1, dark: 0x3B211D),
                deep: Color(light: 0xC4402A, dark: 0xFF9A87),
                light: Color(light: 0xFF8C74, dark: 0xFFB2A2),
                track: Color(light: 0xFF5A3D, dark: 0xFF7A66).opacity(0.22),
                onTint: Color(light: 0xC4402A, dark: 0xFF9A87)
            )
        case .face:
            return AccentSet(
                accent: Color(light: 0x2D5BFF, dark: 0x7894FF),
                tint: Color(light: 0xE4EAFF, dark: 0x1C274A),
                deep: Color(light: 0x2D5BFF, dark: 0x9AADFF),
                light: Color(light: 0xC8D5FF, dark: 0xB6C4FF),
                track: Color(light: 0x2D5BFF, dark: 0x7894FF).opacity(0.20),
                onTint: Color(light: 0x2D5BFF, dark: 0x9AADFF)
            )
        }
    }
}

struct AccentSet {
    let accent: Color
    let tint: Color
    let deep: Color
    let light: Color
    let track: Color
    let onTint: Color
}

private struct AccentKey: EnvironmentKey {
    // Screens outside a module inherit Body rather than rendering with an
    // undefined colour, matching the CSS `:root` default.
    static let defaultValue = Module.body.accent
}

extension EnvironmentValues {
    var accent: AccentSet {
        get { self[AccentKey.self] }
        set { self[AccentKey.self] = newValue }
    }
}

extension View {
    /// Marks a subtree as belonging to a module. Every accent below reads from
    /// it, so a screen never hard-codes orange or blue.
    func module(_ module: Module) -> some View {
        environment(\.accent, module.accent)
    }
}

// MARK: - Type

/// The two families the design uses, with an honest fallback.
///
/// `public/fonts/` in the web app ships woff2, which iOS cannot load, so the
/// TTFs are not bundled yet. Rather than hard-code the custom name and get a
/// silent system substitution at the wrong weight, this checks whether the face
/// is actually registered and falls back to the system font at the matching
/// weight and a display-appropriate design. Dropping the TTFs into the bundle
/// and adding `UIAppFonts` makes every call site pick them up with no code
/// change.
enum AxisFont {
    static let displayFamily = "BricolageGrotesque-ExtraBold"
    static let textFamily = "InstrumentSans-Regular"

#if canImport(UIKit)
    private static let hasDisplay = UIFont(name: displayFamily, size: 12) != nil
    private static let hasText = UIFont(name: textFamily, size: 12) != nil
#elseif canImport(AppKit)
    private static let hasDisplay = NSFont(name: displayFamily, size: 12) != nil
    private static let hasText = NSFont(name: textFamily, size: 12) != nil
#else
    private static let hasDisplay = false
    private static let hasText = false
#endif

    /// Bricolage Grotesque in the design; tight, heavy, for headings.
    static func display(_ size: CGFloat, _ weight: Font.Weight = .heavy) -> Font {
        let style = displayStyle(for: size)
        return hasDisplay
            ? .custom(displayFamily, size: size, relativeTo: style)
            : .system(style, design: .default, weight: weight)
    }

    /// Instrument Sans in the design; everything that is not a heading.
    static func text(_ size: CGFloat, _ weight: Font.Weight = .regular) -> Font {
        let style = textStyle(for: size)
        return hasText
            ? .custom(textFace(for: weight), size: size, relativeTo: style)
            : .system(style, design: .default, weight: weight)
    }

    private static func displayStyle(for size: CGFloat) -> Font.TextStyle {
        switch size {
        case 34...: return .largeTitle
        case 28...: return .title
        case 22...: return .title2
        case 20...: return .title3
        case 17...: return .headline
        default: return .subheadline
        }
    }

    private static func textStyle(for size: CGFloat) -> Font.TextStyle {
        switch size {
        case 20...: return .title3
        case 17...: return .body
        case 15...: return .callout
        case 13...: return .footnote
        default: return .caption
        }
    }

    private static func textFace(for weight: Font.Weight) -> String {
        if weight == .bold || weight == .heavy || weight == .black {
            return "InstrumentSans-Bold"
        }
        if weight == .semibold {
            return "InstrumentSans-SemiBold"
        }
        if weight == .medium {
            return "InstrumentSans-Medium"
        }
        return textFamily
    }

    /// True when the real faces are present, so a diagnostic can say so rather
    /// than the difference being invisible.
    static var bundled: Bool { hasDisplay && hasText }
}

extension Color {
    init(hex: UInt32) {
        self.init(
            .sRGB,
            red: Double((hex >> 16) & 0xFF) / 255,
            green: Double((hex >> 8) & 0xFF) / 255,
            blue: Double(hex & 0xFF) / 255,
            opacity: 1
        )
    }

    /// A trait-aware colour for brand accents that need tuned light and dark
    /// variants instead of a system semantic equivalent.
    init(light: UInt32, dark: UInt32) {
#if canImport(UIKit)
        self.init(uiColor: UIColor { traits in
            UIColor(axisHex: traits.userInterfaceStyle == .dark ? dark : light)
        })
#elseif canImport(AppKit)
        self.init(nsColor: NSColor(name: nil) { appearance in
            let isDark = appearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua
            return NSColor(axisHex: isDark ? dark : light)
        })
#else
        self.init(hex: light)
#endif
    }
}

#if canImport(UIKit)
private extension UIColor {
    convenience init(axisHex: UInt32) {
        self.init(
            red: CGFloat((axisHex >> 16) & 0xFF) / 255,
            green: CGFloat((axisHex >> 8) & 0xFF) / 255,
            blue: CGFloat(axisHex & 0xFF) / 255,
            alpha: 1
        )
    }
}
#elseif canImport(AppKit)
private extension NSColor {
    convenience init(axisHex: UInt32) {
        self.init(
            calibratedRed: CGFloat((axisHex >> 16) & 0xFF) / 255,
            green: CGFloat((axisHex >> 8) & 0xFF) / 255,
            blue: CGFloat(axisHex & 0xFF) / 255,
            alpha: 1
        )
    }
}
#endif
