import Foundation

/// Building a routine from what was measured.
///
/// The rules this encodes are the ones people get wrong, and they are what
/// makes it more useful than a list of ingredients:
///
///   Fewer steps, held. A twelve-step routine abandoned in three weeks is worth
///   less than four steps kept for a year, so there is a hard cap and it is
///   spent on the highest-scoring things rather than on covering every sign.
///
///   One new active at a time. Starting three at once means that when the skin
///   objects — and it will — there is no way to know which one to drop. The
///   ramp introduces them in order of value, weeks apart.
///
///   Conflicts get scheduled, not dropped. A retinoid and an acid are both
///   worth having; they just cannot go on together. The night schedule resolves
///   that instead of picking one and silently discarding the other.
///
///   The barrier comes first. On skin that is measurably compromised, every
///   irritant is held back until it reads better — because an active applied to
///   a broken barrier makes the thing it was meant to treat worse.
///
/// Everything omitted is reported with the reason. A recommendation you cannot
/// interrogate is indistinguishable from a guess.
enum SkinExperience: String, CaseIterable, Codable, Sendable {
    case new, some, experienced

    var label: String {
        switch self {
        case .new: return "New to this"
        case .some: return "Some experience"
        case .experienced: return "Tolerates strong actives"
        }
    }
}

struct SkinPreferences: Codable, Sendable, Equatable {
    /// Pregnancy, breastfeeding, or simply a decision not to use them.
    var avoidRetinoids = false
    var experience: SkinExperience = .new
    /// Hard cap on steps per session. Four is a routine people keep.
    var maxStepsPerSession = 5

    static let `default` = SkinPreferences()
}

enum SkinFrequency: String, Codable, Sendable {
    case daily, alternate, twiceWeekly, weekly, asNeeded

    var label: String {
        switch self {
        case .daily: return "Every day"
        case .alternate: return "Every other night"
        case .twiceWeekly: return "Twice a week"
        case .weekly: return "Once a week"
        case .asNeeded: return "When needed"
        }
    }
}

struct SkinRoutineStep: Identifiable, Sendable {
    let ingredient: SkinIngredient
    let phase: SkinPhase
    let frequency: SkinFrequency
    /// One sentence tying the step to the measurement.
    let reason: String

    var id: String { "\(ingredient.rawValue)-\(phase.rawValue)" }
}

struct SkinNightPlan: Identifiable, Sendable {
    let night: String
    let ingredients: [SkinIngredient]
    let note: String

    var id: String { night }
}

struct SkinRampWeek: Identifiable, Sendable {
    let week: Int
    let instruction: String
    let watchFor: String

    var id: Int { week }
}

struct SkinShoppingItem: Identifiable, Sendable {
    let ingredient: SkinIngredient
    let phase: SkinPhase
    let look: String
    let why: String

    var id: String { ingredient.rawValue }
}

struct SkinOmission: Identifiable, Sendable {
    let ingredient: SkinIngredient
    let reason: String

    var id: String { ingredient.rawValue }
}

struct SkinRoutine: Sendable {
    let morning: [SkinRoutineStep]
    let evening: [SkinRoutineStep]
    /// Seven nights, resolving every conflict between chosen actives.
    let week: [SkinNightPlan]
    let ramp: [SkinRampWeek]
    let shopping: [SkinShoppingItem]
    let omitted: [SkinOmission]
    let cautions: [String]
    /// True when the barrier gate held everything irritating back.
    let barrierFirst: Bool

    /// True when at least one night differs from the others.
    ///
    /// The week exists to resolve alternation and conflicts. When every night
    /// is the same it resolves nothing, and seven identical rows are noise that
    /// teaches the reader to skip the section on the routines where it matters.
    var weekVaries: Bool {
        guard let first = week.first else { return false }
        return week.contains { $0.note != first.note }
    }
}

enum SkinRoutines {

    /// Dryness or reactivity above this, and the routine is barrier repair
    /// only. Not a soft preference — actives on a compromised barrier reliably
    /// make the original complaint worse, so this overrides the scoring.
    static let barrierThreshold = 58

    private static let evidenceMultiplier: [SkinEvidence: Double] = [
        .strong: 1.0, .moderate: 0.85, .limited: 0.55
    ]

    private static let nights = ["Mon", "Tue", "Wed", "Thu", "Fri", "Sat", "Sun"]

    static func build(
        type: SkinTypeResult,
        signs: [SkinSignScore],
        preferences: SkinPreferences = .default
    ) -> SkinRoutine {
        var severities: [SkinSign: Int] = [:]
        var confidences: [SkinSign: Double] = [:]
        for score in signs {
            severities[score.sign] = score.severity
            confidences[score.sign] = score.confidence
        }

        let sensitive = type.isPositive(.sensitivity, "S")
        let barrierCompromised = (severities[.dryness] ?? 0) >= barrierThreshold
            || (severities[.sensitivity] ?? 0) >= barrierThreshold

        var omitted: [SkinOmission] = []
        let candidates = rank(
            severities: severities,
            confidences: confidences,
            type: type,
            preferences: preferences,
            sensitive: sensitive,
            barrierCompromised: barrierCompromised,
            omitted: &omitted
        )

        let cleanser = pickCleanser(type: type, severities: severities, barrierCompromised: barrierCompromised)
        let moisturiser = pickMoisturiser(type: type, severities: severities, sensitive: sensitive)
        let sunscreen = pickSunscreen(type: type, sensitive: sensitive)

        let treats = pickTreats(candidates, preferences: preferences, barrierCompromised: barrierCompromised)
        let hydrators = pick(candidates, phase: .hydrate, limit: barrierCompromised ? 2 : 1)
        let targeted = barrierCompromised ? [] : pick(candidates, phase: .targeted, limit: 1)

        let morningTreat = treats.filter { $0.info.timeOfDay != .evening }
        let eveningTreat = treats.filter { $0.info.timeOfDay != .morning }

        func step(_ ingredient: SkinIngredient, _ frequency: SkinFrequency) -> SkinRoutineStep {
            SkinRoutineStep(
                ingredient: ingredient,
                phase: ingredient.phase,
                frequency: frequency,
                reason: why(ingredient, severities: severities)
            )
        }

        var morning: [SkinRoutineStep] = [step(cleanser, .daily)]
        morning += morningTreat.prefix(1).map { step($0, frequency(for: $0, among: treats)) }
        morning += hydrators.map { step($0, .daily) }
        morning.append(step(moisturiser, .daily))
        morning.append(step(sunscreen, .daily))
        morning = Array(morning.prefix(preferences.maxStepsPerSession + 1))

        var evening: [SkinRoutineStep] = [step(cleanser, .daily)]
        evening += eveningTreat.map { step($0, frequency(for: $0, among: treats)) }
        evening += hydrators.map { step($0, .daily) }
        evening.append(step(moisturiser, .daily))
        evening += targeted.map { step($0, .asNeeded) }
        evening = Array(evening.prefix(preferences.maxStepsPerSession + 1))

        let week = schedule(
            eveningTreats: eveningTreat,
            targeted: targeted,
            frequency: { frequency(for: $0, among: treats) }
        )

        let purchases = dedupe([cleanser] + treats + hydrators + [moisturiser, sunscreen] + targeted)

        return SkinRoutine(
            morning: morning,
            evening: evening,
            week: week,
            ramp: ramp(treats: treats, barrierCompromised: barrierCompromised, preferences: preferences),
            shopping: shopping(purchases, severities: severities),
            omitted: omitted,
            cautions: cautions(
                treats: treats, type: type, preferences: preferences,
                barrierCompromised: barrierCompromised, severities: severities
            ),
            barrierFirst: barrierCompromised
        )
    }

    // MARK: - Ranking

    private struct Candidate {
        let ingredient: SkinIngredient
        let score: Double
    }

    /// Score every ingredient against what was actually measured.
    ///
    /// The score is the sum of "how well this treats sign X" times "how bad X
    /// is", so an excellent treatment for a problem the person does not have
    /// scores zero. Confidence weighting matters too: a sign the frame barely
    /// supported should not drive a purchase.
    private static func rank(
        severities: [SkinSign: Int],
        confidences: [SkinSign: Double],
        type: SkinTypeResult,
        preferences: SkinPreferences,
        sensitive: Bool,
        barrierCompromised: Bool,
        omitted: inout [SkinOmission]
    ) -> [Candidate] {
        var candidates: [Candidate] = []

        for ingredient in SkinIngredient.allCases {
            let info = ingredient.info

            if info.pregnancyQuery && preferences.avoidRetinoids {
                omitted.append(SkinOmission(
                    ingredient: ingredient,
                    reason: "Held back because you asked to avoid retinoids. Ask a clinician if that changes."
                ))
                continue
            }
            if info.experiencedOnly && preferences.experience != .experienced {
                omitted.append(SkinOmission(
                    ingredient: ingredient,
                    reason: "A harsher option than you need — a gentler ingredient covers the same ground."
                ))
                continue
            }
            if barrierCompromised && info.avoidOnDamagedBarrier {
                omitted.append(SkinOmission(
                    ingredient: ingredient,
                    reason: "The barrier reads compromised. This goes back on the list once dryness settles."
                ))
                continue
            }
            if sensitive && info.irritancy >= 2 && preferences.experience == .new {
                omitted.append(SkinOmission(
                    ingredient: ingredient,
                    reason: "Too strong a start for reactive skin. Revisit once the basics are established."
                ))
                continue
            }

            var score = 0.0
            for (sign, strength) in info.treats {
                let severity = Double(severities[sign] ?? 0)
                score += strength * (severity / 100) * (confidences[sign] ?? 0.5)
            }
            score *= evidenceMultiplier[info.evidence] ?? 1
            if sensitive { score *= 1 - Double(info.irritancy) * 0.12 }

            // Sunscreen is not scored against a measurement. It is the only step
            // whose value is mostly in what it prevents, and it goes in
            // regardless.
            if info.phase == .protect { score += 0.5 }

            // A nudge from the pigment axis: on skin that marks, tone work and
            // sun protection are worth more than raw severity suggests, because
            // the downside of a breakout is longer-lived.
            if type.isPositive(.pigment, "P"), (info.treats[.unevenTone] ?? 0) > 0 {
                score *= 1.2
            }

            candidates.append(Candidate(ingredient: ingredient, score: score))
        }

        return candidates.sorted { $0.score > $1.score }
    }

    private static func pickCleanser(
        type: SkinTypeResult,
        severities: [SkinSign: Int],
        barrierCompromised: Bool
    ) -> SkinIngredient {
        if barrierCompromised { return .gentleCleanser }
        if type.isPositive(.sensitivity, "S") { return .gentleCleanser }
        if (severities[.oiliness] ?? 0) >= 45 || (severities[.breakouts] ?? 0) >= 40 {
            return .gelCleanser
        }
        return .gentleCleanser
    }

    private static func pickMoisturiser(
        type: SkinTypeResult,
        severities: [SkinSign: Int],
        sensitive: Bool
    ) -> SkinIngredient {
        if (severities[.dryness] ?? 0) >= 55 { return .ceramides }
        if sensitive && (severities[.redness] ?? 0) >= 40 { return .colloidalOatmeal }
        if (severities[.dryness] ?? 0) >= 30 { return .ceramides }
        if type.primary == .oily { return .dimethicone }
        return .ceramides
    }

    /// Mineral and tinted where visible light matters — pigmenting or reactive
    /// skin. On pigmenting skin this is the highest-value product in the
    /// routine, and a clear filter does not block the wavelengths that drive it.
    private static func pickSunscreen(type: SkinTypeResult, sensitive: Bool) -> SkinIngredient {
        type.isPositive(.pigment, "P") || sensitive ? .mineralSunscreen : .organicSunscreen
    }

    /// At most two leave-on actives.
    ///
    /// Two is the number that fits alternate nights without either becoming
    /// fortnightly, and about as much as anyone new to this keeps up.
    private static func pickTreats(
        _ candidates: [Candidate],
        preferences: SkinPreferences,
        barrierCompromised: Bool
    ) -> [SkinIngredient] {
        guard !barrierCompromised else { return [] }
        let limit = preferences.experience == .new ? 1 : 2

        var chosen: [SkinIngredient] = []
        for candidate in candidates {
            if chosen.count >= limit { break }
            guard candidate.ingredient.phase == .treat, candidate.score >= 0.12 else { continue }
            // Two actives that conflict are fine — they get scheduled apart —
            // but two that do the same job are one purchase wasted, and two
            // from the same family are a mistake however little their treatment
            // profiles overlap.
            let clashes = chosen.contains {
                SkinIngredients.sameFamily($0, candidate.ingredient)
                    || overlaps($0, candidate.ingredient)
            }
            if clashes { continue }
            chosen.append(candidate.ingredient)
        }
        return chosen
    }

    /// True when two ingredients address substantially the same signs.
    private static func overlaps(_ a: SkinIngredient, _ b: SkinIngredient) -> Bool {
        let first = a.info.treats
        let second = b.info.treats
        var shared = 0.0
        var total = 0.0
        for sign in Set(first.keys).union(second.keys) {
            let x = first[sign] ?? 0
            let y = second[sign] ?? 0
            shared += min(x, y)
            total += max(x, y)
        }
        return total > 0 && shared / total > 0.55
    }

    private static func pick(_ candidates: [Candidate], phase: SkinPhase, limit: Int) -> [SkinIngredient] {
        candidates
            .filter { $0.ingredient.phase == phase && $0.score > 0.08 }
            .prefix(limit)
            .map(\.ingredient)
    }

    private static func frequency(for ingredient: SkinIngredient, among treats: [SkinIngredient]) -> SkinFrequency {
        let clashes = treats.contains { $0 != ingredient && SkinIngredients.conflict(ingredient, $0) }
        if clashes { return .alternate }
        return ingredient.info.rampWeeks >= 6 ? .alternate : .daily
    }

    // MARK: - Scheduling

    /// Lay the evening actives across seven nights.
    ///
    /// Conflicting actives alternate; a single active with a long ramp gets rest
    /// nights; nights with nothing scheduled are named as recovery nights
    /// rather than left blank, because "do nothing tonight" is an instruction
    /// people otherwise ignore.
    private static func schedule(
        eveningTreats: [SkinIngredient],
        targeted: [SkinIngredient],
        frequency: (SkinIngredient) -> SkinFrequency
    ) -> [SkinNightPlan] {
        var plans: [SkinNightPlan] = []
        let clashing = eveningTreats.count == 2
            && SkinIngredients.conflict(eveningTreats[0], eveningTreats[1])

        for (index, night) in nights.enumerated() {
            var scheduled: [SkinIngredient] = []
            var note = "Cleanse, hydrate, moisturise. Nothing active."

            if eveningTreats.count == 1 {
                let only = eveningTreats[0]
                // Rest nights are for ingredients that need them. Alternating
                // something with no irritancy and no ramp halves its effect for
                // nothing, and teaches the user that the rest nights elsewhere
                // in the plan are arbitrary.
                let nightly = frequency(only) == .daily
                if nightly || index % 2 == 0 {
                    scheduled.append(only)
                    note = nightly
                        ? "\(only.name) tonight, as every night."
                        : "\(only.name) tonight."
                } else {
                    note = "Recovery night — moisturiser only. This is part of the plan, not a day off."
                }
            } else if eveningTreats.count == 2 {
                if clashing {
                    let pick = index % 2 == 0 ? eveningTreats[0] : eveningTreats[1]
                    scheduled.append(pick)
                    note = "\(pick.name) tonight — never on the same night as the other."
                } else {
                    scheduled.append(contentsOf: eveningTreats)
                    note = "\(eveningTreats[0].name), then \(eveningTreats[1].name)."
                }
            }

            plans.append(SkinNightPlan(night: night, ingredients: scheduled, note: note))
        }

        // Place the spot treatment on a night it does not clash with. Benzoyl
        // peroxide is the common case and it conflicts with both retinoids and
        // vitamin C, so appending it to a fixed night puts it on top of the
        // active about half the time — which is the irritation people then
        // blame on the retinoid.
        for extra in targeted {
            guard let index = plans.firstIndex(where: { plan in
                plan.ingredients.allSatisfy { !SkinIngredients.conflict($0, extra) }
            }) else { continue }
            let plan = plans[index]
            plans[index] = SkinNightPlan(
                night: plan.night,
                ingredients: plan.ingredients + [extra],
                note: "\(plan.note) \(extra.name) on individual spots if it is needed."
            )
        }

        return plans
    }

    /// The introduction schedule.
    ///
    /// Weeks, not days, and one thing at a time. The `watchFor` column is the
    /// part that matters: it names the normal adjustment so it is not mistaken
    /// for a reaction, and names the reaction so it is not mistaken for
    /// adjustment.
    private static func ramp(
        treats: [SkinIngredient],
        barrierCompromised: Bool,
        preferences: SkinPreferences
    ) -> [SkinRampWeek] {
        if barrierCompromised {
            return [
                SkinRampWeek(
                    week: 1,
                    instruction: "Cleanser, moisturiser, sunscreen. Nothing else at all.",
                    watchFor: "Tightness after cleansing means the cleanser is still too strong."
                ),
                SkinRampWeek(
                    week: 2,
                    instruction: "Same three. Add an occlusive over the moisturiser at night if it still flakes.",
                    watchFor: "Flaking should be visibly reducing by now. If not, the routine is not the problem."
                ),
                SkinRampWeek(
                    week: 4,
                    instruction: "Re-scan. Once dryness reads below the barrier threshold, actives come back.",
                    watchFor: "Adding an active while the barrier is still down restarts this from week one."
                )
            ]
        }

        var weeks: [SkinRampWeek] = [
            SkinRampWeek(
                week: 1,
                instruction: "Cleanser, moisturiser and sunscreen only. Get those three automatic first.",
                watchFor: "Nothing should sting. If something does, it is the wrong product."
            )
        ]

        var week = 2
        for ingredient in treats {
            let info = ingredient.info
            weeks.append(SkinRampWeek(
                week: week,
                instruction: "Introduce \(info.name). \(info.use)",
                watchFor: info.irritancy >= 2
                    ? "Mild dryness and flaking in the first fortnight is expected. Burning, swelling or a rash is not — stop."
                    : "Some tingling on application is normal. Persistent stinging is not."
            ))
            week += max(2, Int(ceil(Double(info.rampWeeks) / 2)))
        }

        weeks.append(SkinRampWeek(
            week: week,
            instruction: "Re-scan and compare. Twelve weeks is the earliest most of this shows up.",
            watchFor: preferences.experience == .new
                ? "Resist adding anything else before this point. One change at a time is what makes the trend readable."
                : "If a sign has not moved at all by now, that is the one to change — not everything at once."
        ))

        return weeks
    }

    // MARK: - Explanation

    private static func shopping(
        _ ingredients: [SkinIngredient],
        severities: [SkinSign: Int]
    ) -> [SkinShoppingItem] {
        let order = Dictionary(
            uniqueKeysWithValues: SkinPhase.order.enumerated().map { ($1, $0) }
        )
        return ingredients
            .sorted { (order[$0.phase] ?? 0) < (order[$1.phase] ?? 0) }
            .map {
                SkinShoppingItem(
                    ingredient: $0,
                    phase: $0.phase,
                    look: $0.info.look,
                    why: why($0, severities: severities)
                )
            }
    }

    private static func why(_ ingredient: SkinIngredient, severities: [SkinSign: Int]) -> String {
        let info = ingredient.info
        if info.phase == .protect {
            return "Every day, regardless of what was measured. It is the only step that prevents rather than treats."
        }
        let ranked = info.treats
            .map { (sign: $0.key, weight: $0.value * Double(severities[$0.key] ?? 0) / 100) }
            .filter { $0.weight > 0.08 }
            .sorted { $0.weight > $1.weight }

        guard let top = ranked.first else {
            return "A base step — it is here to hold the routine together, not to treat anything."
        }
        return "For \(top.sign.label.lowercased()), measured at \(severities[top.sign] ?? 0)/100."
    }

    private static func cautions(
        treats: [SkinIngredient],
        type: SkinTypeResult,
        preferences: SkinPreferences,
        barrierCompromised: Bool,
        severities: [SkinSign: Int]
    ) -> [String] {
        var cautions: [String] = []

        if barrierCompromised {
            cautions.append(
                "Dryness at \(severities[.dryness] ?? 0) and reactivity at \(severities[.sensitivity] ?? 0) are high enough that every active has been held back. Repair first — the actives will work better afterwards and worse now."
            )
        }
        for ingredient in treats {
            let info = ingredient.info
            if info.pregnancyQuery {
                cautions.append("\(info.name) is one to ask a clinician about if you are pregnant, trying, or breastfeeding.")
            }
            if info.irritancy >= 2 {
                cautions.append("Patch test \(info.name) on the jaw for three nights before putting it on your whole face.")
            }
        }
        if treats.count > 1 && treats.contains(where: { !$0.info.conflicts.isEmpty }) {
            cautions.append("The two actives are scheduled on alternate nights. Layering them is what causes the irritation people blame on the stronger one.")
        }
        if type.isPositive(.pigment, "P") {
            cautions.append("On skin that marks, picking at a spot costs months of pigment. That is a bigger lever than any product here.")
        }
        if preferences.experience == .new {
            cautions.append("Introduce one new product at a time, a fortnight apart, or a reaction tells you nothing about its cause.")
        }
        return cautions
    }

    private static func dedupe(_ ingredients: [SkinIngredient]) -> [SkinIngredient] {
        var seen: Set<SkinIngredient> = []
        return ingredients.filter { seen.insert($0).inserted }
    }
}
