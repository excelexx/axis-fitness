import SwiftUI

/// Every verdict for a target, as a sequence.
///
/// The chart's whole job is to be readable without being persuasive. It plots
/// the points and draws no trend line, no projection and no summary of
/// direction — see `JudgeTimeline` for why. What it does encode is *how much to
/// trust each mark*, because that is the thing a row of confident-looking dots
/// would otherwise hide.
struct JudgeTimelineView: View {
    @EnvironmentObject private var model: AppModel

    @State private var timelines: [JudgeTimeline] = []
    @State private var loading = true

    private var accountID: String { model.currentUser?.id ?? "" }

    var body: some View {
        Screen {
            header
            if loading {
                Card {
                    Text("Loading…")
                        .font(AxisFont.text(14, .regular))
                        .foregroundStyle(Tokens.textMuted2)
                }
            } else if timelines.isEmpty {
                empty
            } else {
                ForEach(timelines, id: \.targetID) { timeline in
                    section(timeline)
                }
                legend
            }
            footnote
        }
        .navigationTitle("Over time")
        .navigationBarTitleDisplayMode(.inline)
        .task { await load() }
        .onAppear { Task { await load() } }
    }

    // MARK: - Sections

    private var header: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Every verdict, in order")
                .font(AxisFont.display(28))
                .foregroundStyle(Tokens.ink)
                .accessibilityAddTraits(.isHeader)
            Text(
                """
                One mark per comparison, placed by when you took the photo. Axis draws no \
                trend through them — four verdicts from an instrument nobody has validated \
                do not support a line, and drawing one would invent the confidence.
                """
            )
            .font(AxisFont.text(14, .regular))
            .foregroundStyle(Tokens.textMuted2)
            .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var empty: some View {
        Card {
            Text(
                """
                No verdicts yet. Take a second photo of something you are tracking and the \
                comparisons will appear here in order.
                """
            )
            .font(AxisFont.text(14, .regular))
            .foregroundStyle(Tokens.textMuted2)
            .fixedSize(horizontal: false, vertical: true)
        }
    }

    private func section(_ timeline: JudgeTimeline) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            SectionLabel(timeline.targetLabel)
            Card {
                VStack(alignment: .leading, spacing: 12) {
                    chart(timeline)
                    axisLabels(timeline)
                    Text(timeline.summary)
                        .font(AxisFont.text(12, .regular))
                        .foregroundStyle(Tokens.textFaint)
                        .fixedSize(horizontal: false, vertical: true)
                    if timeline.differed > 0 {
                        Text(
                            """
                            You read \(timeline.differed) of these differently. That is the \
                            interesting part of the record, not a fault in it.
                            """
                        )
                        .font(AxisFont.text(12, .regular))
                        .foregroundStyle(Tokens.textFaint)
                        .fixedSize(horizontal: false, vertical: true)
                    }
                }
            }
        }
    }

    // MARK: - The chart

    private static let chartHeight: CGFloat = 132

    private func chart(_ timeline: JudgeTimeline) -> some View {
        GeometryReader { geometry in
            let width = geometry.size.width
            let height = geometry.size.height
            let inset: CGFloat = 14

            ZStack(alignment: .topLeading) {
                // The midline is where "no change" sits, and it is the only
                // rule drawn. Gridlines at intermediate magnitudes would imply
                // the axis is measured; it is ordinal.
                Rectangle()
                    .fill(Tokens.ink.opacity(0.10))
                    .frame(height: 1)
                    .offset(y: height / 2)
                    .accessibilityHidden(true)

                // Both ends of the axis are named, even when no mark reaches
                // them. Without this the empty half of a chart whose verdicts
                // all point one way reads as a layout mistake rather than as
                // the range a mark could have occupied — and "all four are in
                // the top half" is a fact worth being able to see.
                extentLabel(towardPhrase(timeline.goal))
                    .position(x: width - inset, y: inset - 2)
                extentLabel(awayPhrase(timeline.goal))
                    .position(x: width - inset, y: height - inset + 2)

                ForEach(timeline.points) { point in
                    let x = inset + (width - inset * 2) * timeline.position(of: point)
                    let y = height / 2 - (height / 2 - inset) * point.axis

                    mark(point)
                        .position(x: x, y: y)

                    // The person's own reading, when it differs. Drawn as a
                    // separate mark joined by a line rather than as a second
                    // series, because two full series would read as two
                    // instruments of equal standing — and one of them is a
                    // single observation by somebody looking at their own face.
                    if let reading = point.reading, reading != point.direction {
                        let readingY =
                            height / 2
                            - (height / 2 - inset)
                                * JudgeTimeline.Point(
                                    checkInID: point.checkInID, at: point.at,
                                    direction: reading, magnitude: nil,
                                    confidence: 1, reading: nil
                                ).axis

                        Path { path in
                            path.move(to: CGPoint(x: x, y: y))
                            path.addLine(to: CGPoint(x: x, y: readingY))
                        }
                        .stroke(
                            Tokens.ink.opacity(0.22),
                            style: StrokeStyle(lineWidth: 1, dash: [2, 3])
                        )
                        .accessibilityHidden(true)

                        Circle()
                            .strokeBorder(Tokens.ink.opacity(0.55), lineWidth: 1.5)
                            .frame(width: 7, height: 7)
                            .position(x: x, y: readingY)
                            .accessibilityHidden(true)
                    }
                }
            }
        }
        .frame(height: Self.chartHeight)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(accessibilityDescription(timeline))
    }

    /// The name of one end of the vertical axis.
    private func extentLabel(_ text: String) -> some View {
        Text(text)
            .font(AxisFont.text(10, .regular))
            .foregroundStyle(Tokens.textFaint.opacity(0.8))
            .fixedSize()
            .frame(alignment: .trailing)
            .accessibilityHidden(true)
    }

    private func towardPhrase(_ goal: TargetGoal) -> String {
        switch goal {
        case .decrease: "less of it"
        case .increase: "more of it"
        case .unspecified: "toward your goal"
        }
    }

    private func awayPhrase(_ goal: TargetGoal) -> String {
        switch goal {
        case .decrease: "more of it"
        case .increase: "less of it"
        case .unspecified: "away from it"
        }
    }

    /// One point.
    ///
    /// Filled when the claim clears the threshold for being stated as a
    /// finding, hollow when it does not — so a row of dots cannot read as a row
    /// of results. Size carries magnitude; opacity carries confidence within
    /// the statable band, which means a weak claim is literally fainter than a
    /// strong one.
    @ViewBuilder
    private func mark(_ point: JudgeTimeline.Point) -> some View {
        let size = markSize(point)

        if point.direction == .unclear {
            // A distinct shape, not a distinct height. "Nothing moved" and "I
            // cannot say" are different statements, and placing them at
            // different heights would imply an ordering between them.
            // Backed by the card's own surface so the midline does not run
            // through the glyph — an unclear verdict sits exactly on that rule
            // by construction, so the collision is guaranteed rather than
            // occasional.
            Image(systemName: "questionmark")
                .font(.system(size: 9, weight: .bold))
                .foregroundStyle(Tokens.textFaint)
                .padding(3)
                .background(Tokens.surface, in: Circle())
        } else if point.isStatable {
            Circle()
                .fill(Tokens.ink.opacity(0.35 + 0.5 * point.confidence))
                .frame(width: size, height: size)
        } else {
            Circle()
                .strokeBorder(Tokens.ink.opacity(0.4), lineWidth: 1.5)
                .frame(width: size, height: size)
        }
    }

    private func markSize(_ point: JudgeTimeline.Point) -> CGFloat {
        switch point.magnitude {
        case .major: 14
        case .noticeable: 11
        case .slight: 9
        case nil: 9
        }
    }

    /// Dates only. The vertical axis names itself at both ends now, and
    /// repeating "up = less of it" here said the same thing a third time.
    private func axisLabels(_ timeline: JudgeTimeline) -> some View {
        HStack {
            Text(timeline.span.map { $0.first.formatted(.dateTime.month().day()) } ?? "")
            Spacer(minLength: 8)
            Text(timeline.span.map { $0.last.formatted(.dateTime.month().day()) } ?? "")
        }
        .font(AxisFont.text(11, .regular))
        .foregroundStyle(Tokens.textFaint)
        .accessibilityHidden(true)
    }

    private var legend: some View {
        VStack(alignment: .leading, spacing: 10) {
            SectionLabel("Reading the marks")
            Card {
                VStack(alignment: .leading, spacing: 10) {
                    legendRow(
                        "Solid", "Confident enough for Axis to state as a finding.")
                    legendRow(
                        "Hollow", "Too uncertain to state. Shown, not hidden.")
                    legendRow(
                        "Larger", "A bigger claimed change. Size is the magnitude.")
                    legendRow(
                        "Question mark", "Axis declined to call a direction at all.")
                    legendRow(
                        "Ringed mark on a dashed line", "Where your own reading differed.")
                }
            }
        }
    }

    private func legendRow(_ term: String, _ meaning: String) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 10) {
            Text(term)
                .font(AxisFont.text(13, .semibold))
                .foregroundStyle(Tokens.ink)
                .frame(width: 96, alignment: .leading)
            Text(meaning)
                .font(AxisFont.text(13, .regular))
                .foregroundStyle(Tokens.textMuted2)
                .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 0)
        }
        .accessibilityElement(children: .combine)
    }

    private var footnote: some View {
        Text(
            """
            Every comparison is against the same reference photo, not against the one \
            before it, so these are not steps in a sequence that can be added up. A run of \
            marks near the middle is the most common outcome and is not a failure.
            """
        )
        .font(AxisFont.text(12, .regular))
        .foregroundStyle(Tokens.textFaint)
        .fixedSize(horizontal: false, vertical: true)
    }

    // MARK: - Accessibility

    /// A chart is invisible to VoiceOver, so the sequence is spoken instead.
    ///
    /// Reads the points in order with their dates rather than summarising,
    /// because a summary here would be the trend claim the chart deliberately
    /// refuses to make.
    private func accessibilityDescription(_ timeline: JudgeTimeline) -> String {
        guard !timeline.points.isEmpty else { return "No verdicts." }
        let spoken = timeline.points.map { point -> String in
            let date = point.at.formatted(date: .abbreviated, time: .omitted)
            let claim = phrase(point.direction, goal: timeline.goal)
            let certainty = point.isStatable ? "" : ", too uncertain to state"
            let differed = point.agrees == false ? ", you read it differently" : ""
            return "\(date), \(claim)\(certainty)\(differed)"
        }
        return "\(timeline.points.count) comparisons. " + spoken.joined(separator: ". ")
    }

    private func phrase(_ direction: Direction, goal: TargetGoal) -> String {
        switch direction {
        case .improved: goal == .increase ? "more of it" : "less of it"
        case .worse: goal == .increase ? "less of it" : "more of it"
        case .unchanged: "no change"
        case .unclear: "could not tell"
        }
    }

    private func load() async {
        guard let vault = model.store else {
            loading = false
            return
        }
        timelines = await JudgeTimeline.load(accountID: accountID, in: vault)
        loading = false
    }
}
