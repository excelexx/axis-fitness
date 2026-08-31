import SwiftUI

/// What Axis can try to answer, and how far it gets.
///
/// ## Why this is the companion to the refusal screen and not a feature list
///
/// `RefusalsView` tells a person the twenty-six questions no photograph
/// answers. On its own that screen is unbalanced: it is the app being candid
/// about its limits with nothing stating its reach, and a person who reads only
/// that one comes away thinking the product does less than it does.
///
/// This is the other side — the eighty-four corpus questions that pass the MVP
/// filter — and the temptation it has to survive is being written as marketing.
/// Eighty-four questions listed as eighty-four things Axis does would be false
/// for fifty-five of them today, and it would be false in the direction this
/// codebase treats as the central risk.
///
/// So the status on every row is computed from `QuestionPrimitive.availability`
/// and nobody editing this file can raise it. Twenty-five questions here say
/// **Not yet** and name what is missing. That is the honest shape of the thing,
/// and it is also more useful: a person who finds their question and sees what
/// stands in its way knows something real about the product, which is more than
/// a checkmark would have told them.
///
/// ## Why the counts lead
///
/// The header states eighteen, forty-one and twenty-five before any question
/// appears. Someone deciding whether to trust the app is asking how much of
/// this is real, and burying that under eighty-four rows they have to tally
/// themselves would be a way of not answering.
struct QuestionsView: View {
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    let questions: [Question]

    @State private var filter: Filter = .all
    @State private var search = ""

    init(questions: [Question] = QuestionCatalogue.all) {
        self.questions = questions
    }

    /// The three ways a person arrives at this screen: browsing, checking
    /// whether their question is supported, or auditing what is not.
    enum Filter: String, CaseIterable, Identifiable, Hashable {
        case all
        case offered
        case blocked

        var id: String { rawValue }

        var label: String {
            switch self {
            case .all: return "All"
            case .offered: return "Can do"
            case .blocked: return "Not yet"
            }
        }
    }

    var body: some View {
        Screen {
            ScreenTitle("What Axis can try to answer")

            Paragraph(
                "These are the questions people actually ask about their own "
                + "face and body, in the words they ask them. Each one says "
                + "what Axis would measure, over what window, and how far it "
                + "can currently get.")

            summaryCards

            Paragraph(
                "Nothing on this screen is a promise typed in by hand. Each "
                + "status is worked out from two things Axis can check about "
                + "itself: whether it has the measurement, and whether it can "
                + "see the part of you the question is about. A question needs "
                + "both, and most need the second more than you would think — "
                + "Axis reads faces, so a question about a shoulder or a "
                + "hairline is not a harder version of the same problem, it is "
                + "a different one.")

            controls

            if visible.isEmpty {
                Notice(
                    text: "No question here matches \"\(search)\". The corpus has "
                    + "eighty-four, phrased the way people phrase them — try a "
                    + "single word, like \"jawline\" or \"acne\".")
            } else {
                ForEach(orderedDomains, id: \.rawValue) { domain in
                    let group = visible.filter { $0.domain == domain }
                    if !group.isEmpty {
                        section(domain, group)
                    }
                }
            }

            footer
        }
    }

    // MARK: - Header

    private var summaryCards: some View {
        let summary = QuestionCatalogue.summary
        // Three tiles side by side collapse into unreadable columns once the
        // type ramp gets long, and the numbers are the point of the header.
        return AdaptiveRow(stacked: dynamicTypeSize.isAccessibilitySize) {
            StatTile(
                value: "\(summary.ready)",
                caption: "answerable now",
                style: .ink)
            StatTile(
                value: "\(summary.limited)",
                caption: "answerable, narrowed")
            StatTile(
                value: "\(summary.blocked)",
                caption: "not yet")
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(
            "Of \(summary.total) questions, \(summary.ready) are answerable "
            + "now, \(summary.limited) are answerable in a narrowed form, and "
            + "\(summary.blocked) are not yet possible.")
    }

    private var controls: some View {
        VStack(alignment: .leading, spacing: 10) {
            Segmented(
                options: Filter.allCases,
                label: \.label,
                selection: $filter,
                accessibilityLabel: "Filter questions")

            SearchField(
                text: $search,
                prompt: "Find your question")
        }
    }

    // MARK: - Body

    private var visible: [Question] {
        let filtered: [Question]
        switch filter {
        case .all: filtered = questions
        case .offered: filtered = questions.filter { $0.answerability != .blocked }
        case .blocked: filtered = questions.filter { $0.answerability == .blocked }
        }

        let needle = search.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        guard !needle.isEmpty else { return filtered }
        // The target is searched as well as the phrasing: someone who knows the
        // anatomical word for the thing they care about should not have to
        // guess which colloquialism the corpus filed it under.
        return filtered.filter {
            $0.question.lowercased().contains(needle)
                || $0.target.lowercased().contains(needle)
                || $0.domain.title.lowercased().contains(needle)
                || $0.site.plainName.lowercased().contains(needle)
        }
    }

    private var orderedDomains: [Question.Domain] {
        let present = Set(visible.map(\.domain))
        return QuestionCatalogue.domainOrder.filter(present.contains)
    }

    @ViewBuilder
    private func section(_ domain: Question.Domain, _ group: [Question]) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            SectionLabel(domain.title)

            ForEach(group) { question in
                // A destination link, not `NavigationLink(value:)`.
                //
                // This screen is pushed onto the You tab's stack, and that
                // stack's path is `[YouDestination]` -- a homogeneous typed
                // path. A value link carrying any other type appends nothing
                // and reports nothing: the row simply does not respond, which
                // is what shipped for as long as it took to tap one in the
                // simulator. `make reachable` was green throughout, because
                // QuestionDetailView is mentioned here either way. Its own
                // closing line says so: it cannot tell whether the reference
                // is on a path a person can walk.
                //
                // A destination link pushes onto the stack without going
                // through its path, so the feature stays self-contained
                // instead of widening a shared router to carry its route.
                NavigationLink {
                    QuestionDetailView(question: question)
                } label: {
                    QuestionRow(question: question)
                }
                .buttonStyle(.plain)
            }
        }
    }

    private var footer: some View {
        VStack(alignment: .leading, spacing: 12) {
            SectionLabel("What is not here")

            Paragraph(
                "Twenty-six more questions are ones no photograph answers — "
                + "they are on the \"What Axis won't tell you\" screen, with "
                + "the reason for each. The remaining sixty-two of the corpus's "
                + "172 need a tape measure, true depth, a second person or a "
                + "studio, and are not what this app is.")

            if let top = QuestionCatalogue.summary.blockers.first {
                Card(style: .tint) {
                    VStack(alignment: .leading, spacing: 8) {
                        Overline("the next one worth building")
                        Text(top.primitive.plainName)
                            .font(AxisFont.text(15, .bold))
                            .fixedSize(horizontal: false, vertical: true)
                        Text(
                            "\(top.questions) of the questions above are waiting "
                            + "on this one measurement.")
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

// MARK: - Row

private struct QuestionRow: View {
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    let question: Question

    var body: some View {
        Card(radius: Tokens.rCardSm) {
            VStack(alignment: .leading, spacing: 8) {
                AdaptiveRow(stacked: dynamicTypeSize.isAccessibilitySize, spacing: 10) {
                    Text(question.prompt)
                        .font(AxisFont.text(14.5, .semibold))
                        .foregroundStyle(Tokens.ink)
                        .fixedSize(horizontal: false, vertical: true)
                        .frame(maxWidth: .infinity, alignment: .leading)

                    AnswerabilityBadge(answerability: question.answerability)
                }

                Text(question.target)
                    .font(AxisFont.text(12.5, .medium))
                    .foregroundStyle(Tokens.textMuted)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(
                "\(question.prompt) Measured as \(question.target). "
                + question.answerability.label + ".")
            .accessibilityAddTraits(.isButton)
        }
    }
}

/// The status of one question, as a word rather than a colour.
///
/// Colour alone would put the whole claim on a channel some people cannot see
/// and every screenshot loses. The tint is the redundant half.
struct AnswerabilityBadge: View {
    let answerability: Question.Answerability

    var body: some View {
        Text(answerability.label)
            .font(AxisFont.text(11.5, .bold))
            .padding(.horizontal, 10)
            .padding(.vertical, 5)
            .foregroundStyle(foreground)
            .background(background, in: Capsule())
            .fixedSize(horizontal: false, vertical: true)
    }

    private var foreground: Color {
        switch answerability {
        case .ready: return Tokens.onInk
        case .limited, .blocked: return Tokens.textMuted
        }
    }

    private var background: Color {
        switch answerability {
        case .ready: return Tokens.contrastSurface
        case .limited: return Tokens.surfaceRaised
        case .blocked: return Tokens.surfaceRaised
        }
    }
}

/// A row that becomes a column at accessibility sizes.
///
/// Extracted because three screens in this feature need the same reflow and
/// each one getting it slightly differently is how a type ramp stops being
/// tested. `isAccessibilitySize` drives real layout here, not a font swap.
struct AdaptiveRow<Content: View>: View {
    var stacked: Bool
    var spacing: CGFloat = 12
    @ViewBuilder var content: Content

    var body: some View {
        if stacked {
            VStack(alignment: .leading, spacing: spacing) { content }
        } else {
            HStack(alignment: .top, spacing: spacing) { content }
        }
    }
}

/// The keyboard behaviour a search field wants, where it exists.
///
/// `textInputAutocapitalization` and `submitLabel` are UIKit-backed and absent
/// from the macOS SDK, and this screen is in `check-surfaces-ui.sh`, which
/// type-checks it without Xcode. Using them inline would have bought two
/// keyboard niceties at the cost of the screen's only no-Xcode gate.
private struct SearchFieldInput: ViewModifier {
    func body(content: Content) -> some View {
        #if os(iOS)
        content
            .textInputAutocapitalization(.never)
            .submitLabel(.search)
        #else
        content
        #endif
    }
}

/// A plain search field on the app's field card.
///
/// `.searchable` belongs to a `List` or a navigation container and this feature
/// is built on `Screen`, which is a `ScrollView`. Rather than restructure the
/// screen around a modifier, the field is the app's own.
struct SearchField: View {
    @Binding var text: String
    let prompt: String

    var body: some View {
        HStack(spacing: 10) {
            Image(systemName: "magnifyingglass")
                .font(.system(size: 14, weight: .semibold))
                .foregroundStyle(Tokens.textMuted2)
                .accessibilityHidden(true)

            TextField(prompt, text: $text)
                .font(AxisFont.text(14, .medium))
                .foregroundStyle(Tokens.ink)
                .autocorrectionDisabled()
                .accessibilityLabel(prompt)
                .modifier(SearchFieldInput())

            if !text.isEmpty {
                Button {
                    text = ""
                } label: {
                    Image(systemName: "xmark.circle.fill")
                        .font(.system(size: 15))
                        .foregroundStyle(Tokens.textFaint)
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Clear search")
            }
        }
        .padding(.horizontal, 14)
        .frame(minHeight: 44)
        .background(
            Tokens.surface,
            in: RoundedRectangle(cornerRadius: Tokens.rRow, style: .continuous))
    }
}
