import Charts
import ImageIO
import SwiftUI
import UIKit

struct FacePhotoCollection: Identifiable {
    let target: FaceTarget
    let checkIns: [FaceCheckIn]

    var id: String { target.id }
}

private struct FaceDashboardInlineLoading: View {
    var body: some View {
        HStack(spacing: 12) {
            ProgressView().tint(Module.face.accent.accent)
            Text("Opening your skin history…")
                .font(AxisFont.text(13, .medium))
                .foregroundStyle(Tokens.textMuted2)
        }
        .frame(maxWidth: .infinity, minHeight: 88, alignment: .center)
        .background(Tokens.surface, in: RoundedRectangle(cornerRadius: Tokens.rCardSm, style: .continuous))
    }
}

private struct FaceDashboardInlineError: View {
    let message: String
    let onRetry: () -> Void

    var body: some View {
        SkinDashboardEmptyCard(
            icon: "exclamationmark.arrow.triangle.2.circlepath",
            title: "Skin history unavailable",
            detail: message,
            actionTitle: "Try loading again",
            actionSystemImage: "arrow.clockwise",
            action: onRetry
        )
    }
}

struct SkinDashboardEmptyCard: View {
    let icon: String
    let title: String
    let detail: String
    let actionTitle: String?
    let actionSystemImage: String
    let actionEnabled: Bool
    let action: (() -> Void)?

    init(
        icon: String,
        title: String,
        detail: String,
        actionTitle: String? = nil,
        actionSystemImage: String = "camera",
        actionEnabled: Bool = true,
        action: (() -> Void)? = nil
    ) {
        self.icon = icon
        self.title = title
        self.detail = detail
        self.actionTitle = actionTitle
        self.actionSystemImage = actionSystemImage
        self.actionEnabled = actionEnabled
        self.action = action
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .top, spacing: 12) {
                Image(systemName: icon)
                    .font(.system(size: 17, weight: .semibold))
                    .foregroundStyle(Module.face.accent.deep)
                    .frame(width: 42, height: 42)
                    .background(Module.face.accent.tint, in: Circle())
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 4) {
                    Text(title)
                        .font(AxisFont.text(15, .bold))
                    Text(detail)
                        .font(AxisFont.text(13, .medium))
                        .foregroundStyle(Tokens.textMuted2)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }

            if let actionTitle, let action {
                Button(action: action) {
                    Label(actionTitle, systemImage: actionSystemImage)
                        .font(AxisFont.text(13.5, .bold))
                        .padding(.horizontal, 15)
                        .frame(minHeight: 42)
                }
                .buttonStyle(.glass)
                .buttonBorderShape(.capsule)
                .fixedSize(horizontal: true, vertical: false)
                .disabled(!actionEnabled)
            }
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Tokens.surface, in: RoundedRectangle(cornerRadius: Tokens.rCardSm, style: .continuous))
    }
}

private struct SkinStatSeverityBar: View {
    let value: Int

    static func color(for value: Int) -> Color {
        switch SkinBand.of(severity: value) {
        case .clear: return Color(light: 0x41845B, dark: 0x76BD90)
        case .mild: return Color(light: 0xB58A16, dark: 0xE3C55A)
        case .moderate: return Color(light: 0xCC712E, dark: 0xF5A15A)
        case .marked: return Color(light: 0xC64743, dark: 0xEF8580)
        }
    }

    var body: some View {
        ProgressView(value: SkinDashboardHistory.ringFraction(value))
            .tint(Self.color(for: value))
            .frame(height: 6)
            .accessibilityHidden(true)
    }
}

struct SkinStatCompactRow: View {
    let score: SkinSignScore
    let change: String
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
        ViewThatFits(in: .horizontal) {
            HStack(spacing: 12) {
                labels
                Spacer(minLength: 8)
                value.frame(width: 100)
            }
            VStack(alignment: .leading, spacing: 8) {
                labels
                value
            }
        }
        .padding(.vertical, 12)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(score.label), \(score.severity) out of 100, \(SkinBand.of(severity: score.severity).label), \(change)\(score.confidence < 0.6 ? ", lower confidence" : "")")
    }

    private var labels: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(score.label)
                .font(AxisFont.text(13.5, .bold))
                .foregroundStyle(Tokens.ink)
                .fixedSize(horizontal: false, vertical: true)
            Text([SkinBand.of(severity: score.severity).label.capitalized, change].filter { !$0.isEmpty }.joined(separator: " · "))
                .font(AxisFont.text(11, .medium))
                .foregroundStyle(Tokens.textMuted2)
            if score.confidence < 0.6 {
                Text("Lower confidence")
                    .font(AxisFont.text(10.5, .medium))
                    .foregroundStyle(Tokens.textMuted2)
            }
        }
    }

    private var value: some View {
        HStack(spacing: 8) {
            if !dynamicTypeSize.isAccessibilitySize {
                SkinStatSeverityBar(value: score.severity)
            }
            Text("\(score.severity)")
                .font(AxisFont.text(16, .bold))
                .monospacedDigit()
                .foregroundStyle(Tokens.ink)
        }
    }
}

private struct RoutinePeriodSection: View {
    let title: String
    let steps: [SkinRoutineStep]
    let routine: SkinRoutine
    let scores: [SkinSignScore]
    let history: [SkinProfile]
    let focusedStep: String?
    let onViewPlan: (String) -> Void
    let onStepVisible: (String) -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 9) {
            SectionLabel(title)
            ForEach(Array(steps.enumerated()), id: \.element.id) { index, step in
                SkinRoutineStepDisclosure(
                    period: title.lowercased(),
                    index: index + 1,
                    step: step,
                    routine: routine, scores: scores, history: history,
                    focusedStep: focusedStep, onViewPlan: onViewPlan,
                    onStepVisible: onStepVisible
                )
            }
        }
    }
}

struct SkinRoutineStepDisclosure: View {
    let period: String
    let index: Int
    let step: SkinRoutineStep
    let routine: SkinRoutine
    let scores: [SkinSignScore]
    let history: [SkinProfile]
    let focusedStep: String?
    let onViewPlan: (String) -> Void
    let onStepVisible: (String) -> Void
    var completed = false
    var onToggle: (() -> Void)? = nil
    @State private var expanded = false
    private var stepID: String { "\(period).\(step.id)" }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            DisclosureGroup(isExpanded: $expanded) {
                VStack(alignment: .leading, spacing: 5) {
                    Text(step.phase.label.uppercased())
                        .font(AxisFont.text(10.5, .bold))
                        .tracking(0.5)
                        .foregroundStyle(Module.face.accent.deep)
                    Text(step.frequency.label)
                        .font(AxisFont.text(11.5, .bold))
                        .foregroundStyle(Module.face.accent.deep)
                    Text(step.reason)
                        .font(AxisFont.text(12.5, .medium))
                        .foregroundStyle(Tokens.textMuted2)
                    Text(step.ingredient.info.use)
                        .font(AxisFont.text(12, .medium))
                        .foregroundStyle(Tokens.textFaint)
                    Text("On the label: \(step.ingredient.info.inci.joined(separator: ", "))")
                        .font(AxisFont.text(12, .medium))
                        .foregroundStyle(Tokens.textFaint)
                    Text("\(step.ingredient.info.evidence.label) — \(step.ingredient.info.evidence.note)")
                        .font(AxisFont.text(12, .medium))
                        .foregroundStyle(Tokens.textFaint)
                    if let note = step.ingredient.info.note {
                        Text(note)
                            .font(AxisFont.text(12, .medium))
                            .foregroundStyle(Tokens.textMuted2)
                    }
                }
                .padding(.top, 8)
            } label: {
                HStack(spacing: 11) {
                    if let onToggle {
                        Button(action: onToggle) {
                            Image(systemName: completed ? "checkmark.circle.fill" : "circle")
                                .font(.system(size: 25))
                                .frame(width: 44, height: 44)
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel("Mark \(step.ingredient.name) \(completed ? "incomplete" : "complete")")
                    } else {
                        Text("\(index)")
                            .font(AxisFont.text(12, .bold))
                            .frame(width: 28, height: 28)
                    }
                    VStack(alignment: .leading, spacing: 3) {
                        Text(step.ingredient.name)
                            .font(AxisFont.text(14, .bold))
                            .foregroundStyle(Tokens.ink)
                        if onToggle != nil, step.frequency != .daily {
                            Text(step.frequency.label)
                                .font(AxisFont.text(11, .medium))
                                .foregroundStyle(Tokens.textMuted2)
                        }
                    }
                    Spacer(minLength: 6)
                }
            }
            .tint(Module.face.accent.deep)
            let linkedScores = SkinPlanConnections.scores(for: step, in: scores)
            if expanded, !linkedScores.isEmpty {
                LazyVGrid(columns: [GridItem(.adaptive(minimum: 120), alignment: .leading)], alignment: .leading, spacing: 7) {
                    ForEach(linkedScores) { score in
                        NavigationLink {
                            SkinStatDetailView(score: score, history: history, routine: routine, onViewPlan: onViewPlan)
                        } label: {
                            Text(score.label)
                                .font(AxisFont.text(11, .semibold))
                                .foregroundStyle(Module.face.accent.deep)
                                .padding(.horizontal, 10)
                                .padding(.vertical, 8)
                                .frame(minHeight: 44)
                                .background(Module.face.accent.tint, in: Capsule())
                        }
                        .buttonStyle(.plain)
                        .accessibilityHint("Opens this reading and the steps that address it")
                    }
                }
            }
        }
        .padding(14)
        .background(Tokens.surface, in: RoundedRectangle(cornerRadius: Tokens.rCardSm, style: .continuous))
        .id(stepID)
        .task(id: focusedStep) {
            guard focusedStep == stepID else { return }
            expanded = true
            await Task.yield()
            onStepVisible(stepID)
        }
        .accessibilityIdentifier("face.plan.\(period).step.\(step.id).\(index)")
    }
}

struct RoutineDetailsDisclosure<Content: View>: View {
    let title: String
    @ViewBuilder let content: () -> Content
    @State private var expanded = false

    var body: some View {
        DisclosureGroup(title, isExpanded: $expanded) {
            VStack(alignment: .leading, spacing: 10) {
                content()
            }
            .padding(.top, 10)
        }
        .font(AxisFont.text(13.5, .bold))
        .tint(Module.face.accent.deep)
        .padding(14)
        .background(Tokens.surface, in: RoundedRectangle(cornerRadius: Tokens.rCardSm, style: .continuous))
    }
}

// MARK: - Stat detail

struct SkinStatDetailView: View {
    let score: SkinSignScore
    let history: [SkinProfile]
    var routine: SkinRoutine? = nil
    var onViewPlan: ((String) -> Void)? = nil
    @Environment(\.dismiss) private var dismiss
    @State private var range: SkinTrendRange = .weeks

    private var points: [SkinTrendPoint] {
        SkinDashboardHistory.points(for: score.sign, in: history, range: range)
    }

    var body: some View {
        Screen {
            Overline("Skin stat", tint: Module.face.accent.deep)
            ScreenTitle(score.label)

            HStack(spacing: 12) {
                SkinDetailRing(value: score.severity)
                VStack(alignment: .leading, spacing: 3) {
                    Text("\(score.severity) / 100")
                        .font(AxisFont.display(24, .heavy))
                    Text(SkinBand.of(severity: score.severity).label.capitalized)
                        .font(AxisFont.text(12.5, .bold))
                        .foregroundStyle(Module.face.accent.deep)
                    Text("How sure · \(Int((score.confidence * 100).rounded()))%")
                        .font(AxisFont.text(11.5, .medium))
                        .foregroundStyle(Tokens.textMuted2)
                    Text("Concern score · Lower is better")
                        .font(AxisFont.text(11.5, .medium))
                        .foregroundStyle(Tokens.textMuted2)
                }
            }

            Card(style: .tint) {
                VStack(alignment: .leading, spacing: 7) {
                    Text("What it means")
                        .font(AxisFont.text(14, .bold))
                    Text(score.sign.dashboardDescription)
                        .font(AxisFont.text(13, .medium))
                        .foregroundStyle(Tokens.textMuted2)
                    Text(score.detail)
                        .font(AxisFont.text(12.5, .medium))
                        .foregroundStyle(Tokens.textMuted2)
                    if !score.drivers.isEmpty {
                        Text("This reading was driven most by \(score.drivers.map { $0.label.lowercased() }.joined(separator: ", ")).")
                            .font(AxisFont.text(11.5, .medium))
                            .foregroundStyle(Tokens.textFaint)
                    }
                }
            }

            planConnections

            SectionLabel("Over time")
            GlassSegmented(
                options: SkinTrendRange.allCases,
                label: \.label,
                selection: $range,
                accessibilityLabel: "History range"
            )
            .accessibilityIdentifier("face.stat.range")

            historyCard

            Text("Each point is one saved scan. Axis does not fill in days when you did not scan.")
                .font(AxisFont.text(11.5, .medium))
                .foregroundStyle(Tokens.textFaint)
        }
        .navigationTitle(score.label)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar(.visible, for: .navigationBar)
        .module(.face)
    }

    @ViewBuilder
    private var planConnections: some View {
        SectionLabel("What targets this")
        if let routine {
            let matches = SkinPlanConnections.steps(for: score.sign, in: routine)
            let omissions = SkinPlanConnections.omissions(for: score.sign, in: routine)
            if matches.isEmpty {
                Card {
                    VStack(alignment: .leading, spacing: 6) {
                        Text(omissions.isEmpty ? "Tracking only" : "Not in your current plan")
                            .font(AxisFont.text(14, .bold))
                        Text(omissions.isEmpty
                             ? "Your current plan has no step targeting this reading. Keep scanning to follow it over time."
                             : "Related options were held back for the reasons below.")
                            .font(AxisFont.text(12.5, .medium))
                            .foregroundStyle(Tokens.textMuted2)
                    }
                }
            }
            ForEach(matches) { match in
                Card {
                    VStack(alignment: .leading, spacing: 7) {
                        Text(match.step.ingredient.name)
                            .font(AxisFont.text(14, .bold))
                        Text("\(match.period) · Step \(match.index) · \(match.step.frequency.label)")
                            .font(AxisFont.text(11.5, .semibold))
                            .foregroundStyle(Module.face.accent.deep)
                        Text("For \(score.label.lowercased())")
                            .font(AxisFont.text(12.5, .semibold))
                        Text(match.step.reason)
                            .font(AxisFont.text(12.5, .medium))
                            .foregroundStyle(Tokens.textMuted2)
                        Text(match.step.ingredient.info.use)
                            .font(AxisFont.text(12.5, .medium))
                            .foregroundStyle(Tokens.textMuted2)
                        if let onViewPlan {
                            Button("View in plan") {
                                dismiss()
                                onViewPlan(match.id)
                            }
                            .font(AxisFont.text(12.5, .bold))
                            .foregroundStyle(Module.face.accent.deep)
                            .frame(minHeight: 44)
                            .accessibilityLabel("View \(match.step.ingredient.name), \(match.period.lowercased()) step \(match.index), in plan")
                        }
                    }
                }
            }
            if !omissions.isEmpty {
                RoutineDetailsDisclosure(title: "Why some options are on hold") {
                    ForEach(omissions) { omission in
                        Text("\(omission.ingredient.name) — \(omission.reason)")
                            .font(AxisFont.text(12.5, .medium))
                            .foregroundStyle(Tokens.textMuted2)
                    }
                }
            }
        } else {
            Paragraph("Your plan needs a usable skin reading before it can link steps to this stat.")
        }
    }

    @ViewBuilder
    private var historyCard: some View {
        Card {
            if points.isEmpty {
                Text("No scans fall inside this range yet.")
                    .font(AxisFont.text(13, .medium))
                    .foregroundStyle(Tokens.textMuted2)
                    .frame(maxWidth: .infinity, minHeight: 190, alignment: .center)
            } else {
                Chart(points) { point in
                    LineMark(
                        x: .value("Date", point.date),
                        y: .value("Reading", point.value)
                    )
                    .foregroundStyle(Module.face.accent.accent)
                    .interpolationMethod(.linear)
                    PointMark(
                        x: .value("Date", point.date),
                        y: .value("Reading", point.value)
                    )
                    .foregroundStyle(Module.face.accent.deep)
                    .symbolSize(35)
                }
                .chartYScale(domain: 0...100)
                .chartYAxis {
                    AxisMarks(position: .leading, values: [0, 25, 50, 75, 100])
                }
                .frame(height: 210)
                .accessibilityElement(children: .ignore)
                .accessibilityLabel("\(score.label) history")
                .accessibilityValue(historyAccessibilityValue)

                Text(points.count == 1 ? "This scan is your baseline." : trendSummary)
                    .font(AxisFont.text(12, .medium))
                    .foregroundStyle(Tokens.textMuted2)
            }
        }
    }

    private var trendSummary: String {
        guard let first = points.first, let last = points.last else { return "" }
        let delta = last.value - first.value
        if delta == 0 { return "No net change across these scans." }
        return "\(abs(delta)) points \(delta > 0 ? "higher" : "lower") across these scans."
    }

    private var historyAccessibilityValue: String {
        points.map {
            "\($0.date.formatted(date: .abbreviated, time: .omitted)), \($0.value)"
        }.joined(separator: "; ")
    }
}

private struct SkinDetailRing: View {
    let value: Int

    var body: some View {
        ZStack {
            Circle().stroke(Tokens.surfaceRaised, lineWidth: 10)
            Circle()
                .trim(from: 0, to: SkinDashboardHistory.ringFraction(value))
                .stroke(SkinStatSeverityBar.color(for: value), style: StrokeStyle(lineWidth: 10, lineCap: .round))
                .rotationEffect(.degrees(-90))
        }
        .frame(width: 80, height: 80)
        .accessibilityHidden(true)
    }
}

private extension SkinSign {
    var dashboardDescription: String {
        switch self {
        case .oiliness: return "Visible surface shine and sebum concentration, especially through the forehead and nose."
        case .dryness: return "Signs of low surface lipids such as flaking and roughness around the cheeks and jaw."
        case .dehydration: return "Fine, crepe-like texture linked to low water content; it can appear even when skin is oily."
        case .redness: return "How much visible redness is spread across the cheeks and central face in this capture."
        case .sensitivity: return "A reactivity proxy based on patchiness, visible vessels, and barrier texture—not redness alone."
        case .breakouts: return "The density and size of visible breakout-like spots across measured facial regions."
        case .pores: return "How visible pores appear around the nose and cheeks under the current capture conditions."
        case .unevenTone: return "Variation in visible tone and spot contrast across the measured forehead and cheeks."
        case .darkCircles: return "Visible under-eye colour difference. This is kept separate from under-eye shape or puffiness."
        case .eyeBags: return "A visual puffiness proxy based on under-eye shape and shadow, kept separate from colour."
        case .foreheadLines: return "Visible horizontal and glabella line patterns measured across the forehead."
        case .crowsFeet: return "Visible line patterns near the outer corners of the eyes."
        case .smileLines: return "Visible nasolabial and perioral line patterns around the mouth."
        case .firmness: return "A pose-sensitive proxy based mainly on visible jawline definition; it is not a tissue measurement."
        }
    }
}

// MARK: - Skin type detail

struct SkinTypeDetailView: View {
    let profile: SkinProfile?
    let onChanged: () -> Void

    @EnvironmentObject private var model: AppModel
    @State private var reading: SkinAnalysisResult
    @State private var corrections: [SkinCorrection] = []
    @State private var loadError: String?

    init(
        reading: SkinAnalysisResult,
        profile: SkinProfile?,
        onChanged: @escaping () -> Void
    ) {
        self.profile = profile
        self.onChanged = onChanged
        _reading = State(initialValue: reading)
    }

    var body: some View {
        Screen {
            Overline("Your skin type", tint: Module.face.accent.deep)
            if let type = reading.skinType {
                Text(type.code)
                    .font(AxisFont.display(48, .heavy))
                    .tracking(2)
                    .foregroundStyle(Module.face.accent.deep)
                ScreenTitle(type.name ?? type.primary.label)
                Paragraph(type.description)

                SectionLabel("How sure")
                ForEach(Array(SkinHead.type.classes.enumerated()), id: \.offset) { index, label in
                    let value = index < type.primaryProbabilities.count
                        ? type.primaryProbabilities[index]
                        : 0
                    ProgressBar(
                        fraction: value,
                        label: "\(label.capitalized) · \(Int((value * 100).rounded()))%"
                    )
                }

                SectionLabel("The four axes")
                ForEach(type.axes) { axis in
                    axisCard(axis)
                }

                personalisationNote
            } else {
                Paragraph("This scan did not support a complete skin type.")
            }

            if let loadError {
                Text(loadError)
                    .font(AxisFont.text(12, .medium))
                    .foregroundStyle(Tokens.textMuted2)
            }

            Text("A skin type is a guide to product texture and tolerance, not a diagnosis.")
                .font(AxisFont.text(11.5, .medium))
                .foregroundStyle(Tokens.textFaint)
        }
        .navigationTitle("Skin type")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar(.visible, for: .navigationBar)
        .module(.face)
        .task { await reloadPersonalisation() }
    }

    private func axisCard(_ axis: SkinAxisReading) -> some View {
        Card {
            VStack(alignment: .leading, spacing: 7) {
                HStack(spacing: 10) {
                    Text(axis.letter)
                        .font(AxisFont.text(13, .bold))
                        .foregroundStyle(.white)
                        .frame(width: 30, height: 30)
                        .background(Module.face.accent.accent, in: Circle())
                    VStack(alignment: .leading, spacing: 1) {
                        Text(axis.label.uppercased())
                            .font(AxisFont.text(10.5, .bold))
                            .tracking(0.55)
                            .foregroundStyle(Tokens.textMuted)
                        Text(axis.value)
                            .font(AxisFont.text(14, .bold))
                    }
                    Spacer(minLength: 6)
                    Text("\(Int((axis.confidence * 100).rounded()))%")
                        .font(AxisFont.text(12.5, .bold))
                        .foregroundStyle(Tokens.textMuted2)
                }
                Text(axis.rationale)
                    .font(AxisFont.text(12.5, .medium))
                    .foregroundStyle(Tokens.textMuted2)
                correctionControl(for: axis)
            }
        }
    }

    private func correctionControl(for axis: SkinAxisReading) -> some View {
        let head = axis.axis.head
        let count = corrections.filter { $0.head == head }.count
        return DisclosureGroup {
            VStack(alignment: .leading, spacing: 8) {
                Text("Choose what is accurate for you. After \(SkinPersonalisation.minimumCorrections) corrections on an axis, Axis starts personalising that boundary on this device.\(count > 0 ? " \(count) saved so far." : "")")
                    .font(AxisFont.text(12, .medium))
                    .foregroundStyle(Tokens.textMuted2)
                HStack(spacing: 7) {
                    ForEach(Array(head.classes.enumerated()), id: \.offset) { index, label in
                        Button(label.capitalized) {
                            Task { await correct(head: head, label: index) }
                        }
                        .font(AxisFont.text(12, .semibold))
                        .padding(.horizontal, 12)
                        .frame(minHeight: 38)
                        .background(Tokens.bg, in: Capsule())
                        .overlay(Capsule().strokeBorder(Tokens.hairline))
                        .buttonStyle(.plain)
                        .disabled(profile == nil)
                    }
                }
            }
            .padding(.top, 8)
        } label: {
            Text("Not right?")
                .font(AxisFont.text(13, .bold))
                .foregroundStyle(Module.face.accent.deep)
        }
        .tint(Module.face.accent.deep)
    }

    @ViewBuilder
    private var personalisationNote: some View {
        let summary = SkinPersonalisation.summary(corrections)
        let active = SkinHead.allCases.filter { summary[$0]?.active == true }
        if active.isEmpty {
            Text("Not personalised yet. Your corrections are the real labels Axis uses to adapt this reading on-device.")
                .font(AxisFont.text(11.5, .medium))
                .foregroundStyle(Tokens.textFaint)
        } else {
            RoutineDetailsDisclosure(title: "Personalised reading") {
                Text("Fine-tuned from \(corrections.count) corrections across \(active.map(\.rawValue).joined(separator: ", ")).")
                    .font(AxisFont.text(12, .medium))
                    .foregroundStyle(Tokens.textMuted2)
                Button("Reset personalisation") {
                    Task { await resetPersonalisation() }
                }
                .font(AxisFont.text(12.5, .bold))
                .foregroundStyle(Module.face.accent.deep)
                .frame(minHeight: 40)
                .buttonStyle(.plain)
            }
        }
    }

    @MainActor
    private func reloadPersonalisation() async {
        guard let vault = model.store else { return }
        do {
            corrections = try await SkinStore.corrections(in: vault)
            if let profile {
                let preferences = try await SkinStore.preferences(in: vault)
                let tuned = try await SkinStore.model(in: vault)
                reading = SkinAnalysis.rebuild(
                    from: profile,
                    preferences: preferences,
                    model: tuned
                )
            }
            loadError = nil
        } catch {
            loadError = error.localizedDescription
        }
    }

    @MainActor
    private func correct(head: SkinHead, label: Int) async {
        guard let vault = model.store, let profile else { return }
        do {
            try await SkinStore.correct(
                head: head,
                label: label,
                against: profile,
                in: vault
            )
            await reloadPersonalisation()
            onChanged()
        } catch {
            loadError = error.localizedDescription
        }
    }

    @MainActor
    private func resetPersonalisation() async {
        guard let vault = model.store else { return }
        do {
            try await SkinStore.resetPersonalisation(in: vault)
            await reloadPersonalisation()
            onChanged()
        } catch {
            loadError = error.localizedDescription
        }
    }
}

// MARK: - Photo comparison

struct SkinPhotoComparisonPanel: View {
    let collections: [FacePhotoCollection]
    let vault: AccountStore?

    @State private var targetID: String?
    @State private var leftID: String?
    @State private var rightID: String?

    private var selectedCollection: FacePhotoCollection? {
        collections.first { $0.target.id == targetID }
    }

    private var availableCheckIns: [FaceCheckIn] {
        selectedCollection?.checkIns.sorted { $0.seq < $1.seq } ?? []
    }

    private var beforeChoices: [FaceCheckIn] {
        guard let right = checkIn(id: rightID) else {
            return Array(availableCheckIns.dropLast())
        }
        return availableCheckIns.filter { $0.seq < right.seq }
    }

    private var afterChoices: [FaceCheckIn] {
        guard let left = checkIn(id: leftID) else {
            return Array(availableCheckIns.dropFirst())
        }
        return availableCheckIns.filter { $0.seq > left.seq }
    }

    private var signature: String {
        collections.map {
            "\($0.target.id):\($0.checkIns.map(\.id).joined(separator: ","))"
        }.joined(separator: "|")
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 13) {
            if collections.isEmpty {
                SkinDashboardEmptyCard(
                    icon: "photo.on.rectangle.angled",
                    title: "Your photo timeline starts here",
                    detail: "Your skin scans appear here automatically. Take two scans to compare them."
                )
            } else {
                SectionLabel("Photo collection")
                comparisonMenu(
                    title: selectedCollection?.target.label ?? "Choose a collection",
                    accessibilityLabel: "Photo collection"
                ) {
                    ForEach(collections) { collection in
                        Button(collection.target.label) {
                            selectTarget(collection.target.id)
                        }
                    }
                }
                .accessibilityIdentifier("face.photos.goal")

                if availableCheckIns.count >= 2 {
                    HStack(spacing: 10) {
                        comparisonMenu(
                            title: shortDate(for: checkIn(id: leftID)),
                            accessibilityLabel: "Before photo"
                        ) {
                            ForEach(beforeChoices) { checkIn in
                                Button(photoLabel(checkIn)) { selectLeft(checkIn.id) }
                            }
                        }
                        .accessibilityIdentifier("face.photos.before")

                        comparisonMenu(
                            title: shortDate(for: checkIn(id: rightID)),
                            accessibilityLabel: "After photo"
                        ) {
                            ForEach(afterChoices) { checkIn in
                                Button(photoLabel(checkIn)) { selectRight(checkIn.id) }
                            }
                        }
                        .accessibilityIdentifier("face.photos.after")
                    }

                    HStack(alignment: .top, spacing: 10) {
                        FaceComparisonPhotoCard(
                            title: "Before",
                            checkIn: checkIn(id: leftID),
                            vault: vault
                        )
                        FaceComparisonPhotoCard(
                            title: "After",
                            checkIn: checkIn(id: rightID),
                            vault: vault
                        )
                    }
                    .accessibilityElement(children: .contain)

                    Text("This is a same-goal visual comparison. Choose the same lighting and angle when you can.")
                        .font(AxisFont.text(11.5, .medium))
                        .foregroundStyle(Tokens.textFaint)
                        .fixedSize(horizontal: false, vertical: true)
                } else if let only = availableCheckIns.first {
                    FaceComparisonPhotoCard(title: "First photo", checkIn: only, vault: vault)
                        .frame(maxWidth: 220)
                    SkinDashboardEmptyCard(
                        icon: "plus.circle",
                        title: "Add one more photo",
                        detail: "The first photo is saved. A second check-in in this goal will unlock side-by-side comparison."
                    )
                } else {
                    SkinDashboardEmptyCard(
                        icon: "camera",
                        title: "No photos in this goal",
                        detail: "Take the first Face check-in to create its reference photo."
                    )
                }
            }
        }
        .task { chooseDefaultsIfNeeded() }
        .onChange(of: signature) { _, _ in chooseDefaultsIfNeeded() }
    }

    private func comparisonMenu<Content: View>(
        title: String,
        accessibilityLabel: String,
        @ViewBuilder content: () -> Content
    ) -> some View {
        Menu(content: content) {
            HStack(spacing: 8) {
                Text(title)
                    .font(AxisFont.text(13, .bold))
                    .foregroundStyle(Tokens.ink)
                    .lineLimit(1)
                Spacer(minLength: 4)
                Image(systemName: "chevron.up.chevron.down")
                    .font(.system(size: 10, weight: .bold))
                    .foregroundStyle(Module.face.accent.deep)
            }
            .padding(.horizontal, 13)
            .frame(maxWidth: .infinity, minHeight: 44)
            .background(Tokens.surface, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
            .overlay {
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .strokeBorder(Tokens.hairline)
            }
        }
        .buttonStyle(.plain)
        .accessibilityLabel(accessibilityLabel)
        .accessibilityValue(title)
    }

    private func chooseDefaultsIfNeeded() {
        let validTarget = collections.contains { $0.target.id == targetID }
        if !validTarget {
            targetID = collections.first(where: { $0.checkIns.count >= 2 })?.target.id
                ?? collections.first?.target.id
        }
        resetPhotoPair()
    }

    private func selectTarget(_ id: String) {
        targetID = id
        leftID = nil
        rightID = nil
        resetPhotoPair()
    }

    private func selectLeft(_ id: String) {
        leftID = id
        guard let left = checkIn(id: id),
              let right = checkIn(id: rightID),
              left.seq < right.seq else {
            rightID = availableCheckIns.first { $0.seq > (checkIn(id: id)?.seq ?? .max) }?.id
            return
        }
    }

    private func selectRight(_ id: String) {
        rightID = id
        guard let right = checkIn(id: id),
              let left = checkIn(id: leftID),
              left.seq < right.seq else {
            leftID = availableCheckIns.last { $0.seq < (checkIn(id: id)?.seq ?? .min) }?.id
            return
        }
    }

    private func resetPhotoPair() {
        let checkIns = availableCheckIns
        guard !checkIns.isEmpty else {
            leftID = nil
            rightID = nil
            return
        }
        if checkIns.count == 1 {
            leftID = checkIns[0].id
            rightID = nil
            return
        }
        let ids = Set(checkIns.map(\.id))
        let chronological = checkIn(id: leftID).map { left in
            checkIn(id: rightID).map { left.seq < $0.seq } ?? false
        } ?? false
        if leftID == rightID
            || !ids.contains(leftID ?? "")
            || !ids.contains(rightID ?? "")
            || !chronological {
            leftID = checkIns.first?.id
            rightID = checkIns.last?.id
        }
    }

    private func checkIn(id: String?) -> FaceCheckIn? {
        availableCheckIns.first { $0.id == id }
    }

    private func shortDate(for checkIn: FaceCheckIn?) -> String {
        checkIn?.at.formatted(date: .abbreviated, time: .omitted) ?? "Choose"
    }

    private func photoLabel(_ checkIn: FaceCheckIn) -> String {
        let kind = checkIn.seq == 0 ? "Baseline" : "Check-in \(checkIn.seq + 1)"
        return "\(kind) · \(shortDate(for: checkIn))"
    }
}

private struct FaceComparisonPhotoCard: View {
    let title: String
    let checkIn: FaceCheckIn?
    let vault: AccountStore?

    @State private var image: UIImage?
    @State private var loadFailed = false

    var body: some View {
        VStack(alignment: .leading, spacing: 7) {
            Group {
                if let image {
                    Image(uiImage: image)
                        .resizable()
                        .scaledToFill()
                } else if loadFailed || checkIn == nil {
                    FaceComparisonPlaceholder()
                } else {
                    Tokens.surfaceRaised.overlay {
                        ProgressView().tint(Module.face.accent.accent)
                    }
                }
            }
            .aspectRatio(3.0 / 4.0, contentMode: .fit)
            .frame(maxWidth: .infinity)
            .clipped()
            .clipShape(RoundedRectangle(cornerRadius: 9, style: .continuous))

            Text(title)
                .font(AxisFont.text(12.5, .bold))
            Text(checkIn?.at.formatted(date: .abbreviated, time: .omitted) ?? "Unavailable")
                .font(AxisFont.text(11, .medium))
                .foregroundStyle(Tokens.textMuted2)
        }
        .padding(9)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Tokens.surface, in: RoundedRectangle(cornerRadius: Tokens.rCardSm, style: .continuous))
        .task(id: checkIn?.blobId) { await load() }
        .accessibilityElement(children: .combine)
        .accessibilityLabel("\(title) photo")
        .accessibilityValue(checkIn?.at.formatted(date: .long, time: .omitted) ?? "Unavailable")
    }

    @MainActor
    private func load() async {
        image = nil
        loadFailed = false
        guard let checkIn, let vault else {
            loadFailed = true
            return
        }
        do {
            guard let data = try await vault.getBlob(id: checkIn.blobId),
                  !Task.isCancelled,
                  let thumbnail = skinGoalPhotoThumbnail(from: data) else {
                if !Task.isCancelled { loadFailed = true }
                return
            }
            image = thumbnail
        } catch {
            if !Task.isCancelled { loadFailed = true }
        }
    }
}

private struct FaceComparisonPlaceholder: View {
    var body: some View {
        ZStack {
            Tokens.surfaceRaised
            Image(systemName: "photo.badge.exclamationmark")
                .font(.system(size: 22, weight: .semibold))
                .foregroundStyle(Tokens.textMuted2)
        }
        .accessibilityHidden(true)
    }
}

private func skinGoalPhotoThumbnail(from data: Data) -> UIImage? {
    guard let source = CGImageSourceCreateWithData(data as CFData, nil) else {
        return nil
    }
    let options: [CFString: Any] = [
        kCGImageSourceCreateThumbnailFromImageAlways: true,
        kCGImageSourceCreateThumbnailWithTransform: true,
        kCGImageSourceThumbnailMaxPixelSize: 720,
        kCGImageSourceShouldCacheImmediately: true
    ]
    guard let image = CGImageSourceCreateThumbnailAtIndex(
        source,
        0,
        options as CFDictionary
    ) else {
        return nil
    }
    return UIImage(cgImage: image)
}
