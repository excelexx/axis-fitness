import Foundation

/// The conditions a measurement was made under.
///
/// Named `MeasurementProvenance` rather than `CaptureProvenance` because
/// `Axis/Face/FaceModels.swift` already has a type by the latter name with a
/// different and lighter shape (device, system, app, source, camera position).
/// The collision only surfaced when the test-compile gate started building both
/// modules together — it would have failed `make build` on a machine with
/// Xcode, and nothing on this one would have caught it.
///
/// The two are not merged deliberately. The Face one records where a
/// *photograph* came from; this one records the conditions a *measurement* was
/// made under, and the extra fields — weights hash, lens, lock states, local
/// hour — exist because they are covariates rather than metadata. Widening the
/// Face type to carry them would put them on every photograph whether or not
/// anything was measured from it.
///
/// ## Why every field here is load-bearing
///
/// `brownfield/STATE.md`, uncontested next action 1:
///
/// > … capture provenance (device, OS, app version, weights hash, lens, lock
/// > states)
///
/// And, from the wave-3 close, the reason it matters more than it looks:
///
/// > The in-frame patch is physically constant, so any unexplained step in its
/// > measured value is an OS update, a lens hand-off, or a new learned prior.
/// > Changepoint-detect on it and segment the trend at the step rather than
/// > reporting through it. No published work does this, and it is the only
/// > defence found against silent photometric drift.
///
/// That defence is impossible without this record. A trend that steps on the
/// day iOS shipped a new camera pipeline is indistinguishable from a trend that
/// steps because the person changed, unless the app wrote down which day that
/// was. **Provenance is not metadata; it is the covariate.**
///
/// The specific hazards each field exists for are on each property, because a
/// field whose purpose is not written down is a field someone will later
/// decide is redundant.
struct MeasurementProvenance: Codable, Sendable, Equatable {

    // MARK: - Software

    /// Model identifier, e.g. `iPhone17,2`.
    ///
    /// The marketing name is deliberately not used: two devices sold under one
    /// name can have different sensors, and the identifier is what actually
    /// discriminates.
    let deviceModel: String

    /// e.g. `26.1.2`.
    ///
    /// The most important single field. Apple's ISP is not versioned
    /// separately, so an OS version is the only available proxy for "the
    /// camera pipeline changed underneath us", and the camera persona
    /// established that there is no public API to lock its behaviour.
    let osVersion: String

    /// This app's version, so a change in *our* measurement code is
    /// distinguishable from a change in theirs.
    let appVersion: String

    /// Hash of the model weights in use.
    ///
    /// A retrained skin model is a new instrument. Comparing a reading taken
    /// under one set of weights to a reading taken under another is comparing
    /// two instruments, and the judge surface already learned this the hard
    /// way — `brownfield/STATE.md` records that `JudgeAgreement.partitioned`
    /// documented exactly this rule, was tested, was called by nothing, and
    /// every screen pooled anyway.
    let weightsHash: String

    // MARK: - Optics

    /// Which physical camera, e.g. `Back Dual Wide`, `TrueDepth`.
    ///
    /// A multi-camera iPhone hands off between lenses *silently* as the subject
    /// distance changes. The focal length, the distortion profile and the
    /// sensor all change at that boundary, so a hand-off inside a series is a
    /// step change with no bodily cause.
    let lensIdentifier: String?

    /// 35mm-equivalent focal length.
    ///
    /// Perspective distortion is a strong function of this, and several corpus
    /// questions — jawline, nose, midface — are explicitly flagged as
    /// focal-length confounded.
    let focalLength35mm: Double?

    /// Distance from lens to subject, metres, where the device can measure it.
    let subjectDistance: Double?

    // MARK: - Lock states

    /// Whether exposure was locked at capture.
    ///
    /// Auto-exposure will happily expose two photographs of the same face
    /// differently because of what is behind it. When these are false, the
    /// capture is a photograph; when they are true, it is closer to a
    /// measurement.
    let exposureLocked: Bool
    let whiteBalanceLocked: Bool
    let focusLocked: Bool

    /// ISO and shutter, where reported. Useful for explaining a noisy frame
    /// after the fact rather than for gating one at the time.
    let iso: Double?
    let exposureDuration: Double?

    /// Whether the torch or screen flash fired.
    ///
    /// A flash is a controlled illuminant and is *better* for colour, so this
    /// is not a defect flag — it is a covariate, and mixing flash and non-flash
    /// captures in one series is the problem rather than either alone.
    let illuminationAssisted: Bool

    // MARK: - Time

    let capturedAt: Date

    /// Local hour, 0–23.
    ///
    /// Stored separately from the timestamp because it is the covariate that
    /// matters for every EPH target, and deriving it later needs the timezone
    /// that was in force *then*, which is not recoverable from a UTC instant.
    /// Sebum has a strong diurnal cycle; a series of forehead-shine readings
    /// without the hour is a series of readings of the person's schedule.
    let localHour: Int

    init(
        deviceModel: String,
        osVersion: String,
        appVersion: String,
        weightsHash: String,
        lensIdentifier: String? = nil,
        focalLength35mm: Double? = nil,
        subjectDistance: Double? = nil,
        exposureLocked: Bool = false,
        whiteBalanceLocked: Bool = false,
        focusLocked: Bool = false,
        iso: Double? = nil,
        exposureDuration: Double? = nil,
        illuminationAssisted: Bool = false,
        capturedAt: Date,
        localHour: Int
    ) {
        self.deviceModel = deviceModel
        self.osVersion = osVersion
        self.appVersion = appVersion
        self.weightsHash = weightsHash
        self.lensIdentifier = lensIdentifier
        self.focalLength35mm = focalLength35mm
        self.subjectDistance = subjectDistance
        self.exposureLocked = exposureLocked
        self.whiteBalanceLocked = whiteBalanceLocked
        self.focusLocked = focusLocked
        self.iso = iso
        self.exposureDuration = exposureDuration
        self.illuminationAssisted = illuminationAssisted
        self.capturedAt = capturedAt
        self.localHour = localHour
    }

    // MARK: - Comparability

    /// A reason two captures may not be directly comparable.
    ///
    /// Each is a *step change with no bodily cause*. They are returned as a
    /// list rather than a Bool because the right response differs: a lens
    /// hand-off is a reason to re-baseline, an unlocked exposure is a reason to
    /// widen the error bar, and an app-version change may be neither.
    enum Break: String, Codable, Sendable, Equatable {
        case differentDevice
        case osVersionChanged
        case appVersionChanged
        case weightsChanged
        case lensChanged
        case focalLengthChanged
        case illuminationModeChanged
        case timeOfDayDiffers

        /// Whether this break invalidates the comparison outright, as opposed
        /// to widening its uncertainty.
        ///
        /// Only two do. A different device and different weights are different
        /// instruments; the rest are the same instrument used differently, and
        /// treating them as fatal would segment every real series into
        /// fragments.
        var isFatal: Bool {
            switch self {
            case .differentDevice, .weightsChanged: return true
            default: return false
            }
        }

        var explanation: String {
            switch self {
            case .differentDevice:
                return "These were taken on different phones, which measure differently."
            case .osVersionChanged:
                return "iOS changed how the camera processes photos between these two."
            case .appVersionChanged:
                return "Axis itself changed between these two."
            case .weightsChanged:
                return "Axis's measurement model was updated between these two, "
                    + "so they came from different instruments."
            case .lensChanged:
                return "The phone used a different lens for these two."
            case .focalLengthChanged:
                return "These were taken at noticeably different distances."
            case .illuminationModeChanged:
                return "One of these used the flash and the other did not."
            case .timeOfDayDiffers:
                return "These were taken at very different times of day."
            }
        }
    }

    /// What stands between these two captures.
    ///
    /// - Parameter timeOfDaySensitive: set for EPH targets, where the hour is a
    ///   confound rather than a curiosity. Passed in rather than inferred,
    ///   because this type does not know what is being measured — and a file
    ///   that guessed would be wrong for half the callers.
    func breaks(
        against other: MeasurementProvenance,
        timeOfDaySensitive: Bool = false
    ) -> [Break] {
        var found: [Break] = []
        if deviceModel != other.deviceModel { found.append(.differentDevice) }
        if osVersion != other.osVersion { found.append(.osVersionChanged) }
        if appVersion != other.appVersion { found.append(.appVersionChanged) }
        if weightsHash != other.weightsHash { found.append(.weightsChanged) }
        if let mine = lensIdentifier, let theirs = other.lensIdentifier, mine != theirs {
            found.append(.lensChanged)
        }
        if let mine = focalLength35mm, let theirs = other.focalLength35mm,
           theirs > 0, abs(mine - theirs) / theirs > 0.15 {
            found.append(.focalLengthChanged)
        }
        if illuminationAssisted != other.illuminationAssisted {
            found.append(.illuminationModeChanged)
        }
        if timeOfDaySensitive {
            // Circular distance on a 24-hour clock: 23:00 and 01:00 are two
            // hours apart, not twenty-two.
            let raw = abs(localHour - other.localHour)
            if min(raw, 24 - raw) > 4 { found.append(.timeOfDayDiffers) }
        }
        return found
    }

    /// Whether the capture was made under controlled optics.
    ///
    /// All three locks. Reported rather than required: `CONSUMER_REFRAME.md`
    /// puts low friction first, and demanding locked exposure would turn a
    /// two-second capture into a procedure. What it buys is a narrower error
    /// bar on the readings that happen to have it.
    var isControlled: Bool {
        exposureLocked && whiteBalanceLocked && focusLocked
    }

    /// A short line for a diagnostics screen.
    var summary: String {
        var parts = [deviceModel, "iOS \(osVersion)", "app \(appVersion)"]
        if let lensIdentifier { parts.append(lensIdentifier) }
        parts.append(isControlled ? "locked" : "auto")
        return parts.joined(separator: " · ")
    }
}
