import SwiftUI

/// One reading, with everything needed to judge it.
///
/// ## Why a measurement screen is mostly not the number
///
/// The number is one line. The rest of this screen is what makes it
/// interpretable, and every part of it exists because the schema forced the
/// question:
///
/// - **What was measured, of what.** `Measurand` carries a property, a target
///   and a laterality, so "1.42" becomes "left cheek redness, as a ratio".
/// - **How well it is known.** `Quantity` cannot exist without an uncertainty,
///   and the displayed precision follows it — a value shown to three decimals
///   when the error is half a unit is a claim nobody made.
/// - **Under what conditions.** `MeasurementProvenance` is the covariate, not
///   metadata: a step in a trend on the day iOS changed its camera pipeline is
///   not a change in the person.
/// - **Whether it can be compared to anything.** `Observation.incomparabilities`
///   knows the answer and this screen shows it rather than drawing a line
///   through two readings from different phones.
struct MeasurementDetailView: View {
    let observation: Observation
    let previous: Observation?
    let noise: PersonalNoise.Estimate?
    /// The history this reading belongs to, when there is one.
    ///
    /// Optional and defaulted because a reading is interpretable without it --
    /// everything above is about this one measurement -- and because a series
    /// of one is not a trend. `TrendView` refuses below three points, so the
    /// link is offered rather than the trend inlined: a person who taps through
    /// to be told there is not enough history has learned something, and a
    /// chart of two points shown without asking teaches the opposite.
    var series: Series?

    var body: some View {
        Screen {
            ScreenTitle(observation.measurand.label.capitalized)

            headline
            changeSection
            uncertaintySection
            comparabilitySection
            provenanceSection
            stationaritySection
            trendSection
        }
    }

    // MARK: - Over time

    @ViewBuilder
    private var trendSection: some View {
        if let series, series.observations.count > 1 {
            VStack(alignment: .leading, spacing: 10) {
                SectionLabel("Over time")
                NavigationLink {
                    TrendView(series: series)
                } label: {
                    Card {
                        HStack(spacing: 10) {
                            VStack(alignment: .leading, spacing: 4) {
                                Text("See the whole history")
                                    .font(AxisFont.text(15, .semibold))
                                    .foregroundStyle(Tokens.ink)
                                Text(
                                    "\(series.observations.count) readings"
                                    + (series.observations.count < Series.minimumBaseline
                                       ? " — fewer than the \(Series.minimumBaseline) a trend needs"
                                       : ""))
                                    .font(AxisFont.text(12.5, .medium))
                                    .foregroundStyle(Tokens.textMuted)
                                    .fixedSize(horizontal: false, vertical: true)
                            }
                            Spacer(minLength: 8)
                            Image(systemName: "chevron.right")
                                .font(.system(size: 12, weight: .semibold))
                                .foregroundStyle(Tokens.textMuted2)
                        }
                    }
                }
                .buttonStyle(.plain)
                .accessibilityLabel(
                    "See the whole history, \(series.observations.count) readings")
            }
        }
    }

    // MARK: - The number

    private var headline: some View {
        Card(style: .accent) {
            VStack(alignment: .leading, spacing: 6) {
                Text(observation.quantity.displayString)
                    .font(AxisFont.display(34, .heavy))
                    .tracking(-0.6)
                    .monospacedDigit()

                Text(observation.measurand.property.label.capitalized
                     + " · " + observation.measurand.unit.ucum)
                    .font(AxisFont.text(12, .medium))
                    .foregroundStyle(Tokens.textMuted)
            }
        }
    }

    // MARK: - Change

    /// The one thing a person actually wants, gated on whether it is real.
    ///
    /// `ChangeReport` returns three answers and no fourth, and the two that are
    /// not `detected` show nothing rather than "no significant change" — which
    /// is technically right and reads as a failure.
    @ViewBuilder
    private var changeSection: some View {
        if let previous {
            let verdict = ChangeReport.of(
                previous: previous.quantity.value,
                current: observation.quantity.value,
                noise: noise,
                higherIsBetter: false)

            if let message = ChangeReport.message(
                for: verdict, measurand: observation.measurand.label) {
                Card {
                    Text(message)
                        .font(AxisFont.text(15, .medium))
                        .fixedSize(horizontal: false, vertical: true)
                }
            }

            // The explanation is pull, not push. It belongs behind a tap.
            DisclosureGroup("Why?") {
                Text(ChangeReport.explanation(
                    for: verdict, measurand: observation.measurand.label))
                    .font(AxisFont.text(13, .medium))
                    .foregroundStyle(Tokens.textMuted)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.top, 6)
            }
            .font(AxisFont.text(13, .semibold))
        }
    }

    // MARK: - Uncertainty

    private var uncertaintySection: some View {
        Card(radius: Tokens.rCardSm) {
            VStack(alignment: .leading, spacing: 6) {
                Overline("How well this is known", muted: true)
                Text(observation.quantity.fullString)
                    .font(AxisFont.text(14, .semibold))
                    .monospacedDigit()

                if !observation.quantity.uncertainty.isKnown {
                    // Not zero. Zero would read as perfectly measured.
                    Text("Axis has not yet established how much this reading "
                         + "moves between photos, so it cannot say whether a "
                         + "change is real.")
                        .font(AxisFont.text(12, .medium))
                        .foregroundStyle(Tokens.textMuted)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
        }
    }

    // MARK: - Comparability

    /// Rather than drawing a line through two readings from different phones.
    @ViewBuilder
    private var comparabilitySection: some View {
        if let previous {
            let problems = observation.incomparabilities(with: previous)
            if !problems.isEmpty {
                VStack(alignment: .leading, spacing: 8) {
                    SectionLabel("Compared with your last one")
                    ForEach(Array(problems.enumerated()), id: \.offset) { _, problem in
                        Card(style: problem.isFatal ? .tint : .plain, radius: Tokens.rCardSm) {
                            Text(problem.explanation)
                                .font(AxisFont.text(13, .medium))
                                .fixedSize(horizontal: false, vertical: true)
                        }
                    }
                }
            }
        }
    }

    // MARK: - Provenance

    /// Shown because a step in a trend on the day the camera pipeline changed
    /// is not a change in the person — and the only way anyone can see that is
    /// if the conditions travelled with the reading.
    private var provenanceSection: some View {
        VStack(alignment: .leading, spacing: 8) {
            SectionLabel("How it was taken")
            Card(radius: Tokens.rCardSm) {
                VStack(alignment: .leading, spacing: 4) {
                    row("Device", observation.provenance.deviceModel)
                    row("iOS", observation.provenance.osVersion)
                    row("Axis", observation.provenance.appVersion)
                    if let lens = observation.provenance.lensIdentifier {
                        row("Lens", lens)
                    }
                    row("Camera settings",
                        observation.provenance.isControlled ? "locked" : "automatic")
                    row("Time of day", "\(observation.provenance.localHour):00")
                }
            }
        }
    }

    private func row(_ label: String, _ value: String) -> some View {
        HStack {
            Text(label)
                .font(AxisFont.text(12, .medium))
                .foregroundStyle(Tokens.textMuted)
            Spacer()
            Text(value)
                .font(AxisFont.text(12, .semibold))
        }
    }

    // MARK: - Stationarity

    /// What kind of thing this is, and therefore what can be asked of it.
    ///
    /// The corpus's claim is that registration strategy is fully determined by
    /// this and nothing else, so it is worth a person seeing it: "this changes
    /// over hours" explains far more than an error bar does.
    private var stationaritySection: some View {
        Card(radius: Tokens.rCardSm) {
            VStack(alignment: .leading, spacing: 6) {
                Overline("What kind of thing this is", muted: true)
                Text(observation.measurand.stationarity.userExplanation)
                    .font(AxisFont.text(13, .medium))
                    .foregroundStyle(Tokens.textMuted)
                    .fixedSize(horizontal: false, vertical: true)

                if !observation.measurand.stationarity.supportsLongitudinalComparison {
                    Text("Axis will not chart this over time.")
                        .font(AxisFont.text(13, .semibold))
                }
            }
        }
    }
}
