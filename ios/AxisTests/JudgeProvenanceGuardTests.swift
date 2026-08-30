import XCTest

@testable import Axis

/// Reading the provenance that was recorded from the start and consumed by
/// nothing.
///
/// This is the defence against the two confounds the trials could not measure —
/// device change and time of day — because neither can be rendered, and because
/// the model's own confound list only reports what is visible in the frame.
final class JudgeProvenanceGuardTests: XCTestCase {

    private func provenance(
        device: String = "iPhone17,1",
        system: String = "26.5",
        app: String = "1.0 (1)",
        source: CaptureSource = .camera,
        camera: String? = "front"
    ) -> CaptureProvenance {
        CaptureProvenance(
            deviceModel: device,
            systemVersion: system,
            appVersion: app,
            source: source,
            cameraPosition: camera
        )
    }

    // MARK: - Nothing to report

    func testIdenticalProvenanceProducesNoDifferences() {
        let assessment = JudgeProvenanceGuard.assess(
            reference: provenance(), current: provenance()
        )

        XCTAssertTrue(assessment.isEmpty)
        XCTAssertNil(assessment.message)
        XCTAssertFalse(assessment.spansPipelines)
    }

    /// Records written before provenance existed have none. Treating that
    /// absence as a difference would flag every old series exactly once, which
    /// is the most confusing possible behaviour.
    func testMissingProvenanceIsNotADifference() {
        for (reference, current) in [
            (nil, provenance()),
            (provenance(), nil),
            (nil, nil),
        ] as [(CaptureProvenance?, CaptureProvenance?)] {
            let assessment = JudgeProvenanceGuard.assess(reference: reference, current: current)
            XCTAssertTrue(assessment.isEmpty, "a missing record must not read as a change")
        }
    }

    /// The app version changing is not a capture difference. Every update would
    /// otherwise flag every subsequent check-in.
    func testAnAppVersionChangeAloneIsNotReported() {
        let assessment = JudgeProvenanceGuard.assess(
            reference: provenance(app: "1.0 (1)"),
            current: provenance(app: "1.1 (9)")
        )

        XCTAssertTrue(assessment.isEmpty)
    }

    // MARK: - Each difference

    func testADeviceChangeIsDetectedAndNamed() {
        let assessment = JudgeProvenanceGuard.assess(
            reference: provenance(device: "iPhone15,2"),
            current: provenance(device: "iPhone17,1")
        )

        XCTAssertEqual(assessment.principal?.kind, .device)
        XCTAssertTrue(assessment.spansPipelines)
        let message = try? XCTUnwrap(assessment.message)
        XCTAssertTrue(message?.contains("iPhone15,2") ?? false)
        XCTAssertTrue(message?.contains("iPhone17,1") ?? false)
    }

    /// The case the provenance doc comment was written for: a library import
    /// and a camera capture travel different pipelines.
    func testACaptureSourceChangeIsDetected() {
        let assessment = JudgeProvenanceGuard.assess(
            reference: provenance(source: .camera),
            current: provenance(source: .photoLibrary, camera: nil)
        )

        XCTAssertEqual(assessment.principal?.kind, .captureSource)
        XCTAssertTrue(assessment.spansPipelines)
    }

    func testACameraPositionChangeIsDetected() {
        let assessment = JudgeProvenanceGuard.assess(
            reference: provenance(camera: "front"),
            current: provenance(camera: "back")
        )

        XCTAssertEqual(assessment.principal?.kind, .cameraPosition)
        XCTAssertTrue(assessment.spansPipelines)
    }

    /// An OS update changes the processing of the same pipeline rather than
    /// swapping it, so it is reported without the stronger warning.
    func testAnOSUpdateIsReportedButDoesNotSpanPipelines() {
        let assessment = JudgeProvenanceGuard.assess(
            reference: provenance(system: "26.4"),
            current: provenance(system: "26.5")
        )

        XCTAssertEqual(assessment.principal?.kind, .systemVersion)
        XCTAssertFalse(assessment.spansPipelines)
        XCTAssertFalse(
            assessment.message?.contains("may be the phone rather than you") ?? true,
            "an OS bump alone must not carry the pipeline warning"
        )
    }

    // MARK: - Not double-reporting

    /// An import has no camera position. Comparing nil against a value would
    /// report a camera change on top of the source change that already covers
    /// it.
    func testAnImportDoesNotAlsoReportACameraChange() {
        let assessment = JudgeProvenanceGuard.assess(
            reference: provenance(source: .camera, camera: "front"),
            current: provenance(source: .photoLibrary, camera: nil)
        )

        XCTAssertEqual(assessment.differences.count, 1)
        XCTAssertEqual(assessment.differences.first?.kind, .captureSource)
    }

    /// `restored` is a third source: a check-in brought back from a backup,
    /// whose original pipeline is unknown. It must read as a source change like
    /// any other rather than being silently equated with a camera capture.
    func testARestoredCaptureCountsAsASourceChange() {
        let assessment = JudgeProvenanceGuard.assess(
            reference: provenance(source: .camera),
            current: provenance(source: .restored, camera: nil)
        )

        XCTAssertEqual(assessment.principal?.kind, .captureSource)
        XCTAssertTrue(assessment.spansPipelines)
    }

    func testEverySourcePairingIsHandled() {
        let sources: [CaptureSource] = [.camera, .photoLibrary, .restored]
        for reference in sources {
            for current in sources {
                let assessment = JudgeProvenanceGuard.assess(
                    reference: provenance(source: reference, camera: nil),
                    current: provenance(source: current, camera: nil)
                )
                if reference == current {
                    XCTAssertTrue(assessment.isEmpty, "\(reference) vs itself is not a change")
                } else {
                    XCTAssertFalse(
                        assessment.isEmpty, "\(reference) vs \(current) should be a change"
                    )
                }
            }
        }
    }

    // MARK: - Ordering

    /// A one-line notice must lead with the most consequential difference. A
    /// different handset is a different sensor; an OS bump is not.
    func testTheMostConsequentialDifferenceLeads() {
        let assessment = JudgeProvenanceGuard.assess(
            reference: provenance(device: "iPhone15,2", system: "26.4", camera: "front"),
            current: provenance(device: "iPhone17,1", system: "26.5", camera: "back")
        )

        XCTAssertEqual(assessment.differences.count, 3)
        XCTAssertEqual(assessment.principal?.kind, .device)
        XCTAssertEqual(
            assessment.differences.map(\.kind),
            [.device, .cameraPosition, .systemVersion],
            "differences must be ordered by how much the pipeline changes"
        )
    }

    func testSeverityOrderingIsTotalAndDistinct() {
        let kinds: [JudgeProvenanceGuard.Difference.Kind] = [
            .device, .captureSource, .cameraPosition, .systemVersion,
        ]
        let severities = kinds.map(\.severity)

        XCTAssertEqual(Set(severities).count, kinds.count, "two kinds share a severity")
        XCTAssertEqual(severities, severities.sorted(by: >), "declared order must match severity")
    }

    // MARK: - The message

    func testEveryDifferenceProducesAReadableSentence() {
        let cases: [(CaptureProvenance, CaptureProvenance)] = [
            (provenance(device: "a"), provenance(device: "b")),
            (provenance(source: .camera), provenance(source: .photoLibrary, camera: nil)),
            (provenance(camera: "front"), provenance(camera: "back")),
            (provenance(system: "26.4"), provenance(system: "26.5")),
        ]
        for (reference, current) in cases {
            let assessment = JudgeProvenanceGuard.assess(reference: reference, current: current)
            let message = assessment.message ?? ""
            XCTAssertFalse(message.isEmpty)
            XCTAssertTrue(message.hasSuffix(".") || message.hasSuffix("you."), "got: \(message)")
        }
    }

    /// The point of the warning is that part of an apparent change may be the
    /// equipment, and the copy has to say that rather than merely note a
    /// difference.
    func testAPipelineChangeSaysWhyItMatters() throws {
        let assessment = JudgeProvenanceGuard.assess(
            reference: provenance(device: "iPhone15,2"),
            current: provenance(device: "iPhone17,1")
        )
        let message = try XCTUnwrap(assessment.message)

        XCTAssertTrue(message.contains("pipeline") || message.contains("phone rather than you"))
    }
}
