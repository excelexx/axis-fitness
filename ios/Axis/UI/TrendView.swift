import SwiftUI

/// A reading over time, drawn as the several series it may actually be.
///
/// ## Why this is not one line
///
/// `STATE.md`'s uncontested item 4 is the reason: the in-frame control patch is
/// physically constant, so a step in *its* value is an OS update, a lens
/// hand-off or a new learned prior — and every reading taken after that step is
/// offset from every reading before it. Drawing one line through the step
/// reports an instrument change as a change in the person, which is the single
/// most convincing wrong thing this product could show.
///
/// So `ChangepointDetector.segments` cuts the series and this draws one line
/// per segment, with a marked break. The break is annotated where the
/// provenance can explain it — "iOS changed how the camera processes photos
/// between these two" — and flagged more plainly where it cannot.
///
/// ## And why it may be no line at all
///
/// `Series.trend()` refuses a trend from fewer than three points. The corpus's
/// dominant failure mode is regression to the mean: people begin tracking at a
/// symptom peak, placebo arms alone show up to 51.2% lesion reduction, and any
/// product that reports a trend from a baseline of one tells almost everyone
/// they are improving and is right by accident.
struct TrendView: View {
    let series: Series
    let controlPoints: [ChangepointDetector.Point]

    init(series: Series, controlPoints: [ChangepointDetector.Point] = []) {
        self.series = series
        self.controlPoints = controlPoints
    }

    private var changepoints: [ChangepointDetector.Changepoint] {
        ChangepointDetector.detect(controlPoints)
    }

    var body: some View {
        Screen {
            ScreenTitle(series.measurand.label.capitalized)

            verdictSection

            if !changepoints.isEmpty {
                breakSection
            }

            chart
            footnote
        }
    }

    // MARK: - The verdict

    @ViewBuilder
    private var verdictSection: some View {
        switch series.trend() {
        case .insufficientBaseline(let have, let need):
            Card(style: .tint) {
                VStack(alignment: .leading, spacing: 8) {
                    Text("\(have) of \(need) readings")
                        .font(AxisFont.display(22, .heavy))
                        .tracking(-0.3)
                    // Framed as what is missing, not as a failure — and the
                    // reason is given, because "not enough data" invites the
                    // person to assume the app is limited rather than careful.
                    Text("Axis will not call a trend from fewer than \(need). "
                         + "People usually start tracking on a bad day, so a "
                         + "line drawn from one reading almost always slopes "
                         + "the flattering way.")
                        .font(AxisFont.text(13, .medium))
                        .foregroundStyle(Tokens.textMuted)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }

        case .changed(let by, let over):
            Card(style: .accent) {
                VStack(alignment: .leading, spacing: 6) {
                    Text(by.displayString)
                        .font(AxisFont.display(28, .heavy))
                        .tracking(-0.5)
                        .monospacedDigit()
                    Text("over \(Int(over / 86_400)) days, which is more than "
                         + "this reading normally moves.")
                        .font(AxisFont.text(13, .medium))
                        .foregroundStyle(Tokens.textMuted)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }

        case .stable(let within):
            Card {
                Text("Steady, to within \(within.displayString) — which is as "
                     + "close as this can be measured.")
                    .font(AxisFont.text(15, .medium))
                    .fixedSize(horizontal: false, vertical: true)
            }

        case .provisional(let by):
            Card(style: .tint) {
                VStack(alignment: .leading, spacing: 6) {
                    Text("Moved by \(by.displayString)")
                        .font(AxisFont.text(16, .semibold))
                    Text("Axis does not yet know how much this reading varies "
                         + "between photos, so it cannot say whether that is real.")
                        .font(AxisFont.text(13, .medium))
                        .foregroundStyle(Tokens.textMuted)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }

        case .notApplicable(let stationarity):
            Card(style: .tint) {
                Text(stationarity.userExplanation)
                    .font(AxisFont.text(15, .medium))
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    // MARK: - Breaks

    private var breakSection: some View {
        VStack(alignment: .leading, spacing: 8) {
            SectionLabel("Measured differently after")
            ForEach(Array(changepoints.enumerated()), id: \.offset) { _, changepoint in
                Card(radius: Tokens.rCardSm) {
                    VStack(alignment: .leading, spacing: 4) {
                        Text(changepoint.at.formatted(date: .abbreviated, time: .omitted))
                            .font(AxisFont.text(13, .semibold))
                        Text(ChangepointDetector.message(for: changepoint))
                            .font(AxisFont.text(12, .medium))
                            .foregroundStyle(Tokens.textMuted)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
            }
        }
    }

    // MARK: - The chart

    /// One path per segment, drawn without joining across a break.
    ///
    /// Deliberately unlabelled on the y-axis. The absolute value of most of
    /// these measurands is an arbitrary construction — the corpus classes 72 of
    /// 172 questions as needing a metric invented — and putting numbers on the
    /// axis would imply they mean something outside this app.
    private var chart: some View {
        let values = series.observations.map(\.quantity.value)
        let cuts = Set(changepoints.map(\.index))

        return Card {
            GeometryReader { geometry in
                let low = values.min() ?? 0
                let high = values.max() ?? 1
                let span = max(high - low, 1e-9)

                ZStack {
                    ForEach(Array(segmentRanges(cuts: cuts).enumerated()), id: \.offset) { _, range in
                        Path { path in
                            for index in range {
                                let x = geometry.size.width
                                    * Double(index) / Double(max(values.count - 1, 1))
                                let y = geometry.size.height
                                    * (1 - (values[index] - low) / span)
                                if index == range.lowerBound {
                                    path.move(to: CGPoint(x: x, y: y))
                                } else {
                                    path.addLine(to: CGPoint(x: x, y: y))
                                }
                            }
                        }
                        .stroke(Tokens.ink, lineWidth: 2)
                    }

                    // The break, drawn as a gap rather than a joined line.
                    ForEach(Array(cuts).sorted(), id: \.self) { cut in
                        let x = geometry.size.width
                            * Double(cut) / Double(max(values.count - 1, 1))
                        Path { path in
                            path.move(to: CGPoint(x: x, y: 0))
                            path.addLine(to: CGPoint(x: x, y: geometry.size.height))
                        }
                        .stroke(Tokens.hairline, style: StrokeStyle(lineWidth: 1, dash: [3, 3]))
                    }
                }
            }
            .frame(height: 140)
        }
    }

    private func segmentRanges(cuts: Set<Int>) -> [Range<Int>] {
        let count = series.observations.count
        guard count > 1 else { return [] }
        guard !cuts.isEmpty else { return [0..<count] }
        var ranges: [Range<Int>] = []
        var start = 0
        for cut in cuts.sorted() where cut > start && cut < count {
            ranges.append(start..<cut)
            start = cut
        }
        if start < count { ranges.append(start..<count) }
        return ranges
    }

    private var footnote: some View {
        Text("\(series.observations.count) readings over "
             + "\(Int(series.span / 86_400)) days. The scale is Axis's own — "
             + "these numbers are comparable with your other readings and with "
             + "nothing else.")
            .font(AxisFont.text(12, .medium))
            .foregroundStyle(Tokens.textFaint)
            .fixedSize(horizontal: false, vertical: true)
    }
}
