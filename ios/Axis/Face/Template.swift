import Foundation

/// Choosing what a check-in is compared against.
///
/// The web app, and this app until now, compared every check-in against the
/// first photograph forever. That is the cheapest possible choice and it has a
/// measured defect: **asymmetric processing manufactures change.**
///
/// Reuter et al. 2012 (*NeuroImage* 61(4):1402–1418) built a longitudinal
/// pipeline specifically to remove this. Their negative result is the one that
/// matters here: initialising timepoint 2 from timepoint 1, versus initialising
/// timepoint 1 from timepoint 2, produced systematically different measured
/// change on the same data, significant at p<0.001. Not noise — a bias with a
/// direction, introduced purely by which image was treated as the origin.
/// Removing interpolation asymmetries alone was explicitly not enough. The fix
/// was architectural: build an unbiased within-subject template that privileges
/// no timepoint, and process every timepoint against that. Test-retest ICC
/// across 16 structures rose from 0.853 to 0.927 with no change to the scanner,
/// the subjects, or the acquisition.
///
/// We cannot co-register and resample photographs the way that pipeline does
/// volumes. What we can do is stop privileging the first photograph for a
/// reason as arbitrary as it having been taken first. A baseline shot slightly
/// too close, or in unusual light, contaminates every verdict that follows it,
/// and the user has no way to know.
///
/// So the reference is the **medoid** of the captures: the one whose framing is
/// most typical of the whole series. It is still one real photograph — nothing
/// is synthesised, and the judge still sees two genuine images — but which one
/// it is now depends on the series as a whole rather than on capture order.
enum Template {
    /// Below this the medoid is meaningless: with two or three captures the
    /// "most typical" one is an artefact of a tiny sample, and switching
    /// reference on that basis is noise dressed up as method.
    static let minimumForMedoid = 4

    /// How far off-centre the standing reference has to be before it is worth
    /// replacing it.
    ///
    /// Hysteresis, and it is load-bearing. Every reference change starts a new
    /// epoch, and verdicts either side of one cannot be pooled (see
    /// `referenceEpoch`), so a reference that drifts with every capture would
    /// reset the trend continually and the app would never say anything. The
    /// reference should change rarely, when it is clearly wrong, and not
    /// otherwise.
    static let switchMargin = 0.25

    struct Choice: Equatable {
        /// The check-in to judge the new photograph against.
        let reference: FaceCheckIn
        /// Epoch the resulting verdict belongs to.
        let epoch: Int
    }

    /// Picks the reference for the next check-in.
    ///
    /// `checkIns` must be the existing series, oldest first. Returns nil when
    /// there is nothing to compare against yet, which is the baseline case.
    static func choose(from checkIns: [FaceCheckIn]) -> Choice? {
        guard let baseline = checkIns.first else { return nil }

        let standing = currentReference(in: checkIns) ?? baseline
        let standingEpoch = checkIns.compactMap(\.referenceEpoch).max() ?? 0

        // Only captures with a measured skin fraction can be ranked. Older
        // records predate the field; they stay in the history and out of the
        // selection rather than being guessed at.
        let measurable = checkIns.filter { $0.skinFraction != nil }
        guard measurable.count >= minimumForMedoid,
              let centre = median(measurable.compactMap(\.skinFraction))
        else {
            return Choice(reference: standing, epoch: standingEpoch)
        }

        let best = measurable.min { a, b in
            abs((a.skinFraction ?? 0) - centre) < abs((b.skinFraction ?? 0) - centre)
        }
        guard let best else { return Choice(reference: standing, epoch: standingEpoch) }

        // Keep the standing reference unless it is materially off-centre. The
        // comparison is relative to the median rather than absolute, so it
        // means the same thing for a tight series and a scattered one.
        let standingOffset = standing.skinFraction.map { abs($0 - centre) / max(centre, 0.0001) }
        guard let offset = standingOffset else {
            return Choice(reference: best, epoch: standingEpoch + 1)
        }
        if offset <= switchMargin || best.id == standing.id {
            return Choice(reference: standing, epoch: standingEpoch)
        }
        return Choice(reference: best, epoch: standingEpoch + 1)
    }

    /// The reference the most recent judged check-in actually used.
    private static func currentReference(in checkIns: [FaceCheckIn]) -> FaceCheckIn? {
        guard let referenceId = checkIns.last(where: { $0.referenceId != nil })?.referenceId
        else { return nil }
        return checkIns.first { $0.id == referenceId }
    }

    /// Which epoch a series is currently in. Records written before epochs
    /// existed are all one implicit epoch 0.
    static func currentEpoch(in checkIns: [FaceCheckIn]) -> Int {
        checkIns.compactMap(\.referenceEpoch).max() ?? 0
    }

    /// Explains a reference change, for the readout. Silence when nothing
    /// changed — a reference switch is not something the user did wrong.
    static func describeEpochChange(in checkIns: [FaceCheckIn]) -> String? {
        let epochs = Set(checkIns.compactMap(\.referenceEpoch))
        guard epochs.count > 1, let latest = epochs.max() else { return nil }
        let inEpoch = checkIns.filter { ($0.referenceEpoch ?? 0) == latest }.count
        guard inEpoch < 2 else { return nil }
        return "Comparing against a more typical photo of yours now, so the trend starts fresh."
    }
}

func median(_ values: [Double]) -> Double? {
    guard !values.isEmpty else { return nil }
    let sorted = values.sorted()
    let middle = sorted.count / 2
    if sorted.count % 2 == 1 { return sorted[middle] }
    return (sorted[middle - 1] + sorted[middle]) / 2
}
