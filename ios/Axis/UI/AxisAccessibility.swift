import SwiftUI

/// Motion and transparency, honoured.
///
/// These became required rather than advisable the moment Liquid Glass shipped
/// in `PrimaryButton` and `QuietButton`. The *system* button styles handle
/// Reduce Transparency themselves — that is one of the reasons to prefer them
/// over a hand-rolled fill — but anything reaching for `glassEffect` directly
/// does not, and the app had **no** reduce-motion handling at all: nine
/// unconditional animations, and `accessibilityReduceMotion` appeared nowhere.
///
/// Both wrappers exist so the handling is written once and correctly rather
/// than remembered at each site, which is the way it stops being remembered.

// MARK: - Glass

/// Manual glass with a stated opaque fallback.
///
/// The `fallback` argument is deliberately **not** defaulted. Every call site
/// has to say what the surface looks like when transparency is off, because
/// that is the part people forget — a glass surface with no fallback does not
/// degrade, it disappears, and the control inside it goes with it.
struct AxisGlassModifier<S: Shape>: ViewModifier {
    let glass: Glass
    let shape: S
    let fallback: Color
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency

    func body(content: Content) -> some View {
        if reduceTransparency {
            content.background(fallback, in: shape)
        } else {
            content.glassEffect(glass, in: shape)
        }
    }
}

extension View {
    /// Applies Liquid Glass, falling back to a solid fill when the person has
    /// asked for reduced transparency.
    func axisGlass<S: Shape>(
        _ glass: Glass = .regular,
        in shape: S,
        fallback: Color
    ) -> some View {
        modifier(AxisGlassModifier(glass: glass, shape: shape, fallback: fallback))
    }
}

// MARK: - Motion

/// An animation that respects Reduce Motion.
///
/// Reduce Motion does not mean "no feedback". Apple's guidance is to replace
/// movement with a cross-fade rather than remove the transition, so a change
/// still reads as a change — an instant cut is disorienting in a different way.
struct AxisAnimationModifier<V: Equatable>: ViewModifier {
    let animation: Animation?
    let value: V
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func body(content: Content) -> some View {
        content.animation(reduceMotion ? .easeInOut(duration: 0.15) : animation, value: value)
    }
}

extension View {
    /// Use instead of `.animation(_:value:)` for anything that moves, scales or
    /// slides. Position changes become a cross-fade under Reduce Motion.
    func axisAnimation<V: Equatable>(_ animation: Animation?, value: V) -> some View {
        modifier(AxisAnimationModifier(animation: animation, value: value))
    }
}

/// A transition that respects Reduce Motion.
///
/// `.slide`, `.scale` and `.move` all translate content across the screen,
/// which is precisely what the setting asks not to happen.
extension AnyTransition {
    static func axis(_ transition: AnyTransition, reduceMotion: Bool) -> AnyTransition {
        reduceMotion ? .opacity : transition
    }
}

/// Reads the two settings, for code that has to branch rather than wrap.
struct AxisAccessibility {
    let reduceMotion: Bool
    let reduceTransparency: Bool

    /// Whether a decorative animation should run at all.
    ///
    /// Distinct from `axisAnimation`, which substitutes a cross-fade for a
    /// state change. A purely decorative loop — a pulsing dot, a shimmer — has
    /// no state to communicate and should simply stop.
    var allowsDecorativeMotion: Bool { !reduceMotion }

    /// Whether a surface may be translucent.
    var allowsGlass: Bool { !reduceTransparency }
}

private struct AxisAccessibilityKey: EnvironmentKey {
    static let defaultValue = AxisAccessibility(reduceMotion: false, reduceTransparency: false)
}

extension EnvironmentValues {
    var axisAccessibility: AxisAccessibility {
        get { self[AxisAccessibilityKey.self] }
        set { self[AxisAccessibilityKey.self] = newValue }
    }
}

/// Publishes both settings as one value, so a view reads one environment key
/// rather than two and cannot accidentally honour only one of them.
struct AxisAccessibilityReader: ViewModifier {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency

    func body(content: Content) -> some View {
        content.environment(
            \.axisAccessibility,
            AxisAccessibility(
                reduceMotion: reduceMotion,
                reduceTransparency: reduceTransparency
            )
        )
    }
}

extension View {
    /// Applied once, at the root.
    func readsAccessibilitySettings() -> some View {
        modifier(AxisAccessibilityReader())
    }
}
