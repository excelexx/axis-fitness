import SwiftUI

/// Code-drawn oval and movement cue, in the same fixed 3:4 space as the camera.
struct FaceCaptureGuideOverlay: View {
    let instruction: FaceCaptureInstruction
    let progress: Double
    private let green = Color(red: 0.20, green: 0.84, blue: 0.48)

    var body: some View {
        GeometryReader { geometry in
            let size = CGSize(width: geometry.size.width * 0.64,
                              height: geometry.size.height * 0.78)
            let center = CGPoint(x: geometry.size.width / 2, y: geometry.size.height / 2)
            ZStack {
                Path { path in
                    path.addRect(CGRect(origin: .zero, size: geometry.size))
                    path.addEllipse(in: CGRect(x: center.x - size.width / 2,
                                               y: center.y - size.height / 2,
                                               width: size.width, height: size.height))
                }
                .fill(.black.opacity(0.24), style: FillStyle(eoFill: true))

                Ellipse()
                    .strokeBorder(instruction.isPositioned ? green.opacity(0.65) : .white.opacity(0.65), lineWidth: 2)
                    .frame(width: size.width, height: size.height)

                if let edge = highlightedEdge {
                    FaceOvalArc(startDegrees: edge - 28.8, fraction: 0.16)
                        .stroke(.white, style: StrokeStyle(lineWidth: 5, lineCap: .round))
                        .frame(width: size.width, height: size.height)
                }

                if instruction == .closer || instruction == .back {
                    Image(systemName: instruction == .closer
                          ? "arrow.down.right.and.arrow.up.left" : "arrow.up.left.and.arrow.down.right")
                        .font(.system(size: 24, weight: .semibold))
                        .foregroundStyle(.white)
                        .padding(10)
                        .background(.black.opacity(0.60), in: Circle())
                        .offset(y: size.height / 2 - 26)
                }

                FaceOvalArc(startDegrees: -90, fraction: min(1, max(0, progress)))
                    .stroke(green, style: StrokeStyle(lineWidth: 5, lineCap: .round))
                    .frame(width: size.width, height: size.height)
                    .axisAnimation(.linear(duration: 0.2), value: progress)
            }
            .frame(width: geometry.size.width, height: geometry.size.height)
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    private var highlightedEdge: Double? {
        switch instruction {
        case .moveLeft: return 180
        case .moveRight: return 0
        case .raisePhone: return -90
        case .lowerPhone: return 90
        default: return nil
        }
    }
}

/// Draw arcs in the oval's own coordinates; rotating a trimmed Ellipse would
/// rotate its long axis as well and put the progress outside the target.
private struct FaceOvalArc: Shape {
    var startDegrees: Double
    var fraction: Double
    var animatableData: Double {
        get { fraction }
        set { fraction = newValue }
    }

    func path(in rect: CGRect) -> Path {
        guard fraction > 0 else { return Path() }
        var path = Path()
        let count = max(2, Int(ceil(fraction * 180)))
        for index in 0...count {
            let angle = (startDegrees + 360 * fraction * Double(index) / Double(count)) * .pi / 180
            let point = CGPoint(x: rect.midX + rect.width / 2 * cos(angle),
                                y: rect.midY + rect.height / 2 * sin(angle))
            if index == 0 { path.move(to: point) } else { path.addLine(to: point) }
        }
        return path
    }
}

struct FaceCaptureCoachPanel: View {
    let instruction: FaceCaptureInstruction
    let pose: FaceCapturePose
    var status: String? = nil
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            if dynamicTypeSize.isAccessibilitySize {
                Text("Step \(instruction.step + 1) of 4 · \(["Position", "Distance", "Angle", "Hold"][instruction.step])")
                    .font(AxisFont.text(12, .bold))
                    .foregroundStyle(Tokens.textMuted2)
            } else {
                HStack(spacing: 6) {
                    ForEach(Array(["Position", "Distance", "Angle", "Hold"].enumerated()), id: \.offset) { index, label in
                        HStack(spacing: 3) {
                            if index < instruction.step {
                                Image(systemName: "checkmark").font(.system(size: 9, weight: .bold))
                            }
                            Text(label).font(AxisFont.text(11, index == instruction.step ? .bold : .medium))
                        }
                        .foregroundStyle(index == instruction.step ? Tokens.ink : Tokens.textMuted2)
                        .padding(.vertical, 5)
                        .padding(.horizontal, 7)
                        .background(index == instruction.step ? Tokens.surface : .clear, in: Capsule())
                    }
                }
                .accessibilityHidden(true)
            }

            HStack(alignment: .center, spacing: 14) {
                if !dynamicTypeSize.isAccessibilitySize {
                    FaceTurnExample(instruction: instruction, pose: pose)
                        .frame(width: 70, height: 86)
                        .background(Tokens.surface, in: RoundedRectangle(cornerRadius: 18))
                        .accessibilityHidden(true)
                }
                VStack(alignment: .leading, spacing: 5) {
                    Text(status ?? instruction.title)
                        .font(AxisFont.display(21, .heavy))
                        .foregroundStyle(Tokens.ink)
                    if status == nil {
                        Text(instruction.detail)
                            .font(AxisFont.text(13, .medium))
                            .foregroundStyle(Tokens.textMuted2)
                    }
                }
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .accessibilityElement(children: .combine)
        }
    }
}

/// An example head, separate from the user's face. Features move around a
/// curved head to demonstrate rotation instead of translating the whole head.
private struct FaceTurnExample: View {
    let instruction: FaceCaptureInstruction
    let pose: FaceCapturePose
    @Environment(\.axisAccessibility) private var accessibility

    var body: some View {
        if accessibility.allowsDecorativeMotion, demonstratesTurn {
            TimelineView(.animation(minimumInterval: 1.0 / 30.0)) { timeline in
                let phase = timeline.date.timeIntervalSinceReferenceDate
                    .truncatingRemainder(dividingBy: 2.8) / 2.8
                // Turn, pause, then softly return to repeat the demonstration.
                let amount = phase < 0.55 ? (1 - cos(phase / 0.55 * .pi)) / 2
                    : phase < 0.8 ? 1 : (1 + cos((phase - 0.8) / 0.2 * .pi)) / 2
                drawing(turn: fromTurn + (toTurn - fromTurn) * amount)
            }
        } else {
            drawing(turn: instruction.step < 2 ? 0 : toTurn)
        }
    }

    private var demonstratesTurn: Bool {
        [.turnLeft, .turnRight, .easeLeft, .easeRight, .faceForward].contains(instruction)
    }

    private var fromTurn: Double {
        switch instruction {
        case .easeLeft: return -0.95
        case .easeRight: return 0.95
        case .faceForward: return pose == .right ? 0.6 : -0.6
        default: return 0
        }
    }

    private var toTurn: Double {
        switch instruction {
        case .turnLeft, .easeLeft: return -0.65
        case .turnRight, .easeRight: return 0.65
        case .faceForward: return 0
        default: return pose == .front ? 0 : pose == .left ? -0.65 : 0.65
        }
    }

    private func drawing(turn: Double) -> some View {
        Canvas { context, size in
            let w = size.width, h = size.height
            let shift = CGFloat(turn) * w * 0.14
            let face = CGRect(x: w * 0.22, y: h * 0.13, width: w * 0.56, height: h * 0.60)
            let ink = Tokens.textMuted2
            context.fill(Path(ellipseIn: face), with: .color(ink.opacity(0.13)))
            context.stroke(Path(ellipseIn: face), with: .color(ink.opacity(0.72)), lineWidth: 1.7)
            var shoulders = Path()
            shoulders.move(to: CGPoint(x: w * 0.10, y: h * 0.9))
            shoulders.addQuadCurve(to: CGPoint(x: w * 0.9, y: h * 0.9),
                                   control: CGPoint(x: w * 0.5, y: h * 0.65))
            context.stroke(shoulders, with: .color(ink.opacity(0.55)), lineWidth: 1.7)
            let eyeSpacing = w * (0.11 - abs(CGFloat(turn)) * 0.04)
            for sign in [-1.0, 1.0] {
                let x = w * 0.5 + shift + CGFloat(sign) * eyeSpacing
                context.fill(Path(ellipseIn: CGRect(x: x - 1.8, y: h * 0.35, width: 3.6, height: 3.6)),
                             with: .color(ink))
            }
            var nose = Path()
            nose.move(to: CGPoint(x: w * 0.5 + shift, y: h * 0.40))
            nose.addLine(to: CGPoint(x: w * 0.5 + shift * 1.6, y: h * 0.50))
            nose.addLine(to: CGPoint(x: w * 0.5 + shift - 3, y: h * 0.50))
            context.stroke(nose, with: .color(ink), style: StrokeStyle(lineWidth: 1.5, lineCap: .round))
            var mouth = Path()
            mouth.move(to: CGPoint(x: w * 0.42 + shift, y: h * 0.59))
            mouth.addQuadCurve(to: CGPoint(x: w * 0.58 + shift, y: h * 0.59),
                               control: CGPoint(x: w * 0.5 + shift, y: h * 0.62))
            context.stroke(mouth, with: .color(ink), lineWidth: 1.5)
        }
    }
}
