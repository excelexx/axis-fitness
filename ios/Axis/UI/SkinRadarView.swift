import Charts
import SwiftUI

struct SkinRadarCard: View {
    let profile: SkinProfile
    let scores: [SkinSignScore]
    let history: [SkinProfile]
    let routine: SkinRoutine?
    let onRoutine: (String?) -> Void
    @State private var comparesBaseline = false
    @Environment(\.dynamicTypeSize) private var typeSize

    private var baseline: SkinProfile? {
        history.filter { $0.measuredAt < profile.measuredAt }.min { $0.measuredAt < $1.measuredAt }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            VStack(alignment: .leading, spacing: 5) {
                Text("Your skin at a glance").font(AxisFont.display(23, .heavy))
                Text("Higher is better · Photo-based scores / 100")
                    .font(AxisFont.text(12, .medium)).foregroundStyle(Tokens.textMuted2)
                Text(profile.measuredAt.formatted(date: .abbreviated, time: .omitted))
                    .font(AxisFont.text(11, .medium)).foregroundStyle(Tokens.textMuted2)
            }
            if typeSize.isAccessibilitySize {
                ForEach(SkinOverviewAxis.allCases) { axis in
                    NavigationLink { detail(axis) } label: {
                        VStack(alignment: .leading, spacing: 5) {
                            Text(axis.label)
                            Text(axis.value(in: profile).map { "\($0) / 100" } ?? "Unavailable")
                                .foregroundStyle(Tokens.textMuted2)
                        }.font(AxisFont.text(15, .semibold)).padding(.vertical, 8)
                    }.buttonStyle(.plain)
                }
            } else {
                GeometryReader { geometry in
                    let size = geometry.size
                    let center = CGPoint(x: size.width / 2, y: size.height / 2)
                    let radius = min(size.width * 0.24, size.height * 0.29)
                    ZStack {
                        radar(center: center, radius: radius)
                        ForEach(Array(SkinOverviewAxis.allCases.enumerated()), id: \.element.id) { index, axis in
                            let point = location(index, fraction: 1, center: center, radius: radius + 43)
                            NavigationLink { detail(axis) } label: {
                                VStack(spacing: 3) {
                                    Text(axis.label).font(AxisFont.text(11.5, .semibold))
                                        .foregroundStyle(Tokens.textMuted2)
                                    Text(axis.value(in: profile).map(String.init) ?? "—")
                                        .font(AxisFont.text(17, .bold)).monospacedDigit()
                                        .foregroundStyle(Tokens.ink)
                                }.frame(width: 90, height: 48)
                                    .contentShape(Rectangle())
                            }
                            .buttonStyle(.plain)
                            .position(x: min(size.width - 45, max(45, point.x)), y: point.y)
                            .accessibilityLabel("\(axis.label), \(axis.value(in: profile).map { "\($0) out of 100" } ?? "unavailable"). View history and explanation")
                            .accessibilityIdentifier("skin.radar.\(axis.id)")
                        }
                    }
                }
                .frame(height: 292)
            }
            if let baseline {
                Button { comparesBaseline.toggle() } label: {
                    Label(comparesBaseline ? "Hide baseline" : "Compare baseline", systemImage: comparesBaseline ? "checkmark.circle.fill" : "circle")
                        .font(AxisFont.text(12, .bold)).frame(minHeight: 44)
                }.buttonStyle(.plain).foregroundStyle(Module.face.accent.deep)
                    .accessibilityValue(comparesBaseline ? "On" : "Off")
                if comparesBaseline {
                    Text("Dashed outline · \(baseline.measuredAt.formatted(date: .abbreviated, time: .omitted))\(typeSize.isAccessibilitySize ? ". Open a reading to compare its history." : "")")
                        .font(AxisFont.text(11, .medium)).foregroundStyle(Tokens.textMuted2)
                }
            }
            Text("Tap a label to explore. Gaps mean unavailable, not zero. These scores are not percentages of skin health.")
                .font(AxisFont.text(11, .medium)).foregroundStyle(Tokens.textMuted2)
        }
        .padding(18).frame(maxWidth: .infinity, alignment: .leading)
        .background(Tokens.surface, in: RoundedRectangle(cornerRadius: 24))
        .accessibilityIdentifier("skin.radar")
    }

    private func detail(_ axis: SkinOverviewAxis) -> some View {
        SkinOverviewDetailView(axis: axis, profile: profile, scores: scores, history: history,
                               routine: routine, onRoutine: onRoutine)
    }

    private func location(_ index: Int, fraction: Double, center: CGPoint, radius: Double) -> CGPoint {
        let angle = Double(index) * 2 * .pi / 5 - .pi / 2
        return CGPoint(x: center.x + cos(angle) * radius * fraction,
                       y: center.y + sin(angle) * radius * fraction)
    }

    private func polygon(_ values: [Int?], center: CGPoint, radius: Double) -> Path {
        Path { path in
            for index in 0..<5 {
                let next = (index + 1) % 5
                guard let value = values[index], let following = values[next] else { continue }
                path.move(to: location(index, fraction: Double(value) / 100, center: center, radius: radius))
                path.addLine(to: location(next, fraction: Double(following) / 100, center: center, radius: radius))
            }
        }
    }

    private func radar(center: CGPoint, radius: Double) -> some View {
        let values = SkinOverviewAxis.allCases.map { $0.value(in: profile) }
        return ZStack {
            ForEach([25, 50, 75, 100], id: \.self) { level in
                polygon(Array(repeating: Optional(level), count: 5), center: center, radius: radius)
                    .stroke(Tokens.textMuted.opacity(0.23), lineWidth: 1)
            }
            Path { path in
                for index in 0..<5 {
                    path.move(to: center)
                    path.addLine(to: location(index, fraction: 1, center: center, radius: radius))
                }
            }.stroke(Tokens.textMuted.opacity(0.18), lineWidth: 1)
            if comparesBaseline, let baseline {
                polygon(SkinOverviewAxis.allCases.map { $0.value(in: baseline) }, center: center, radius: radius)
                    .stroke(Tokens.textMuted2, style: StrokeStyle(lineWidth: 1.5, dash: [4, 4]))
            }
            if values.allSatisfy({ $0 != nil }) {
                Path { path in
                    path.addLines(values.enumerated().map { index, value in
                        location(index, fraction: Double(value ?? 0) / 100, center: center, radius: radius)
                    })
                    path.closeSubpath()
                }.fill(Module.face.accent.accent.opacity(0.16))
            }
            polygon(values, center: center, radius: radius)
                .stroke(Module.face.accent.deep, style: StrokeStyle(lineWidth: 2.5, lineCap: .round))
            ForEach(0..<5, id: \.self) { index in
                if let value = values[index] {
                    Circle().fill(Module.face.accent.deep).frame(width: 7, height: 7)
                        .position(location(index, fraction: Double(value) / 100, center: center, radius: radius))
                }
            }
        }.accessibilityHidden(true).allowsHitTesting(false)
    }
}

struct SkinOverviewDetailView: View {
    let axis: SkinOverviewAxis
    let profile: SkinProfile
    let scores: [SkinSignScore]
    let history: [SkinProfile]
    let routine: SkinRoutine?
    let onRoutine: (String?) -> Void
    @State private var range: SkinTrendRange = .weeks

    var body: some View {
        Screen {
            Overline("Key reading", tint: Module.face.accent.deep)
            ScreenTitle(axis.label)
            Text(axis.value(in: profile).map { "\($0) / 100" } ?? "Unavailable")
                .font(AxisFont.display(38, .heavy))
            Text("Higher means fewer visible concerns.").font(AxisFont.text(13, .semibold))
            if axis.value(in: profile) != nil, let confidence = axis.confidence(in: scores) {
                Text("How sure · \(Int((confidence * 100).rounded()))% estimated support from the source readings")
                    .font(AxisFont.text(11, .medium)).foregroundStyle(Tokens.textMuted2)
            }
            SkinReadingHistoryChart(title: axis.label, points: axis.points(in: history, range: range),
                                    range: $range, higherIsBetter: true)
            Card {
                VStack(alignment: .leading, spacing: 8) {
                    Text("How this score works").font(AxisFont.text(15, .bold))
                    Text(axis.explanation).font(AxisFont.text(13, .medium))
                    Text("A display score, not a clinical measure or a comparison with other people. Capture conditions can change the result.")
                        .font(AxisFont.text(12, .medium)).foregroundStyle(Tokens.textMuted2)
                }
            }
            SectionLabel("Original readings")
            Text("Original concern scores run the other way: lower means less of that concern.")
                .font(AxisFont.text(12, .medium)).foregroundStyle(Tokens.textMuted2)
            if axis == .smoothness, axis.value(in: profile) != nil {
                Text("Surface roughness · \(100 - (axis.value(in: profile) ?? 100)) / 100")
                    .font(AxisFont.text(14, .semibold))
                Text("The related readings below help explain texture, but are not the smoothness score itself.")
                    .font(AxisFont.text(12, .medium)).foregroundStyle(Tokens.textMuted2)
            }
            ForEach(axis.sourceSigns, id: \.rawValue) { sign in
                if let source = scores.first(where: { $0.sign == sign }), profile.wasReportable(sign),
                   let value = profile.severities[sign.rawValue] {
                    let saved = SkinSignScore(sign: sign, severity: value, band: .of(severity: value),
                                              confidence: source.confidence, detail: source.detail, drivers: source.drivers)
                    NavigationLink {
                        SkinStatDetailView(score: saved, history: history, routine: routine,
                                           onViewPlan: { onRoutine($0) })
                    } label: { SkinStatCompactRow(score: saved, change: "Original concern score") }.buttonStyle(.plain)
                } else {
                    Text("\(sign.label) · Unavailable in this scan")
                        .font(AxisFont.text(13, .medium)).foregroundStyle(Tokens.textMuted2)
                }
            }
        }.navigationTitle(axis.label).navigationBarTitleDisplayMode(.inline)
            .toolbar(.visible, for: .navigationBar).module(.face)
    }
}

struct SkinReadingHistoryChart: View {
    let title: String
    let points: [SkinTrendPoint]
    @Binding var range: SkinTrendRange
    var higherIsBetter = false

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            GlassSegmented(options: SkinTrendRange.allCases, label: \.label,
                           selection: $range, accessibilityLabel: "History range")
            if points.isEmpty {
                Text("No supported readings in this range yet.")
                    .font(AxisFont.text(13, .medium)).foregroundStyle(Tokens.textMuted2)
                    .frame(maxWidth: .infinity, minHeight: 160)
            } else {
                Chart(points) { point in
                    LineMark(x: .value("Date", point.date), y: .value(title, point.value))
                        .foregroundStyle(Module.face.accent.deep)
                    PointMark(x: .value("Date", point.date), y: .value(title, point.value))
                        .foregroundStyle(Module.face.accent.deep).symbolSize(35)
                }
                .chartYScale(domain: 0...100)
                .chartYAxis { AxisMarks(position: .leading, values: [0, 25, 50, 75, 100]) }
                .frame(height: 210)
                .accessibilityElement(children: .ignore)
                .accessibilityLabel("\(title) history. \(higherIsBetter ? "Higher is better" : "Lower means less of this concern")")
                .accessibilityValue(points.map { "\($0.date.formatted(date: .abbreviated, time: .omitted)): \($0.value)" }.joined(separator: "; "))
            }
            Text("\(higherIsBetter ? "Higher is better." : "Lower means less of this concern.") Each dot is a saved scan, not a daily estimate. \(points.count == 1 ? "This is your starting point." : "Small changes can come from capture conditions.")")
                .font(AxisFont.text(11.5, .medium)).foregroundStyle(Tokens.textMuted2)
        }
    }
}
