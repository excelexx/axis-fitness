import Foundation

/// The twenty-six questions Axis declines, with what it offers instead.
///
/// Derived by hand from the `snr = "U"` rows of
/// `brownfield/expansion/question_corpus.py`, each keeping its corpus id so the
/// two can be compared. `Tools/check-refusals.sh` does compare them, in both
/// directions, and `make refusals` runs it.
///
/// The wording is the product here. `brownfield/reports/CONSUMER_REFRAME.md`
/// §2.1 puts it plainly — answering these produces confident noise a person
/// reads as progress — so each entry has to be specific enough that the refusal
/// reads as knowledge rather than as the app giving up.
enum RefusalCatalogue {

    static let all: [Refusal] = [

        // MARK: - Not an optical observable at all

        Refusal(
            id: "S07",
            question: "Is my skin barrier recovering?",
            ground: .notOptical,
            because: "Barrier function is measured as water loss through the "
                + "skin, with a probe held against it. There is no version of "
                + "that a lens can do.",
            redirect: "Visible flaking, redness and tightness are real and Axis "
                + "does track them. They are consequences of the barrier, not "
                + "the barrier."),

        Refusal(
            id: "D01",
            question: "Does my skin look dehydrated?",
            ground: .notOptical,
            because: "Hydration is measured by how the skin holds an electrical "
                + "charge. What a photo shows is light bouncing off the surface, "
                + "which moves with the room, not with water content.",
            redirect: "Flaking and dullness are visible and are tracked. If you "
                + "want the actual number, a corneometer reading at a clinic is "
                + "the instrument."),

        Refusal(
            id: "G03",
            question: "Has my skin lost firmness?",
            ground: .notOptical,
            because: "Firmness is a mechanical property: the instrument pulls "
                + "the skin and measures how it springs back. A photograph "
                + "records none of that.",
            redirect: "Lines and folds at rest are visible and are tracked. "
                + "They are related to firmness but they are not the same "
                + "measurement, and Axis will not pretend otherwise."),

        Refusal(
            id: "D02",
            question: "Am I retaining water today?",
            ground: .notOptical,
            because: "Separating fluid from tissue needs a current passed "
                + "through the body. In an image the two look identical.",
            redirect: "Weight over a week says more about fluid than any photo "
                + "can, because fluid moves fast and tissue does not."),

        Refusal(
            id: "W01",
            question: "Am I actually losing fat, or just water?",
            ground: .notOptical,
            because: "Imaging cannot tell the two apart. Anything claiming to "
                + "from a photo is guessing.",
            redirect: "Time separates them when a single reading cannot. Fluid "
                + "swings over days; fat does not. Look at a month, not a "
                + "morning."),

        Refusal(
            id: "R02",
            question: "Is my diastasis recti closing?",
            ground: .notOptical,
            because: "The gap between the abdominal muscles is measured by "
                + "touch or by ultrasound. The skin above it does not report it.",
            redirect: "A physiotherapist can measure this properly in one "
                + "appointment, and can tell you what the number means for you.",
            medical: true),

        Refusal(
            id: "C05",
            question: "Is my scleroderma skin tightening?",
            ground: .notOptical,
            because: "The clinical score for this is a palpation score — a "
                + "clinician pinching the skin in seventeen places. It has no "
                + "photographic equivalent.",
            redirect: "This one belongs with your rheumatology team, who score "
                + "it directly and are tracking it already.",
            medical: true),

        // MARK: - Real, but below the noise

        Refusal(
            id: "N01",
            question: "Do I look tired today?",
            ground: .belowNoise,
            because: "A night of total sleep deprivation produced no "
                + "significant change in objective facial measurements. People "
                + "could tell; instruments could not.",
            redirect: "If you feel tired, you are tired — that is better "
                + "evidence than anything Axis could extract from a photo."),

        Refusal(
            id: "N02",
            question: "Did those eight hours actually change how I look?",
            ground: .belowNoise,
            because: "Same evidence as looking tired: overnight change in facial "
                + "measurements sits below what any camera can resolve.",
            redirect: "Sleep shows up over months in skin quality, and Axis can "
                + "see that horizon. It cannot see last night."),

        Refusal(
            id: "A04",
            question: "Is my under-eye hollowness getting worse with age?",
            ground: .belowNoise,
            because: "The relevant distance changes by about 0.2 mm per decade. "
                + "The best agreement anyone has published for a phone camera "
                + "is roughly ±0.5 mm. The error is two and a half decades of "
                + "signal.",
            redirect: "Photographs a decade apart, looked at side by side, will "
                + "answer this better than any measurement Axis could take."),

        Refusal(
            id: "A06",
            question: "Am I getting more hooded eyes?",
            ground: .belowNoise,
            because: "The yearly change is far smaller than how much the "
                + "measurement moves with your expression, the camera angle and "
                + "the light.",
            redirect: "Axis keeps your photographs. Comparing two of them years "
                + "apart is the honest version of this question."),

        Refusal(
            id: "A10",
            question: "Has my midface gotten longer?",
            ground: .belowNoise,
            because: "Adult midface height does not change. Any reading that "
                + "moved would be the camera moving, not you.",
            redirect: "If something about your face genuinely looks different to "
                + "you, that is worth a conversation with a professional rather "
                + "than a measurement.",
            appearanceRisk: true),

        Refusal(
            id: "A03",
            question: "Has my nose gotten smaller since I stopped touching it?",
            ground: .belowNoise,
            because: "There is no mechanism by which this would happen. The "
                + "true change is zero and the measurement error is not, so any "
                + "number Axis produced would be pure noise.",
            redirect: "Nothing to track here — which is the good answer, not a "
                + "brush-off.",
            appearanceRisk: true),

        Refusal(
            id: "A11",
            question: "Am I more symmetrical after chewing on both sides?",
            ground: .belowNoise,
            because: "People do not notice facial asymmetry below about 3.4 mm, "
                + "and chewing habits do not move bone by anything close to "
                + "that.",
            redirect: "Everyone is asymmetric, and the amount that would have to "
                + "change for anyone to see it is not the amount chewing "
                + "changes.",
            appearanceRisk: true),

        Refusal(
            id: "Y04",
            question: "Is one side of my jaw bigger from chewing on it?",
            ground: .belowNoise,
            because: "Habitual chewing does not move the jaw by enough to "
                + "separate from how you were sitting when the photo was taken.",
            redirect: "A dentist can check for a real muscular or joint "
                + "asymmetry in a way a photograph cannot.",
            appearanceRisk: true),

        Refusal(
            id: "E06",
            question: "Is my jaw more defined since I started wearing the retainer?",
            ground: .belowNoise,
            because: "A retainer moves teeth. Whatever it does to the jaw line "
                + "over six months is below the difference between two photos "
                + "taken on two different days.",
            redirect: "Your orthodontist is measuring the thing the retainer "
                + "actually changes, and can show you it.",
            appearanceRisk: true),

        Refusal(
            id: "K01",
            question: "Is my kid growing normally?",
            ground: .belowNoise,
            because: "Growth velocity needs at least six months to rise above "
                + "measurement error — and this is a photograph of a child, "
                + "which Axis will not make into a tracked measurement.",
            redirect: "Height and weight at a routine check-up, plotted on a "
                + "growth chart, is the real instrument and it is free.",
            appearanceRisk: true,
            medical: true),

        Refusal(
            id: "M04",
            question: "Is my progress slowing down?",
            ground: .belowNoise,
            because: "Asking how fast something is changing needs roughly ten "
                + "times the data of asking whether it changed at all. Almost "
                + "nobody has enough for this, and a confident answer would be "
                + "manufactured.",
            redirect: "Axis will tell you whether the level has changed, which "
                + "it can actually support. Ask again with a much longer "
                + "history."),

        // MARK: - Confounded by the state of the day

        Refusal(
            id: "A12",
            question: "Is my forehead less shiny than it used to be?",
            ground: .confounded,
            because: "Sebum runs on a strong daily cycle. Two photos taken at "
                + "different hours differ more than months of real change.",
            redirect: "Captured at the same time of day, every time, this "
                + "becomes answerable. That is a real setting, not a fob-off."),

        Refusal(
            id: "S03",
            question: "Are my pores smaller?",
            ground: .confounded,
            because: "Pore openings are essentially fixed in size. What changes "
                + "between photos is oil and the angle of the light, and that "
                + "is what a pore measurement would be reading.",
            redirect: "Oiliness itself is trackable and is what actually moved. "
                + "Axis reports that instead."),

        Refusal(
            id: "F04",
            question: "Am I more vascular than last month?",
            ground: .confounded,
            because: "How dilated your blood vessels are at the moment of the "
                + "photo swamps a month of change in body composition. "
                + "Temperature and whether you just trained decide the reading.",
            redirect: "Body composition changes underneath it are trackable over "
                + "a longer window, and are what you are really asking about."),

        // MARK: - The referent is other people

        Refusal(
            id: "G01",
            question: "Am I ageing faster than my friends?",
            ground: .needsOtherPeople,
            because: "There is no version of this inside your own history. "
                + "Answering it would mean measuring other people, which Axis "
                + "does not do.",
            redirect: "How you are changing against your own past is the "
                + "question Axis is built for, and it is the more useful one.",
            appearanceRisk: true),

        Refusal(
            id: "A15",
            question: "Do I look better or worse than last year, honestly?",
            ground: .needsOtherPeople,
            because: "\"Better\" is other people's perception. There is no "
                + "measurement of it, and an app that produced a number would "
                + "be inventing a verdict.",
            redirect: "Axis can show you what actually changed and let you "
                + "decide what you think of it. That division is deliberate.",
            appearanceRisk: true),

        Refusal(
            id: "M10",
            question: "Am I bigger than the guy in this photo?",
            ground: .needsOtherPeople,
            because: "It needs a true scale on a stranger's photograph, which "
                + "cannot be recovered — and it needs a stranger's photograph.",
            redirect: "Your own history is the only comparison that means "
                + "anything here, and it is the only one Axis will make.",
            appearanceRisk: true),

        // MARK: - Not a measurement

        Refusal(
            id: "M06",
            question: "Which side is my good side?",
            ground: .notAMeasurement,
            because: "There is no quantity here. It is a preference, and a "
                + "number would only be dressing one up as a fact.",
            redirect: "Axis can show you both sides over time. Which one you "
                + "like is yours."),

        // MARK: - Unbounded

        Refusal(
            id: "Z07",
            question: "Just tell me if anything about me is changing.",
            ground: .unbounded,
            because: "Checking every measurement at once is a search over "
                + "dozens of tests, and a search that wide finds something "
                + "every time by chance alone.",
            redirect: "Pick what you are actually tracking. A question asked of "
                + "one thing can be answered; asked of everything it cannot.",
            appearanceRisk: true),
    ]

    /// Look up by corpus id.
    static func refusal(id: String) -> Refusal? {
        all.first { $0.id == id }
    }

    /// Grounds present in the catalogue, in the order the screen shows them.
    ///
    /// Ordered by how surprising the refusal is rather than alphabetically:
    /// "no camera can do this" is the one people have not thought of, and
    /// leading with it is what makes the rest read as knowledge.
    static let groundOrder: [Refusal.Ground] = [
        .notOptical, .belowNoise, .confounded,
        .needsOtherPeople, .notAMeasurement, .unbounded,
    ]

    static func refusals(for ground: Refusal.Ground) -> [Refusal] {
        all.filter { $0.ground == ground }
    }
}
