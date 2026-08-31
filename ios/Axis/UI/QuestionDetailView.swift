import SwiftUI

/// One question, and everything Axis knows about whether it can answer it.
///
/// ## What this screen is for
///
/// Someone arrives here having found their own question in a list of
/// eighty-four. They want one of two things: to know what they will get, or to
/// know why they will not get it. The screen answers whichever applies first,
/// before any of the classification detail, because a person who reads only the
/// top card should still leave with the true answer.
///
/// ## Why the classification is shown at all
///
/// Everything below the first card is the corpus's own reasoning: what would be
/// measured, how the measurement escapes needing a ruler in the frame, over
/// what window, and which measurement steps it decomposes into. Most people
/// will not read it.
///
/// It is here because the alternative is a status with nothing behind it, and a
/// status with nothing behind it is indistinguishable from a guess. This
/// codebase already contains the argument in `JudgeRequestInspector`, which
/// derives its privacy claims from the actual outbound request rather than
/// describing them: a claim a person can check is a different kind of claim.
/// The same applies to "Axis can do this".
///
/// ## The marginal case
///
/// Thirty-five of the eighty-four are `marginal` — the effect and the
/// measurement error are the same size. The temptation is to present those as
/// "answerable, lower confidence", which is wrong in a way that matters: a
/// marginal question supports a *direction over a full horizon* and does not
/// support a *magnitude at any horizon*, and a null result on one carries no
/// information at all. That is a difference in kind, so `Evidence.claim` states
/// it in words rather than attaching a smaller number to the same sentence.
struct QuestionDetailView: View {
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    let question: Question

    var body: some View {
        Screen {
            header
            verdict

            if question.needsClarification {
                clarification
            }

            whatWouldBeMeasured

            // The one capability in this catalogue a person can go and use
            // from here. Offered only where the question actually rests on it,
            // rather than as a general entry point: arriving at a left-right
            // comparison from a question about weight would be an invitation to
            // measure something the question was not about.
            if question.primitives.contains(.p12) {
                tryIt
            }

            steps

            if question.regulatory == .boundary || question.highRisk {
                boundaries
            }
        }
    }

    // MARK: - Header

    private var header: some View {
        VStack(alignment: .leading, spacing: 10) {
            Overline(question.domain.title)

            Text(question.prompt)
                .font(AxisFont.display(26, .heavy))
                .tracking(-0.4)
                .foregroundStyle(Tokens.ink)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityAddTraits(.isHeader)

            AnswerabilityBadge(answerability: question.answerability)
        }
    }

    // MARK: - The answer

    @ViewBuilder
    private var verdict: some View {
        switch question.answerability {
        case .ready:
            Card(style: .ink) {
                VStack(alignment: .leading, spacing: 8) {
                    Text("Axis can answer this")
                        .font(AxisFont.text(15, .bold))
                    Text(question.evidence.claim)
                        .font(AxisFont.text(13, .medium))
                        .opacity(0.85)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .accessibilityElement(children: .combine)
            }

        case .limited:
            Card(style: .tint) {
                VStack(alignment: .leading, spacing: 10) {
                    Text("Axis can answer part of this")
                        .font(AxisFont.text(15, .bold))
                        .fixedSize(horizontal: false, vertical: true)

                    Text(question.evidence.claim)
                        .font(AxisFont.text(13, .medium))
                        .foregroundStyle(Tokens.textMuted)
                        .fixedSize(horizontal: false, vertical: true)

                    // The narrowing is the reason this card is not the green
                    // one. Stating the limit and then hiding what it is would
                    // be worse than not stating it.
                    // Narrowings from the measurement and from the subject
                    // together — a question can be limited by either, and a
                    // person needs both before deciding what the answer is
                    // worth.
                    ForEach(Array(question.narrowings.enumerated()), id: \.offset) { _, text in
                        Text(text)
                            .font(AxisFont.text(12.5, .semibold))
                            .foregroundStyle(Tokens.ink)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
                .accessibilityElement(children: .combine)
            }

        case .blocked:
            Card {
                VStack(alignment: .leading, spacing: 10) {
                    Text("Axis cannot answer this yet")
                        .font(AxisFont.text(15, .bold))
                        .fixedSize(horizontal: false, vertical: true)

                    Text(
                        "The question itself is answerable — the research says "
                        + "the change is big enough to see from an ordinary "
                        + "photo. What is missing is on this side.")
                        .font(AxisFont.text(13, .medium))
                        .foregroundStyle(Tokens.textMuted)
                        .fixedSize(horizontal: false, vertical: true)

                    // The subject first when that is what is missing. "Axis
                    // cannot see the part of you this is about" is more
                    // surprising than "Axis has no measurement for it", and a
                    // person who reads one line should read that one.
                    if question.isBlockedBySite, let reason = question.site.absenceReason {
                        VStack(alignment: .leading, spacing: 4) {
                            Text("This is about \(question.site.plainName)")
                                .font(AxisFont.text(13.5, .bold))
                                .foregroundStyle(Tokens.ink)
                                .fixedSize(horizontal: false, vertical: true)
                            Text(reason)
                                .font(AxisFont.text(12.5, .medium))
                                .foregroundStyle(Tokens.textMuted)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                    }

                    ForEach(question.missingPrimitives) { primitive in
                        VStack(alignment: .leading, spacing: 4) {
                            Text(primitive.plainName)
                                .font(AxisFont.text(13.5, .bold))
                                .foregroundStyle(Tokens.ink)
                                .fixedSize(horizontal: false, vertical: true)
                            if let reason = primitive.absenceReason {
                                Text(reason)
                                    .font(AxisFont.text(12.5, .medium))
                                    .foregroundStyle(Tokens.textMuted)
                                    .fixedSize(horizontal: false, vertical: true)
                            }
                        }
                    }
                }
                .accessibilityElement(children: .combine)
            }
        }
    }

    /// A destination link rather than `NavigationLink(value:)`.
    ///
    /// This screen sits on the You tab's stack, whose path is
    /// `[YouDestination]` — a homogeneous typed path that silently discards a
    /// value of any other type. See CLAUDE.md's traps; it cost eighty-four dead
    /// rows once already.
    private var tryIt: some View {
        NavigationLink {
            SymmetryView()
        } label: {
            Card(style: .accent) {
                VStack(alignment: .leading, spacing: 6) {
                    Text("Try the left-right comparison")
                        .font(AxisFont.text(14.5, .bold))
                        .foregroundStyle(Tokens.ink)
                        .fixedSize(horizontal: false, vertical: true)
                    Text(
                        "This question rests on comparing your two sides within "
                        + "one photograph. You can run that now.")
                        .font(AxisFont.text(12.5, .medium))
                        .foregroundStyle(Tokens.textMuted)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .accessibilityElement(children: .combine)
                .accessibilityAddTraits(.isButton)
            }
        }
        .buttonStyle(.plain)
    }

    @ViewBuilder
    private var clarification: some View {
        Notice(
            text: "Asked as it stands, this could mean more than one thing, and the "
            + "two readings have different answers. Axis asks which you meant "
            + "rather than picking one.")
    }

    // MARK: - The measurement

    private var whatWouldBeMeasured: some View {
        VStack(alignment: .leading, spacing: 12) {
            SectionLabel("What would be measured")

            Card {
                VStack(alignment: .leading, spacing: 12) {
                    DetailRow(
                        label: "What it is about",
                        value: question.site.plainName)
                    DetailRow(
                        label: "The measurement",
                        value: question.target)
                    DetailRow(
                        label: "How it avoids needing a ruler",
                        value: question.scaleBasis.summary)
                    DetailRow(
                        label: "Where the number comes from",
                        value: question.metricBasis.summary)
                    DetailRow(
                        label: "Over what window",
                        value: horizonSentence)
                    DetailRow(
                        label: "What you would have to do",
                        value: captureSentence)
                }
            }

            if !question.note.isEmpty {
                Card(radius: Tokens.rCardSm) {
                    VStack(alignment: .leading, spacing: 6) {
                        Overline("from the research")
                        // The corpus note verbatim. It is written for whoever
                        // is building this, not for the person reading it, and
                        // paraphrasing it into product voice is how a hedge
                        // becomes a claim.
                        Text(question.note)
                            .font(AxisFont.text(12.5, .medium))
                            .foregroundStyle(Tokens.textMuted)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    .accessibilityElement(children: .combine)
                    .accessibilityLabel("From the research: \(question.note)")
                }
            }
        }
    }

    private var horizonSentence: String {
        switch question.evidence {
        case .detectable:
            return "\(question.horizon), which is long enough for the change to "
                + "clear the error in measuring it"
        case .marginal:
            return "\(question.horizon), and not usefully before then — the "
                + "change and the measurement error are the same size"
        }
    }

    private var captureSentence: String {
        let base = question.reach.summary
        return question.captureFriction > 1
            ? base + " It needs a little care with framing and light, not a "
                + "second person."
            : base + " One ordinary photo is enough."
    }

    // MARK: - The decomposition

    private var steps: some View {
        VStack(alignment: .leading, spacing: 12) {
            SectionLabel("What answering it takes")

            Paragraph(
                "Every question in Axis breaks down into measurement steps. "
                + "This one needs \(question.primitives.count) of them, and its "
                + "status above is the weakest of these — not a judgement typed "
                + "in beside it.")

            ForEach(question.primitives) { primitive in
                Card(radius: Tokens.rCardSm) {
                    VStack(alignment: .leading, spacing: 6) {
                        AdaptiveRow(
                            stacked: dynamicTypeSize.isAccessibilitySize,
                            spacing: 10
                        ) {
                            Text(primitive.plainName)
                                .font(AxisFont.text(13.5, .semibold))
                                .foregroundStyle(Tokens.ink)
                                .fixedSize(horizontal: false, vertical: true)
                                .frame(maxWidth: .infinity, alignment: .leading)

                            AvailabilityBadge(availability: primitive.availability)
                        }

                        if let detail = primitive.restriction ?? primitive.absenceReason {
                            Text(detail)
                                .font(AxisFont.text(12.5, .medium))
                                .foregroundStyle(Tokens.textMuted)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                    }
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel(stepLabel(primitive))
                }
            }
        }
    }

    private func stepLabel(_ primitive: QuestionPrimitive) -> String {
        let state: String
        switch primitive.availability {
        case .present: state = "Axis has this."
        case .restricted: state = "Axis has a narrower version of this."
        case .absent: state = "Axis does not have this."
        }
        let detail = primitive.restriction ?? primitive.absenceReason ?? ""
        return "\(primitive.plainName). \(state) \(detail)"
    }

    // MARK: - Boundaries

    @ViewBuilder
    private var boundaries: some View {
        VStack(alignment: .leading, spacing: 12) {
            SectionLabel("Where this stops")

            if question.regulatory == .boundary {
                Card(radius: Tokens.rCardSm) {
                    VStack(alignment: .leading, spacing: 6) {
                        Text("The wording decides what this is")
                            .font(AxisFont.text(13.5, .bold))
                            .fixedSize(horizontal: false, vertical: true)
                        Text(
                            "Asked one way this is an observation about how you "
                            + "look. Asked another it is a question about a "
                            + "condition, and that is a clinician's answer, not "
                            + "an app's. Axis stays on the first side and will "
                            + "say so rather than drift across.")
                            .font(AxisFont.text(12.5, .medium))
                            .foregroundStyle(Tokens.textMuted)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    .accessibilityElement(children: .combine)
                }
            }

            if question.highRisk {
                // `safe = 2` in the corpus: body-image, disordered-eating or
                // paediatric-imaging exposure. Eight of the eighty-four carry
                // it, and the reason it gets a card rather than a flag is that
                // the useful thing to say is about the person, not the metric.
                Card(radius: Tokens.rCardSm) {
                    VStack(alignment: .leading, spacing: 6) {
                        Text("Worth knowing before you track this")
                            .font(AxisFont.text(13.5, .bold))
                            .fixedSize(horizontal: false, vertical: true)
                        Text(
                            "Measuring this one repeatedly makes some people "
                            + "feel worse rather than better informed. A number "
                            + "that moves within its own noise reads as a "
                            + "change, and watching for it daily is how that "
                            + "starts. If that is a risk for you, this is a "
                            + "reasonable question to leave alone.")
                            .font(AxisFont.text(12.5, .medium))
                            .foregroundStyle(Tokens.textMuted)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    .accessibilityElement(children: .combine)
                }
            }
        }
    }
}

// MARK: - Pieces

/// A label-and-value pair that becomes two lines at accessibility sizes.
private struct DetailRow: View {
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    let label: String
    let value: String

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Overline(label, muted: true)
            Text(value)
                .font(AxisFont.text(13.5, .medium))
                .foregroundStyle(Tokens.ink)
                .fixedSize(horizontal: false, vertical: true)
        }
        .accessibilityElement(children: .combine)
        .accessibilityLabel("\(label): \(value)")
    }
}

/// Whether Axis has one measurement step, as a word.
struct AvailabilityBadge: View {
    let availability: QuestionPrimitive.Availability

    var body: some View {
        Text(label)
            .font(AxisFont.text(11.5, .bold))
            .padding(.horizontal, 10)
            .padding(.vertical, 5)
            .foregroundStyle(availability == .present ? Tokens.onInk : Tokens.textMuted)
            .background(
                availability == .present ? Tokens.contrastSurface : Tokens.surfaceRaised,
                in: Capsule())
            .fixedSize(horizontal: false, vertical: true)
    }

    private var label: String {
        switch availability {
        case .present: return "have it"
        case .restricted: return "partly"
        case .absent: return "missing"
        }
    }
}
