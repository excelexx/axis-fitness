import Foundation

/// A region of the same person that should *not* change, used as the reference
/// for one that might.
///
/// ## What this replaces
///
/// From `brownfield/expansion/QUESTION_SPACE_STRESS_TEST.md` §10.2, *"In-frame
/// negative-control region replaces absolute photometric calibration"*:
///
/// > **Replaces:** colour-card calibration, controlled lighting, cross-device
/// > colour management.
/// >
/// > pick a skin region that should *not* change — mid-forehead for an
/// > acne-on-cheek question, the contralateral untreated area, the sclera
/// > (near-invariant white), the iris, or a tooth — and report the target
/// > *relative to it*. The user's own body supplies the comparison star.
///
/// "The user's own body supplies the comparison star" is the whole idea, and
/// the astronomy borrowing is exact: differential photometry does not measure a
/// star's absolute brightness, it measures the ratio to a nearby star that is
/// known to be steady, because every atmospheric and instrumental term divides
/// out. The same terms divide out here — illuminant colour, exposure, white
/// balance, sensor response — because both regions are in one photograph.
///
/// ## The free self-diagnostic
///
/// > if the negative-control region moves, the capture is bad and the reading
/// > should be discarded rather than reported. Measuring something that should
/// > not change is the cheapest possible quality gate.
///
/// That is `ControlDrift`, and it is a genuinely different check from anything
/// in `Quality/`. The quality gate asks *does this frame look measurable*. This
/// asks *did this frame actually measure the same thing as last time* — and it
/// can answer that without knowing anything about photography, because it has
/// a quantity whose true value is known not to have changed.
///
/// ## The risk, which decides the design
///
/// > **Risk:** control regions are only invariant under some questions
/// > (forehead is a terrible control for a sebum question), so control
/// > selection must be question-conditioned — which is precisely what a
/// > measurement compiler is for.
///
/// So `select(for:)` takes a measurand, and refuses rather than returning a
/// default. A wrong control is worse than none: it divides the signal by
/// something that moved, and produces a confidently wrong ratio.
enum NegativeControl {

    /// A region offered as a control.
    enum Region: String, Codable, Sendable, CaseIterable, Equatable {
        /// Mid-forehead. Large, flat, usually well lit.
        case midForehead
        /// The same region on the other side of the body.
        ///
        /// The strongest control there is when the condition is one-sided, and
        /// the same thing `BilateralComparison` uses — this file is the general
        /// case of which that is the special one.
        case contralateral
        /// The white of the eye. Near-invariant, and the corpus names it.
        case sclera
        /// A tooth. Also near-invariant, and visible only when smiling.
        case tooth
        /// The bridge of the nose.
        case noseBridge
        /// The chin.
        case chin

        var anatomy: TargetIdentity.Anatomy {
            switch self {
            case .midForehead:   return .forehead
            case .contralateral: return .cheek
            case .sclera:        return .sclera
            case .tooth:         return .tooth
            case .noseBridge:    return .nose
            case .chin:          return .chin
            }
        }

        /// Whether this region requires an expression that changes the face.
        ///
        /// A tooth is only visible in a smile, and a smile moves the
        /// nasolabial folds, the cheeks and the perioral region — so using a
        /// tooth as the control for any of those is self-defeating.
        var requiresSmile: Bool { self == .tooth }

        var label: String {
            switch self {
            case .midForehead:   return "mid-forehead"
            case .contralateral: return "the other side"
            case .sclera:        return "the white of the eye"
            case .tooth:         return "a tooth"
            case .noseBridge:    return "the bridge of the nose"
            case .chin:          return "the chin"
            }
        }
    }

    /// Why a region is or is not a valid control for a given measurand.
    enum Rejection: String, Sendable, Equatable {
        /// The control region shares the property being measured, so it is not
        /// invariant under this question.
        ///
        /// The corpus's own example: "forehead is a terrible control for a
        /// sebum question", because the forehead is the *oiliest* part of the
        /// face and moves with exactly the thing being measured.
        case notInvariantUnderThisQuestion
        /// The control is the target.
        case sameRegionAsTarget
        /// Using it would change the expression the target is measured under.
        case requiresConflictingExpression
        /// The property cannot be measured on that region at all — melanin on
        /// a sclera is not a thing.
        case propertyNotMeasurableThere

        var explanation: String {
            switch self {
            case .notInvariantUnderThisQuestion:
                return "that region changes with the same thing being measured"
            case .sameRegionAsTarget:
                return "that is the region being measured"
            case .requiresConflictingExpression:
                return "using it would need a different facial expression"
            case .propertyNotMeasurableThere:
                return "that property cannot be measured on that region"
            }
        }
    }

    /// Whether a region can serve as a control for a measurand.
    ///
    /// Returns nil when it can. The rejection cases are the useful output.
    static func reject(_ region: Region, for measurand: Measurand) -> Rejection? {
        if region.anatomy == measurand.target.anatomy
            && region != .contralateral {
            return .sameRegionAsTarget
        }

        // The corpus's named failure. A control must be invariant under the
        // question, and "invariant" is a property of the pair, not of the
        // region.
        switch measurand.property {
        case .texture where region == .midForehead:
            // Shine and roughness both live in `texture` here, and the
            // forehead is the T-zone. It is the single worst choice for
            // anything sebum-adjacent and the corpus names it explicitly.
            return .notInvariantUnderThisQuestion
        case .colour where region == .midForehead:
            // Forehead pigmentation moves with sun exposure at least as much
            // as a cheek does.
            return .notInvariantUnderThisQuestion
        case .density, .count:
            // Pore and lesion density are region-specific; there is no region
            // whose density is invariant while another's changes.
            guard region == .contralateral else { return .notInvariantUnderThisQuestion }
        default:
            break
        }

        // A sclera or a tooth has no skin properties.
        if region == .sclera || region == .tooth {
            switch measurand.property {
            case .colour: break
            default: return .propertyNotMeasurableThere
            }
        }

        if region.requiresSmile {
            switch measurand.target.anatomy {
            case .nasolabial, .perioral, .lip, .cheek, .chin, .smile:
                return .requiresConflictingExpression
            default: break
            }
        }

        return nil
    }

    /// The best control for a measurand, or nil if none is defensible.
    ///
    /// Nil is a real and common answer. A caller that needs a control and gets
    /// nil must report an absolute value with the caveat that it is absolute,
    /// rather than dividing by something arbitrary — which is the failure this
    /// whole file is written to prevent.
    ///
    /// Ordering is by strength: the contralateral region shares everything with
    /// the target except the condition, so nothing else comes close.
    static func select(for measurand: Measurand) -> Region? {
        var ordered: [Region] = []
        if measurand.target.anatomy.isPaired && measurand.target.laterality != .midline {
            ordered.append(.contralateral)
        }
        ordered += [.sclera, .noseBridge, .chin, .midForehead, .tooth]
        return ordered.first { reject($0, for: measurand) == nil }
    }

    /// Every region that would serve, strongest first. For a diagnostics view.
    static func candidates(for measurand: Measurand) -> [Region] {
        var ordered: [Region] = []
        if measurand.target.anatomy.isPaired && measurand.target.laterality != .midline {
            ordered.append(.contralateral)
        }
        ordered += [.sclera, .noseBridge, .chin, .midForehead, .tooth]
        return ordered.filter { reject($0, for: measurand) == nil }
    }

    // MARK: - Relative reporting

    /// A target measured against its control.
    struct RelativeReading: Sendable, Equatable {
        let target: Quantity
        let control: Quantity
        let region: Region
        /// Target divided by control — the quantity that survives a change of
        /// illuminant, camera or exposure.
        let ratio: Quantity

        /// The ratio, expressed so a reader can tell which way is which.
        var summary: String {
            String(format: "%.3g relative to %@", ratio.value, region.label)
        }
    }

    /// Express a target relative to its control.
    ///
    /// Returns nil when the two are not commensurable or when the control is
    /// near zero, rather than producing an enormous ratio — a control that has
    /// gone to zero is a broken measurement, not an infinite signal.
    static func relative(
        target: Quantity,
        control: Quantity,
        region: Region
    ) -> RelativeReading? {
        guard abs(control.value) > 1e-6, let ratio = target / control else { return nil }
        return RelativeReading(
            target: target, control: control, region: region, ratio: ratio)
    }
}

/// The self-diagnostic: has the control moved when it should not have?
///
/// > Measuring something that should not change is the cheapest possible
/// > quality gate.
///
/// This answers a question the capture-quality gate cannot. `Quality/` inspects
/// one frame and asks whether it *looks* measurable — sharp enough, evenly lit,
/// correctly framed. It has no way to know whether the frame measures the same
/// thing as the last one, because it has never seen the last one.
///
/// A control region has a known-constant true value, so any change in its
/// measured value is instrument drift by construction. That is a stronger
/// statement than anything a single-frame heuristic can make, and it costs one
/// extra region per capture.
enum ControlDrift {

    enum Verdict: Sendable, Equatable {
        /// The control held. The reading can be trusted.
        case stable(drift: Double)
        /// The control moved. The reading should be discarded, not reported.
        case drifted(by: Double, threshold: Double)
        /// No baseline for the control yet, so nothing can be said.
        ///
        /// Distinct from `stable`. The first capture in a series has nothing to
        /// drift against, and reporting it as stable would claim a check that
        /// was never run.
        case noBaseline
        /// The uncertainty is unknown, so no threshold exists.
        case notAssessable
    }

    /// How far a control may move, as a fraction of its baseline value.
    ///
    /// PROVENANCE: chosen, NOT validated. It is deliberately generous: a
    /// control that trips on ordinary variation would discard good captures,
    /// and the corpus's framing is that this is a *cheap* gate rather than a
    /// strict one.
    static let relativeTolerance = 0.15

    /// Compare a control reading against its own history.
    ///
    /// - Parameter baseline: earlier readings of the same control region,
    ///   under the same measurand. Their median is the reference — a mean would
    ///   be dragged by the first bad capture, the same error the `Series`
    ///   baseline made and that its harness caught.
    static func assess(
        current: Quantity,
        baseline: [Quantity]
    ) -> Verdict {
        let usable = baseline.filter { $0.unit == current.unit }
        guard !usable.isEmpty else { return .noBaseline }

        let level = StatsDescriptive.median(usable.map(\.value))
        guard abs(level) > 1e-9 else { return .notAssessable }

        let drift = abs(current.value - level) / abs(level)

        // Where an uncertainty exists, use it: a control whose measurement
        // error is large has not "drifted" merely by moving within that error.
        if let error = current.uncertainty.standardError, error > 0, abs(level) > 0 {
            let noiseFraction = StatsDistribution.normalQuantile(0.975) * error / abs(level)
            let threshold = max(relativeTolerance, noiseFraction)
            return drift > threshold
                ? .drifted(by: drift, threshold: threshold)
                : .stable(drift: drift)
        }

        return drift > relativeTolerance
            ? .drifted(by: drift, threshold: relativeTolerance)
            : .stable(drift: drift)
    }

    /// What to tell the person.
    ///
    /// A drifted control is not their fault and is not a defect they can see,
    /// so the message explains the consequence rather than the mechanism.
    static func message(for verdict: Verdict) -> String? {
        switch verdict {
        case .stable, .noBaseline, .notAssessable:
            return nil
        case .drifted:
            return "Something about the lighting or the camera differs enough "
                + "from your other photos that this reading would not be "
                + "comparable. It has not been added to your history."
        }
    }
}
