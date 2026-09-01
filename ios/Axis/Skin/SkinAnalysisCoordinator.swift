import SwiftUI
import UIKit

/// App-lifetime state for a skin analysis that outlives its capture screen.
///
/// `SkinScanView` hands its three images here and dismisses. The coordinator,
/// rather than that transient view, owns the task, which lets someone continue
/// using Axis while the CPU-heavy measurement runs. Account changes explicitly
/// cancel the task before invalidating its vault, so a result from one account
/// can never surface in another.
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
        [(pose: String, image: UIImage)],
        AccountStore,
        ProgressHandler
    ) async throws -> SkinAnalysisResult

    @Published private(set) var phase: Phase = .idle
    /// Changes once for each completed, refused, or failed background job.
    /// Screens observe this value instead of polling protected storage.
    @Published private(set) var completionRevision = 0
    private(set) var lastResult: SkinAnalysisResult?

    private let analyzer: Analyzer
    private var task: Task<Void, Never>?
    private var jobID: UUID?

    init(analyzer: @escaping Analyzer = { images, vault, progress in
        try await SkinStore.analyse(
            images: images,
            in: vault,
            progress: progress
        )
    }) {
        self.analyzer = analyzer
    }

    /// Starts one job. A second tap cannot create a second writer while the
    /// first scan is still measuring.
    @discardableResult
    func start(
        images: [(pose: String, image: UIImage)],
        in vault: AccountStore
    ) -> Bool {
        guard task == nil, !images.isEmpty else { return false }

        let id = UUID()
        jobID = id
        lastResult = nil
        phase = .running(.preparing)
        let analyzer = self.analyzer

        // This unstructured task is intentional: its lifetime belongs to this
        // app-scoped coordinator, not to the sheet that submitted the images.
        task = Task { [weak self] in
            do {
                let result = try await analyzer(images, vault) { [weak self] progress in
                    await self?.accept(progress, for: id)
                }
                try Task.checkCancellation()
                self?.finish(result, for: id)
            } catch is CancellationError {
                self?.finishCancellation(for: id)
            } catch {
                self?.finish(error: error, for: id)
            }
        }
        return true
    }

    /// Cancels for account teardown. Ordinary navigation never calls this.
    func cancel() {
        jobID = nil
        task?.cancel()
        task = nil
        lastResult = nil
        phase = .idle
    }

    /// Hides a terminal status. A running job cannot be hidden, so progress is
    /// always visible until the work actually stops.
    func dismissStatus() {
        guard !phase.isRunning else { return }
        phase = .idle
    }

    /// Marks the optional repeatability-harvest prompt as handled without
    /// discarding the completed reading itself.
    func clearHarvestAsk() {
        lastResult?.harvestAsk = false
    }

    private func accept(_ progress: SkinAnalysisProgress, for id: UUID) {
        guard jobID == id, task != nil else { return }
        phase = .running(SkinAnalysisProgress(
            fraction: min(max(progress.fraction, 0), 1),
            label: progress.label
        ))
    }

    private func finish(_ result: SkinAnalysisResult, for id: UUID) {
        guard jobID == id, task != nil else { return }
        task = nil
        jobID = nil
        lastResult = result
        if result.measured {
            phase = .completed(message: "Your skin reading is ready")
        } else {
            phase = .needsRetake(message: "Skin scan needs another try")
        }
        completionRevision &+= 1
    }

    private func finish(error: Error, for id: UUID) {
        guard jobID == id, task != nil else { return }
        task = nil
        jobID = nil
        lastResult = nil
        phase = .failed(message: error.localizedDescription)
        completionRevision &+= 1
    }

    private func finishCancellation(for id: UUID) {
        guard jobID == id else { return }
        task = nil
        jobID = nil
        lastResult = nil
        phase = .idle
    }
}

/// Compact status that stays above whichever tab the person uses while a skin
/// scan is measured. The bar occupies the safe area rather than drawing under
/// the status bar or Dynamic Island.
struct SkinAnalysisActivityBar: View {
    @ObservedObject var coordinator: SkinAnalysisCoordinator
    let onOpenSkin: () -> Void

    var body: some View {
        if coordinator.phase.isVisible {
            VStack(alignment: .leading, spacing: 6) {
                HStack(spacing: 9) {
                    statusIcon
                        .frame(width: 18)
                        .accessibilityHidden(true)
                    Text(statusMessage)
                        .font(AxisFont.text(12.5, .semibold))
                        .foregroundStyle(Tokens.ink)
                        .lineLimit(2)
                    Spacer(minLength: 8)
                    if !coordinator.phase.isRunning {
                        Button("Open Skin", action: onOpenSkin)
                            .font(AxisFont.text(11.5, .bold))
                            .foregroundStyle(Module.face.accent.deep)
                            .frame(minHeight: 32)
                            .buttonStyle(.plain)
                            .accessibilityHint("Opens the skin reading and retry controls")
                        Button {
                            coordinator.dismissStatus()
                        } label: {
                            Image(systemName: "xmark")
                                .font(.system(size: 11, weight: .bold))
                                .frame(width: 32, height: 32)
                                .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        .foregroundStyle(Tokens.textMuted2)
                        .accessibilityLabel("Dismiss skin scan status")
                    }
                }

                if case .running(let progress) = coordinator.phase {
                    ProgressView(value: progress.fraction, total: 1)
                        .progressViewStyle(.linear)
                        .tint(Module.face.accent.accent)
                        .accessibilityLabel("Skin scan progress")
                        .accessibilityValue("\(Int((progress.fraction * 100).rounded())) percent")
                }
            }
            .padding(.leading, 13)
            .padding(.trailing, 7)
            .padding(.vertical, 7)
            .axisGlass(
                .regular,
                in: RoundedRectangle(cornerRadius: 16, style: .continuous),
                fallback: Tokens.surface
            )
            .overlay {
                RoundedRectangle(cornerRadius: 16, style: .continuous)
                    .strokeBorder(Tokens.hairline.opacity(0.7))
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 4)
            .accessibilityElement(children: .contain)
            .accessibilityLabel(statusMessage)
        }
    }

    @ViewBuilder
    private var statusIcon: some View {
        switch coordinator.phase {
        case .idle:
            EmptyView()
        case .running:
            Image(systemName: "sparkles")
                .foregroundStyle(Module.face.accent.deep)
        case .completed:
            Image(systemName: "checkmark.circle.fill")
                .foregroundStyle(Module.face.accent.deep)
        case .needsRetake:
            Image(systemName: "arrow.clockwise.circle.fill")
                .foregroundStyle(Module.face.accent.deep)
        case .failed:
            Image(systemName: "exclamationmark.circle.fill")
                .foregroundStyle(Tokens.textMuted2)
        }
    }

    private var statusMessage: String {
        switch coordinator.phase {
        case .idle:
            return ""
        case .running(let progress):
            return progress.label
        case .completed(let message),
             .needsRetake(let message),
             .failed(let message):
            return message
        }
    }
}
