import Foundation

// Behaviour checks for the in-frame negative control and the enrolment noise
// floor -- compositions §10.2 and §10.3.
//
// The two things that carry the weight:
//
//   - Control selection is question-conditioned. The corpus names the failure:
//     "forehead is a terrible control for a sebum question". A wrong control is
//     worse than none, because it divides the signal by something that moved.
//   - An enrolment SEM is a LOWER BOUND on the real one. Three captures a
//     minute apart share a room, a lamp, a time of day and an expression, and
//     silently promoting that to a between-day claim is the one error that
//     makes every subsequent change look significant.

@main
struct VerifyControl {
    static func main() {
        var failures = 0
        var checks = 0

        func check(_ label: String, _ condition: Bool, _ detail: @autoclosure () -> String = "") {
            checks += 1
            if condition {
                print("  ok    \(label)")
            } else {
                failures += 1
                let extra = detail()
                print("  FAIL  \(label)" + (extra.isEmpty ? "" : " — \(extra)"))
            }
        }
        func section(_ title: String) { print("\n\(title)") }

        let epoch = Date(timeIntervalSince1970: 1_760_000_000)

        func measurand(
            _ property: Measurand.Property,
            _ anatomy: TargetIdentity.Anatomy,
            _ laterality: TargetIdentity.Laterality = .midline,
            unit: MeasurandUnit = .ratio
        ) -> Measurand {
            Measurand(property: property,
                      target: TargetIdentity(anatomy: anatomy, laterality: laterality),
                      unit: unit, stationarity: .globalShape)
        }

        // MARK: - Control selection

        section("Control selection — question-conditioned, per the corpus's named risk")

        // The corpus's own example, and the whole reason `select` takes a
        // measurand rather than returning a default.
        let sebumOnCheek = measurand(.texture, .cheek, .left)
        check("the forehead is rejected as a control for a texture question",
              NegativeControl.reject(.midForehead, for: sebumOnCheek)
                == .notInvariantUnderThisQuestion)
        check("and it is not what select returns",
              NegativeControl.select(for: sebumOnCheek) != .midForehead,
              "\(String(describing: NegativeControl.select(for: sebumOnCheek)))")

        // The strongest control shares everything with the target except the
        // condition.
        check("a one-sided target gets the contralateral region",
              NegativeControl.select(for: measurand(.colour, .cheek, .left)) == .contralateral)
        check("a midline target does not",
              NegativeControl.select(for: measurand(.colour, .forehead)) != .contralateral)

        check("a region is never its own control",
              NegativeControl.reject(.chin, for: measurand(.colour, .chin))
                == .sameRegionAsTarget)

        // A tooth is only visible in a smile, and a smile moves the very
        // regions it would be a control for.
        check("a tooth is rejected for a nasolabial question",
              NegativeControl.reject(.tooth, for: measurand(.colour, .nasolabial, .left))
                == .requiresConflictingExpression)
        check("a tooth is acceptable for a forehead question",
              NegativeControl.reject(.tooth, for: measurand(.colour, .forehead)) == nil)

        check("a sclera cannot supply a texture reading",
              NegativeControl.reject(.sclera, for: measurand(.texture, .forehead))
                == .propertyNotMeasurableThere)
        check("but can supply a colour one",
              NegativeControl.reject(.sclera, for: measurand(.colour, .forehead)) == nil)

        // Density has no invariant region other than the other side, because
        // pore and lesion density are region-specific.
        check("density questions accept only the contralateral control",
              NegativeControl.candidates(
                for: measurand(.density, .cheek, .left, unit: .perSquareMillimetre))
                == [.contralateral])
        check("a midline density question has no valid control at all",
              NegativeControl.select(
                for: measurand(.density, .forehead, unit: .perSquareMillimetre)) == nil)

        check("candidates are ordered strongest first",
              NegativeControl.candidates(for: measurand(.colour, .cheek, .left)).first
                == .contralateral)
        for region in NegativeControl.Region.allCases {
            check("\(region.rawValue) has a plain-language label", !region.label.isEmpty)
        }

        // MARK: - Relative reporting

        section("Relative reporting — the user's own body as the comparison star")

        let relative = NegativeControl.relative(
            target: Quantity(0.6, .ratio, uncertainty: .standard(0.01)),
            control: Quantity(0.4, .ratio, uncertainty: .standard(0.01)),
            region: .contralateral)
        check("a target is expressible relative to its control", relative != nil)
        check("the ratio is right", abs((relative?.ratio.value ?? 0) - 1.5) < 1e-9)
        check("and it carries an uncertainty",
              relative?.ratio.uncertainty.isKnown == true)

        // A control that has gone to zero is a broken measurement, not an
        // infinite signal.
        check("a zero control yields nothing rather than an enormous ratio",
              NegativeControl.relative(
                target: Quantity(0.6, .ratio, uncertainty: .unknown),
                control: Quantity(0, .ratio, uncertainty: .unknown),
                region: .contralateral) == nil)

        // MARK: - Control drift

        section("Control drift — the cheapest possible quality gate")

        let baseline = [
            Quantity(0.50, .ratio, uncertainty: .standard(0.005)),
            Quantity(0.51, .ratio, uncertainty: .standard(0.005)),
            Quantity(0.49, .ratio, uncertainty: .standard(0.005)),
        ]

        if case .stable = ControlDrift.assess(
            current: Quantity(0.505, .ratio, uncertainty: .standard(0.005)),
            baseline: baseline) {
            check("a control that held reads as stable", true)
        } else {
            check("a control that held reads as stable", false)
        }

        if case .drifted = ControlDrift.assess(
            current: Quantity(0.80, .ratio, uncertainty: .standard(0.005)),
            baseline: baseline) {
            check("a control that moved 60% is caught", true)
        } else {
            check("a control that moved is caught", false)
        }

        // The first capture has nothing to drift against, and calling it stable
        // would claim a check that was never run.
        check("no baseline is not the same as stable",
              ControlDrift.assess(
                current: Quantity(0.5, .ratio, uncertainty: .unknown),
                baseline: []) == .noBaseline)

        // A single bad first capture must not become the reference.
        let peakedBaseline = [
            Quantity(0.90, .ratio, uncertainty: .standard(0.005)),
            Quantity(0.50, .ratio, uncertainty: .standard(0.005)),
            Quantity(0.50, .ratio, uncertainty: .standard(0.005)),
        ]
        if case .stable = ControlDrift.assess(
            current: Quantity(0.50, .ratio, uncertainty: .standard(0.005)),
            baseline: peakedBaseline) {
            check("the baseline is a median, so one bad capture does not set it", true)
        } else {
            check("the baseline is robust to one bad capture", false,
                  "\(ControlDrift.assess(current: Quantity(0.50, .ratio, uncertainty: .standard(0.005)), baseline: peakedBaseline))")
        }

        // A control whose own measurement error is large has not drifted merely
        // by moving within that error.
        if case .stable = ControlDrift.assess(
            current: Quantity(0.60, .ratio, uncertainty: .standard(0.08)),
            baseline: baseline.map {
                Quantity($0.value, .ratio, uncertainty: .standard(0.08))
            }) {
            check("a noisy control is not called drifted for moving within its noise", true)
        } else {
            check("a noisy control is judged against its own noise", false)
        }

        check("a drifted capture explains the consequence, not the mechanism",
              ControlDrift.message(for: .drifted(by: 0.5, threshold: 0.15))?
                .contains("not been added") == true)
        check("a stable capture says nothing",
              ControlDrift.message(for: .stable(drift: 0.01)) == nil)
        check("mismatched units give no baseline",
              ControlDrift.assess(
                current: Quantity(0.5, .ratio, uncertainty: .unknown),
                baseline: [Quantity(0.5, .millimetre, uncertainty: .unknown)]) == .noBaseline)

        // MARK: - Enrolment

        section("Enrolment noise floor — forty seconds, once")

        func capture(_ offset: Double, _ value: Double, clean: Bool = true)
            -> EnrolmentNoiseFloor.Capture {
            EnrolmentNoiseFloor.Capture(
                at: epoch.addingTimeInterval(offset),
                readings: ["redness": value], clean: clean)
        }

        let good = [capture(0, 50.0), capture(20, 53.0), capture(40, 47.0)]
        check("a well-formed enrolment set validates",
              EnrolmentNoiseFloor.validate(good) == nil,
              "\(String(describing: EnrolmentNoiseFloor.validate(good)))")

        check("two captures is not enough",
              EnrolmentNoiseFloor.validate(Array(good.prefix(2)))
                == .tooFewCaptures(have: 2, need: 3))

        // Three frames from one continuous hold measure the sensor, not the
        // protocol, and would report a flatteringly small SEM. BENCHMARKS.md
        // specifies full repositioning for exactly this reason.
        if case .capturesTooClose = EnrolmentNoiseFloor.validate(
            [capture(0, 50), capture(1, 50.1), capture(2, 49.9)]) {
            check("captures without repositioning are refused", true)
        } else {
            check("captures without repositioning are refused", false)
        }

        if case .sessionTooLong = EnrolmentNoiseFloor.validate(
            [capture(0, 50), capture(20, 53), capture(3600, 47)]) {
            check("a set spread over an hour is refused", true)
        } else {
            check("a set spread over an hour is refused", false)
        }

        if case .captureRejected(let index) = EnrolmentNoiseFloor.validate(
            [capture(0, 50), capture(20, 53, clean: false), capture(40, 47)]) {
            check("an unusable capture is named by position", index == 1)
        } else {
            check("an unusable capture is rejected", false)
        }

        let estimates = EnrolmentNoiseFloor.estimate(from: good)
        check("an estimate is produced", estimates.count == 1)
        check("it recovers the spread of the three readings",
              abs((estimates.first?.sem ?? 0) - 3.0) < 0.5,
              "\(estimates.first?.sem ?? -1)")
        check("its scope is within-session, not between-day",
              estimates.first?.scope == .withinSession)
        check("SDC follows from SEM",
              abs((estimates.first?.smallestDetectableChange ?? 0)
                  - 1.959963984540054 * 2.0.squareRoot() * (estimates.first?.sem ?? 0)) < 1e-9)

        // At two degrees of freedom the interval is enormous, which is the
        // honest cost of a forty-second protocol and is shown rather than
        // hidden.
        if let estimate = estimates.first {
            check("the confidence interval on three captures is very wide",
                  estimate.semUpperBound / max(estimate.semLowerBound, 1e-9) > 3,
                  String(format: "%.2f to %.2f", estimate.semLowerBound, estimate.semUpperBound))
        }

        // The corpus's stated risk. Promoting a within-session figure to a
        // between-day claim must be an explicit choice, never a default.
        let inflated = EnrolmentNoiseFloor.estimate(from: good, inflateToBetweenDay: true)
        check("inflation is opt-in and widens the estimate",
              (inflated.first?.sem ?? 0) > (estimates.first?.sem ?? 0))
        check("and relabels the scope",
              inflated.first?.scope == .betweenDay)
        check("the inflation factor is a named, arguable constant",
              EnrolmentNoiseFloor.betweenDayInflation > 1)

        check("an invalid set produces no estimate at all",
              EnrolmentNoiseFloor.estimate(from: Array(good.prefix(2))).isEmpty)

        check("the ask emphasises putting the phone down",
              EnrolmentNoiseFloor.body.lowercased().contains("putting it down matters"))
        check("the completion message states the limitation",
              EnrolmentNoiseFloor.completion(estimates).contains("Day-to-day"))
        check("a failed enrolment says so plainly",
              EnrolmentNoiseFloor.completion([]).contains("could not be compared"))


        // MARK: - Changepoint detection

        section("Changepoint detection — segment the trend at the step")

        // STATE.md, uncontested item 4: "The in-frame patch is physically
        // constant, so any unexplained step in its measured value is an OS
        // update, a lens hand-off, or a new learned prior... No published work
        // does this, and it is the only defence found against silent
        // photometric drift."

        struct Noise {
            private var state: UInt32
            init(seed: UInt32) { state = seed }
            mutating func gaussian() -> Double {
                state &+= 0x6D2B79F5
                var z = state
                z = (z ^ (z >> 15)) &* (z | 1)
                z ^= z &+ (z ^ (z >> 7)) &* (z | 61)
                let u1 = max(Double((z ^ (z >> 14)) & 0xFFFFFF) / Double(0x1000000), 1e-9)
                state &+= 0x6D2B79F5
                var w = state
                w = (w ^ (w >> 15)) &* (w | 1)
                w ^= w &+ (w ^ (w >> 7)) &* (w | 61)
                let u2 = Double((w ^ (w >> 14)) & 0xFFFFFF) / Double(0x1000000)
                return (-2 * log(u1)).squareRoot() * cos(2 * Double.pi * u2)
            }
        }

        func provenanceAt(os: String = "26.1.2", lens: String = "Back Dual Wide")
            -> MeasurementProvenance {
            MeasurementProvenance(
                deviceModel: "iPhone17,2", osVersion: os, appVersion: "1.4.0",
                weightsHash: "abc", lensIdentifier: lens, focalLength35mm: 26,
                capturedAt: epoch, localHour: 10)
        }

        func point(_ index: Int, _ value: Double,
                   provenance: MeasurementProvenance? = nil)
            -> ChangepointDetector.Point {
            ChangepointDetector.Point(
                at: epoch.addingTimeInterval(Double(index) * 86_400),
                value: value, provenance: provenance)
        }

        // A control that held. Nothing to find, and finding something here
        // would split a person's history for no reason.
        var random = Noise(seed: 99)
        let steady = (0..<24).map { point($0, 0.50 + random.gaussian() * 0.004) }
        check("a steady control has no changepoints",
              ChangepointDetector.detect(steady).isEmpty,
              "\(ChangepointDetector.detect(steady).count) found")
        check("a steady control is one segment",
              ChangepointDetector.segments(steady).count == 1)

        // A permanent step, which is what an OS update looks like. ControlDrift
        // would reject every capture after it forever; the right answer is to
        // cut the series and carry on.
        var stepped: [ChangepointDetector.Point] = []
        for index in 0..<12 {
            stepped.append(point(index, 0.50 + random.gaussian() * 0.004,
                                 provenance: provenanceAt()))
        }
        for index in 12..<24 {
            stepped.append(point(index, 0.62 + random.gaussian() * 0.004,
                                 provenance: provenanceAt(os: "26.2.0")))
        }
        let found = ChangepointDetector.detect(stepped)
        check("a permanent step is detected", !found.isEmpty, "\(found.count)")
        if let first = found.first {
            check("the step is located at the right point",
                  abs(first.index - 12) <= 1, "\(first.index)")
            check("the shift is reported with the right sign and size",
                  abs(abs(first.shift) - 0.12) < 0.01, "\(first.shift)")
            // The whole value of the composition: a step that coincides with an
            // OS change is explained, and an unexplained one is the more
            // worrying case.
            check("the step is explained by the provenance",
                  first.isExplained
                    && first.explanation.contains(.osVersionChanged),
                  "\(first.explanation)")
            check("an explained step says what changed",
                  ChangepointDetector.message(for: first).contains("camera"))
        }
        check("a stepped series is split into two segments",
              ChangepointDetector.segments(stepped).count == 2,
              "\(ChangepointDetector.segments(stepped).count)")
        check("only the most recent segment is comparable to a new reading",
              ChangepointDetector.currentSegment(stepped)?.lowerBound ?? 0 > 10)

        // An unexplained step is the more worrying finding, and says less
        // because less is known.
        var unexplained: [ChangepointDetector.Point] = []
        for index in 0..<12 {
            unexplained.append(point(index, 0.50 + random.gaussian() * 0.004,
                                     provenance: provenanceAt()))
        }
        for index in 12..<24 {
            unexplained.append(point(index, 0.62 + random.gaussian() * 0.004,
                                     provenance: provenanceAt()))
        }
        if let first = ChangepointDetector.detect(unexplained).first {
            check("a step with no provenance change is flagged as unexplained",
                  !first.isExplained)
            check("and says Axis cannot tell what changed",
                  ChangepointDetector.message(for: first).contains("cannot tell"))
        } else {
            check("an unexplained step is still detected", false)
        }

        // A false changepoint splits a person's history and orphans their
        // baseline, which is far worse than reporting through a small step.
        var drifty: [ChangepointDetector.Point] = []
        for index in 0..<24 {
            drifty.append(point(index, 0.50 + Double(index) * 0.001
                                + random.gaussian() * 0.004))
        }
        // A step and a ramp are genuinely different findings. A step is
        // instrumental; a ramp is the shape a real slow change makes, and
        // cutting the series there discards real history to defend against an
        // artefact that is not present.
        check("a slow drift is not mistaken for a step",
              ChangepointDetector.detect(drifty).isEmpty,
              "\(ChangepointDetector.detect(drifty).count) found")
        check("a straight line fits a ramp better than two means do",
              ChangepointDetector.linearResidualVariance(drifty.map(\.value))
                < ChangepointDetector.twoMeansResidualVariance(
                    drifty.map(\.value), splitAt: 12))
        check("and fits a step far worse",
              ChangepointDetector.linearResidualVariance(stepped.map(\.value))
                > ChangepointDetector.twoMeansResidualVariance(
                    stepped.map(\.value), splitAt: 12)
                    * ChangepointDetector.minimumAdvantageOverRamp)

        check("a short series yields nothing rather than guessing",
              ChangepointDetector.detect(Array(steady.prefix(6))).isEmpty)
        check("an empty series has no segments",
              ChangepointDetector.segments([]).isEmpty)
        check("a constant series cannot be split",
              ChangepointDetector.bestSplit(
                (0..<20).map { point($0, 0.5) }) == nil)
        check("segments tile the series with no gaps",
              ChangepointDetector.segments(stepped)
                .reduce(0) { $0 + $1.count } == stepped.count)

        print("\n\(checks - failures)/\(checks) checks passed")
        if failures > 0 {
            print("\(failures) FAILED")
            exit(1)
        }
    }
}
