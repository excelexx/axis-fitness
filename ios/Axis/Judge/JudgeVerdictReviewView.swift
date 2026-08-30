import SwiftUI

/// Reading a pair yourself, before finding out what the model said.
///
/// **The blinding is the whole design.** An agreement rate collected by showing
/// someone the model's answer and then asking whether they agree does not
/// measure agreement — it measures compliance, and it measures it in the
/// direction that flatters the product. Anchoring on a stated answer is one of
/// the most reliably reproduced effects in judgement research, and this screen
/// would be its ideal habitat: an ambiguous stimulus, a confident-sounding
/// claim, and no cost to going along with it.
///
/// So the order is: photographs, then the question, then — only after an answer
/// is given — the verdict. The person cannot see what they are agreeing with
/// until they have stopped being able to agree with it.
///
/// The cost of this is real and is accepted: it makes the screen two steps
/// instead of one, and someone who only wants to see the verdict has to give a
/// reading first. That is the correct trade. A measurement that flatters is
/// worth less than no measurement, because it will be believed.
struct JudgeVerdictReviewView: View {
    let item: JudgeReviewItem
    let referenceImage: Data?
    let currentImage: Data
    /// Nil unless a panel produced the verdict. Revealed with the verdict, not
    /// before — knowing three models were involved is itself an anchor.
    var consensus: EnsembleJudge.Consensus?
    let onRecord: (Direction) -> Void

    @State private var given: Direction?
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        Screen {
            header
            photographs
            if let given {
                answered(given)
            } else {
                question
            }
        }
        .navigationTitle(item.targetLabel)
        .navigationBarTitleDisplayMode(.inline)
        .axisAnimation(.easeInOut(duration: 0.28), value: given)
    }

    // MARK: - Header

    private var header: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(given == nil ? "What do you see?" : "What you both saw")
                .font(AxisFont.display(26))
                .foregroundStyle(Tokens.ink)
                .accessibilityAddTraits(.isHeader)
            Text(subtitle)
                .font(AxisFont.text(14, .regular))
                .foregroundStyle(Tokens.textMuted2)
                .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var subtitle: String {
        guard given == nil else {
            return "Your reading is saved. It is a second opinion, not a correction."
        }
        let interval = item.intervalLabel.map { ", \($0)" } ?? ""
        return """
            Two photos of \(item.targetLabel.lowercased())\(interval). Axis has an answer \
            and is holding it back until you have given yours.
            """
    }

    // MARK: - The photographs

    /// Side by side rather than stacked, and at equal size.
    ///
    /// Equal size matters more than it looks: a larger "now" would be read as
    /// the important one, and any asymmetry in presentation is an asymmetry in
    /// how carefully each is examined.
    private var photographs: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 10) {
                photograph(referenceImage, caption: "then", at: item.referenceAt)
                photograph(currentImage, caption: "now", at: item.currentAt)
            }
            if referenceImage == nil {
                Text(
                    """
                    The photo this was compared against is no longer available, so only \
                    the newer one is shown. Read with that in mind.
                    """
                )
                .font(AxisFont.text(12, .regular))
                .foregroundStyle(Tokens.textFaint)
                .fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    @ViewBuilder
    private func photograph(_ data: Data?, caption: String, at: Date?) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            ZStack {
                if let data, let image = UIImage(data: data) {
                    Image(uiImage: image)
                        .resizable()
                        .aspectRatio(contentMode: .fill)
                } else {
                    Rectangle()
                        .fill(Tokens.surface)
                        .overlay {
                            Image(systemName: "photo")
                                .font(.system(size: 20, weight: .regular))
                                .foregroundStyle(Tokens.textFaint)
                        }
                }
            }
            .frame(maxWidth: .infinity)
            .aspectRatio(3 / 4, contentMode: .fit)
            .clipShape(RoundedRectangle(cornerRadius: Tokens.rCardSm, style: .continuous))
            .overlay {
                RoundedRectangle(cornerRadius: Tokens.rCardSm, style: .continuous)
                    .strokeBorder(Tokens.ink.opacity(0.08), lineWidth: 1)
            }

            HStack(spacing: 6) {
                Text(caption)
                    .font(AxisFont.text(12, .semibold))
                    .foregroundStyle(Tokens.ink)
                if let at {
                    Text(at.formatted(date: .abbreviated, time: .omitted))
                        .font(AxisFont.text(12, .regular))
                        .foregroundStyle(Tokens.textFaint)
                }
            }
        }
        .accessibilityElement(children: .combine)
        .accessibilityLabel(
            "\(caption)\(at.map { ", \($0.formatted(date: .abbreviated, time: .omitted))" } ?? "")"
        )
    }

    // MARK: - The question

    private var question: some View {
        VStack(alignment: .leading, spacing: 10) {
            SectionLabel("Your reading")
            VStack(spacing: 8) {
                ForEach(Self.options, id: \.direction) { option in
                    choice(option)
                }
            }
            Text(
                """
                There is no wrong answer here and nothing depends on matching. \
                "Can't tell" is a real reading and the most useful one when it is true.
                """
            )
            .font(AxisFont.text(12, .regular))
            .foregroundStyle(Tokens.textFaint)
            .fixedSize(horizontal: false, vertical: true)
        }
    }

    /// A full-width row per option rather than a segmented control.
    ///
    /// Four directional choices with real meaning do not fit in a segment: the
    /// labels get truncated to one word each, and "improved" versus "worse"
    /// collapses into a pair of words with no reference to the person's actual
    /// goal. Each row can carry the goal-relative phrasing, which is what makes
    /// the question answerable.
    private func choice(_ option: Option) -> some View {
        Button {
            record(option.direction)
        } label: {
            HStack(alignment: .center, spacing: 12) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(option.title(for: item.goal))
                        .font(AxisFont.text(15, .semibold))
                        .foregroundStyle(Tokens.ink)
                        .multilineTextAlignment(.leading)
                    Text(option.detail)
                        .font(AxisFont.text(12, .regular))
                        .foregroundStyle(Tokens.textMuted2)
                        .multilineTextAlignment(.leading)
                        .fixedSize(horizontal: false, vertical: true)
                }
                Spacer(minLength: 8)
                Image(systemName: "chevron.right")
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(Tokens.textFaint)
                    .accessibilityHidden(true)
            }
            .padding(.vertical, 12)
            .padding(.horizontal, 16)
            .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
            .axisGlass(
                .regular,
                in: RoundedRectangle(cornerRadius: Tokens.rCardSm, style: .continuous),
                fallback: Tokens.surface
            )
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(.isButton)
    }

    // MARK: - After answering

    private func answered(_ direction: Direction) -> some View {
        VStack(alignment: .leading, spacing: 18) {
            comparison(direction)
            if let consensus {
                JudgeConsensusView(consensus: consensus)
            }
            evidence
        }
    }

    /// The two readings, side by side, with no verdict on which is right.
    ///
    /// Deliberately does not congratulate a match or flag a mismatch. A label
    /// is a second opinion, not ground truth — people are also wrong about
    /// their own faces, and framing agreement as correctness would make the
    /// next label an attempt to score rather than a reading.
    private func comparison(_ mine: Direction) -> some View {
        let narration = VerdictNarrator.narrate(
            item.verdict, target: item.targetLabel, consensus: consensus)
        let matched = mine == item.verdict.direction

        return VStack(alignment: .leading, spacing: 10) {
            SectionLabel(matched ? "You agreed" : "You differed")
            Card {
                VStack(alignment: .leading, spacing: 14) {
                    reading("You saw", phrase(for: mine), emphasised: true)
                    Rectangle()
                        .fill(Tokens.ink.opacity(0.06))
                        .frame(height: 1)
                        .accessibilityHidden(true)
                    reading("Axis saw", phrase(for: item.verdict.direction), emphasised: false)

                    Text(narration.headline)
                        .font(AxisFont.text(14, .semibold))
                        .foregroundStyle(Tokens.ink)
                        .fixedSize(horizontal: false, vertical: true)
                    if let detail = narration.detail {
                        Text(detail)
                            .font(AxisFont.text(13, .regular))
                            .foregroundStyle(Tokens.textMuted2)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    Text(narration.confidenceLabel)
                        .font(AxisFont.text(12, .regular))
                        .foregroundStyle(Tokens.textFaint)
                }
            }
            .overlay(alignment: .leading) {
                RoundedRectangle(cornerRadius: 1.5, style: .continuous)
                    .fill(matched ? Tokens.ink.opacity(0.5) : Tokens.textFaint.opacity(0.5))
                    .frame(width: 3)
                    .padding(.vertical, 14)
                    .padding(.leading, 1)
                    .accessibilityHidden(true)
            }

            Text(
                matched
                    ? "Agreement is not proof either of you is right — it is one observation."
                    : """
                    A difference is the more informative outcome. It is recorded as one \
                    observation, not as a correction to either reading.
                    """
            )
            .font(AxisFont.text(12, .regular))
            .foregroundStyle(Tokens.textFaint)
            .fixedSize(horizontal: false, vertical: true)
        }
    }

    private func reading(_ who: String, _ what: String, emphasised: Bool) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 10) {
            Text(who)
                .font(AxisFont.text(13, .regular))
                .foregroundStyle(Tokens.textMuted2)
            Spacer(minLength: 8)
            Text(what)
                .font(AxisFont.text(15, .semibold))
                .foregroundStyle(emphasised ? Tokens.ink : Tokens.textMuted2)
                .multilineTextAlignment(.trailing)
        }
        .accessibilityElement(children: .combine)
    }

    @ViewBuilder
    private var evidence: some View {
        if !item.verdict.evidence.isEmpty || !item.verdict.confounds.isEmpty {
            VStack(alignment: .leading, spacing: 10) {
                SectionLabel("What Axis pointed at")
                Card {
                    VStack(alignment: .leading, spacing: 12) {
                        ForEach(item.verdict.evidence, id: \.self) { line in
                            bullet(line, muted: false)
                        }
                        if !item.verdict.confounds.isEmpty {
                            if !item.verdict.evidence.isEmpty {
                                Rectangle()
                                    .fill(Tokens.ink.opacity(0.06))
                                    .frame(height: 1)
                                    .accessibilityHidden(true)
                            }
                            ForEach(item.verdict.confounds, id: \.self) { line in
                                bullet(line, muted: true)
                            }
                        }
                    }
                }
            }
        }
    }

    private func bullet(_ text: String, muted: Bool) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 8) {
            Text(muted ? "—" : "·")
                .font(AxisFont.text(13, .regular))
                .foregroundStyle(Tokens.textFaint)
                .accessibilityHidden(true)
            Text(text)
                .font(AxisFont.text(13, .regular))
                .foregroundStyle(muted ? Tokens.textMuted2 : Tokens.ink)
                .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 0)
        }
    }

    // MARK: - Options

    struct Option {
        let direction: Direction
        let detail: String
        /// Phrased against the person's goal rather than in the abstract.
        /// "Improved" is meaningless without knowing whether they are trying to
        /// increase or decrease the thing.
        func title(for goal: TargetGoal) -> String {
            switch direction {
            case .improved:
                switch goal {
                case .decrease: "There is less of it"
                case .increase: "There is more of it"
                case .unspecified: "It moved toward the goal"
                }
            case .worse:
                switch goal {
                case .decrease: "There is more of it"
                case .increase: "There is less of it"
                case .unspecified: "It moved away from the goal"
                }
            case .unchanged: "It looks the same"
            case .unclear: "I can't tell from these"
            }
        }
    }

    static let options: [Option] = [
        Option(direction: .improved, detail: "A change in the direction you want."),
        Option(direction: .unchanged, detail: "Nothing you would call a change."),
        Option(direction: .worse, detail: "A change in the other direction."),
        Option(
            direction: .unclear,
            detail: "The photos differ in ways that are not the thing itself — light, angle, distance."
        ),
    ]

    private func phrase(for direction: Direction) -> String {
        Self.options.first { $0.direction == direction }?.title(for: item.goal)
            ?? direction.rawValue
    }

    private func record(_ direction: Direction) {
        given = direction
        onRecord(direction)
    }
}
