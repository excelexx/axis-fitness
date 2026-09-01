import Combine
import SwiftUI

/// The skin readout: what was measured, what it means, and what to do.
///
/// Three sections rather than one long scroll, because the three questions have
/// different audiences on different days — "what is my skin type" is asked once,
/// "what changed" weekly, "what do I buy" at the shop.
///
/// Two decisions worth calling out. The face map is drawn from the same region
/// constants the measurement samples, so it cannot drift out of step with what
/// is actually being measured; and every axis carries a "not right?" control,
/// which is not politeness but the only route real labels have into the model.
struct SkinView: View {

    enum Panel: String, CaseIterable, Identifiable {
        case type, signs, plan
        var id: String { rawValue }
        var label: String {
            switch self {
            case .type: return "TYPE"
            case .signs: return "SIGNS"
            case .plan: return "PLAN"
            }
        }
    }

    @EnvironmentObject private var model: AppModel
    @State private var panel: Panel = .type
    @State private var reading: SkinAnalysisResult?
    @State private var profile: SkinProfile?
    @State private var corrections: [SkinCorrection] = []
    @State private var loaded = false
    @State private var loadError: String?
    @State private var showingScan = false
    @State private var showingHarvestAsk = false

    var body: some View {
        Screen {
            Overline("Axis", tint: Module.face.accent.deep)
            HStack(alignment: .firstTextBaseline) {
                ScreenTitle("Skin")
                Spacer(minLength: 12)
            }
            Segmented(
                options: Panel.allCases,
                label: \.label,
                selection: $panel,
                accessibilityLabel: "Section"
            )
            .padding(.bottom, 2)

            PrimaryButton(title: scanButtonTitle) {
                showingScan = true
            }
            .disabled(model.skinAnalysis.phase.isRunning)
            .padding(.bottom, 2)

            if let result = model.skinAnalysis.lastResult, !result.measured {
                backgroundRefusal(result)
            }

            if !loaded {
                ProgressView("Opening your skin history…")
                    .font(AxisFont.text(13, .medium))
                    .frame(maxWidth: .infinity, minHeight: 96)
            } else if let loadError {
                Card(style: .tint) {
                    VStack(alignment: .leading, spacing: 8) {
                        Text("Skin history unavailable").font(AxisFont.text(14, .bold))
                        Text(loadError)
                            .font(AxisFont.text(12.5, .medium))
                            .foregroundStyle(Tokens.textMuted2)
                        TextButton(title: "Try again") { Task { await reload() } }
                    }
                }
            } else if let reading, reading.measured {
                switch panel {
                case .type: typeSection(reading)
                case .signs: signsSection(reading)
                case .plan: planSection(reading)
                }
            } else {
                emptyState
            }
        }
        .navigationTitle("Skin")
        .navigationBarTitleDisplayMode(.inline)
        .module(.face)
        .task {
            await reload()
            presentPendingHarvestAsk()
        }
        .refreshable { await reload() }
        // The underlying screen stays alive while its full-screen capture is
        // presented. The coordinator publishes exactly one revision when the
        // detached analysis finishes, so history is reloaded once without a
        // timer or repeated protected-store reads.
        .onReceive(model.skinAnalysis.$completionRevision.dropFirst()) { _ in
            presentPendingHarvestAsk()
            Task { await reload() }
        }
        .fullScreenCover(isPresented: $showingScan) {
            SkinScanView()
        }
        .confirmationDialog(
            NoiseHarvest.askTitle,
            isPresented: $showingHarvestAsk,
            titleVisibility: .visible
        ) {
            Button("Take a second photo") {
                showingScan = true
            }
            Button(NoiseHarvest.askDecline) {
                Task { await declineHarvest(forever: false) }
            }
            Button(NoiseHarvest.askDeclineForever) {
                Task { await declineHarvest(forever: true) }
            }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text(NoiseHarvest.askBody)
        }
    }

    private var scanButtonTitle: String {
        if model.skinAnalysis.phase.isRunning { return "Measuring in background…" }
        return reading?.measured == true ? "New skin scan" : "Scan my skin"
    }

    private func backgroundRefusal(_ result: SkinAnalysisResult) -> some View {
        Card(style: .tint) {
            VStack(alignment: .leading, spacing: 8) {
                Text("This scan needs another try")
                    .font(AxisFont.display(18, .heavy))
                Text(result.summary)
                    .font(AxisFont.text(12.5, .medium))
                    .foregroundStyle(Tokens.textMuted2)
                    .fixedSize(horizontal: false, vertical: true)
                ForEach(result.reliability.filter(\.blocking).prefix(2)) { finding in
                    Text(finding.message)
                        .font(AxisFont.text(12, .medium))
                        .foregroundStyle(Tokens.textMuted2)
                }
                TextButton(title: "Try the scan again") {
                    showingScan = true
                }
            }
        }
    }

    private func presentPendingHarvestAsk() {
        guard model.skinAnalysis.lastResult?.harvestAsk == true else { return }
        showingHarvestAsk = true
    }

    private func declineHarvest(forever: Bool) async {
        guard let vault = model.store else { return }
        if forever {
            try? await NoiseStore.optOut(in: vault)
        } else {
            try? await NoiseStore.declineAsk(in: vault)
        }
        model.skinAnalysis.clearHarvestAsk()
    }

    // MARK: - Empty

    private var emptyState: some View {
        VStack(alignment: .leading, spacing: 12) {
            if let reading, reading.blocked {
                Overline("Scan not usable")
                ForEach(reading.reliability.filter(\.blocking)) { finding in
                    Paragraph(finding.message)
                }
            } else {
                Paragraph(
                    "No skin reading yet. Take a face scan on bare skin, in the same light each time, and the analysis appears here."
                )
            }
        }
    }

    // MARK: - Type

    @ViewBuilder
    private func typeSection(_ reading: SkinAnalysisResult) -> some View {
        if let type = reading.skinType {
            Card(style: .tint) {
                VStack(alignment: .leading, spacing: 6) {
                    Text(type.code)
                        .font(AxisFont.display(44, .heavy))
                        .tracking(2)
                        .foregroundStyle(Module.face.accent.accent)
                    Text(type.name ?? "Partial reading")
                        .font(AxisFont.text(16, .bold))
                    Text(type.description)
                        .font(AxisFont.text(13, .medium))
                        .foregroundStyle(Tokens.textMuted2)
                }
            }

            SectionLabel("How sure")
            VStack(alignment: .leading, spacing: 8) {
                ForEach(Array(SkinHead.type.classes.enumerated()), id: \.offset) { index, label in
                    let value = index < type.primaryProbabilities.count ? type.primaryProbabilities[index] : 0
                    ProgressBar(
                        fraction: value,
                        label: "\(label.capitalized) · \(Int((value * 100).rounded()))%"
                    )
                }
            }
            Text(
                type.primaryAbstained
                    ? "Too close to call from this photograph, so no type is claimed."
                    : "Calibrated on held-out data — when the model says \(Int((type.primaryConfidence * 100).rounded()))%, it is right about that often."
            )
            .font(AxisFont.text(12, .medium))
            .foregroundStyle(Tokens.textMuted2)

            SectionLabel("The four axes")
            ForEach(type.axes) { axis in
                axisRow(axis)
            }

            personalisationNote
        }
    }

    private func axisRow(_ axis: SkinAxisReading) -> some View {
        Card {
            VStack(alignment: .leading, spacing: 8) {
                HStack(spacing: 10) {
                    Text(axis.letter)
                        .font(AxisFont.display(15, .heavy))
                        .foregroundStyle(axis.abstained ? Tokens.textMuted : .white)
                        .frame(width: 30, height: 30)
                        .background(
                            axis.abstained ? Tokens.surface : Module.face.accent.accent,
                            in: RoundedRectangle(cornerRadius: 9, style: .continuous)
                        )
                    VStack(alignment: .leading, spacing: 1) {
                        Text(axis.label.uppercased())
                            .font(AxisFont.text(11, .bold))
                            .tracking(0.6)
                            .foregroundStyle(Tokens.textMuted)
                        Text(axis.value).font(AxisFont.text(14, .bold))
                    }
                    Spacer(minLength: 8)
                    Text(axis.abstained ? "—" : "\(Int((axis.confidence * 100).rounded()))%")
                        .font(AxisFont.text(13, .bold))
                        .foregroundStyle(Tokens.textMuted2)
                }
                Text(axis.rationale)
                    .font(AxisFont.text(12.5, .medium))
                    .foregroundStyle(Tokens.textMuted2)

                correctionControl(for: axis)
            }
        }
        .accessibilityElement(children: .contain)
        .accessibilityLabel("\(axis.label), \(axis.value)")
    }

    /// Telling the model it was wrong is the only route a real label has into
    /// it. Burying this would leave the app permanently reasoning from a
    /// simulator, so it sits on every axis rather than in a settings screen.
    @ViewBuilder
    private func correctionControl(for axis: SkinAxisReading) -> some View {
        let head = axis.axis.head
        let count = corrections.filter { $0.head == head }.count

        DisclosureGroup {
            VStack(alignment: .leading, spacing: 8) {
                Text(
                    "Tell it what your skin actually is. \(SkinPersonalisation.minimumCorrections) corrections on an axis and it starts adjusting — on this device, from your scans, and nowhere else."
                        + (count > 0 ? " \(count) so far." : "")
                )
                .font(AxisFont.text(12, .medium))
                .foregroundStyle(Tokens.textMuted2)

                HStack(spacing: 6) {
                    ForEach(Array(head.classes.enumerated()), id: \.offset) { index, label in
                        Button(label.capitalized) {
                            Task { await correct(head: head, label: index) }
                        }
                        .font(AxisFont.text(12, .semibold))
                        .padding(.horizontal, 12)
                        .padding(.vertical, 8)
                        .background(Tokens.bg, in: Capsule())
                        .overlay(Capsule().strokeBorder(Tokens.hairline))
                        .buttonStyle(.plain)
                    }
                }
            }
            .padding(.top, 8)
        } label: {
            Text("Not right?")
                .font(AxisFont.text(13, .bold))
                .foregroundStyle(Module.face.accent.accent)
        }
        .tint(Module.face.accent.accent)
    }

    @ViewBuilder
    private var personalisationNote: some View {
        let summary = SkinPersonalisation.summary(corrections)
        let active = SkinHead.allCases.filter { summary[$0]?.active == true }

        if active.isEmpty {
            Text(
                "The model has not been personalised yet. It is running on weights trained from a documented simulator, not from photographs — your corrections are the only real labels it will ever see."
            )
            .font(AxisFont.text(12, .medium))
            .foregroundStyle(Tokens.textMuted2)
        } else {
            SectionLabel("Personalised")
            Text(
                "Fine-tuned on \(corrections.count) of your corrections, across \(active.map(\.rawValue).joined(separator: ", ")). The adjustment is anchored to the original weights, so corrections move the boundary rather than replace it."
            )
            .font(AxisFont.text(12, .medium))
            .foregroundStyle(Tokens.textMuted2)
            TextButton(title: "Reset personalisation") {
                Task { await resetPersonalisation() }
            }
        }
    }

    // MARK: - Signs

    @ViewBuilder
    private func signsSection(_ reading: SkinAnalysisResult) -> some View {
        if reading.regionsUsed.isEmpty {
            SectionLabel("Where")
            // The map is a property of the photographs, and this reading was
            // rebuilt from the scan record. Drawing an empty face would suggest
            // every region measured as nothing, which is a different claim.
            Text(
                "The face map is rebuilt from the photographs, and this reading came from the stored scan rather than from frames. The readings below are unaffected — they were computed when the scan was taken. Run a new scan to see the map."
            )
            .font(AxisFont.text(12, .medium))
            .foregroundStyle(Tokens.textMuted2)
        } else {
            SectionLabel("Where")
            SkinFaceMap(readings: reading.regions)
                .frame(maxWidth: 280)
                .frame(maxWidth: .infinity)
            Text(
                "Drawn from the same regions the measurement samples. Unshaded areas were out of frame or turned away and were not measured."
            )
            .font(AxisFont.text(12, .medium))
            .foregroundStyle(Tokens.textMuted2)
        }

        SectionLabel("Readings")
        ForEach(
            reading.signs.sorted {
                Double($0.severity) * $0.confidence > Double($1.severity) * $1.confidence
            }
        ) { score in
            signRow(score)
        }

        if !reading.referrals.isEmpty {
            SectionLabel("Worth an opinion")
            ForEach(reading.referrals) { referral in
                Card(style: .tint) {
                    VStack(alignment: .leading, spacing: 4) {
                        Text(referral.headline).font(AxisFont.text(13, .bold))
                        Text(referral.body)
                            .font(AxisFont.text(12.5, .medium))
                            .foregroundStyle(Tokens.textMuted2)
                    }
                }
            }
        }

        standingNotes
    }

    private func signRow(_ score: SkinSignScore) -> some View {
        Card {
            VStack(alignment: .leading, spacing: 6) {
                HStack(alignment: .firstTextBaseline) {
                    Text(score.label).font(AxisFont.text(14, .bold))
                    Spacer(minLength: 8)
                    Text("\(score.severity)").font(AxisFont.display(16, .heavy))
                }
                ProgressBar(fraction: Double(score.severity) / 100, label: "")
                HStack(spacing: 8) {
                    Text(score.band.label.uppercased())
                        .font(AxisFont.text(10, .bold))
                        .tracking(0.5)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 2)
                        .background(bandFill(score.band), in: Capsule())
                        .foregroundStyle(score.band == .marked ? .white : Tokens.ink)
                    Text("\(Int((score.confidence * 100).rounded()))% confidence")
                        .font(AxisFont.text(11, .semibold))
                        .foregroundStyle(Tokens.textMuted)
                }
                Text(score.detail)
                    .font(AxisFont.text(12.5, .medium))
                    .foregroundStyle(Tokens.textMuted2)
                Text("From \(score.drivers.map { $0.label.lowercased() }.joined(separator: ", ")).")
                    .font(AxisFont.text(11.5, .medium))
                    .foregroundStyle(Tokens.textFaint)
            }
        }
        .accessibilityElement(children: .combine)
        .accessibilityLabel("\(score.label), \(score.severity) out of 100, \(score.band.label)")
    }

    private func bandFill(_ band: SkinBand) -> Color {
        switch band {
        case .clear: return Tokens.surface
        case .mild: return Module.face.accent.tint
        case .moderate: return Tokens.warn
        case .marked: return Module.face.accent.accent
        }
    }

    // MARK: - Plan

    @ViewBuilder
    private func planSection(_ reading: SkinAnalysisResult) -> some View {
        if let routine = reading.routine {
            if routine.barrierFirst {
                Notice(
                    text: "Every active is on hold. Dryness or reactivity is high enough that an active would make the thing it treats worse — repair first, then re-scan."
                )
            }

            SectionLabel("Morning")
            ForEach(Array(routine.morning.enumerated()), id: \.offset) { index, step in
                stepRow(index: index + 1, step: step)
            }

            SectionLabel("Evening")
            ForEach(Array(routine.evening.enumerated()), id: \.offset) { index, step in
                stepRow(index: index + 1, step: step)
            }

            // The week resolves alternation and conflicts. When every night is
            // the same it resolves nothing, and seven identical rows teach the
            // reader to skip the section on the routines where it matters.
            if routine.weekVaries {
                SectionLabel("The week")
                Card {
                    VStack(alignment: .leading, spacing: 6) {
                        ForEach(routine.week) { night in
                            HStack(alignment: .top, spacing: 8) {
                                Text(night.night)
                                    .font(AxisFont.text(12, .bold))
                                    .foregroundStyle(Module.face.accent.accent)
                                    .frame(width: 34, alignment: .leading)
                                Text(night.note)
                                    .font(AxisFont.text(12.5, .medium))
                                    .foregroundStyle(Tokens.textMuted2)
                            }
                        }
                    }
                }
            }

            SectionLabel("Introducing it")
            ForEach(routine.ramp) { week in
                Card {
                    VStack(alignment: .leading, spacing: 3) {
                        Text("Week \(week.week)")
                            .font(AxisFont.text(12, .bold))
                            .foregroundStyle(Module.face.accent.accent)
                        Text(week.instruction).font(AxisFont.text(12.5, .semibold))
                        Text(week.watchFor)
                            .font(AxisFont.text(12, .medium))
                            .foregroundStyle(Tokens.textMuted)
                    }
                }
            }

            SectionLabel("What to buy")
            ForEach(routine.shopping) { item in
                Card {
                    VStack(alignment: .leading, spacing: 3) {
                        HStack(alignment: .firstTextBaseline) {
                            Text(item.ingredient.name).font(AxisFont.text(14, .bold))
                            Spacer(minLength: 8)
                            Text(item.phase.label.uppercased())
                                .font(AxisFont.text(10, .bold))
                                .tracking(0.6)
                                .foregroundStyle(Module.face.accent.accent)
                        }
                        Text(item.look).font(AxisFont.text(12.5, .semibold))
                        Text(item.why)
                            .font(AxisFont.text(12, .medium))
                            .foregroundStyle(Tokens.textMuted2)
                        Text("On the label: \(item.ingredient.info.inci.joined(separator: ", "))")
                            .font(AxisFont.text(12, .medium))
                            .foregroundStyle(Tokens.textFaint)
                        Text("\(item.ingredient.info.evidence.label) — \(item.ingredient.info.evidence.note)")
                            .font(AxisFont.text(12, .medium))
                            .foregroundStyle(Tokens.textFaint)
                        if let note = item.ingredient.info.note {
                            Text(note)
                                .font(AxisFont.text(12, .medium))
                                .foregroundStyle(Tokens.textMuted2)
                        }
                    }
                }
            }

            if !routine.omitted.isEmpty {
                SectionLabel("Left out on purpose")
                ForEach(routine.omitted.prefix(6)) { omission in
                    Text("\(omission.ingredient.name) — \(omission.reason)")
                        .font(AxisFont.text(12.5, .medium))
                        .foregroundStyle(Tokens.textMuted2)
                }
            }

            if !routine.cautions.isEmpty {
                SectionLabel("Before you start")
                ForEach(routine.cautions, id: \.self) { caution in
                    Text(caution)
                        .font(AxisFont.text(12.5, .medium))
                        .foregroundStyle(Tokens.textMuted2)
                }
            }

            Text(SkinSafety.routineNote)
                .font(AxisFont.text(12, .medium))
                .foregroundStyle(Tokens.textMuted2)

            standingNotes
        }
    }

    private func stepRow(index: Int, step: SkinRoutineStep) -> some View {
        Card {
            HStack(alignment: .top, spacing: 10) {
                Text("\(index)")
                    .font(AxisFont.text(12, .bold))
                    .foregroundStyle(Module.face.accent.accent)
                    .frame(width: 22, height: 22)
                    .background(Module.face.accent.tint, in: RoundedRectangle(cornerRadius: 7, style: .continuous))
                VStack(alignment: .leading, spacing: 2) {
                    Text(step.ingredient.name).font(AxisFont.text(14, .bold))
                    Text(step.frequency.label.uppercased())
                        .font(AxisFont.text(11, .bold))
                        .tracking(0.5)
                        .foregroundStyle(Module.face.accent.accent)
                    Text(step.reason)
                        .font(AxisFont.text(12.5, .medium))
                        .foregroundStyle(Tokens.textMuted2)
                    Text(step.ingredient.info.use)
                        .font(AxisFont.text(12.5, .medium))
                        .foregroundStyle(Tokens.textFaint)
                }
            }
        }
    }

    private var standingNotes: some View {
        VStack(alignment: .leading, spacing: 6) {
            ForEach(SkinSafety.standingNotes, id: \.self) { note in
                Text(note)
                    .font(AxisFont.text(11.5, .medium))
                    .foregroundStyle(Tokens.textFaint)
            }
        }
        .padding(.top, 6)
    }

    // MARK: - Data

    private func reload() async {
        guard let vault = model.store else {
            loaded = true
            return
        }
        do {
            let stored = try await SkinStore.latest(in: vault)
            let saved = try await SkinStore.corrections(in: vault)
            let preferences = try await SkinStore.preferences(in: vault)
            let tuned = try await SkinStore.model(in: vault)

            profile = stored
            corrections = saved
            reading = stored.map {
                SkinAnalysis.rebuild(from: $0, preferences: preferences, model: tuned)
            }
            loadError = nil
        } catch {
            loadError = error.localizedDescription
        }
        loaded = true
    }

    private func correct(head: SkinHead, label: Int) async {
        guard let vault = model.store, let profile else { return }
        do {
            try await SkinStore.correct(head: head, label: label, against: profile, in: vault)
            await reload()
        } catch {
            loadError = error.localizedDescription
        }
    }

    private func resetPersonalisation() async {
        guard let vault = model.store else { return }
        do {
            try await SkinStore.resetPersonalisation(in: vault)
            await reload()
        } catch {
            loadError = error.localizedDescription
        }
    }
}

/// The face map.
///
/// Drawn from `SkinRegions.shape`, the same constants the measurement samples.
/// A hand-placed diagram would drift out of step with what is actually being
/// measured, and a map that shows the wrong place is worse than no map.
struct SkinFaceMap: View {
    let readings: [SkinRegion: SkinRegionReading]

    enum Layer: String, CaseIterable, Identifiable {
        case shine, redness, texture
        var id: String { rawValue }
        var label: String { rawValue.uppercased() }
    }

    @State private var layer: Layer = .shine
    @Environment(\.accent) private var accent

    /// A neutral frame, so the schematic uses the same proportions on every
    /// face rather than the proportions of the last one measured.
    private var frame: (browV: Double, mouthV: Double, chinV: Double, noseV: Double) {
        (-0.30, 1.12, 1.84, 0.68)
    }

    var body: some View {
        VStack(spacing: 10) {
            Segmented(
                options: Layer.allCases,
                label: \.label,
                selection: $layer,
                accessibilityLabel: "Map layer"
            )
            Canvas { context, size in
                let unit = size.width / 3.2
                let origin = CGPoint(x: size.width / 2, y: size.height * 0.30)

                func place(_ u: Double, _ v: Double) -> CGPoint {
                    CGPoint(x: origin.x + u * unit, y: origin.y + v * unit)
                }

                // The head, for orientation only.
                let head = CGRect(
                    x: origin.x - 1.35 * unit,
                    y: origin.y - 1.5 * unit,
                    width: 2.7 * unit,
                    height: 3.4 * unit
                )
                context.fill(Path(ellipseIn: head), with: .color(Tokens.surface))

                for region in SkinRegion.allCases {
                    let shape = shapeFor(region)
                    let centre = place(shape.u, shape.v)
                    let rect = CGRect(
                        x: centre.x - shape.ru * unit,
                        y: centre.y - shape.rv * unit,
                        width: 2 * shape.ru * unit,
                        height: 2 * shape.rv * unit
                    )
                    let path = Path(ellipseIn: rect)
                    if let value = value(for: region) {
                        context.fill(path, with: .color(accent.accent.opacity(0.12 + value * 0.78)))
                    } else {
                        context.stroke(
                            path,
                            with: .color(Tokens.hairline),
                            style: StrokeStyle(lineWidth: 1, dash: [3, 3])
                        )
                    }
                }

                // Eyes and mouth, so it reads as a face rather than a blob.
                for side in [-0.5, 0.5] {
                    let eye = place(side, 0)
                    context.fill(
                        Path(ellipseIn: CGRect(
                            x: eye.x - 0.20 * unit, y: eye.y - 0.10 * unit,
                            width: 0.40 * unit, height: 0.20 * unit
                        )),
                        with: .color(Tokens.textFaint.opacity(0.55))
                    )
                }
                let mouth = place(0, frame.mouthV)
                context.fill(
                    Path(ellipseIn: CGRect(
                        x: mouth.x - 0.30 * unit, y: mouth.y - 0.09 * unit,
                        width: 0.60 * unit, height: 0.18 * unit
                    )),
                    with: .color(Tokens.textFaint.opacity(0.55))
                )
            }
            .aspectRatio(1.05, contentMode: .fit)
            .accessibilityLabel("Face map, \(layer.rawValue)")
            .accessibilityValue(accessibilitySummary)
        }
    }

    private func shapeFor(_ region: SkinRegion) -> SkinRegionShape {
        // A schematic frame: neutral proportions rather than the last face's,
        // built through the same function the measurement uses so the two
        // cannot disagree about where a region is.
        SkinRegions.shape(region, frame: SkinFrame(schematic: frame))
    }

    private func value(for region: SkinRegion) -> Double? {
        guard let reading = readings[region] else { return nil }
        switch layer {
        case .shine: return reading.shine
        case .redness: return reading.erythema
        case .texture: return reading.roughness
        }
    }

    private var accessibilitySummary: String {
        let measured = SkinRegion.allCases.compactMap { region -> String? in
            guard let value = value(for: region) else { return nil }
            return "\(region.label) \(Int((value * 100).rounded()))"
        }
        return measured.isEmpty ? "Nothing measured" : measured.joined(separator: ", ")
    }
}
