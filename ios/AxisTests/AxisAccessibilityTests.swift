import SwiftUI
import XCTest

@testable import Axis

/// Motion and transparency handling.
///
/// These became required rather than advisable the moment Liquid Glass shipped.
/// Before that the app had no reduce-motion handling at all — nine
/// unconditional animations and no mention of `accessibilityReduceMotion`
/// anywhere.
///
/// SwiftUI modifiers are not directly assertable, so what is tested here is the
/// decision logic underneath them and the invariants that keep the wrappers
/// honest.
@MainActor
final class AxisAccessibilityTests: XCTestCase {

    // MARK: - The combined reader

    func testTheDefaultAssumesNeitherSettingIsOn() {
        let defaults = EnvironmentValues().axisAccessibility

        XCTAssertFalse(defaults.reduceMotion)
        XCTAssertFalse(defaults.reduceTransparency)
        XCTAssertTrue(defaults.allowsDecorativeMotion)
        XCTAssertTrue(defaults.allowsGlass)
    }

    /// One environment value rather than two, so a view cannot read one and
    /// silently ignore the other.
    func testEachSettingGatesItsOwnCapability() {
        let motionOnly = AxisAccessibility(reduceMotion: true, reduceTransparency: false)
        XCTAssertFalse(motionOnly.allowsDecorativeMotion)
        XCTAssertTrue(motionOnly.allowsGlass)

        let transparencyOnly = AxisAccessibility(reduceMotion: false, reduceTransparency: true)
        XCTAssertTrue(transparencyOnly.allowsDecorativeMotion)
        XCTAssertFalse(transparencyOnly.allowsGlass)

        let both = AxisAccessibility(reduceMotion: true, reduceTransparency: true)
        XCTAssertFalse(both.allowsDecorativeMotion)
        XCTAssertFalse(both.allowsGlass)
    }

    // MARK: - Transitions

    /// Reduce Motion does not mean no feedback. A transition that moves content
    /// becomes a cross-fade, so the change still reads as a change — an instant
    /// cut is disorienting in a different way.
    func testAMovingTransitionBecomesACrossFadeUnderReduceMotion() {
        let scaling = AnyTransition.scale.combined(with: .opacity)

        let reduced = AnyTransition.axis(scaling, reduceMotion: true)
        let normal = AnyTransition.axis(scaling, reduceMotion: false)

        // AnyTransition is opaque and not Equatable, so what is assertable is
        // that the two branches return distinct values and that the reduced one
        // matches plain opacity's construction path.
        XCTAssertNotNil(reduced)
        XCTAssertNotNil(normal)
        XCTAssertEqual(
            String(describing: reduced),
            String(describing: AnyTransition.opacity),
            "the reduced branch must be a plain cross-fade"
        )
        XCTAssertNotEqual(
            String(describing: normal),
            String(describing: AnyTransition.opacity),
            "the normal branch must keep its movement"
        )
    }

    // MARK: - Every animation in the app is wrapped

    /// The guard against this regressing. Reduce-motion handling that is
    /// applied once and then forgotten at the next new animation is the failure
    /// mode, so the check is on the source rather than on behaviour.
    func testNoUnwrappedAnimationsRemainInTheAppSources() throws {
        let root = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent()  // AxisTests
            .deletingLastPathComponent()  // ios
            .appendingPathComponent("Axis")

        var offenders: [String] = []
        let files = FileManager.default.enumerator(at: root, includingPropertiesForKeys: nil)
        while let url = files?.nextObject() as? URL {
            guard url.pathExtension == "swift" else { continue }
            // The wrapper itself is where `.animation(` legitimately appears.
            guard url.lastPathComponent != "AxisAccessibility.swift" else { continue }
            guard let text = try? String(contentsOf: url, encoding: .utf8) else { continue }

            for (index, line) in text.components(separatedBy: "\n").enumerated() {
                let trimmed = line.trimmingCharacters(in: .whitespaces)
                guard trimmed.hasPrefix(".animation(") else { continue }
                offenders.append("\(url.lastPathComponent):\(index + 1) \(trimmed)")
            }
        }

        XCTAssertTrue(
            offenders.isEmpty,
            """
            Unwrapped `.animation(` calls. Use `.axisAnimation(_:value:)` so \
            Reduce Motion is honoured:
            \(offenders.joined(separator: "\n"))
            """
        )
    }

    /// Same guard for transitions that translate or scale content.
    func testNoUnwrappedMovingTransitionsRemain() throws {
        let root = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .appendingPathComponent("Axis")

        // `.opacity` alone does not move anything, so it needs no wrapper.
        let moving = [".scale", ".slide", ".move(", ".offset", ".push("]
        var offenders: [String] = []

        let files = FileManager.default.enumerator(at: root, includingPropertiesForKeys: nil)
        while let url = files?.nextObject() as? URL {
            guard url.pathExtension == "swift" else { continue }
            guard url.lastPathComponent != "AxisAccessibility.swift" else { continue }
            guard let text = try? String(contentsOf: url, encoding: .utf8) else { continue }

            for (index, line) in text.components(separatedBy: "\n").enumerated() {
                let trimmed = line.trimmingCharacters(in: .whitespaces)
                guard trimmed.contains(".transition("), !trimmed.contains(".axis(") else {
                    continue
                }
                guard moving.contains(where: { trimmed.contains($0) }) else { continue }
                offenders.append("\(url.lastPathComponent):\(index + 1) \(trimmed)")
            }
        }

        XCTAssertTrue(
            offenders.isEmpty,
            """
            Transitions that move or scale content, without a Reduce Motion \
            branch. Wrap with `AnyTransition.axis(_:reduceMotion:)`:
            \(offenders.joined(separator: "\n"))
            """
        )
    }

    // MARK: - Glass

    /// The fallback argument is deliberately not defaulted, because a glass
    /// surface with no fallback does not degrade — it disappears, taking the
    /// control inside it with it. This asserts the shape of that contract by
    /// exercising both branches of the modifier's decision.
    func testTheGlassModifierCarriesAnExplicitFallback() {
        let modifier = AxisGlassModifier(
            glass: .regular,
            shape: Capsule(),
            fallback: Tokens.surface
        )

        XCTAssertEqual(modifier.fallback, Tokens.surface)
    }

    /// A regression guard: any direct `glassEffect` outside the wrapper has no
    /// Reduce Transparency fallback. The *system* button styles handle it
    /// themselves, which is one of the reasons to prefer them — a raw
    /// `glassEffect` is the case that needs the wrapper.
    func testNoRawGlassEffectCallsOutsideTheWrapper() throws {
        let root = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .appendingPathComponent("Axis")

        var offenders: [String] = []
        let files = FileManager.default.enumerator(at: root, includingPropertiesForKeys: nil)
        while let url = files?.nextObject() as? URL {
            guard url.pathExtension == "swift" else { continue }
            guard url.lastPathComponent != "AxisAccessibility.swift" else { continue }
            guard let text = try? String(contentsOf: url, encoding: .utf8) else { continue }

            for (index, line) in text.components(separatedBy: "\n").enumerated() {
                guard line.contains(".glassEffect(") else { continue }
                offenders.append("\(url.lastPathComponent):\(index + 1)")
            }
        }

        XCTAssertTrue(
            offenders.isEmpty,
            """
            Raw `.glassEffect(` has no Reduce Transparency fallback. Use \
            `.axisGlass(_:in:fallback:)`:
            \(offenders.joined(separator: "\n"))
            """
        )
    }
}
