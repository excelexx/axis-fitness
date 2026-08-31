import PhotosUI
import SwiftUI

#if canImport(UIKit)
import UIKit
#endif

/// Comparing your left against your right, in one photograph.
///
/// ## Why this screen is mostly about what it refuses
///
/// The capability behind it — `Axis/Bilateral` — is the answer to eighteen of
/// the eighty-four questions in the catalogue, and it is the cheapest accurate
/// thing in the product: both sides come from one frame, so there is no
/// between-session drift to correct for.
///
/// It is also the easiest place in the app to produce a confident wrong answer.
/// Everyone is asymmetric under a precise enough measurement, so a tool that
/// reports every measurable difference will always find something — and the
/// person most likely to open this screen is the person already worried about
/// their face. That is what `safe = 2` in the corpus is warning about, and it
/// is why three of the four outcomes here are ways of not making a claim.
///
/// So the screen leads with the two things that can invalidate the reading
/// before it shows any reading: whether the head was straight, and whether the
/// light was even. Someone who sees "your head was turned" can take another
/// photograph. Someone shown a finding derived from a turned head cannot
/// un-see it.
///
/// ## One frame, and no history
///
/// Deliberately not stored. A bilateral comparison is a statement about one
/// photograph and Axis has no figure for how much that statement moves between
/// two photographs of the same unchanged face — `BilateralNorms
/// .bilateralTestRetest` is `.notMeasured`. Keeping a series of readings would
/// invite reading a trend across them, and there is no basis for that yet.
struct SymmetryView: View {
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    @State private var result: BilateralEngine.Result?
    @State private var failure: String?
    @State private var measuring = false
    @State private var photoPickerItem: PhotosPickerItem?

    /// Injectable so previews and `make reachable` have something to construct
    /// without a camera, and so the rendering can be exercised against a result
    /// that no photograph on this device would produce.
    init(result: BilateralEngine.Result? = nil) {
        _result = State(initialValue: result)
    }

    var body: some View {
        Screen {
            ScreenTitle("Left against right")

            Paragraph(
                "One photograph, both sides. Because they share the same light "
                + "and the same instant, this is the one comparison Axis can "
                + "make without needing anything from a previous session.")

            if let result {
                capture(result)
            } else {
                invitation
            }

            limits
        }
        .onChange(of: photoPickerItem) { _, item in
            guard let item else { return }
            Task { await load(item) }
        }
    }

    /// The picker, where there is a `UIImage` to decode into.
    ///
    /// `SkinRaster(image:)` lives in `SkinRaster+Image.swift`, the one file in
    /// the skin subsystem that needs UIKit, and it is excluded from the macOS
    /// gates for that reason. Rather than shim this screen — a stand-in for an
    /// app type is a second copy of a declaration and it drifts, which is what
    /// `make shims` exists to catch — the capture path compiles out and the
    /// screen keeps its shape, so `check-surfaces-ui.sh` still type-checks
    /// every call it makes into the design system and into Bilateral.
    @ViewBuilder
    private func picker(_ title: String, prominent: Bool) -> some View {
        #if canImport(UIKit)
        PhotosPicker(selection: $photoPickerItem, matching: .images) {
            Text(title)
                .font(AxisFont.text(prominent ? 15 : 14, prominent ? .bold : .semibold))
                .frame(maxWidth: .infinity, minHeight: prominent ? 50 : 46)
                .foregroundStyle(prominent ? Tokens.onInk : Tokens.ink)
                .background(
                    prominent ? Tokens.contrastSurface : Tokens.surface,
                    in: RoundedRectangle(cornerRadius: Tokens.rRow, style: .continuous))
        }
        .disabled(measuring)
        .accessibilityLabel(title)
        #else
        EmptyView()
        #endif
    }

    // MARK: - Before a photograph

    private var invitation: some View {
        VStack(alignment: .leading, spacing: 12) {
            Card(style: .tint) {
                VStack(alignment: .leading, spacing: 8) {
                    Text("For this to mean anything")
                        .font(AxisFont.text(15, .bold))
                    Text(
                        "Face the camera straight on, and stand where the light "
                        + "reaches both sides of your face equally. Axis checks "
                        + "both of those and will tell you if either is off "
                        + "rather than measuring anyway.")
                        .font(AxisFont.text(13, .medium))
                        .foregroundStyle(Tokens.textMuted)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .accessibilityElement(children: .combine)
            }

            picker(measuring ? "Measuring…" : "Choose a photograph", prominent: true)

            if let failure {
                Notice(text: failure)
            }
        }
    }

    // MARK: - After one

    @ViewBuilder
    private func capture(_ result: BilateralEngine.Result) -> some View {
        conditions(result)

        let findings = result.findings
        let withheld = result.withheld

        VStack(alignment: .leading, spacing: 12) {
            SectionLabel("What Axis found")

            if findings.isEmpty && result.globals.isEmpty {
                Card {
                    VStack(alignment: .leading, spacing: 8) {
                        Text("Nothing this photograph can resolve")
                            .font(AxisFont.text(15, .bold))
                            .fixedSize(horizontal: false, vertical: true)
                        // The distinction the whole module is built to keep.
                        Text(
                            "That is not the same as \"your two sides match\". "
                            + "It means any difference between them is smaller "
                            + "than what this photograph can separate from the "
                            + "way it was taken.")
                            .font(AxisFont.text(13, .medium))
                            .foregroundStyle(Tokens.textMuted)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    .accessibilityElement(children: .combine)
                }
            }

            ForEach(Array(findings.enumerated()), id: \.offset) { _, comparison in
                Card(style: .accent) {
                    VStack(alignment: .leading, spacing: 6) {
                        Overline(comparison.label)
                        Text(comparison.sentence(subject: .unlabelled))
                            .font(AxisFont.text(13.5, .semibold))
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    .accessibilityElement(children: .combine)
                }
            }

            ForEach(Array(result.globals.enumerated()), id: \.offset) { _, global in
                Card {
                    VStack(alignment: .leading, spacing: 6) {
                        Overline("across the whole face")
                        Text(global.sentence(subject: .unlabelled))
                            .font(AxisFont.text(13.5, .medium))
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    .accessibilityElement(children: .combine)
                }
            }
        }

        if !withheld.isEmpty {
            VStack(alignment: .leading, spacing: 12) {
                SectionLabel("What it could not measure")

                // Grouped by reason rather than listed per region: five cards
                // all saying "your head was turned" is one fact rendered five
                // times, and the person only has one thing to do about it.
                ForEach(withheldReasons(withheld), id: \.reason.rawValue) { entry in
                    Card(radius: Tokens.rCardSm) {
                        VStack(alignment: .leading, spacing: 6) {
                            Text(entry.reason.summary)
                                .font(AxisFont.text(13, .medium))
                                .foregroundStyle(Tokens.textMuted)
                                .fixedSize(horizontal: false, vertical: true)
                            Text(entry.labels.joined(separator: " · "))
                                .font(AxisFont.text(12, .semibold))
                                .foregroundStyle(Tokens.textFaint)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                        .accessibilityElement(children: .combine)
                    }
                }
            }
        }

        picker("Try another photograph", prominent: false)
    }

    @ViewBuilder
    private func conditions(_ result: BilateralEngine.Result) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            SectionLabel("The photograph itself")

            Card(radius: Tokens.rCardSm) {
                VStack(alignment: .leading, spacing: 10) {
                    conditionRow(
                        title: "Head angle",
                        detail: poseSentence(result.pose),
                        good: (result.pose.yawDegrees ?? .infinity)
                            <= BilateralGate.refusePoseAboveYawDegrees)
                    conditionRow(
                        title: "Lighting",
                        detail: BilateralIllumination.summary(result.illumination),
                        good: result.illumination.admitsColour)
                }
            }
        }
    }

    private func conditionRow(title: String, detail: String, good: Bool) -> some View {
        AdaptiveRow(stacked: dynamicTypeSize.isAccessibilitySize, spacing: 10) {
            VStack(alignment: .leading, spacing: 3) {
                Text(title)
                    .font(AxisFont.text(13.5, .bold))
                    .fixedSize(horizontal: false, vertical: true)
                Text(detail)
                    .font(AxisFont.text(12.5, .medium))
                    .foregroundStyle(Tokens.textMuted)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .frame(maxWidth: .infinity, alignment: .leading)

            // A word, not only a colour: the status has to survive a screenshot
            // and a person who does not distinguish the two tints.
            Text(good ? "usable" : "not usable")
                .font(AxisFont.text(11.5, .bold))
                .padding(.horizontal, 10)
                .padding(.vertical, 5)
                .foregroundStyle(good ? Tokens.onInk : Tokens.textMuted)
                .background(
                    good ? Tokens.contrastSurface : Tokens.surfaceRaised,
                    in: Capsule())
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(title): \(good ? "usable" : "not usable"). \(detail)")
    }

    private func poseSentence(_ pose: BilateralPose.Reading) -> String {
        guard let yaw = pose.yawDegrees else {
            return "The detector did not report which way your head was "
                + "facing, so Axis is not assuming it was straight."
        }
        if yaw > BilateralGate.refusePoseAboveYawDegrees {
            return "Turned about \(Int(yaw.rounded()))° away from straight. At "
                + "that angle the side nearer the camera is genuinely larger "
                + "in the picture."
        }
        // Deliberately not "0°". The detector reports head angle in coarse
        // steps, so a reading of straight-on means somewhere near straight-on,
        // and quoting it to the degree would claim a precision it does not have.
        return "Near enough straight on. The detector reports this coarsely, "
            + "so it means within roughly \(Int(pose.bucketHalfWidth))° rather "
            + "than exactly square to the camera."
    }

    private func withheldReasons(
        _ comparisons: [BilateralComparison]
    ) -> [(reason: BilateralGate.Refusal, labels: [String])] {
        var grouped: [BilateralGate.Refusal: [String]] = [:]
        for comparison in comparisons {
            guard case let .withheld(reason) = comparison.outcome else { continue }
            let name = "\(comparison.label) · \(comparison.measure.plainName)"
            grouped[reason, default: []].append(name)
        }
        // Sorted so the list does not reshuffle between redraws.
        return grouped
            .map { (reason: $0.key, labels: $0.value.sorted()) }
            .sorted { $0.reason.rawValue < $1.reason.rawValue }
    }

    // MARK: - What it cannot do

    private var limits: some View {
        VStack(alignment: .leading, spacing: 12) {
            SectionLabel("What this cannot do")

            // Read from the capability rather than restated here, so this
            // screen and the question catalogue cannot describe the same
            // capability differently. It is currently an *absence* reason
            // rather than a restriction: the comparison is built and reports
            // nothing.
            if let reason = QuestionPrimitive.p12.absenceReason
                ?? QuestionPrimitive.p12.restriction {
                Paragraph(reason)
            }

            Card(radius: Tokens.rCardSm) {
                VStack(alignment: .leading, spacing: 6) {
                    Text("Why there is no history for this")
                        .font(AxisFont.text(13.5, .bold))
                        .fixedSize(horizontal: false, vertical: true)
                    Text(
                        "Axis does not yet know how much a left-right reading "
                        + "moves between two photographs of the same unchanged "
                        + "face. Until it does, each reading stands on its own "
                        + "and none of them are strung into a trend.")
                        .font(AxisFont.text(12.5, .medium))
                        .foregroundStyle(Tokens.textMuted)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .accessibilityElement(children: .combine)
            }
        }
    }

    // MARK: - Measuring

    /// A failure the person can do something about.
    ///
    /// Three cases, and telling them apart is the whole point.
    ///
    /// `SkinGeometryError` means the detector ran and reached a conclusion —
    /// no face, too small, unreadable — and it already carries wording written
    /// for a person.
    ///
    /// Anything else is Vision failing to run at all, and it arrives as a
    /// bridged `NSError`, which does **not** conform to `LocalizedError` in
    /// Swift. An earlier version cast to `LocalizedError`, got nil, and fell
    /// through to "that photograph could not be read as a face" — which blames
    /// the person's photograph for the app's failure and sends them off to take
    /// a better one that will fail identically. That is the worst kind of
    /// unhelpful: confidently wrong about whose problem it is.
    ///
    /// The specific case worth naming is
    /// `com.apple.Vision` code 9, *could not create inference context*, which
    /// is what the iOS Simulator returns for every face-landmark request
    /// because the model cannot be loaded there. It is not a device failure and
    /// it is not the photograph; it is where the app is running. See CLAUDE.md's
    /// traps — anyone verifying this screen in the simulator will hit it.
    static func message(for error: Error) -> String {
        if let geometry = error as? SkinGeometryError,
           let description = geometry.errorDescription {
            return description
                + " Axis needs a clear, front-on photograph with your whole "
                + "face in frame."
        }

        let nsError = error as NSError
        if nsError.domain == "com.apple.Vision" {
            return "The face detector could not start here, so nothing was "
                + "measured. This is not your photograph — on the iOS "
                + "Simulator this always fails, and on a device it should not."
        }

        return "Something went wrong reading that photograph, and it was not "
            + "the photograph's fault. Nothing was measured."
    }

    private func load(_ item: PhotosPickerItem) async {
        #if canImport(UIKit)
        defer { photoPickerItem = nil }
        failure = nil
        measuring = true
        defer { measuring = false }

        guard let data = try? await item.loadTransferable(type: Data.self),
              let picked = UIImage(data: data) else {
            failure = "That photograph could not be read."
            return
        }

        // Off the main actor: locating a face and walking every pixel of five
        // region pairs is not work to do while the screen is trying to draw.
        let measured = await Task.detached(priority: .userInitiated) {
            () -> Result<BilateralEngine.Result, Error> in
            do {
                guard let raster = SkinRaster(image: picked) else {
                    throw SkinGeometryError.undecodable
                }
                let geometry = try SkinLandmarks.locate(in: raster)
                let regions = SkinRegions.build(from: geometry)
                return .success(BilateralEngine.analyse(
                    raster: raster, geometry: geometry, regions: regions))
            } catch {
                return .failure(error)
            }
        }.value

        switch measured {
        case let .success(value):
            result = value
        case let .failure(error):
            result = nil
            failure = Self.message(for: error)
        }
        #endif
    }
}
