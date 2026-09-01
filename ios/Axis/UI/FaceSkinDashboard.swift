import Charts
import SwiftUI
import UIKit

struct FacePhotoCollection: Identifiable {
    let target: FaceTarget
    let checkIns: [FaceCheckIn]

    var id: String { target.id }
}

/// The skin readout lives directly on Face instead of behind a second
/// dashboard. Goals and photographs remain Face-owned; the stat history and
/// routine remain Skin-owned. This view is only their presentation boundary.
struct FaceSkinDashboard: View {
    @Binding var panel: FaceDashboardPanel
    let reading: SkinAnalysisResult?
    let latestScanResult: SkinAnalysisResult?
    let profile: SkinProfile?
    let history: [SkinProfile]
    let loaded: Bool
    let loadError: String?
    let photoCollections: [FacePhotoCollection]
    let vault: AccountStore?
    let skinScanEnabled: Bool
    let onSkinScan: () -> Void
    let onSkinDataChanged: () -> Void

    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            if loaded,
               loadError == nil,
               let reading,
               reading.measured {
                NavigationLink {
                    SkinTypeDetailView(
                        reading: reading,
                        profile: profile,
                        onChanged: onSkinDataChanged
                    )
                } label: {
                    if let type = reading.skinType {
                        SkinTypeSummaryCard(type: type)
                    } else {
                        SkinTypeUnavailableSummaryCard()
                    }
                }
                .buttonStyle(.plain)
                .accessibilityHint("Opens the full skin type explanation")
                .accessibilityIdentifier("face.skin-type")
            }

            GlassSegmented(
                options: FaceDashboardPanel.allCases,
                label: \.label,
                selection: $panel,
                accessibilityLabel: "Face dashboard section"
            )
            .accessibilityIdentifier("face.dashboard-tabs")

            switch panel {
            case .photos:
                SkinPhotoComparisonPanel(
                    collections: photoCollections,
                    vault: vault
                )
            case .stats, .plan:
                if !loaded {
                    FaceDashboardInlineLoading()
                } else if let loadError {
                    FaceDashboardInlineError(
                        message: loadError,
                        onRetry: onSkinDataChanged
                    )
                } else if panel == .stats {
                    statsPanel
                } else {
                    planPanel
                }
            }
        }
    }

    @ViewBuilder
    private var statsPanel: some View {
        if let latestScanResult, !latestScanResult.measured {
            Card(style: .tint) {
                VStack(alignment: .leading, spacing: 7) {
                    Text("This scan needs another try")
                        .font(AxisFont.text(14, .bold))
                    Text(latestScanResult.summary)
                        .font(AxisFont.text(12.5, .medium))
                        .foregroundStyle(Tokens.textMuted2)
                    ForEach(latestScanResult.reliability.filter(\.blocking).prefix(2)) { finding in
                        Text(finding.message)
                            .font(AxisFont.text(12, .medium))
                            .foregroundStyle(Tokens.textMuted2)
                    }
                    Button("Try the scan again", action: onSkinScan)
                        .font(AxisFont.text(12.5, .bold))
                        .foregroundStyle(Module.face.accent.deep)
                        .frame(minHeight: 40)
                        .buttonStyle(.plain)
                        .disabled(!skinScanEnabled)
                }
            }
        }

        if let reading, reading.measured {
            let scores = orderedScores(in: reading)
            if scores.isEmpty {
                SkinDashboardEmptyCard(
                    icon: "circle.dotted",
                    title: "No reportable stats",
                    detail: "This scan could not measure a skin stat confidently. Try again in clear, even light."
                )
            } else {
                SectionLabel("Your readings")
                LazyVGrid(columns: statColumns, spacing: 10) {
                    ForEach(scores) { score in
                        NavigationLink {
                            SkinStatDetailView(score: score, history: history)
                        } label: {
                            SkinStatRingCard(score: score)
                        }
                        .buttonStyle(.plain)
                        .accessibilityElement(children: .ignore)
                        .accessibilityLabel(
                            "\(score.label), \(score.severity) out of 100, how sure \(Int((score.confidence * 100).rounded())) percent"
                        )
                        .accessibilityHint("Opens description and history graph")
                        .accessibilityIdentifier("face.stat.\(score.sign.rawValue)")
                    }
                }

                Text("Scores compare your own scans over time; they are not comparisons with other people.")
                    .font(AxisFont.text(11.5, .medium))
                    .foregroundStyle(Tokens.textFaint)
                    .fixedSize(horizontal: false, vertical: true)
            }

            if !reading.referrals.isEmpty {
                SectionLabel("Worth an opinion")
                ForEach(reading.referrals) { referral in
                    Card(style: .tint) {
                        VStack(alignment: .leading, spacing: 4) {
                            Text(referral.headline)
                                .font(AxisFont.text(13.5, .bold))
                            Text(referral.body)
                                .font(AxisFont.text(12.5, .medium))
                                .foregroundStyle(Tokens.textMuted2)
                        }
                    }
                }
            }

            RoutineDetailsDisclosure(title: "About these readings") {
                ForEach(SkinSafety.standingNotes, id: \.self) { note in
                    Text(note)
                        .font(AxisFont.text(12, .medium))
                        .foregroundStyle(Tokens.textMuted2)
                }
            }
        } else {
            SkinDashboardEmptyCard(
                icon: "circle.dotted",
                title: "No skin stats yet",
                detail: "Take a three-angle skin scan to see your type, readings, and plan.",
                actionTitle: "New skin scan",
                actionEnabled: skinScanEnabled,
                action: onSkinScan
            )
        }
    }

    @ViewBuilder
    private var planPanel: some View {
        if let routine = reading?.routine {
            if routine.barrierFirst {
                Notice(
                    text: "Repair comes first for this reading, so stronger actives are on hold until your next scan."
                )
            }

            RoutinePeriodSection(title: "Morning", steps: routine.morning)
            RoutinePeriodSection(title: "Evening", steps: routine.evening)

            if routine.weekVaries {
                RoutineDetailsDisclosure(title: "Weekly schedule") {
                    ForEach(routine.week) { night in
                        HStack(alignment: .top, spacing: 10) {
                            Text(night.night)
                                .font(AxisFont.text(12, .bold))
                                .foregroundStyle(Module.face.accent.deep)
                                .frame(width: 32, alignment: .leading)
                            Text(night.note)
                                .font(AxisFont.text(12.5, .medium))
                                .foregroundStyle(Tokens.textMuted2)
                        }
                    }
                }
            }

            if !routine.ramp.isEmpty {
                RoutineDetailsDisclosure(title: "Introducing products") {
                    ForEach(routine.ramp) { week in
                        VStack(alignment: .leading, spacing: 3) {
                            Text("Week \(week.week)")
                                .font(AxisFont.text(12, .bold))
                                .foregroundStyle(Module.face.accent.deep)
                            Text(week.instruction)
                                .font(AxisFont.text(12.5, .semibold))
                            Text(week.watchFor)
                                .font(AxisFont.text(12, .medium))
                                .foregroundStyle(Tokens.textMuted2)
                        }
                    }
                }
            }

            if !routine.shopping.isEmpty {
                RoutineDetailsDisclosure(title: "Product notes") {
                    ForEach(routine.shopping) { item in
                        VStack(alignment: .leading, spacing: 3) {
                            HStack(alignment: .firstTextBaseline) {
                                Text(item.ingredient.name)
                                    .font(AxisFont.text(13, .bold))
                                Spacer(minLength: 8)
                                Text(item.phase.label.uppercased())
                                    .font(AxisFont.text(10, .bold))
                                    .tracking(0.5)
                                    .foregroundStyle(Module.face.accent.deep)
                            }
                            Text(item.look)
                                .font(AxisFont.text(12.5, .semibold))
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
            }

            if !routine.cautions.isEmpty || !routine.omitted.isEmpty {
                RoutineDetailsDisclosure(title: "Before you start") {
                    ForEach(routine.cautions, id: \.self) { caution in
                        Text(caution)
                            .font(AxisFont.text(12.5, .medium))
                            .foregroundStyle(Tokens.textMuted2)
                    }
                    ForEach(routine.omitted.prefix(6)) { omission in
                        Text("\(omission.ingredient.name) was left out — \(omission.reason)")
                            .font(AxisFont.text(12.5, .medium))
                            .foregroundStyle(Tokens.textMuted2)
                    }
                }
            }

            Text(SkinSafety.routineNote)
                .font(AxisFont.text(11.5, .medium))
                .foregroundStyle(Tokens.textFaint)
                .fixedSize(horizontal: false, vertical: true)
        } else {
            SkinDashboardEmptyCard(
                icon: "list.number",
                title: "Your plan starts with a scan",
                detail: "Axis will build a short morning and evening routine from a usable skin reading.",
                actionTitle: "New skin scan",
                actionEnabled: skinScanEnabled,
                action: onSkinScan
            )
        }
    }

    private var statColumns: [GridItem] {
        Array(
            repeating: GridItem(.flexible(), spacing: 10),
            count: dynamicTypeSize.isAccessibilitySize ? 1 : 2
        )
    }

    private func orderedScores(in reading: SkinAnalysisResult) -> [SkinSignScore] {
        let scores = Dictionary(uniqueKeysWithValues: reading.reportableSigns.map { ($0.sign, $0) })
        return SkinSign.allCases.compactMap { scores[$0] }
    }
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

private struct SkinDashboardEmptyCard: View {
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

private struct SkinTypeSummaryCard: View {
    let type: SkinTypeResult

    var body: some View {
        HStack(spacing: 14) {
            Text(type.code)
                .font(AxisFont.display(28, .heavy))
                .tracking(1.2)
                .foregroundStyle(Module.face.accent.deep)
                .frame(minWidth: 82, alignment: .leading)

            VStack(alignment: .leading, spacing: 3) {
                Text("YOUR SKIN TYPE")
                    .font(AxisFont.text(10.5, .bold))
                    .tracking(0.65)
                    .foregroundStyle(Tokens.textMuted)
                Text(type.name ?? "Partial reading")
                    .font(AxisFont.text(15, .bold))
                    .foregroundStyle(Tokens.ink)
                    .lineLimit(2)
                Text("How sure · \(Int((type.primaryConfidence * 100).rounded()))%")
                    .font(AxisFont.text(11.5, .medium))
                    .foregroundStyle(Tokens.textMuted2)
            }
            Spacer(minLength: 4)
            Image(systemName: "chevron.right")
                .font(.system(size: 12, weight: .bold))
                .foregroundStyle(Module.face.accent.deep)
                .accessibilityHidden(true)
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Module.face.accent.tint, in: RoundedRectangle(cornerRadius: Tokens.rCardSm, style: .continuous))
        .accessibilityElement(children: .combine)
        .accessibilityLabel("Skin type \(type.code), \(type.name ?? "partial reading")")
        .accessibilityValue("How sure \(Int((type.primaryConfidence * 100).rounded())) percent")
    }
}

private struct SkinTypeUnavailableSummaryCard: View {
    var body: some View {
        HStack(spacing: 14) {
            Image(systemName: "face.smiling")
                .font(.system(size: 22, weight: .semibold))
                .foregroundStyle(Module.face.accent.deep)
                .frame(width: 58, height: 58)
                .background(.white.opacity(0.72), in: Circle())
                .accessibilityHidden(true)

            VStack(alignment: .leading, spacing: 3) {
                Text("YOUR SKIN TYPE")
                    .font(AxisFont.text(10.5, .bold))
                    .tracking(0.65)
                    .foregroundStyle(Tokens.textMuted)
                Text("Needs another clear scan")
                    .font(AxisFont.text(15, .bold))
                    .foregroundStyle(Tokens.ink)
                Text("Your measured stats are still shown below")
                    .font(AxisFont.text(11.5, .medium))
                    .foregroundStyle(Tokens.textMuted2)
            }
            Spacer(minLength: 4)
            Image(systemName: "chevron.right")
                .font(.system(size: 12, weight: .bold))
                .foregroundStyle(Module.face.accent.deep)
                .accessibilityHidden(true)
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Module.face.accent.tint, in: RoundedRectangle(cornerRadius: Tokens.rCardSm, style: .continuous))
        .accessibilityElement(children: .combine)
        .accessibilityLabel("Skin type needs another clear scan")
    }
}

private struct SkinStatRingCard: View {
    let score: SkinSignScore
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
        content
            .padding(14)
            .frame(maxWidth: .infinity, alignment: .leading)
            .modifier(SquareStatCard(enabled: !dynamicTypeSize.isAccessibilitySize))
            .background(Tokens.surface, in: RoundedRectangle(cornerRadius: Tokens.rCardSm, style: .continuous))
            .contentShape(RoundedRectangle(cornerRadius: Tokens.rCardSm, style: .continuous))
    }

    private var content: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 10) {
                ZStack {
                    Circle()
                        .stroke(Tokens.surfaceRaised, lineWidth: 8)
                    Circle()
                        .trim(from: 0, to: SkinDashboardHistory.ringFraction(score.severity))
                        .stroke(
                            Module.face.accent.accent,
                            style: StrokeStyle(lineWidth: 8, lineCap: .round)
                        )
                        .rotationEffect(.degrees(-90))
                }
                .frame(width: 58, height: 58)
                .accessibilityHidden(true)

                Text("\(score.severity)")
                    .font(AxisFont.display(24, .heavy))
                    .foregroundStyle(Tokens.ink)
            }

            Spacer(minLength: 0)
            Text(score.label)
                .font(AxisFont.text(13.5, .bold))
                .foregroundStyle(Tokens.ink)
                .lineLimit(2)
                .fixedSize(horizontal: false, vertical: true)
            Text("How sure · \(Int((score.confidence * 100).rounded()))%")
                .font(AxisFont.text(10.5, .medium))
                .foregroundStyle(Tokens.textMuted2)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
    }
}

private struct SquareStatCard: ViewModifier {
    let enabled: Bool

    @ViewBuilder
    func body(content: Content) -> some View {
        if enabled {
            content.aspectRatio(1, contentMode: .fit)
        } else {
            content.frame(minHeight: 130)
        }
    }
}

private struct RoutinePeriodSection: View {
    let title: String
    let steps: [SkinRoutineStep]

    var body: some View {
        VStack(alignment: .leading, spacing: 9) {
            SectionLabel(title)
            ForEach(Array(steps.enumerated()), id: \.element.id) { index, step in
                SkinRoutineStepDisclosure(
                    period: title.lowercased(),
                    index: index + 1,
                    step: step
                )
            }
        }
    }
}

private struct SkinRoutineStepDisclosure: View {
    let period: String
    let index: Int
    let step: SkinRoutineStep
    @State private var expanded = false

    var body: some View {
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
                Text("\(index)")
                    .font(AxisFont.text(12, .bold))
                    .foregroundStyle(Module.face.accent.deep)
                    .frame(width: 28, height: 28)
                    .background(Module.face.accent.tint, in: Circle())
                Text(step.ingredient.name)
                    .font(AxisFont.text(14, .bold))
                    .foregroundStyle(Tokens.ink)
                Spacer(minLength: 6)
            }
        }
        .tint(Module.face.accent.deep)
        .padding(14)
        .background(Tokens.surface, in: RoundedRectangle(cornerRadius: Tokens.rCardSm, style: .continuous))
        .accessibilityIdentifier("face.plan.\(period).step.\(step.id).\(index)")
    }
}

private struct RoutineDetailsDisclosure<Content: View>: View {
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
                    Text(score.band.label.capitalized)
                        .font(AxisFont.text(12.5, .bold))
                        .foregroundStyle(Module.face.accent.deep)
                    Text("How sure · \(Int((score.confidence * 100).rounded()))%")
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
        .module(.face)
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
                .stroke(Module.face.accent.accent, style: StrokeStyle(lineWidth: 10, lineCap: .round))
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
                ScreenTitle(type.name ?? "Partial reading")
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
                    Text(axis.abstained ? "—" : "\(Int((axis.confidence * 100).rounded()))%")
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

private struct SkinPhotoComparisonPanel: View {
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
                    title: "No Face photos yet",
                    detail: "Set a goal and save two check-ins. They will stay in that goal and become available here."
                )
            } else {
                SectionLabel("Goal")
                comparisonMenu(
                    title: selectedCollection?.target.label ?? "Choose a goal",
                    accessibilityLabel: "Photo comparison goal"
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
                  let thumbnail = faceDashboardThumbnail(from: data) else {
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
