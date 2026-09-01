import SwiftUI

/// The shared primitives, ported from `src/ui/components.tsx` and
/// `components.module.css`.
///
/// Every value here comes from the handoff's token table. No borders and no
/// shadows: where the web CSS separates by fill colour, so does this.

// MARK: - Cards

private struct AxisAccentSurfaceModifier: ViewModifier {
    let color: Color
    let radius: CGFloat

    func body(content: Content) -> some View {
        content
            .background(
                Tokens.surface,
                in: RoundedRectangle(cornerRadius: radius, style: .continuous)
            )
            .overlay(alignment: .leading) {
                Capsule()
                    .fill(color)
                    .frame(width: 4)
                    .padding(.vertical, 12)
                    .padding(.leading, 7)
                    .accessibilityHidden(true)
                    .allowsHitTesting(false)
            }
    }
}

extension View {
    /// A neutral adaptive panel with one compact, meaning-bearing colour cue.
    func axisAccentSurface(_ color: Color, radius: CGFloat = Tokens.rCardSm) -> some View {
        modifier(AxisAccentSurfaceModifier(color: color, radius: radius))
    }
}

enum CardStyle {
    /// Grey fill, the default.
    case plain
    /// Neutral fill with a compact accent rail.
    case accent
    /// Neutral raised fill with a compact accent rail.
    case tint
    /// Deliberate high-contrast fill, white text.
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
            .overlay(alignment: .leading) {
                switch style {
                case .accent, .tint:
                    Capsule()
                        .fill(accent.accent)
                        .frame(width: 4)
                        .padding(.vertical, 12)
                        .padding(.leading, 7)
                        .accessibilityHidden(true)
                        .allowsHitTesting(false)
                case .plain, .ink:
                    EmptyView()
                }
            }
    }

    private var background: Color {
        switch style {
        case .plain: return Tokens.surface
        case .accent: return Tokens.surface
        case .tint: return Tokens.surface
        case .ink: return Tokens.contrastSurface
        }
    }

    private var foreground: Color {
        switch style {
        case .plain: return Tokens.ink
        case .accent: return Tokens.ink
        case .ink: return Tokens.onInk
        case .tint: return Tokens.ink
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
            .fixedSize(horizontal: false, vertical: true)
            .accessibilityAddTraits(.isHeader)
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
            .accessibilityAddTraits(.isHeader)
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
            HStack(spacing: 9) {
                if busy {
                    ProgressView()
                        .accessibilityHidden(true)
                }
                Text(title)
                    .font(AxisFont.display(18, .heavy))
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .frame(maxWidth: .infinity, minHeight: 56)
            .padding(.horizontal, 18)
        }
        // Liquid Glass, prominent, tinted by the module accent. The system
        // style carries its own contrast handling, reduce-transparency
        // fallback and pressed state -- all of which the hand-rolled fill had
        // to approximate and did not.
        .buttonStyle(.glassProminent)
        .tint(accent.accent)
        .buttonBorderShape(.roundedRectangle(radius: Tokens.rTile))
        .opacity(isEnabled ? 1 : 0.45)
        .frame(maxWidth: Tokens.actionMaxWidth)
        .frame(maxWidth: .infinity)
        .accessibilityLabel(title)
        .accessibilityValue(busy ? "In progress" : "")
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
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, minHeight: 52)
                .padding(.horizontal, 18)
                .foregroundStyle(Tokens.ink)
                .opacity(isEnabled ? 1 : 0.45)
        }
        .buttonStyle(.glass)
        .buttonBorderShape(.roundedRectangle(radius: Tokens.rCardSm))
        .frame(maxWidth: Tokens.actionMaxWidth)
        .frame(maxWidth: .infinity)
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
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, minHeight: 52)
                .padding(.horizontal, 18)
                .foregroundStyle(Tokens.textMuted2)
        }
        // Plain glass rather than prominent: this is the secondary action, and
        // the distinction between the two is exactly what the two glass styles
        // are for.
        .buttonStyle(.glass)
        .buttonBorderShape(.roundedRectangle(radius: Tokens.rCardSm))
        .opacity(isEnabled ? 1 : 0.45)
        .frame(maxWidth: Tokens.actionMaxWidth)
        .frame(maxWidth: .infinity)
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
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, minHeight: 44)
                .padding(.horizontal, 12)
                .foregroundStyle(role == .destructive ? Color.red : Tokens.textMuted)
        }
        .buttonStyle(.plain)
        .frame(maxWidth: Tokens.actionMaxWidth)
        .frame(maxWidth: .infinity)
    }
}

/// A compact Liquid Glass control with a full-size, accessible hit target.
///
/// iOS 26 supplies the native refractive treatment and interaction response.
/// Older supported releases keep the same geometry and use system material so
/// callers do not need availability branches of their own.
struct GlassIconButton: View {
    let systemName: String
    let accessibilityLabel: String
    var tint: Color = Tokens.ink
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Image(systemName: systemName)
                .font(.system(size: 15, weight: .bold))
                .foregroundStyle(tint)
                .frame(width: 44, height: 44)
                .contentShape(Circle())
                .modifier(GlassSurface(shape: Circle(), tint: nil, interactive: true))
        }
        .buttonStyle(.plain)
        .frame(minWidth: 44, minHeight: 44)
        .accessibilityLabel(accessibilityLabel)
    }
}

// MARK: - Controls

struct Segmented<T: Hashable & Identifiable>: View {
    let options: [T]
    let label: (T) -> String
    @Binding var selection: T
    var accessibilityLabel = "Options"
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    @ViewBuilder
    var body: some View {
        if dynamicTypeSize.isAccessibilitySize {
            Picker(accessibilityLabel, selection: $selection) {
                ForEach(options) { option in
                    Text(label(option)).tag(option)
                }
            }
            .pickerStyle(.menu)
            .font(AxisFont.text(15, .bold))
            .tint(Tokens.ink)
            .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
            .padding(.horizontal, 14)
            .background(Tokens.surface, in: RoundedRectangle(cornerRadius: Tokens.rRow, style: .continuous))
        } else {
            Picker(accessibilityLabel, selection: $selection) {
                ForEach(options) { option in
                    Text(label(option)).tag(option)
                }
            }
            .pickerStyle(.segmented)
            .font(AxisFont.text(12, .bold))
            .accessibilityLabel(accessibilityLabel)
        }
    }
}

/// A material-backed segmented control that becomes native Liquid Glass on
/// iOS 26 while retaining the app's iOS 17 deployment target.
struct GlassSegmented<T: Hashable & Identifiable>: View {
    let options: [T]
    let label: (T) -> String
    @Binding var selection: T
    let accessibilityLabel: String

    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Namespace private var selectionTransition

    init(
        options: [T],
        label: @escaping (T) -> String,
        selection: Binding<T>,
        accessibilityLabel: String
    ) {
        self.options = options
        self.label = label
        _selection = selection
        self.accessibilityLabel = accessibilityLabel
    }

    @ViewBuilder
    var body: some View {
        if dynamicTypeSize.isAccessibilitySize {
            Menu {
                ForEach(options) { option in
                    Button {
                        selection = option
                    } label: {
                        if selection == option {
                            Label(label(option), systemImage: "checkmark")
                        } else {
                            Text(label(option))
                        }
                    }
                }
            } label: {
                HStack(spacing: 10) {
                    Text(label(selection))
                        .font(AxisFont.text(15, .bold))
                        .foregroundStyle(Tokens.ink)
                        .fixedSize(horizontal: false, vertical: true)
                    Spacer(minLength: 8)
                    Image(systemName: "chevron.up.chevron.down")
                        .font(.system(size: 12, weight: .bold))
                        .foregroundStyle(Tokens.textMuted2)
                        .accessibilityHidden(true)
                }
                .padding(.horizontal, 14)
                .padding(.vertical, 10)
                .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .modifier(
                GlassSurface(
                    shape: RoundedRectangle(cornerRadius: Tokens.rRow, style: .continuous),
                    tint: nil,
                    interactive: true
                )
            )
            .accessibilityLabel(accessibilityLabel)
            .accessibilityValue(label(selection))
        } else {
            HStack(spacing: 0) {
                ForEach(options) { option in
                    Button {
                        if reduceMotion {
                            selection = option
                        } else {
                            withAnimation(.snappy(duration: 0.28, extraBounce: 0.04)) {
                                selection = option
                            }
                        }
                    } label: {
                        Text(label(option))
                            .font(AxisFont.text(12, .bold))
                            .lineLimit(2)
                            .multilineTextAlignment(.center)
                            .padding(.horizontal, 10)
                            .frame(maxWidth: .infinity, minHeight: 44)
                            .foregroundStyle(selection == option ? Tokens.onInk : Tokens.textMuted2)
                            .background {
                                if selection == option {
                                    GlassSelectionIndicator()
                                        .matchedGeometryEffect(id: "glass-segment-selection", in: selectionTransition)
                                }
                            }
                            .contentShape(Capsule())
                    }
                    .buttonStyle(.plain)
                    .frame(minHeight: 44)
                    .accessibilityAddTraits(selection == option ? .isSelected : [])
                }
            }
            .padding(4)
            .modifier(GlassSurface(shape: Capsule(), tint: nil, interactive: true))
            .accessibilityElement(children: .contain)
            .accessibilityLabel(accessibilityLabel)
        }
    }
}

private struct GlassSelectionIndicator: View {
    var body: some View {
        if #available(iOS 26.0, *) {
            Color.clear
                .axisGlass(
                    .regular.tint(Tokens.contrastSurface).interactive(true),
                    in: Capsule(),
                    // The indicator is what marks the selected segment. Without
                    // an opaque fallback it disappears under Reduce
                    // Transparency and the control stops showing its own state.
                    fallback: Tokens.contrastSurface
                )
        } else {
            Capsule().fill(Tokens.contrastSurface)
        }
    }
}

private struct GlassSurface<SurfaceShape: Shape>: ViewModifier {
    let shape: SurfaceShape
    let tint: Color?
    let interactive: Bool

    @ViewBuilder
    func body(content: Content) -> some View {
        if #available(iOS 26.0, *) {
            content
                .axisGlass(
                    .regular.tint(tint).interactive(interactive),
                    in: shape,
                    // The tint when there is one, so a tinted surface stays
                    // recognisably itself; the neutral surface otherwise.
                    fallback: tint ?? Tokens.surface
                )
        } else {
            content
                .background(.ultraThinMaterial, in: shape)
                .overlay {
                    shape.stroke(.white.opacity(0.28), lineWidth: 0.75)
                }
        }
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
                .frame(minHeight: 44, alignment: .leading)
                .contentShape(Rectangle())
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
            .padding(.top, 20)
            .padding(.bottom, 28)
            .frame(maxWidth: Tokens.readableMaxWidth, alignment: .leading)
            .frame(maxWidth: .infinity)
        }
        .background(Tokens.bg)
        .scrollIndicators(.hidden)
        .scrollBounceBehavior(.basedOnSize)
        .scrollDismissesKeyboard(.interactively)
    }
}
