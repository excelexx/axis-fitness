import SwiftUI
import UIKit

/// Owns scans across capture dismissal, navigation, and repeat scans.
@MainActor
final class SkinAnalysisCoordinator: ObservableObject {
    enum Phase: Equatable {
        case idle
        case running(SkinAnalysisProgress)
        case completed(message: String)
        case needsRetake(message: String)
        case failed(message: String)

        var isRunning: Bool {
            if case .running = self { return true }
            return false
        }
        var isVisible: Bool { self != .idle }
    }

    typealias ProgressHandler = @Sendable (SkinAnalysisProgress) async -> Void
    typealias Analyzer = @Sendable (
        [(pose: String, image: UIImage)], AccountStore, ProgressHandler
    ) async throws -> SkinAnalysisResult

    @Published private(set) var phase: Phase = .idle
    /// One revision per scan, as soon as its reading has been saved.
    @Published private(set) var completionRevision = 0
    @Published private(set) var goalRevision = 0
    @Published private(set) var displayedFraction = 0.0
    @Published private(set) var showsCompletion = false
    @Published private(set) var goalMessage: String?
    private(set) var lastResult: SkinAnalysisResult?
    private(set) var summary: SkinScanSummary?

    private let analyzer: Analyzer?
    private let maximumDuration: TimeInterval
    private var task: Task<Void, Never>?
    private var progressTask: Task<Void, Never>?
    private var jobID: UUID?
    private var completedID: UUID?
    private var goalTasks: [UUID: Task<Void, Never>] = [:]
    private var lastGoalTask: Task<Void, Never>?

    init(
        maximumDuration: TimeInterval = 120,
        analyzer: Analyzer? = nil
    ) {
        self.maximumDuration = max(0.1, maximumDuration)
        self.analyzer = analyzer
    }

    /// Only the measurement is single-flight. Goal comparisons are queued in
    /// capture order so they cannot hold up the saved reading or a repeat scan.
    @discardableResult
    func start(
        images: [(pose: String, image: UIImage)],
        in vault: AccountStore,
        captureSetup: SkinCaptureSetupUpdate? = nil,
        evaluateGoals: (@MainActor () async throws -> String)? = nil
    ) -> Bool {
        guard task == nil, !images.isEmpty else { return false }
        let id = UUID()
        jobID = id
        completedID = nil
        lastResult = nil
        summary = nil
        goalMessage = nil
        showsCompletion = false
        displayedFraction = 0
        phase = .running(.preparing)
        let analyzer = self.analyzer

        task = Task { [weak self] in
            do {
                // Read before the analyzer appends this scan, including when
                // two captures happen on the same day.
                let previous = try await SkinStore.latest(in: vault)
                try Task.checkCancellation()
                let progress: ProgressHandler = { [weak self] progress in
                    await self?.accept(progress, for: id)
                }
                let result: SkinAnalysisResult
                if let analyzer {
                    result = try await analyzer(images, vault, progress)
                } else {
                    // The real pipeline saves setup and reading atomically;
                    // injected analyzers retain ownership of their test storage.
                    result = try await SkinStore.analyse(images: images, in: vault,
                                                        captureSetup: captureSetup, progress: progress)
                }
                try Task.checkCancellation()
                guard let self, self.jobID == id else { return }
                self.finish(result, previous: previous, for: id)
                if result.measured, let evaluateGoals {
                    self.enqueueGoals(evaluateGoals, for: id)
                }
            } catch is CancellationError {
                self?.finishCancellation(for: id)
            } catch {
                self?.finish(error: error, for: id)
            }
        }
        startProgress(for: id)
        return true
    }

    func cancel() {
        jobID = nil
        completedID = nil
        task?.cancel()
        task = nil
        progressTask?.cancel()
        progressTask = nil
        for goalTask in goalTasks.values { goalTask.cancel() }
        goalTasks.removeAll()
        lastGoalTask = nil
        lastResult = nil
        summary = nil
        goalMessage = nil
        showsCompletion = false
        displayedFraction = 0
        phase = .idle
    }

    func dismissStatus() {
        guard !phase.isRunning else { return }
        phase = .idle
        showsCompletion = false
    }

    func showCompletion() {
        guard phase.isVisible, !phase.isRunning else { return }
        showsCompletion = true
    }

    func clearHarvestAsk() { lastResult?.harvestAsk = false }

    private func startProgress(for id: UUID) {
        let started = ProcessInfo.processInfo.systemUptime
        progressTask = Task { [weak self] in
            while !Task.isCancelled {
                try? await Task.sleep(for: .milliseconds(50))
                guard !Task.isCancelled, let self, self.jobID == id else { return }
                let elapsed = ProcessInfo.processInfo.systemUptime - started
                // A time-based estimate advances at one fixed rate regardless
                // of coarse pipeline callbacks. 100% is reserved for a save.
                self.displayedFraction = min(0.99, elapsed / self.maximumDuration * 0.99)
                if elapsed >= self.maximumDuration {
                    self.task?.cancel()
                    self.finish(error: ScanTimeout(), for: id)
                    return
                }
            }
        }
    }

    private func accept(_ progress: SkinAnalysisProgress, for id: UUID) {
        guard jobID == id, task != nil else { return }
        // Checkpoints describe the work; they never jump or rewind the ring.
        phase = .running(progress)
    }

    private func releaseJob() {
        task = nil
        jobID = nil
        progressTask?.cancel()
        progressTask = nil
    }

    private func finish(_ result: SkinAnalysisResult, previous: SkinProfile?, for id: UUID) {
        guard jobID == id, task != nil else { return }
        releaseJob()
        completedID = id
        lastResult = result
        displayedFraction = 1
        if result.measured {
            summary = result.profile.map { SkinScanSummary(current: $0, previous: previous) }
            phase = .completed(message: "Your skin reading is ready")
        } else {
            phase = .needsRetake(message: "Skin scan needs another try")
        }
        showsCompletion = true
        completionRevision &+= 1
    }

    private func enqueueGoals(_ evaluate: @escaping @MainActor () async throws -> String, for id: UUID) {
        goalMessage = "Checking your active goals…"
        let predecessor = lastGoalTask
        let queued = Task { [weak self] in
            await predecessor?.value
            guard !Task.isCancelled else { return }
            var message: String
            do {
                message = try await evaluate()
                try Task.checkCancellation()
            } catch is CancellationError {
                return
            } catch {
                message = "Scan saved. Goal checks could not finish: \(error.localizedDescription)"
            }
            guard !Task.isCancelled, let self else { return }
            if self.completedID == id { self.goalMessage = message }
            self.goalTasks.removeValue(forKey: id)
            if self.goalTasks.isEmpty { self.lastGoalTask = nil }
            self.goalRevision &+= 1
        }
        goalTasks[id] = queued
        lastGoalTask = queued
    }

    private func finish(error: Error, for id: UUID) {
        guard jobID == id, task != nil else { return }
        releaseJob()
        lastResult = nil
        summary = nil
        phase = .failed(message: error.localizedDescription)
        showsCompletion = true
        completionRevision &+= 1
    }

    private func finishCancellation(for id: UUID) {
        guard jobID == id else { return }
        releaseJob()
        lastResult = nil
        phase = .idle
    }

    private struct ScanTimeout: LocalizedError {
        var errorDescription: String? {
            "This scan took too long to finish. Please try again in clear, even light."
        }
    }
}

/// The safe-area inset reserves space so the ring cannot cover page titles.
struct SkinAnalysisActivityRing: View {
    @ObservedObject var coordinator: SkinAnalysisCoordinator

    var body: some View {
        if coordinator.phase.isVisible {
            Button { coordinator.showCompletion() } label: {
                ZStack {
                    Circle().stroke(Tokens.hairline, lineWidth: 3)
                    Circle()
                        .trim(from: 0, to: coordinator.displayedFraction)
                        .stroke(Module.face.accent.accent, style: StrokeStyle(lineWidth: 3, lineCap: .round))
                        .rotationEffect(.degrees(-90))
                    if coordinator.phase.isRunning {
                        Text("\(Int(coordinator.displayedFraction * 100))%")
                            .font(AxisFont.text(10, .bold))
                            .monospacedDigit()
                    } else {
                        Image(systemName: coordinator.lastResult?.measured == true ? "checkmark" : "exclamationmark")
                            .font(.system(size: 15, weight: .bold))
                    }
                }
                .foregroundStyle(Module.face.accent.deep)
                .padding(4)
                .frame(width: 44, height: 44)
                .background(Tokens.surface, in: Circle())
            }
            .buttonStyle(.plain)
            .padding(.trailing, Tokens.screenPad)
            .padding(.vertical, 4)
            .accessibilityLabel(coordinator.phase.isRunning ? "Measuring your skin, estimated progress" : "Open scan results")
            .accessibilityValue(coordinator.phase.isRunning ? "\(Int(coordinator.displayedFraction * 100)) percent" : "")
            .accessibilityIdentifier("skin.scan-progress")
        }
    }
}

/// App-owned presentation survives the scan camera being dismissed and works
/// on every tab. It appears only after the reading has been saved or refused.
struct SkinAnalysisCompletionOverlay: View {
    @ObservedObject var coordinator: SkinAnalysisCoordinator
    let onOpenSkin: () -> Void

    var body: some View {
        if coordinator.showsCompletion {
            ZStack {
                Color.black.opacity(0.3).ignoresSafeArea()
                ScrollView {
                    VStack(alignment: .leading, spacing: 18) {
                        HStack {
                            Image(systemName: coordinator.lastResult?.measured == true ? "checkmark.circle.fill" : "arrow.clockwise.circle.fill")
                                .font(.system(size: 32))
                                .foregroundStyle(Module.face.accent.deep)
                            Spacer()
                            Button { coordinator.dismissStatus() } label: {
                                Image(systemName: "xmark").frame(width: 44, height: 44)
                            }
                            .buttonStyle(.plain)
                            .accessibilityLabel("Close scan results")
                        }
                        Text(coordinator.lastResult?.measured == true ? "Your scan is saved" : "Let’s try that scan again")
                            .font(AxisFont.display(26, .heavy))
                            .accessibilityAddTraits(.isHeader)
                        if let summary = coordinator.summary {
                            summaryContent(summary)
                        } else {
                            Text(failureMessage)
                                .font(AxisFont.text(14, .medium))
                        }
                        if let message = coordinator.goalMessage {
                            Text(message)
                                .font(AxisFont.text(12, .medium))
                                .foregroundStyle(Tokens.textMuted2)
                        }
                        Button {
                            coordinator.dismissStatus()
                            onOpenSkin()
                        } label: {
                            Text(coordinator.lastResult?.measured == true ? "View progress" : "Scan again")
                                .font(AxisFont.text(14, .bold))
                                .frame(maxWidth: .infinity, minHeight: 48)
                                .background(Module.face.accent.tint, in: Capsule())
                        }
                        .buttonStyle(.plain)
                        Button("Done") { coordinator.dismissStatus() }
                            .font(AxisFont.text(14, .semibold))
                            .frame(maxWidth: .infinity, minHeight: 44)
                            .buttonStyle(.plain)
                    }
                    .padding(24)
                }
                .scrollBounceBehavior(.basedOnSize)
                .frame(maxWidth: 420, maxHeight: 590)
                .background(Tokens.surface, in: RoundedRectangle(cornerRadius: 28))
                .padding(20)
                .foregroundStyle(Tokens.ink)
                .accessibilityAddTraits(.isModal)
                .accessibilityIdentifier("skin.scan-results")
            }
        }
    }

    @ViewBuilder
    private func summaryContent(_ summary: SkinScanSummary) -> some View {
        HStack {
            VStack(alignment: .leading, spacing: 4) {
                Text("YOUR SKIN TYPE").font(AxisFont.text(10, .bold))
                Text(summary.skinType).font(AxisFont.text(20, .bold))
            }
            Spacer()
            if let previous = summary.previousSkinType, previous != summary.skinType {
                Text("Previously \(previous.lowercased())")
                    .font(AxisFont.text(12, .medium))
            }
        }
        Text(summary.isBaseline ? "Your starting point" : "Biggest changes")
            .font(AxisFont.text(16, .bold))
        if summary.isBaseline {
            Text("This is your first saved reading. Your next scan will show what changed.")
                .font(AxisFont.text(14, .medium))
        } else if summary.changes.isEmpty {
            Text(summary.comparableCount == 0
                 ? "There aren’t matching readings to compare with the previous scan yet."
                 : "Your measured scores are unchanged from the previous scan.")
                .font(AxisFont.text(14, .medium))
        } else {
            ForEach(summary.changes) { change in
                HStack(spacing: 12) {
                    Image(systemName: change.delta < 0 ? "arrow.down.right" : "arrow.up.right")
                        .foregroundStyle(Module.face.accent.deep)
                    VStack(alignment: .leading, spacing: 3) {
                        Text(change.sign.label).font(AxisFont.text(14, .bold))
                        Text("\(change.previous) → \(change.current) / 100")
                            .font(AxisFont.text(12, .medium))
                            .foregroundStyle(Tokens.textMuted2)
                    }
                    Spacer()
                    Text("\(change.delta > 0 ? "+" : "")\(change.delta) pts")
                        .font(AxisFont.text(16, .bold))
                }
            }
            Text("Compared with your previous scan. Lower scores mean less of each visible sign; lighting can affect readings.")
                .font(AxisFont.text(11, .medium))
                .foregroundStyle(Tokens.textMuted2)
        }
    }

    private var failureMessage: String {
        if let result = coordinator.lastResult { return result.summary }
        if case .failed(let message) = coordinator.phase { return message }
        return "Your skin reading is ready."
    }
}
