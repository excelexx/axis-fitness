import SwiftUI

/// How often the model and the person agreed.
///
/// The product's central claim is that a verdict means something, and until
/// this screen existed nothing in the app tested it. A verdict was produced,
/// shown, and never compared to anything
/// (`brownfield/capabilities/judge/JUDGE.md` §7, gap 2).
///
/// Presented as a confusion matrix rather than one accuracy number because the
/// interesting failures are directional, and a single percentage hides the
/// distinction that matters: a model claiming a change the person cannot see
/// manufactures progress, while a model missing one they saw is merely
/// cautious.
struct JudgeAgreementView: View {
    @EnvironmentObject private var model: AppModel

    @State private var report: JudgeAgreementReport?
    @State private var labels: [JudgeLabel] = []
    @State private var split: JudgeInstrumentSplit<JudgeLabel>?
    @State private var selected: JudgeInstrument?
    @State private var progress: JudgeReviewQueue.Progress?
    @State private var exportPreview: JudgeRecordExport?
    @State private var exportURL: URL?
    @State private var exportError: String?

    private var accountID: String { model.currentUser?.id ?? "" }

    /// Row order is fixed rather than derived from the data, so the matrix does
    /// not reshape itself as counts change.
    private let order: [Direction] = [.improved, .unchanged, .worse, .unclear]

    var body: some View {
        Screen {
            header
            reviewLink
            instrumentPicker

            if let report {
                summaryCard(report)
                if report.total > 0 {
                    matrixCard(report)
                    errorModesCard(report)
                }
            }

            if !labels.isEmpty {
                if let split, !split.isSingleInstrument { rejudgeLink }
                calibrationLink
                recentCard
                exportCard
            }

            footnote
        }
        .navigationTitle("Agreement")
        .navigationBarTitleDisplayMode(.inline)
        .task { await reload() }
        // A reading given on the review screen changes both numbers here, and
        // `.task` does not run again when that screen is popped.
        .onAppear { Task { await reload() } }
    }

    /// The way in.
    ///
    /// This screen has been able to report an agreement rate since it shipped
    /// and has never had one, because nothing in the app recorded a reading.
    /// The entry point belongs here specifically: this is where a person finds
    /// out the record is empty, so it is the only place the question "how do I
    /// fill it in" is actually being asked.
    private var reviewLink: some View {
        NavigationLink {
            JudgeReviewListView()
        } label: {
            Card {
                HStack(alignment: .center, spacing: 12) {
                    VStack(alignment: .leading, spacing: 3) {
                        Text("Read verdicts yourself")
                            .font(AxisFont.text(15, .semibold))
                            .foregroundStyle(Tokens.ink)
                        Text(reviewDetail)
                            .font(AxisFont.text(13, .regular))
                            .foregroundStyle(Tokens.textMuted2)
                            .multilineTextAlignment(.leading)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    Spacer(minLength: 8)
                    Image(systemName: "chevron.right")
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(Tokens.textFaint)
                        .accessibilityHidden(true)
                }
                .frame(minHeight: 44)
            }
            .overlay(alignment: .leading) {
                RoundedRectangle(cornerRadius: 1.5, style: .continuous)
                    .fill(Tokens.ink.opacity(0.45))
                    .frame(width: 3)
                    .padding(.vertical, 14)
                    .padding(.leading, 1)
                    .accessibilityHidden(true)
            }
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(.isButton)
    }

    /// Which instrument's record is being read.
    ///
    /// `JudgeAgreement.partitioned` has documented since it shipped that labels
    /// are only comparable within one prompt version and one judge, and nothing
    /// called it — so this screen pooled. Switching model after twenty
    /// comparisons made the rate an average of two models' agreement, weighted
    /// by however many check-ins fell either side of the switch: a number
    /// describing neither, that moves when nothing changes.
    ///
    /// No "all" option, deliberately. See `JudgeInstrumentSplit`.
    @ViewBuilder
    private var instrumentPicker: some View {
        if let split, !split.isSingleInstrument, let selected {
            VStack(alignment: .leading, spacing: 8) {
                Segmented(
                    options: split.instruments,
                    label: { $0.label() },
                    selection: Binding(
                        get: { selected },
                        set: { instrument in
                            self.selected = instrument
                            Task { await reload() }
                        }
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

    /// Offered only when the record is actually split.
    ///
    /// On a device that has used one model throughout there is nothing to bring
    /// forward, and a row proposing to spend requests on that would be an
    /// invitation to waste them.
    private var rejudgeLink: some View {
        NavigationLink {
            JudgeRejudgeView()
        } label: {
            Card {
                HStack(alignment: .center, spacing: 12) {
                    VStack(alignment: .leading, spacing: 3) {
                        Text("Bring the record forward")
                            .font(AxisFont.text(15, .semibold))
                            .foregroundStyle(Tokens.ink)
                        Text(
                            "Ask the model you use now about the pairs you already read, "
                                + "so those readings count again."
                        )
                        .font(AxisFont.text(13, .regular))
                        .foregroundStyle(Tokens.textMuted2)
                        .multilineTextAlignment(.leading)
                        .fixedSize(horizontal: false, vertical: true)
                    }
                    Spacer(minLength: 8)
                    Image(systemName: "chevron.right")
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(Tokens.textFaint)
                        .accessibilityHidden(true)
                }
                .frame(minHeight: 44)
            }
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(.isButton)
    }

    /// The sharper question, one level down.
    ///
    /// Agreement answers "how often did it match". This answers "does its
    /// confidence mean anything" — which matters more, because that number is
    /// what decides whether a verdict is stated as a finding.
    private var calibrationLink: some View {
        NavigationLink {
            JudgeCalibrationCurveView()
        } label: {
            Card {
                HStack(alignment: .center, spacing: 12) {
                    VStack(alignment: .leading, spacing: 3) {
                        Text("Is its confidence real")
                            .font(AxisFont.text(15, .semibold))
                            .foregroundStyle(Tokens.ink)
                        Text("When the model says 90%, does it match you nine times in ten?")
                            .font(AxisFont.text(13, .regular))
                            .foregroundStyle(Tokens.textMuted2)
                            .multilineTextAlignment(.leading)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    Spacer(minLength: 8)
                    Image(systemName: "chevron.right")
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(Tokens.textFaint)
                        .accessibilityHidden(true)
                }
                .frame(minHeight: 44)
            }
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(.isButton)
    }

    /// Taking the measurement off the device.
    ///
    /// Offered here rather than beside the app's other export because it is a
    /// different artefact with a different rule — no photographs, no labels, no
    /// account — and because this is the screen where the numbers it contains
    /// are being looked at.
    private var exportCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            SectionLabel("Take the measurement with you")
            Card {
                VStack(alignment: .leading, spacing: 12) {
                    Text(
                        """
                        One person's forty comparisons are worth more as a line in a shared \
                        record than as a screen only you can see. This writes the numbers — \
                        and every caveat on this page — to a file you can read before you \
                        send it anywhere.
                        """
                    )
                    .font(AxisFont.text(13, .regular))
                    .foregroundStyle(Tokens.textMuted2)
                    .fixedSize(horizontal: false, vertical: true)

                    if let exportPreview {
                        Text(exportPreview.summary)
                            .font(AxisFont.text(12, .regular))
                            .foregroundStyle(Tokens.textFaint)
                            .fixedSize(horizontal: false, vertical: true)
                    }

                    QuietButton(title: "Create measurement file") {
                        Task { await export() }
                    }

                    if let exportError {
                        Text(exportError)
                            .font(AxisFont.text(12, .regular))
                            .foregroundStyle(Tokens.warn)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
            }
            Text(
                """
                Contains no photograph, no tracker name and nothing identifying you. What \
                leaves is directions, confidences, dates and counts.
                """
            )
            .font(AxisFont.text(12, .regular))
            .foregroundStyle(Tokens.textFaint)
            .fixedSize(horizontal: false, vertical: true)
        }
        .sheet(
            isPresented: Binding(
                get: { exportURL != nil },
                set: { if !$0 { exportURL = nil } }
            )
        ) {
            if let exportURL {
                JudgeShareSheet(items: [exportURL])
            }
        }
    }

    @MainActor
    private func export() async {
        guard let vault = model.store else { return }
        exportError = nil
        let record = await JudgeRecordExport.load(accountID: accountID, in: vault)
        exportPreview = record
        do {
            exportURL = try record.write()
        } catch {
            exportError = "The file could not be written. \(error.localizedDescription)"
        }
    }

    private var reviewDetail: String {
        guard let progress, progress.judged > 0 else {
            return "Axis shows you the photos and asks what you see, before saying what it saw."
        }
        guard progress.pending > 0 else {
            return progress.summary
        }
        return "\(progress.pending) waiting. You answer first; Axis answers second."
    }

    // MARK: - Sections

    private var header: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Agreement")
                .font(AxisFont.display(28))
                .foregroundStyle(Tokens.ink)
                .accessibilityAddTraits(.isHeader)
            Text(
                """
                When you record what you see, Axis can check the model against it. \
                This is not a score for you — it is evidence about the model.
                """
            )
            .font(AxisFont.text(14, .regular))
            .foregroundStyle(Tokens.textMuted2)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func summaryCard(_ report: JudgeAgreementReport) -> some View {
        Card(style: report.isReportable && report.agreementRate ?? 0 > 0.75 ? .tint : .plain) {
            VStack(alignment: .leading, spacing: 8) {
                Text(report.headline)
                    .font(AxisFont.text(16, .semibold))
                    .foregroundStyle(Tokens.ink)
                    .fixedSize(horizontal: false, vertical: true)

                if let finding = report.notableFinding {
                    Text(finding)
                        .font(AxisFont.text(13, .regular))
                        .foregroundStyle(Tokens.textMuted2)
                        .fixedSize(horizontal: false, vertical: true)
                }

                if report.unjudged > 0 {
                    Text(
                        """
                        \(report.unjudged) of your readings were on check-ins with no verdict, \
                        so there was nothing to compare them with.
                        """
                    )
                    .font(AxisFont.text(12, .regular))
                    .foregroundStyle(Tokens.textFaint)
                    .fixedSize(horizontal: false, vertical: true)
                }
            }
        }
        .accessibilityElement(children: .combine)
    }

    private func matrixCard(_ report: JudgeAgreementReport) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            SectionLabel("Where you differed")
            Card {
                VStack(alignment: .leading, spacing: 10) {
                    // Column headers. The diagonal is agreement; everything off
                    // it is a specific kind of disagreement.
                    HStack(spacing: 4) {
                        Text("Model ↓ / You →")
                            .font(AxisFont.text(11, .semibold))
                            .foregroundStyle(Tokens.textFaint)
                            .frame(width: 92, alignment: .leading)
                        ForEach(order, id: \.self) { direction in
                            Text(direction.shortLabel)
                                .font(AxisFont.text(11, .semibold))
                                .foregroundStyle(Tokens.textFaint)
                                .frame(maxWidth: .infinity)
                        }
                    }

                    ForEach(order, id: \.self) { judged in
                        HStack(spacing: 4) {
                            Text(judged.shortLabel)
                                .font(AxisFont.text(12, .semibold))
                                .foregroundStyle(Tokens.ink)
                                .frame(width: 92, alignment: .leading)

                            ForEach(order, id: \.self) { labelled in
                                let count = report.matrix[judged]?[labelled] ?? 0
                                let onDiagonal = judged == labelled
                                Text(count == 0 ? "·" : "\(count)")
                                    .font(AxisFont.text(14, count > 0 ? .semibold : .regular))
                                    .foregroundStyle(
                                        count == 0
                                            ? Tokens.textFaint
                                            : (onDiagonal ? Tokens.ink : Module.face.accent.accent)
                                    )
                                    .frame(maxWidth: .infinity, minHeight: 32)
                                    .background(
                                        count > 0 && onDiagonal ? Tokens.surface : .clear,
                                        in: RoundedRectangle(
                                            cornerRadius: Tokens.rThumb, style: .continuous
                                        )
                                    )
                            }
                        }
                        .accessibilityElement(children: .combine)
                        .accessibilityLabel(rowDescription(judged, report))
                    }
                }
            }
            Text("The diagonal is agreement. Anything off it is a disagreement worth looking at.")
                .font(AxisFont.text(12, .regular))
                .foregroundStyle(Tokens.textFaint)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    private func errorModesCard(_ report: JudgeAgreementReport) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            SectionLabel("Kinds of disagreement")
            Card {
                VStack(alignment: .leading, spacing: 12) {
                    errorRow(
                        "Claimed a change you did not see",
                        count: report.falseChange,
                        note: "The one that matters most — it is how a model manufactures progress."
                    )
                    errorRow(
                        "Missed a change you saw",
                        count: report.missedChange,
                        note: "Less damaging. Often a sign the pair was framed inconsistently."
                    )
                    errorRow(
                        "Disagreed about the direction",
                        count: report.inverted,
                        note: "Rare and serious. One of you is reading the pair backwards."
                    )
                }
            }
        }
    }

    private func errorRow(_ title: String, count: Int, note: String) -> some View {
        VStack(alignment: .leading, spacing: 3) {
            HStack(alignment: .firstTextBaseline) {
                Text(title)
                    .font(AxisFont.text(14, .semibold))
                    .foregroundStyle(Tokens.ink)
                Spacer(minLength: 8)
                Text("\(count)")
                    .font(AxisFont.text(15, .semibold))
                    .foregroundStyle(count > 0 ? Module.face.accent.accent : Tokens.textFaint)
            }
            Text(note)
                .font(AxisFont.text(12, .regular))
                .foregroundStyle(Tokens.textMuted2)
                .fixedSize(horizontal: false, vertical: true)
        }
        .accessibilityElement(children: .combine)
    }

    private var recentCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            SectionLabel("Your recent readings")
            Card {
                VStack(alignment: .leading, spacing: 10) {
                    ForEach(labels.prefix(8)) { label in
                        HStack(alignment: .firstTextBaseline) {
                            Text(label.direction.shortLabel)
                                .font(AxisFont.text(13, .semibold))
                                .foregroundStyle(Tokens.ink)
                            Text("vs")
                                .font(AxisFont.text(12, .regular))
                                .foregroundStyle(Tokens.textFaint)
                            Text(label.judgedDirection?.shortLabel ?? "no verdict")
                                .font(AxisFont.text(13, .regular))
                                .foregroundStyle(Tokens.textMuted2)
                            Spacer(minLength: 8)
                            if let agrees = label.agrees {
                                Image(systemName: agrees ? "checkmark" : "xmark")
                                    .font(.system(size: 12, weight: .semibold))
                                    .foregroundStyle(
                                        agrees ? Tokens.textMuted2 : Module.face.accent.accent
                                    )
                                    .accessibilityHidden(true)
                            }
                        }
                        .accessibilityElement(children: .combine)
                    }
                }
            }
            TextButton(title: "Clear readings", role: .destructive) {
                Task { await clear() }
            }
        }
    }

    private var footnote: some View {
        Text(
            """
            Your reading is a second opinion, not the right answer — people are also \
            wrong about their own faces. Below \(JudgeAgreementReport.minimumUsefulSample) \
            comparisons Axis will not report a rate at all, because one disagreement \
            would move it too far to mean anything.
            """
        )
        .font(AxisFont.text(12, .regular))
        .foregroundStyle(Tokens.textFaint)
        .fixedSize(horizontal: false, vertical: true)
    }

    // MARK: - Data

    private func rowDescription(_ judged: Direction, _ report: JudgeAgreementReport) -> String {
        let cells = order.compactMap { labelled -> String? in
            let count = report.matrix[judged]?[labelled] ?? 0
            guard count > 0 else { return nil }
            return "\(count) you called \(labelled.shortLabel)"
        }
        guard !cells.isEmpty else {
            return "Model said \(judged.shortLabel): none"
        }
        return "Model said \(judged.shortLabel): " + cells.joined(separator: ", ")
    }

    @MainActor
    private func reload() async {
        let store = await JudgeLabelStore.shared(for: accountID)
        let all = await store.all()
        let rejudgements = await JudgeRejudgeStore.shared(for: accountID).all()
        let grouped = JudgeInstruments.split(labels: all, rejudgements: rejudgements)
        split = grouped

        // Keep the current choice across a reload when it still exists, so
        // recording a reading does not silently switch which record is shown.
        if selected == nil || !grouped.instruments.contains(selected!) {
            selected = grouped.primary
        }

        // Scoped to one instrument, or — when a reading has no attributable
        // judge at all — to those, so they are still visible somewhere rather
        // than vanishing between partitions.
        let scoped = selected.map { grouped.elements(for: $0) } ?? all
        report = JudgeAgreement.report(for: scoped)
        labels = scoped
        if let vault = model.store {
            progress = await JudgeReviewQueue.progress(accountID: accountID, in: vault)
            exportPreview = await JudgeRecordExport.load(accountID: accountID, in: vault)
        }
    }

    @MainActor
    private func clear() async {
        await JudgeLabelStore.shared(for: accountID).clear()
        await reload()
    }
}

extension Direction: Identifiable {
    public var id: String { rawValue }
}

extension Direction {
    /// Short enough for a matrix column at an accessibility text size.
    var shortLabel: String {
        switch self {
        case .improved: "Better"
        case .worse: "Worse"
        case .unchanged: "Same"
        case .unclear: "Unclear"
        }
    }
}
