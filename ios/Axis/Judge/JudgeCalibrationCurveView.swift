import SwiftUI

/// The reliability diagram, drawn.
///
/// A bar per confidence band showing what the model claimed against how often
/// it matched the person's reading, with the diagonal — perfect calibration —
/// marked. The visual point is that a bar reaching past its own claim line is
/// overconfidence, and that reads at a glance in a way a table of numbers does
/// not.
struct JudgeCalibrationCurveView: View {
    @EnvironmentObject private var model: AppModel

    @State private var split: JudgeInstrumentSplit<JudgeLabel>?
    @State private var curves: [JudgeInstrument: JudgeCalibrationCurve] = [:]
    @State private var selected: JudgeInstrument?

    private var curve: JudgeCalibrationCurve? {
        selected.flatMap { curves[$0] }
    }

    private var accountID: String { model.currentUser?.id ?? "" }

    var body: some View {
        Screen {
            header
            instrumentPicker
            if let curve {
                summaryCard(curve)
                if curve.total > 0 {
                    diagram(curve)
                    table(curve)
                }
                if curve.unreadable > 0 { unreadableNote(curve) }
            }
            scopeCard
        }
        .navigationTitle("Is its confidence real")
        .navigationBarTitleDisplayMode(.inline)
        .task { await load() }
        .onAppear { Task { await load() } }
    }

    // MARK: - Sections

    private var header: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("When it says 90%")
                .font(AxisFont.display(28))
                .foregroundStyle(Tokens.ink)
                .accessibilityAddTraits(.isHeader)
            Text(
                """
                A model that matches you six times in ten and says so is useful. One that \
                matches you six times in ten and says 90% every time is worse than one \
                that says nothing — Axis uses that number to decide whether to state a \
                finding at all.
                """
            )
            .font(AxisFont.text(14, .regular))
            .foregroundStyle(Tokens.textMuted2)
            .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    /// Shown only when more than one instrument has produced verdicts.
    ///
    /// There is deliberately no "all" option — a pooled curve is the thing
    /// `JudgeInstrument` exists to prevent, and offering it as a convenient
    /// default would guarantee it becomes the number people quote.
    @ViewBuilder
    private var instrumentPicker: some View {
        if let split, !split.isSingleInstrument, let selected {
            VStack(alignment: .leading, spacing: 8) {
                Segmented(
                    options: split.instruments,
                    label: { $0.label() },
                    selection: Binding(
                        get: { selected },
                        set: { self.selected = $0 }
                    ),
                    accessibilityLabel: "Instrument"
                )
                if let note = split.scopeNote(for: selected) {
                    Text(note)
                        .font(AxisFont.text(12, .regular))
                        .foregroundStyle(Tokens.textFaint)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
        }
    }

    private func summaryCard(_ curve: JudgeCalibrationCurve) -> some View {
        Card {
            Text(curve.summary)
                .font(AxisFont.text(15, .semibold))
                .foregroundStyle(Tokens.ink)
                .fixedSize(horizontal: false, vertical: true)
        }
        .overlay(alignment: .leading) {
            RoundedRectangle(cornerRadius: 1.5, style: .continuous)
                .fill(rule(for: curve))
                .frame(width: 3)
                .padding(.vertical, 14)
                .padding(.leading, 1)
                .accessibilityHidden(true)
        }
        .accessibilityElement(children: .combine)
    }

    private func rule(for curve: JudgeCalibrationCurve) -> Color {
        guard curve.isReportable else { return Tokens.textFaint.opacity(0.35) }
        guard let gap = curve.worstOverconfidence?.gap,
            gap > JudgeCalibrationCurve.acceptableGap
        else { return Tokens.ink.opacity(0.55) }
        return Tokens.warn
    }

    // MARK: - The diagram

    private func diagram(_ curve: JudgeCalibrationCurve) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            SectionLabel("Claimed against matched")
            Card {
                VStack(alignment: .leading, spacing: 14) {
                    ForEach(curve.bins) { bin in
                        row(bin)
                    }
                }
            }
        }
    }

    /// One band.
    ///
    /// The claim is a tick on the track; the match is a filled bar. A bar that
    /// stops short of its tick is the model overstating, which is the shape a
    /// reader should be able to spot without reading a single number.
    private func row(_ bin: JudgeCalibrationCurve.Bin) -> some View {
        VStack(alignment: .leading, spacing: 5) {
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                Text(bin.label)
                    .font(AxisFont.text(13, .semibold))
                    .foregroundStyle(bin.isReportable ? Tokens.ink : Tokens.textFaint)
                Spacer(minLength: 8)
                Text(countLabel(bin))
                    .font(AxisFont.text(12, .regular))
                    .foregroundStyle(Tokens.textFaint)
                    .monospacedDigit()
            }

            GeometryReader { geometry in
                let width = geometry.size.width
                ZStack(alignment: .leading) {
                    Capsule()
                        .fill(Tokens.ink.opacity(0.07))

                    if bin.isReportable, let rate = bin.agreementRate {
                        Capsule()
                            .fill(Tokens.ink.opacity(0.45))
                            .frame(width: max(2, width * rate))
                    }

                    // The model's own claim, as a tick. Drawn over the bar so
                    // the overlap is visible rather than hidden behind it.
                    Rectangle()
                        .fill(Tokens.ink.opacity(bin.isReportable ? 0.8 : 0.25))
                        .frame(width: 2, height: 14)
                        .offset(x: max(0, min(width - 2, width * bin.meanConfidence - 1)))
                }
            }
            .frame(height: 10)

            if !bin.isReportable {
                Text(
                    bin.total == 0
                        ? "Nothing in this band yet."
                        : """
                        \(bin.total) here — below \
                        \(JudgeCalibrationCurve.Bin.minimumUsefulSample), so no rate is \
                        shown. One disagreement would move it too far to mean anything.
                        """
                )
                .font(AxisFont.text(11, .regular))
                .foregroundStyle(Tokens.textFaint)
                .fixedSize(horizontal: false, vertical: true)
            }
        }
        .accessibilityElement(children: .combine)
        .accessibilityLabel(accessibilityLabel(bin))
    }

    private func countLabel(_ bin: JudgeCalibrationCurve.Bin) -> String {
        guard bin.isReportable, let rate = bin.agreementRate else {
            return "\(bin.total)"
        }
        return "claimed \(percent(bin.meanConfidence)) · matched \(percent(rate))"
    }

    private func accessibilityLabel(_ bin: JudgeCalibrationCurve.Bin) -> String {
        guard bin.isReportable, let rate = bin.agreementRate else {
            return "\(bin.label) band, \(bin.total) comparisons, too few to report."
        }
        return """
            \(bin.label) band, \(bin.total) comparisons. Model claimed \
            \(percent(bin.meanConfidence)), matched your reading \(percent(rate)).
            """
    }

    // MARK: - The numbers

    private func table(_ curve: JudgeCalibrationCurve) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            SectionLabel("Where it overstates")
            Card {
                VStack(alignment: .leading, spacing: 10) {
                    if curve.reportableBins.isEmpty {
                        Text(
                            """
                            No band has enough comparisons yet. Reading a few more verdicts \
                            fills these in.
                            """
                        )
                        .font(AxisFont.text(13, .regular))
                        .foregroundStyle(Tokens.textMuted2)
                        .fixedSize(horizontal: false, vertical: true)
                    } else {
                        ForEach(curve.reportableBins) { bin in
                            gapRow(bin)
                        }
                        Text(
                            """
                            A positive figure means the model sounded more certain than it \
                            turned out to be. Negative means it undersold itself, which is \
                            the harmless direction.
                            """
                        )
                        .font(AxisFont.text(11, .regular))
                        .foregroundStyle(Tokens.textFaint)
                        .fixedSize(horizontal: false, vertical: true)
                    }
                }
            }
        }
    }

    private func gapRow(_ bin: JudgeCalibrationCurve.Bin) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 10) {
            Text(bin.label)
                .font(AxisFont.text(13, .regular))
                .foregroundStyle(Tokens.ink)
            Spacer(minLength: 8)
            Text(signedPercent(bin.gap ?? 0))
                .font(AxisFont.text(14, .semibold))
                .foregroundStyle(
                    (bin.gap ?? 0) > JudgeCalibrationCurve.acceptableGap
                        ? Tokens.warn : Tokens.textMuted2
                )
                .monospacedDigit()
        }
        .accessibilityElement(children: .combine)
    }

    private func unreadableNote(_ curve: JudgeCalibrationCurve) -> some View {
        Text(
            """
            \(curve.unreadable) of your readings could not be placed in a band, because the \
            check-in they belong to no longer has a recorded confidence. They are excluded \
            rather than counted as agreement.
            """
        )
        .font(AxisFont.text(12, .regular))
        .foregroundStyle(Tokens.textFaint)
        .fixedSize(horizontal: false, vertical: true)
    }

    private var scopeCard: some View {
        Text(JudgeCalibrationCurve.scopeNote)
            .font(AxisFont.text(12, .regular))
            .foregroundStyle(Tokens.textFaint)
            .fixedSize(horizontal: false, vertical: true)
    }

    // MARK: - Formatting

    private func percent(_ value: Double) -> String {
        "\(Int((value * 100).rounded()))%"
    }

    private func signedPercent(_ value: Double) -> String {
        let points = Int((value * 100).rounded())
        return points > 0 ? "+\(points)" : "\(points)"
    }

    private func load() async {
        guard let vault = model.store else { return }
        let loaded = await JudgeCalibrationCurve.load(accountID: accountID, in: vault)
        split = loaded.split
        curves = loaded.curves
        // Keep the current choice across a reload when it still exists, so
        // answering a verdict does not silently switch which instrument is
        // being read.
        if selected == nil || !loaded.split.instruments.contains(selected!) {
            selected = loaded.split.primary
        }
    }
}
