import SwiftUI
import UIKit

/// Body-only ownership controls. The parent Body route supplies its existing
/// `BodyLibrary` as an environment object so this screen cannot reach Face, You,
/// or account-global data.
struct BodyDataManagementView: View {
    let onBack: () -> Void

    @EnvironmentObject private var library: BodyLibrary
    @State private var selectedSessionIDs: Set<UUID> = []
    @State private var includeRawDepth = false
    @State private var exportArtifact: BodyExportArtifact?
    @State private var exportTask: Task<Void, Never>?
    @State private var activeExportAction: BodyDataExportAction?
    @State private var pendingSessionDeletion: BodyScanSession?
    @State private var showingDeleteAllConfirmation = false
    @State private var deletingSessionID: UUID?
    @State private var isDeletingAll = false
    @State private var actionErrorMessage: String?
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    private var sessionIDs: [UUID] { library.sessions.map(\.id) }
    private var hasAnyDepth: Bool { library.sessions.contains(where: \.hasDepth) }
    private var allAreSelected: Bool {
        !sessionIDs.isEmpty && selectedSessionIDs == Set(sessionIDs)
    }
    private var isBusy: Bool {
        library.isExporting || library.isDeleting || library.isSaving
    }

    var body: some View {
        VStack(spacing: 0) {
            topBar

            Group {
                if !library.isLoaded {
                    loadingState
                } else if library.loadFailed {
                    loadFailureState
                } else if library.sessions.isEmpty {
                    emptyState
                } else {
                    managementContent
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .foregroundStyle(Tokens.ink)
        .background(Tokens.bg)
        .module(.body)
        .task {
            await library.load()
            await library.removeExpiredExports()
        }
        .onDisappear {
            exportTask?.cancel()
            exportTask = nil
            activeExportAction = nil
            includeRawDepth = false
        }
        .onChange(of: sessionIDs, initial: true) { _, currentIDs in
            selectedSessionIDs.formIntersection(currentIDs)
            if !currentIDs.contains(where: { id in
                library.sessions.first(where: { $0.id == id })?.hasDepth == true
            }) {
                includeRawDepth = false
            }
        }
        .sheet(item: $exportArtifact, onDismiss: {
            includeRawDepth = false
        }) { artifact in
            BodyExportShareSheet(artifact: artifact) { _, error in
                exportArtifact = nil
                includeRawDepth = false
                if let error {
                    actionErrorMessage = error.localizedDescription
                }
            }
        }
        .confirmationDialog(
            "Delete this Body check-in?",
            isPresented: Binding(
                get: { pendingSessionDeletion != nil },
                set: { if !$0 { pendingSessionDeletion = nil } }
            ),
            titleVisibility: .visible,
            presenting: pendingSessionDeletion
        ) { session in
            Button("Delete permanently", role: .destructive) {
                pendingSessionDeletion = nil
                delete(session)
            }
            Button("Cancel", role: .cancel) {
                pendingSessionDeletion = nil
            }
        } message: { session in
            Text("This removes the \(session.createdAt.formatted(date: .abbreviated, time: .shortened)) check-in, including its photos, thumbnails, saved depth, and analysis record. This cannot be undone.")
        }
        .confirmationDialog(
            "Delete all Body history?",
            isPresented: $showingDeleteAllConfirmation,
            titleVisibility: .visible
        ) {
            Button("Delete all permanently", role: .destructive) {
                deleteAll()
            }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("This permanently removes all \(library.sessions.count) Body check-ins from this device, including photos, thumbnails, saved depth, and analysis records. Other tabs are not affected.")
        }
        .alert(
            "Body data needs attention",
            isPresented: Binding(
                get: { actionErrorMessage != nil },
                set: { if !$0 { actionErrorMessage = nil } }
            )
        ) {
            Button("OK", role: .cancel) { actionErrorMessage = nil }
        } message: {
            Text(actionErrorMessage ?? "Please try again.")
        }
    }

    private var topBar: some View {
        HStack(spacing: 12) {
            Button(action: onBack) {
                Image(systemName: "chevron.left")
                    .font(.headline.weight(.bold))
                    .foregroundStyle(Tokens.ink)
                    .frame(width: 48, height: 48)
                    .contentShape(RoundedRectangle(cornerRadius: 7.5, style: .continuous))
            }
            .buttonStyle(.glass)
            .buttonBorderShape(.roundedRectangle(radius: 7.5))
            .disabled(library.isDeleting)
            .opacity(library.isDeleting ? 0.46 : 1)
            .accessibilityLabel("Back")
            .accessibilityHint(library.isDeleting ? "Available after permanent deletion finishes" : "Returns to Body")

            Text("Body data")
                .font(.system(.title2, design: .default, weight: .heavy))
                .foregroundStyle(Tokens.ink)
                .accessibilityAddTraits(.isHeader)

            Spacer(minLength: 0)
        }
        .padding(.horizontal, Tokens.screenPad)
        .padding(.vertical, 10)
        .frame(maxWidth: BodyLayout.readableMaxWidth)
        .frame(maxWidth: .infinity)
        .background(Tokens.bg)
    }

    private var loadingState: some View {
        VStack(spacing: 14) {
            ProgressView()
                .controlSize(.large)
                .tint(Module.body.accent.accent)
            Text("Loading your Body history…")
                .font(.body.weight(.semibold))
                .foregroundStyle(Tokens.textMuted2)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .accessibilityElement(children: .combine)
        .accessibilityLabel("Loading your Body history")
    }

    private var emptyState: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                if let message = library.errorMessage {
                    BodyDataInlineError(message: message) {
                        library.errorMessage = nil
                    }
                }

                VStack(spacing: 14) {
                    Image(systemName: "archivebox")
                        .font(.system(size: 34, weight: .semibold))
                        .foregroundStyle(Module.body.accent.deep)
                        .frame(width: 64, height: 64)
                        .background(Module.body.accent.tint, in: Circle())
                        .accessibilityHidden(true)

                    Text("No Body check-ins")
                        .font(.title3.weight(.bold))
                    Text("After you save progress photos or a full body capture, its export and deletion controls will appear here.")
                        .font(.body)
                        .foregroundStyle(Tokens.textMuted2)
                        .multilineTextAlignment(.center)
                        .lineSpacing(4)
                }
                .frame(maxWidth: .infinity)
                .padding(.horizontal, 22)
                .padding(.vertical, 30)
                .background(
                    Tokens.surface,
                    in: RoundedRectangle(cornerRadius: Tokens.rCard, style: .continuous)
                )

                privacyNotice
            }
            .padding(.horizontal, Tokens.screenPad)
            .padding(.top, 12)
            .padding(.bottom, 28)
            .frame(maxWidth: BodyLayout.readableMaxWidth, alignment: .leading)
            .frame(maxWidth: .infinity)
        }
        .scrollIndicators(.hidden)
        .scrollBounceBehavior(.basedOnSize)
    }

    private var loadFailureState: some View {
        ScrollView {
            VStack(spacing: 14) {
                Image(systemName: "exclamationmark.arrow.triangle.2.circlepath")
                    .font(.system(size: 32, weight: .semibold))
                    .foregroundStyle(Module.body.accent.deep)
                    .frame(width: 66, height: 66)
                    .background(Module.body.accent.tint, in: Circle())
                    .accessibilityHidden(true)
                Text("Body history didn’t load")
                    .font(.title3.weight(.bold))
                    .foregroundStyle(Tokens.ink)
                Text(library.errorMessage ?? "Your saved check-ins could not be opened. They have not been replaced or treated as an empty account.")
                    .font(.body)
                    .foregroundStyle(Tokens.textMuted2)
                    .multilineTextAlignment(.center)
                    .lineSpacing(4)
                Button("Retry") {
                    Task { await library.load(force: true) }
                }
                .font(.body.weight(.bold))
                .foregroundStyle(Module.body.accent.deep)
                .frame(minWidth: 132, minHeight: 50)
                .buttonStyle(.glass)
                .buttonBorderShape(.capsule)
            }
            .padding(24)
            .frame(maxWidth: .infinity, minHeight: 320)
            .background(Tokens.surface, in: RoundedRectangle(cornerRadius: Tokens.rCard, style: .continuous))
            .padding(.horizontal, Tokens.screenPad)
            .padding(.top, 12)
            .padding(.bottom, 28)
            .frame(maxWidth: BodyLayout.readableMaxWidth)
            .frame(maxWidth: .infinity)
        }
        .scrollIndicators(.hidden)
        .scrollBounceBehavior(.basedOnSize)
        .accessibilityElement(children: .contain)
    }

    private var managementContent: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                if let message = library.errorMessage {
                    BodyDataInlineError(message: message) {
                        library.errorMessage = nil
                    }
                }

                privacyNotice
                exportControls
                selectionHeader

                LazyVStack(spacing: 10) {
                    ForEach(library.sessions) { session in
                        BodyDataSessionRow(
                            session: session,
                            thumbnail: library.image(for: session.frame(for: .front) ?? session.frames.first),
                            isSelected: selectedSessionIDs.contains(session.id),
                            isDeleting: deletingSessionID == session.id,
                            controlsDisabled: isBusy,
                            onToggleSelection: { toggleSelection(for: session.id) },
                            onDelete: { pendingSessionDeletion = session }
                        )
                        .task {
                            if let frame = session.frame(for: .front) ?? session.frames.first {
                                await library.loadThumbnail(for: frame)
                            }
                        }
                    }
                }

                deleteAllSection
            }
            .padding(.horizontal, Tokens.screenPad)
            .padding(.top, 8)
            .padding(.bottom, 28)
            .frame(maxWidth: BodyLayout.readableMaxWidth, alignment: .leading)
            .frame(maxWidth: .infinity)
        }
        .scrollIndicators(.hidden)
        .scrollBounceBehavior(.basedOnSize)
    }

    private var privacyNotice: some View {
        VStack(alignment: .leading, spacing: 9) {
            Label("Your Body data stays under your control", systemImage: "lock.shield.fill")
                .font(.headline)
                .foregroundStyle(Tokens.ink)

            Text("Axis stores these captures in protected account files on this iPhone and excludes the Body folder from device backups. An export is a temporary ZIP created only when you ask, and Axis removes its temporary copy when sharing finishes or is canceled. Once you share or save that ZIP, the receiving app or location—not Axis—controls its protection.")
                .font(.subheadline)
                .foregroundStyle(Tokens.ink)
                .lineSpacing(4)

            Text("Exported JPEGs have source EXIF and location metadata removed. Raw LiDAR depth is never included unless you turn it on below. The manifest labels capture route, provenance, and whether any analysis result is validated or withheld.")
                .font(.caption)
                .foregroundStyle(Tokens.ink)
                .lineSpacing(3)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(17)
        .axisAccentSurface(Module.body.accent.accent)
    }

    private var exportControls: some View {
        VStack(alignment: .leading, spacing: 14) {
            VStack(alignment: .leading, spacing: 4) {
                Text("Export check-ins")
                    .font(.title3.weight(.bold))
                Text("Every export includes privacy-stripped photos and a machine-readable manifest.")
                    .font(.subheadline)
                    .foregroundStyle(Tokens.textMuted2)
                    .lineSpacing(3)
            }

            Toggle(isOn: $includeRawDepth) {
                VStack(alignment: .leading, spacing: 3) {
                    Text("Include raw LiDAR depth")
                        .font(.body.weight(.semibold))
                    Text(hasAnyDepth
                         ? depthToggleDetail
                         : "No saved check-in currently contains LiDAR depth.")
                        .font(.caption)
                        .foregroundStyle(Tokens.textMuted2)
                }
            }
            .tint(Module.body.accent.accent)
            .disabled(!hasAnyDepth || isBusy)
            .frame(minHeight: 52)
            .accessibilityHint("Off by default because raw depth is sensitive specialist data")

            ViewThatFits(in: .horizontal) {
                HStack(spacing: 10) {
                    exportSelectedButton
                    exportAllButton
                }
                VStack(spacing: 10) {
                    exportSelectedButton
                    exportAllButton
                }
            }
        }
        .padding(17)
        .background(
            Tokens.surface,
            in: RoundedRectangle(cornerRadius: Tokens.rCard, style: .continuous)
        )
    }

    private var selectedSessionsHaveDepth: Bool {
        library.sessions.contains { session in
            selectedSessionIDs.contains(session.id) && session.hasDepth
        }
    }

    private var depthToggleDetail: String {
        if selectedSessionIDs.isEmpty {
            return "Adds depth and confidence files to Export all where they were saved."
        }
        if selectedSessionsHaveDepth {
            return "Adds saved depth to selected or all exports where available."
        }
        return "The selected set has no depth; this setting applies only to Export all."
    }

    private var exportSelectedButton: some View {
        BodyDataActionButton(
            title: selectedSessionIDs.isEmpty
                ? "Export selected"
                : "Export selected (\(selectedSessionIDs.count))",
            systemImage: "square.and.arrow.up",
            style: .accent,
            busy: library.isExporting && activeExportAction == .selected
        ) {
            startExport(sessionIDs: library.sessions
                .filter { selectedSessionIDs.contains($0.id) }
                .map(\.id), action: .selected)
        }
        .disabled(selectedSessionIDs.isEmpty || isBusy)
    }

    private var exportAllButton: some View {
        BodyDataActionButton(
            title: "Export all (\(library.sessions.count))",
            systemImage: "archivebox",
            style: .neutral,
            busy: library.isExporting && activeExportAction == .all
        ) {
            startExport(sessionIDs: sessionIDs, action: .all)
        }
        .disabled(library.sessions.isEmpty || isBusy)
    }

    private var selectionHeader: some View {
        Group {
            if dynamicTypeSize.isAccessibilitySize {
                VStack(alignment: .leading, spacing: 8) {
                    selectionSummary
                    selectionButton
                }
            } else {
                HStack(spacing: 10) {
                    selectionSummary
                    Spacer(minLength: 8)
                    selectionButton
                }
            }
        }
    }

    private var selectionSummary: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text("Check-ins")
                .font(.headline)
            Text("\(selectedSessionIDs.count) of \(library.sessions.count) selected")
                .font(.caption)
                .foregroundStyle(Tokens.textMuted2)
        }
    }

    private var selectionButton: some View {
        Button(allAreSelected ? "Clear" : "Select all") {
            selectedSessionIDs = allAreSelected ? [] : Set(sessionIDs)
        }
        .font(.subheadline.weight(.bold))
        .foregroundStyle(Module.body.accent.deep)
        .frame(minWidth: 80, minHeight: 44)
        .contentShape(Rectangle())
        .buttonStyle(.glass)
        .buttonBorderShape(.capsule)
        .disabled(isBusy)
    }

    private var deleteAllSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Permanent deletion")
                .font(.headline)
            Text("Deletion works offline and removes Body-owned photos, thumbnails, depth, confidence, and analysis records. It does not change Face, Today, or You data.")
                .font(.subheadline)
                .foregroundStyle(Tokens.textMuted2)
                .lineSpacing(3)

            BodyDataActionButton(
                title: "Delete all Body history",
                systemImage: "trash.fill",
                style: .destructive,
                busy: isDeletingAll
            ) {
                showingDeleteAllConfirmation = true
            }
            .disabled(library.sessions.isEmpty || isBusy)
        }
        .padding(17)
        .axisAccentSurface(.red)
    }

    private func toggleSelection(for id: UUID) {
        if selectedSessionIDs.contains(id) {
            selectedSessionIDs.remove(id)
        } else {
            selectedSessionIDs.insert(id)
        }
    }

    private func startExport(
        sessionIDs: [UUID],
        action: BodyDataExportAction
    ) {
        guard !sessionIDs.isEmpty, !isBusy else { return }
        exportTask?.cancel()
        let includeDepth = includeRawDepth
        activeExportAction = action
        exportTask = Task { @MainActor in
            defer {
                exportTask = nil
                activeExportAction = nil
            }
            do {
                let artifact = try await library.makeExport(
                    sessionIDs: sessionIDs,
                    includeDepthData: includeDepth
                )
                try Task.checkCancellation()
                exportArtifact = artifact
            } catch is CancellationError {
                return
            } catch {
                includeRawDepth = false
                actionErrorMessage = error.localizedDescription
            }
        }
    }

    private func delete(_ session: BodyScanSession) {
        guard !isBusy else { return }
        deletingSessionID = session.id
        Task { @MainActor in
            defer { deletingSessionID = nil }
            do {
                try await library.deleteSession(id: session.id)
                selectedSessionIDs.remove(session.id)
            } catch {
                library.errorMessage = error.localizedDescription
                actionErrorMessage = error.localizedDescription
            }
        }
    }

    private func deleteAll() {
        guard !isBusy else { return }
        isDeletingAll = true
        Task { @MainActor in
            defer { isDeletingAll = false }
            do {
                try await library.deleteAllSessions()
                selectedSessionIDs.removeAll()
                includeRawDepth = false
            } catch {
                library.errorMessage = error.localizedDescription
                actionErrorMessage = error.localizedDescription
            }
        }
    }
}

private enum BodyDataExportAction {
    case selected
    case all
}

private struct BodyDataSessionRow: View {
    let session: BodyScanSession
    let thumbnail: UIImage?
    let isSelected: Bool
    let isDeleting: Bool
    let controlsDisabled: Bool
    let onToggleSelection: () -> Void
    let onDelete: () -> Void

    var body: some View {
        HStack(alignment: .top, spacing: 8) {
            Button(action: onToggleSelection) {
                HStack(alignment: .top, spacing: 12) {
                    selectionIndicator
                    thumbnailView

                    VStack(alignment: .leading, spacing: 5) {
                        Text(session.createdAt.formatted(date: .abbreviated, time: .shortened))
                            .font(.body.weight(.bold))
                            .foregroundStyle(Tokens.ink)
                            .multilineTextAlignment(.leading)

                        Text(session.kind.title)
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(Tokens.ink)

                        Text("\(session.route.title) · \(session.frames.count) \(session.frames.count == 1 ? "view" : "views")")
                            .font(.caption)
                            .foregroundStyle(Tokens.textMuted2)
                            .multilineTextAlignment(.leading)

                        if session.hasDepth {
                            Label("Depth saved", systemImage: "viewfinder")
                                .font(.caption.weight(.semibold))
                                .foregroundStyle(Tokens.ink)
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
                .frame(maxWidth: .infinity, minHeight: 88, alignment: .leading)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .disabled(controlsDisabled)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(accessibilityLabel)
            .accessibilityValue(isSelected ? "Selected" : "Not selected")
            .accessibilityHint("Double tap to \(isSelected ? "remove from" : "add to") export selection")

            Button(action: onDelete) {
                Group {
                    if isDeleting {
                        ProgressView()
                            .tint(.red)
                            .accessibilityHidden(true)
                    } else {
                        Image(systemName: "trash")
                            .font(.body.weight(.semibold))
                            .foregroundStyle(.red)
                    }
                }
                .frame(width: 48, height: 48)
                .contentShape(RoundedRectangle(cornerRadius: 7.5, style: .continuous))
            }
            .buttonStyle(.glass)
            .buttonBorderShape(.roundedRectangle(radius: 7.5))
            .disabled(controlsDisabled)
            .accessibilityLabel("Delete check-in from \(session.createdAt.formatted(date: .abbreviated, time: .omitted))")
            .accessibilityValue(isDeleting ? "In progress" : "")
        }
        .padding(12)
        .background(Tokens.surface, in: RoundedRectangle(cornerRadius: Tokens.rCardSm, style: .continuous))
        .overlay(alignment: .leading) {
            if isSelected {
                Capsule()
                    .fill(Module.body.accent.accent)
                    .frame(width: 4)
                    .padding(.vertical, 12)
                    .padding(.leading, 7)
                    .accessibilityHidden(true)
                    .allowsHitTesting(false)
            }
        }
    }

    private var selectionIndicator: some View {
        Image(systemName: isSelected ? "checkmark.circle.fill" : "circle")
            .font(.system(size: 24, weight: .semibold))
            .foregroundStyle(isSelected ? Module.body.accent.deep : Tokens.textMuted2)
            .frame(width: 44, height: 44)
            .accessibilityHidden(true)
    }

    @ViewBuilder
    private var thumbnailView: some View {
        if let thumbnail {
            Image(uiImage: thumbnail)
                .resizable()
                .scaledToFill()
                .frame(width: 62, height: 82)
                .clipped()
                .clipShape(RoundedRectangle(cornerRadius: 6.5, style: .continuous))
                .accessibilityHidden(true)
        } else {
            RoundedRectangle(cornerRadius: 6.5, style: .continuous)
                .fill(Tokens.bg)
                .frame(width: 62, height: 82)
                .overlay {
                    Image(systemName: "figure.stand")
                        .font(.title2)
                        .foregroundStyle(Tokens.textMuted2)
                }
                .accessibilityHidden(true)
        }
    }

    private var accessibilityLabel: String {
        var parts = [
            session.createdAt.formatted(date: .long, time: .shortened),
            session.kind.title,
            session.route.title,
            "\(session.frames.count) views"
        ]
        if session.hasDepth { parts.append("depth saved") }
        return parts.joined(separator: ", ")
    }
}

private struct BodyDataInlineError: View {
    let message: String
    let onDismiss: () -> Void
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
        Group {
            if dynamicTypeSize.isAccessibilitySize {
                VStack(alignment: .leading, spacing: 10) {
                    errorMessage
                    dismissButton
                }
            } else {
                HStack(alignment: .top, spacing: 12) {
                    Image(systemName: "exclamationmark.triangle.fill")
                        .font(.title3)
                        .foregroundStyle(.red)
                        .frame(width: 32, height: 44)
                        .accessibilityHidden(true)

                    errorMessage
                    Spacer(minLength: 4)
                    dismissButton
                }
            }
        }
        .padding(14)
        .axisAccentSurface(.red)
    }

    private var errorMessage: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text("Some Body data could not be loaded")
                .font(.headline)
            Text(message)
                .font(.subheadline)
                .foregroundStyle(Tokens.textMuted2)
        }
    }

    private var dismissButton: some View {
        Button(action: onDismiss) {
            Image(systemName: "xmark")
                .font(.body.weight(.bold))
                .foregroundStyle(Tokens.textMuted2)
                .frame(width: 44, height: 44)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Dismiss error")
    }
}

private struct BodyDataActionButton: View {
    enum Style {
        case accent
        case neutral
        case destructive
    }

    let title: String
    let systemImage: String
    let style: Style
    let busy: Bool
    let action: () -> Void
    @Environment(\.isEnabled) private var isEnabled

    var body: some View {
        styledButton
            .frame(maxWidth: Tokens.actionMaxWidth)
            .frame(maxWidth: .infinity)
            .accessibilityLabel(title)
            .accessibilityValue(busy ? "In progress" : "")
    }

    @ViewBuilder
    private var styledButton: some View {
        switch style {
        case .accent:
            actionButton
                .buttonStyle(.glassProminent)
                .tint(Module.body.accent.accent)
        case .neutral, .destructive:
            actionButton
                .buttonStyle(.glass)
        }
    }

    private var actionButton: some View {
        Button(action: action) {
            HStack(spacing: 8) {
                if busy {
                    ProgressView()
                        .tint(foreground)
                        .accessibilityHidden(true)
                } else {
                    Image(systemName: systemImage)
                        .font(.body.weight(.semibold))
                        .accessibilityHidden(true)
                }
                Text(title)
                    .font(.body.weight(.bold))
                    .multilineTextAlignment(.center)
            }
            .frame(maxWidth: .infinity, minHeight: 54)
            .padding(.horizontal, 12)
            .foregroundStyle(foreground)
            .contentShape(RoundedRectangle(cornerRadius: 9, style: .continuous))
            .opacity(isEnabled ? 1 : 0.46)
        }
        .buttonBorderShape(.roundedRectangle(radius: 9))
    }

    private var foreground: Color {
        switch style {
        case .accent: .black
        case .neutral: Tokens.ink
        case .destructive: .red
        }
    }
}
