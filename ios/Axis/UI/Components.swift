import SwiftUI

/// The shared primitives, ported from `src/ui/components.tsx` and
/// `components.module.css`.
///
/// Every value here comes from the handoff's token table. No borders and no
/// shadows: where the web CSS separates by fill colour, so does this.

// MARK: - Cards

enum CardStyle {
    /// Grey fill, the default.
    case plain
    /// Solid accent, white text — one per screen at most.
    case accent
    /// Pale accent fill with deep accent text.
    case tint
    /// Near-black fill, white text.
    case ink
}

struct Card<Content: View>: View {
    var style: CardStyle = .plain
    var radius: CGFloat = Tokens.rCard
    @ViewBuilder var content: Content
    @Environment(\.accent) private var accent

    var body: some View {
        content
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.vertical, 16)
            .padding(.horizontal, 18)
            .foregroundStyle(foreground)
            .background(background, in: RoundedRectangle(cornerRadius: radius, style: .continuous))
    }

    private var background: Color {
        switch style {
        case .plain: return Tokens.surface
        case .accent: return accent.accent
        case .tint: return accent.tint
        case .ink: return Tokens.ink
        }
    }

    private var foreground: Color {
        switch style {
        case .plain: return Tokens.ink
        case .accent, .ink: return .white
        case .tint: return accent.onTint
        }
    }
}

// MARK: - Text

struct ScreenTitle: View {
    let text: String
    init(_ text: String) { self.text = text }

    var body: some View {
        Text(text)
            .font(AxisFont.display(30, .heavy))
            .tracking(-0.6) // −0.02em at 30pt
            .foregroundStyle(Tokens.ink)
            .frame(maxWidth: .infinity, alignment: .leading)
    }
}

struct SectionLabel: View {
    let text: String
    init(_ text: String) { self.text = text }

    var body: some View {
        Text(text.uppercased())
            .font(AxisFont.text(12, .bold))
            .tracking(0.72) // 0.06em
            .foregroundStyle(Tokens.textMuted)
            .frame(maxWidth: .infinity, alignment: .leading)
    }
}

struct Overline: View {
    let text: String
    var muted = false
    /// Explicit colour wins. Without this the view's own `foregroundStyle`
    /// swallows any tint applied from outside, which silently turned the
    /// accent-coloured wordmark grey.
    var tint: Color?

    init(_ text: String, muted: Bool = false, tint: Color? = nil) {
        self.text = text
        self.muted = muted
        self.tint = tint
    }

    var body: some View {
        Text(text.uppercased())
            .font(AxisFont.text(muted ? 12 : 11.5, .bold))
            .tracking(0.8) // 0.07em
            .foregroundStyle(tint ?? (muted ? Tokens.textMuted : Tokens.textMuted2))
            .opacity(tint == nil && !muted ? 0.8 : 1)
    }
}

struct Paragraph: View {
    let text: String
    init(_ text: String) { self.text = text }

    var body: some View {
        Text(text)
            .font(AxisFont.text(14, .medium))
            .lineSpacing(14 * 0.55) // line-height 1.55
            .foregroundStyle(Tokens.textMuted2)
            .frame(maxWidth: .infinity, alignment: .leading)
    }
}

struct Chip: View {
    let text: String
    @Environment(\.accent) private var accent
    init(_ text: String) { self.text = text }

    var body: some View {
        Text(text)
            .font(AxisFont.text(12, .semibold))
            .padding(.horizontal, 12)
            .padding(.vertical, 7)
            .foregroundStyle(accent.onTint)
            .background(accent.tint, in: Capsule())
    }
}

// MARK: - Buttons

struct PrimaryButton: View {
    let title: String
    var busy = false
    let action: () -> Void
    @Environment(\.isEnabled) private var isEnabled
    @Environment(\.accent) private var accent

    var body: some View {
        Button(action: action) {
            Group {
                if busy {
                    ProgressView().tint(.white)
                } else {
                    Text(title).font(AxisFont.display(18, .heavy))
                }
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 20)
            .foregroundStyle(.white)
            .background(accent.accent, in: RoundedRectangle(cornerRadius: Tokens.rTile, style: .continuous))
            .opacity(isEnabled ? 1 : 0.45)
        }
        .buttonStyle(.plain)
    }
}

struct DarkButton: View {
    let title: String
    let action: () -> Void
    @Environment(\.isEnabled) private var isEnabled

    var body: some View {
        Button(action: action) {
            Text(title)
                .font(AxisFont.display(16, .heavy))
                .frame(maxWidth: .infinity)
                .padding(.vertical, 17)
                .foregroundStyle(.white)
                .background(Tokens.ink, in: RoundedRectangle(cornerRadius: Tokens.rCardSm, style: .continuous))
                .opacity(isEnabled ? 1 : 0.45)
        }
        .buttonStyle(.plain)
    }
}

struct QuietButton: View {
    let title: String
    let action: () -> Void
    @Environment(\.isEnabled) private var isEnabled

    var body: some View {
        Button(action: action) {
            Text(title)
                .font(AxisFont.display(16, .heavy))
                .frame(maxWidth: .infinity)
                .padding(.vertical, 18)
                .foregroundStyle(Tokens.textMuted2)
                .background(Tokens.surface, in: RoundedRectangle(cornerRadius: Tokens.rCardSm, style: .continuous))
                .opacity(isEnabled ? 1 : 0.45)
        }
        .buttonStyle(.plain)
    }
}

struct TextButton: View {
    let title: String
    var role: ButtonRole?
    let action: () -> Void

    var body: some View {
        Button(role: role, action: action) {
            Text(title)
                .font(AxisFont.text(13.5, .bold))
                .frame(maxWidth: .infinity)
                .padding(.vertical, 8)
                .foregroundStyle(role == .destructive ? Color.red : Tokens.textMuted)
        }
        .buttonStyle(.plain)
    }
}

// MARK: - Controls

struct Segmented<T: Hashable & Identifiable>: View {
    let options: [T]
    let label: (T) -> String
    @Binding var selection: T

    var body: some View {
        HStack(spacing: 0) {
            ForEach(options) { option in
                Button {
                    selection = option
                } label: {
                    Text(label(option))
                        .font(AxisFont.text(12, .bold))
                        .padding(.horizontal, 13)
                        .padding(.vertical, 7)
                        .frame(maxWidth: .infinity)
                        .foregroundStyle(selection == option ? .white : Tokens.textMuted)
                        .background(
                            selection == option ? Tokens.ink : .clear,
                            in: Capsule()
                        )
                }
                .buttonStyle(.plain)
            }
        }
        .padding(4)
        .background(Tokens.surface, in: Capsule())
    }
}

struct ProgressBar: View {
    /// 0–1.
    let fraction: Double
    let label: String
    @Environment(\.accent) private var accent

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(label).font(AxisFont.text(12, .bold)).foregroundStyle(Tokens.textMuted)
            GeometryReader { geometry in
                ZStack(alignment: .leading) {
                    Capsule().fill(accent.track)
                    Capsule().fill(accent.accent)
                        .frame(width: max(0, min(1, fraction)) * geometry.size.width)
                }
            }
            .frame(height: 8)
            .padding(.top, 11)
        }
    }
}

// MARK: - Tiles and notices

struct StatTile: View {
    let value: String
    let caption: String
    var style: CardStyle = .plain

    var body: some View {
        Card(style: style, radius: Tokens.rTile) {
            VStack(alignment: .leading, spacing: 4) {
                Text(value).font(AxisFont.display(26, .heavy)).tracking(-0.4)
                Text(caption).font(AxisFont.text(12, .medium)).opacity(0.75)
            }
        }
    }
}

struct Notice: View {
    let text: String
    var body: some View {
        Card(style: .tint, radius: Tokens.rCardSm) {
            Text(text).font(AxisFont.text(13, .medium))
        }
    }
}

/// A labelled input on the design's grey field card. The label sits inside the
/// fill rather than above it, as in the handoff.
struct FieldCard<Field: View>: View {
    let label: String
    var footnote: String?
    @ViewBuilder var field: Field

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Overline(label, muted: true)
            field
                .font(AxisFont.text(17, .medium))
                .foregroundStyle(Tokens.ink)
                .textFieldStyle(.plain)
            if let footnote {
                Text(footnote)
                    .font(AxisFont.text(12, .medium))
                    .foregroundStyle(Tokens.textMuted)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.vertical, 14)
        .padding(.horizontal, 18)
        .background(Tokens.surface, in: RoundedRectangle(cornerRadius: Tokens.rCardSm, style: .continuous))
    }
}

/// The scrolling body of a screen, with the design's 18pt gutters.
struct Screen<Content: View>: View {
    @ViewBuilder var content: Content

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                content
            }
            .padding(.horizontal, Tokens.screenPad)
            .padding(.vertical, 20)
        }
        .background(Tokens.bg)
        .scrollDismissesKeyboard(.interactively)
    }
}
