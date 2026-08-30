import SwiftUI
import UIKit

/// Uses `UIActivityViewController` instead of `ShareLink` so temporary Body
/// media can be removed deterministically when sharing succeeds or is canceled.
struct BodyExportShareSheet: UIViewControllerRepresentable {
    let artifact: BodyExportArtifact
    var onComplete: (_ completed: Bool, _ error: Error?) -> Void = { _, _ in }

    func makeCoordinator() -> Coordinator {
        Coordinator(artifact: artifact, onComplete: onComplete)
    }

    func makeUIViewController(context: Context) -> UIActivityViewController {
        let controller = UIActivityViewController(
            activityItems: [artifact.fileURL],
            applicationActivities: nil
        )
        controller.completionWithItemsHandler = { [coordinator = context.coordinator] _, completed, _, error in
            coordinator.finish(completed: completed, error: error)
        }
        return controller
    }

    func updateUIViewController(_ uiViewController: UIActivityViewController, context: Context) {}

    final class Coordinator {
        private let artifact: BodyExportArtifact
        private let onComplete: (Bool, Error?) -> Void
        private var didFinish = false

        init(
            artifact: BodyExportArtifact,
            onComplete: @escaping (Bool, Error?) -> Void
        ) {
            self.artifact = artifact
            self.onComplete = onComplete
        }

        func finish(completed: Bool, error: Error?) {
            guard !didFinish else { return }
            didFinish = true
            artifact.cleanup()
            DispatchQueue.main.async { [onComplete] in
                onComplete(completed, error)
            }
        }

        deinit {
            artifact.cleanup()
        }
    }
}
