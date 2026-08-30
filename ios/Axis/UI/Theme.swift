import SwiftUI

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
    static let bg = Color(hex: 0xFFFFFF)
    static let ink = Color(hex: 0x1C1C1E)
    static let surface = Color(hex: 0xF2F2F7)
    static let hairline = Color(hex: 0xECECF1)

    // Text
    // These functional text colours all clear WCAG AA for normal text on the
    // surfaces where they are used. Keep lighter greys for decoration only.
    static let textMuted = Color(hex: 0x686870)
    static let textMuted2 = Color(hex: 0x54545C)
    static let textFaint = Color(hex: 0x75757D)
    static let tabInactive = Color(hex: 0xC4C4CC)
    static let onInk = Color(hex: 0xE8E8EA)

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
                accent: Color(hex: 0xFF5A3D),
                tint: Color(hex: 0xFFE7E1),
                deep: Color(hex: 0xC4402A),
                light: Color(hex: 0xFF8C74),
                track: Color(hex: 0xFF5A3D).opacity(0.22),
                onTint: Color(hex: 0xC4402A)
            )
        case .face:
            return AccentSet(
                accent: Color(hex: 0x2D5BFF),
                tint: Color(hex: 0xE4EAFF),
                deep: Color(hex: 0x2D5BFF),
                light: Color(hex: 0xC8D5FF),
                track: Color(hex: 0x2D5BFF).opacity(0.20),
                onTint: Color(hex: 0x2D5BFF)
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

    private static let hasDisplay = UIFont(name: displayFamily, size: 12) != nil
    private static let hasText = UIFont(name: textFamily, size: 12) != nil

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
}
