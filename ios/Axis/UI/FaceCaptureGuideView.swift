import SwiftUI

/// Code-drawn oval and movement cue, in the same fixed 3:4 space as the camera.
struct FaceCaptureGuideOverlay: View {
    let instruction: FaceCaptureInstruction
    let progress: Double
    var pose: FaceCapturePose = .front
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
                    .strokeBorder(instruction == .ready ? green.opacity(0.65) : .white.opacity(0.40), lineWidth: 2)
                    .frame(width: size.width, height: size.height)

                // A head-shaped outline is a framing target, never a direction
                // arrow. Fade it once centering is done so it does not ask a
                // quarter-turned face to match a frontal silhouette.
                if ![.closer, .back, .raisePhone, .lowerPhone].contains(instruction) {
                    FaceCaptureHeadOutline()
                        .stroke(.white.opacity(instruction.step < 2 ? 0.75 : 0.22),
                                style: StrokeStyle(lineWidth: 2, lineCap: .round, lineJoin: .round))
                        .frame(width: size.width * 0.86, height: size.height * 0.92)
                }

                if instruction.step < 3 {
                    FaceMotionExample(instruction: instruction, pose: pose)
                        .frame(width: size.width * 0.94, height: size.height * 0.95)
                        .opacity(0.85)
                }

                VStack {
                    Spacer()
                    Label(instruction.movementLabel, systemImage: instruction.movementSymbol)
                        .font(.system(size: 12, weight: .bold))
                        .foregroundStyle(.white)
                        .padding(.horizontal, 12)
                        .padding(.vertical, 8)
                        .background(.black.opacity(0.72), in: Capsule())
                        .padding(.bottom, 8)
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

}

private extension FaceCaptureInstruction {
    var movementLabel: String {
        switch self {
        case .moveLeft: return "SLIDE FACE LEFT"
        case .moveRight: return "SLIDE FACE RIGHT"
        case .raisePhone: return "MOVE PHONE UP"
        case .lowerPhone: return "MOVE PHONE DOWN"
        case .closer: return "PHONE CLOSER"
        case .back: return "PHONE FARTHER AWAY"
        case .turnLeft: return "TURN HEAD LEFT"
        case .turnRight: return "TURN HEAD RIGHT"
        case .easeLeft, .easeRight: return "TURN BACK TOWARD CAMERA"
        case .faceForward: return "FACE THE CAMERA"
        case .levelHead: return "LEVEL YOUR HEAD"
        case .lighting: return "EVEN LIGHT ON BOTH CHEEKS"
        case .holdStill, .focusing, .ready: return "HOLD STILL · RING = CAPTURE"
        case .findFace, .oneFace: return "FACE INSIDE THE OUTLINE"
        }
    }

    var movementSymbol: String {
        switch self {
        case .moveLeft: return "arrow.left"
        case .moveRight: return "arrow.right"
        case .raisePhone: return "arrow.up"
        case .lowerPhone: return "arrow.down"
        case .closer, .back: return "iphone"
        case .turnLeft, .easeRight: return "arrow.uturn.left"
        case .turnRight, .easeLeft: return "arrow.uturn.right"
        case .faceForward, .levelHead: return "arrow.trianglehead.2.clockwise.rotate.90"
        case .lighting: return "sun.max"
        case .holdStill, .focusing, .ready: return "camera"
        case .findFace, .oneFace: return "person.crop.rectangle"
        }
    }
}

/// Forehead, temples, cheeks and chin give the target a recognizable face shape.
private struct FaceCaptureHeadOutline: Shape {
    func path(in rect: CGRect) -> Path {
        func p(_ x: CGFloat, _ y: CGFloat) -> CGPoint {
            CGPoint(x: rect.minX + x * rect.width, y: rect.minY + y * rect.height)
        }
        var path = Path()
        path.move(to: p(0.5, 0.03))
        path.addCurve(to: p(0.91, 0.36), control1: p(0.83, 0.03), control2: p(0.92, 0.16))
        path.addCurve(to: p(0.84, 0.72), control1: p(0.98, 0.48), control2: p(0.88, 0.63))
        path.addCurve(to: p(0.5, 0.97), control1: p(0.78, 0.87), control2: p(0.64, 0.97))
        path.addCurve(to: p(0.16, 0.72), control1: p(0.36, 0.97), control2: p(0.22, 0.87))
        path.addCurve(to: p(0.09, 0.36), control1: p(0.12, 0.63), control2: p(0.02, 0.48))
        path.addCurve(to: p(0.5, 0.03), control1: p(0.08, 0.16), control2: p(0.17, 0.03))
        path.closeSubpath()
        return path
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
    var setupMessage: String? = nil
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

            Text(setupMessage ?? "Face outline = position · green ring = capture progress")
                .font(AxisFont.text(11, .medium))
                .foregroundStyle(Tokens.textMuted2)
                .fixedSize(horizontal: false, vertical: true)
        }
    }
}

/// A translucent demonstration over the preview. The target stays fixed;
/// translation moves the whole example, yaw moves only the face features,
/// and distance/height corrections move a phone beside a stationary profile.
private struct FaceMotionExample: View {
    let instruction: FaceCaptureInstruction
    let pose: FaceCapturePose
    @Environment(\.axisAccessibility) private var accessibility

    var body: some View {
        if accessibility.allowsDecorativeMotion, instruction != .findFace, instruction != .oneFace {
            TimelineView(.animation(minimumInterval: 1.0 / 24.0)) { timeline in
                let phase = timeline.date.timeIntervalSinceReferenceDate
                    .truncatingRemainder(dividingBy: 3.2) / 3.2
                // Demonstrate the correction, pause at the target, then fade
                // before resetting; the reset must not look like an instruction.
                let amount = min(1, phase / 0.65)
                let eased = (1 - cos(amount * .pi)) / 2
                drawing(amount: eased).opacity(phase > 0.88 ? (1 - phase) / 0.12 : 1)
            }
        } else {
            drawing(amount: 1)
        }
    }

    private var movesPhone: Bool {
        [.closer, .back, .raisePhone, .lowerPhone].contains(instruction)
    }

    private func drawing(amount: Double) -> some View {
        Canvas { context, size in
            if movesPhone { drawPhone(in: &context, size: size, amount: amount) }
            else { drawHead(in: &context, size: size, amount: amount) }
        }
    }

    private func arrow(in context: inout GraphicsContext, from: CGPoint, to: CGPoint, curved: Bool = false) {
        var path = Path()
        path.move(to: from)
        if curved {
            path.addQuadCurve(to: to, control: CGPoint(x: (from.x + to.x) / 2, y: from.y + 28))
        } else { path.addLine(to: to) }
        let angle = curved ? atan2(-28, (to.x - from.x) / 2) : atan2(to.y - from.y, to.x - from.x)
        for offset in [-0.55, 0.55] {
            path.move(to: to)
            path.addLine(to: CGPoint(x: to.x - 11 * cos(angle + offset), y: to.y - 11 * sin(angle + offset)))
        }
        context.stroke(path, with: .color(.white), style: StrokeStyle(lineWidth: 3, lineCap: .round, lineJoin: .round))
    }

    private func drawHead(in context: inout GraphicsContext, size: CGSize, amount: Double) {
        let w = size.width, h = size.height
        let translating = instruction == .moveLeft || instruction == .moveRight
        let direction = instruction == .moveLeft ? -1.0 : 1.0
        let displacement = translating ? -direction * w * 0.18 * (1 - amount) : 0
        var head = context
        head.translateBy(x: displacement, y: 0)

        var shoulders = Path()
        shoulders.move(to: CGPoint(x: w * 0.06, y: h * 1.03))
        shoulders.addQuadCurve(to: CGPoint(x: w * 0.94, y: h * 1.03),
                               control: CGPoint(x: w * 0.5, y: h * 0.92))
        head.stroke(shoulders, with: .color(.white.opacity(0.75)), lineWidth: 2)

        let from: Double
        let to: Double
        switch instruction {
        case .turnLeft: (from, to) = (0, -0.85)
        case .turnRight: (from, to) = (0, 0.85)
        case .easeLeft: (from, to) = (-1.1, -0.65)
        case .easeRight: (from, to) = (1.1, 0.65)
        case .faceForward: (from, to) = (pose == .right ? 0.7 : -0.7, 0)
        default: (from, to) = (0, 0)
        }
        let turn = from + (to - from) * amount
        let shift = turn * w * 0.20
        if instruction == .levelHead {
            head.translateBy(x: w / 2, y: h * 0.4)
            head.rotate(by: .degrees(18 * (1 - amount)))
            head.translateBy(x: -w / 2, y: -h * 0.4)
        }
        let face = CGRect(x: w * 0.04, y: h * 0.015, width: w * 0.92, height: h * 0.97)
        head.stroke(FaceCaptureHeadOutline().path(in: face), with: .color(.white), lineWidth: 2.5)
        let eyeSpacing = w * (0.12 - abs(turn) * 0.065)
        for sign in [-1.0, 1.0] {
            let eyeX = w * 0.5 + shift + sign * eyeSpacing
            var eye = Path()
            eye.move(to: CGPoint(x: eyeX - w * 0.035, y: h * 0.34))
            eye.addQuadCurve(to: CGPoint(x: eyeX + w * 0.035, y: h * 0.34),
                             control: CGPoint(x: eyeX, y: h * 0.32))
            head.stroke(eye, with: .color(.white), style: StrokeStyle(lineWidth: 2.5, lineCap: .round))
        }
        var nose = Path()
        nose.move(to: CGPoint(x: w * 0.5 + shift, y: h * 0.39))
        nose.addLine(to: CGPoint(x: w * 0.5 + shift * 1.6, y: h * 0.49))
        nose.addLine(to: CGPoint(x: w * 0.5 + shift - 5, y: h * 0.50))
        head.stroke(nose, with: .color(.white), style: StrokeStyle(lineWidth: 3, lineCap: .round, lineJoin: .round))
        var mouth = Path()
        mouth.move(to: CGPoint(x: w * 0.41 + shift, y: h * 0.59))
        mouth.addQuadCurve(to: CGPoint(x: w * 0.59 + shift, y: h * 0.59),
                           control: CGPoint(x: w * 0.5 + shift, y: h * 0.61))
        head.stroke(mouth, with: .color(.white), lineWidth: 2)

        if translating {
            arrow(in: &context,
                  from: CGPoint(x: w * (direction < 0 ? 0.70 : 0.30), y: h * 0.82),
                  to: CGPoint(x: w * (direction < 0 ? 0.30 : 0.70), y: h * 0.82))
        } else if from != to {
            let left = to < from
            arrow(in: &context, from: CGPoint(x: w * (left ? 0.84 : 0.16), y: h * 0.75),
                  to: CGPoint(x: w * (left ? 0.16 : 0.84), y: h * 0.75), curved: true)
        }
    }

    private func drawPhone(in context: inout GraphicsContext, size: CGSize, amount: Double) {
        let w = size.width, h = size.height
        // Side profile facing the phone, with the nose making that direction
        // explicit. This head never moves during a phone correction.
        func p(_ x: CGFloat, _ y: CGFloat) -> CGPoint { CGPoint(x: x * w, y: y * h) }
        var profile = Path()
        profile.move(to: p(0.17, 0.72))
        profile.addCurve(to: p(0.36, 0.24), control1: p(0.05, 0.35), control2: p(0.20, 0.18))
        profile.addQuadCurve(to: p(0.41, 0.40), control: p(0.43, 0.27))
        profile.addLine(to: p(0.48, 0.46))
        profile.addLine(to: p(0.41, 0.49))
        profile.addQuadCurve(to: p(0.35, 0.65), control: p(0.44, 0.63))
        profile.addLine(to: p(0.35, 0.74))
        context.stroke(profile, with: .color(.white), style: StrokeStyle(lineWidth: 2.5, lineCap: .round, lineJoin: .round))
        context.fill(Path(ellipseIn: CGRect(x: w * 0.35, y: h * 0.36, width: 4, height: 4)), with: .color(.white))

        let vertical = instruction == .raisePhone || instruction == .lowerPhone
        let startX = instruction == .closer ? 0.85 : 0.64
        let endX = instruction == .closer ? 0.64 : 0.85
        let startY = instruction == .raisePhone ? 0.62 : 0.28
        let phoneX = vertical ? w * 0.77 : w * (startX + (endX - startX) * amount)
        let phoneY = vertical ? h * (startY + (0.45 - startY) * amount) : h * 0.45
        let phone = CGRect(x: phoneX - w * 0.06, y: phoneY - h * 0.14, width: w * 0.12, height: h * 0.28)
        context.stroke(Path(roundedRect: phone, cornerRadius: 5), with: .color(.white), lineWidth: 3)
        context.fill(Path(ellipseIn: CGRect(x: phoneX - 2, y: phone.minY + 7, width: 4, height: 4)), with: .color(.white))
        if vertical {
            let up = instruction == .raisePhone
            arrow(in: &context, from: p(0.96, up ? 0.62 : 0.28), to: p(0.96, 0.45))
        } else {
            arrow(in: &context, from: p(startX, 0.68), to: p(endX, 0.68))
        }
    }
}
