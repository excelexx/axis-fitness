import SwiftUI

/// A read-only orientation layer over the Body and Face records.
///
/// Today explains what deserves attention and where to go next. It never owns
/// capture or goal-creation flows; every destination is a module dashboard.
struct TodayDashboardView: View {
    @ObservedObject var bodyLibrary: BodyLibrary
    let refreshRequest: Int
    let navigate: (TodayDestination) -> Void

    @EnvironmentObject private var model: AppModel
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @State private var snapshot: TodaySnapshot?
    @State private var isRefreshing = false
    @State private var pendingForceBodyRefresh = false
    @State private var selectedStartModule: TodayModuleID = .face

    var body: some View {
        NavigationStack {
            Screen {
                header

                if let snapshot {
                    dashboard(snapshot)
                } else {
                    loadingState
                }
            }
            .refreshable {
                await refresh(forceBody: true)
            }
            .navigationBarHidden(true)
        }
        .tint(Tokens.ink)
        .task(id: refreshRequest) {
            await refresh()
        }
        .task(id: snapshot?.generatedAt) {
            await refreshAtNextDayBoundary()
        }
        .onChange(of: scenePhase) { _, phase in
            guard phase == .active else { return }
            Task { await refresh() }
        }
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: 9) {
            headerTop

            Text(snapshot?.summary.message ?? "Bringing your Body and Face records together…")
                .font(AxisFont.text(13.5, .medium))
                .foregroundStyle(Tokens.textMuted2)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    @ViewBuilder
    private var headerTop: some View {
        if dynamicTypeSize.isAccessibilitySize {
            VStack(alignment: .leading, spacing: 12) {
                headerTitle
                headerStatus
            }
        } else {
            HStack(alignment: .center, spacing: 12) {
                headerTitle
                Spacer(minLength: 8)
                headerStatus
            }
        }
    }

    private var headerTitle: some View {
        VStack(alignment: .leading, spacing: 5) {
            Text(Self.headerDate.string(from: Date()).uppercased())
                .font(AxisFont.text(12, .bold))
                .tracking(0.72)
                .foregroundStyle(Tokens.textMuted)
            Text("Today")
                .font(AxisFont.display(30, .heavy))
                .tracking(-0.6)
                .foregroundStyle(Tokens.ink)
                .accessibilityAddTraits(.isHeader)
        }
    }

    private var headerStatus: some View {
        TodayStatusPill(
            label: snapshot?.summary.badge ?? "Updating",
            systemName: statusIcon
        )
    }

    @ViewBuilder
    private func dashboard(_ snapshot: TodaySnapshot) -> some View {
        if snapshot.isFirstRun {
            firstRunExperience
        } else {
            if !snapshot.attention.isEmpty {
                SectionLabel("Needs attention")
                VStack(spacing: 9) {
                    ForEach(snapshot.attention) { item in
                        attentionRow(item)
                    }
                }
            }

            SectionLabel("Progress overview")
            moduleGrid(snapshot)

            if !snapshot.recentChanges.isEmpty {
                SectionLabel("Recent changes")
                VStack(spacing: 9) {
                    ForEach(snapshot.recentChanges) { change in
                        changeRow(change)
                    }
                }
            }

            SectionLabel("Upcoming")
            upcomingSection(snapshot)

            if let health = snapshot.recordHealth {
                SectionLabel("Record health")
                recordHealthCard(health)
            }
        }
    }

    private var firstRunExperience: some View {
        VStack(alignment: .leading, spacing: 14) {
            GlassSegmented(
                options: [TodayModuleID.face, .body],
                label: { "\($0.title) goal" },
                selection: $selectedStartModule,
                accessibilityLabel: "First goal module"
            )
            .frame(maxWidth: Tokens.actionMaxWidth)
            .frame(maxWidth: .infinity)

            VStack(alignment: .leading, spacing: 10) {
                Overline("Start here", tint: selectedStartModule.deepColor)
                Text(selectedStartModule.startTitle)
                    .font(AxisFont.display(27, .heavy))
                    .tracking(-0.45)
                    .foregroundStyle(Tokens.ink)
                    .fixedSize(horizontal: false, vertical: true)
                Text(selectedStartModule.startDetail)
                    .font(AxisFont.text(13.5, .medium))
                    .lineSpacing(4)
                    .foregroundStyle(Tokens.textMuted2)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(18)
            .background(
                selectedStartModule.tintColor,
                in: RoundedRectangle(cornerRadius: Tokens.rCard, style: .continuous)
            )

            Button {
                navigate(selectedStartModule.goalDestination)
            } label: {
                HStack(spacing: 9) {
                    Text("Continue in \(selectedStartModule.title)")
                        .font(AxisFont.display(17, .heavy))
                    Image(systemName: "arrow.right")
                        .font(.system(size: 14, weight: .bold))
                        .accessibilityHidden(true)
                }
                .frame(maxWidth: .infinity, minHeight: 54)
                .padding(.horizontal, 18)
            }
            .buttonStyle(.glassProminent)
            .buttonBorderShape(.roundedRectangle(radius: Tokens.rTile))
            .tint(selectedStartModule.accentColor)
            .frame(maxWidth: Tokens.actionMaxWidth)
            .frame(maxWidth: .infinity)
            .accessibilityHint("Opens goal setup inside the \(selectedStartModule.title) tab")

            Text("Goal setup stays inside each module, where you can return to it later.")
                .font(AxisFont.text(12, .medium))
                .foregroundStyle(Tokens.textMuted)
                .frame(maxWidth: .infinity, alignment: .center)
        }
    }

    private var loadingState: some View {
        VStack(spacing: 10) {
            HStack(spacing: 12) {
                ProgressView()
                    .tint(Tokens.ink)
                Text("Loading your dashboard")
                    .font(AxisFont.text(14, .semibold))
                    .foregroundStyle(Tokens.textMuted2)
                Spacer()
            }
            .padding(.vertical, 18)
            .padding(.horizontal, 18)
            .background(Tokens.surface, in: RoundedRectangle(cornerRadius: Tokens.rCardSm, style: .continuous))

            RoundedRectangle(cornerRadius: Tokens.rCard, style: .continuous)
                .fill(Tokens.surface)
                .frame(height: 180)
        }
        .accessibilityElement(children: .combine)
        .accessibilityLabel("Loading today's dashboard")
    }

    @ViewBuilder
    private func moduleGrid(_ snapshot: TodaySnapshot) -> some View {
        if dynamicTypeSize.isAccessibilitySize {
            VStack(spacing: 10) {
                moduleCard(snapshot.body)
                moduleCard(snapshot.face)
            }
        } else {
            ViewThatFits(in: .horizontal) {
                HStack(alignment: .top, spacing: 10) {
                    moduleCard(snapshot.body)
                        .frame(minWidth: 260)
                    moduleCard(snapshot.face)
                        .frame(minWidth: 260)
                }

                VStack(spacing: 10) {
                    moduleCard(snapshot.body)
                    moduleCard(snapshot.face)
                }
            }
        }
    }

    private func moduleCard(_ module: TodayModuleSnapshot) -> some View {
        Button {
            navigate(module.module.destination)
        } label: {
            VStack(alignment: .leading, spacing: 13) {
                HStack(spacing: 10) {
                    Image(systemName: module.module.systemName)
                        .font(.system(size: 16, weight: .bold))
                        .foregroundStyle(module.module.deepColor)
                        .frame(width: 38, height: 38)
                        .background(module.module.tintColor, in: Circle())
                        .accessibilityHidden(true)

                    VStack(alignment: .leading, spacing: 2) {
                        Text(module.module.title)
                            .font(AxisFont.display(19, .heavy))
                            .foregroundStyle(Tokens.ink)
                        Text(module.countLabel)
                            .font(AxisFont.text(11.5, .semibold))
                            .foregroundStyle(Tokens.textMuted)
                    }

                    Spacer(minLength: 6)
                    TodayDestinationGlyph(tint: module.module.accentColor)
                        .accessibilityHidden(true)
                }

                VStack(alignment: .leading, spacing: 5) {
                    Text(module.headline)
                        .font(AxisFont.display(20, .heavy))
                        .tracking(-0.25)
                        .foregroundStyle(Tokens.ink)
                        .fixedSize(horizontal: false, vertical: true)
                    Text(module.detail)
                        .font(AxisFont.text(12.5, .medium))
                        .foregroundStyle(Tokens.textMuted2)
                        .lineSpacing(3)
                        .fixedSize(horizontal: false, vertical: true)
                }

                HStack(spacing: 8) {
                    moduleMetadata(module)
                    Spacer(minLength: 0)
                }
            }
            .frame(maxWidth: .infinity, minHeight: 178, alignment: .topLeading)
            .padding(.vertical, 16)
            .padding(.horizontal, 17)
            .background(Tokens.surface, in: RoundedRectangle(cornerRadius: Tokens.rCard, style: .continuous))
            .contentShape(RoundedRectangle(cornerRadius: Tokens.rCard, style: .continuous))
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .combine)
        .accessibilityLabel(
            "\(module.module.title), \(module.countLabel). \(module.headline). \(module.detail). \(moduleMetadataText(module))"
        )
        .accessibilityHint("Opens the \(module.module.title) dashboard")
    }

    @ViewBuilder
    private func moduleMetadata(_ module: TodayModuleSnapshot) -> some View {
        if case .loading = module.loadState {
            Label(moduleMetadataText(module), systemImage: "arrow.triangle.2.circlepath")
                .foregroundStyle(Tokens.textMuted2)
        } else if case .failed = module.loadState {
            Label(moduleMetadataText(module), systemImage: "exclamationmark.triangle.fill")
                .foregroundStyle(module.module.deepColor)
        } else if module.nextDueAt != nil {
            Label(moduleMetadataText(module), systemImage: "calendar")
                .foregroundStyle(Tokens.textMuted2)
        } else if module.latestAt != nil {
            Label(moduleMetadataText(module), systemImage: "clock")
                .foregroundStyle(Tokens.textMuted2)
        } else {
            Label(moduleMetadataText(module), systemImage: "tray")
                .foregroundStyle(Tokens.textMuted2)
        }
    }

    private func moduleMetadataText(_ module: TodayModuleSnapshot) -> String {
        if case .loading = module.loadState {
            return "Updating"
        }
        if case .failed = module.loadState {
            return "Refresh needed"
        }
        if let nextDueAt = module.nextDueAt {
            let calendar = Calendar.autoupdatingCurrent
            if calendar.isDateInToday(nextDueAt) { return "Due today" }
            if nextDueAt < calendar.startOfDay(for: Date()) {
                return "Due \(Self.shortDate.string(from: nextDueAt))"
            }
            return "Next \(Self.shortDate.string(from: nextDueAt))"
        }
        if let latestAt = module.latestAt {
            return "Latest \(Self.shortDate.string(from: latestAt))"
        }
        return "Waiting for history"
    }

    private func attentionRow(_ item: TodayAttentionItem) -> some View {
        Button {
            navigate(item.destination)
        } label: {
            HStack(alignment: .top, spacing: 12) {
                Image(systemName: item.kind.systemName)
                    .font(.system(size: 14, weight: .bold))
                    .foregroundStyle(item.module.deepColor)
                    .frame(width: 36, height: 36)
                    .background(item.module.tintColor, in: Circle())
                    .accessibilityHidden(true)

                VStack(alignment: .leading, spacing: 4) {
                    Text(item.title)
                        .font(AxisFont.text(14, .bold))
                        .foregroundStyle(Tokens.ink)
                    Text(item.detail)
                        .font(AxisFont.text(12.5, .medium))
                        .foregroundStyle(Tokens.textMuted2)
                        .lineSpacing(3)
                }

                Spacer(minLength: 4)
                Image(systemName: "chevron.forward")
                    .font(.system(size: 12, weight: .bold))
                    .foregroundStyle(item.module.deepColor)
                    .padding(.top, 11)
                    .accessibilityHidden(true)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.vertical, 14)
            .padding(.horizontal, 15)
            .background(Tokens.surface, in: RoundedRectangle(cornerRadius: Tokens.rRow, style: .continuous))
            .contentShape(RoundedRectangle(cornerRadius: Tokens.rRow, style: .continuous))
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .combine)
        .accessibilityHint("Opens the \(item.module.title) dashboard")
    }

    private func changeRow(_ change: TodayChange) -> some View {
        Button {
            navigate(change.destination)
        } label: {
            HStack(alignment: .top, spacing: 12) {
                VStack(alignment: .leading, spacing: 4) {
                    Overline(change.module.title, tint: change.module.deepColor)
                    Text(change.title)
                        .font(AxisFont.display(18, .heavy))
                        .foregroundStyle(Tokens.ink)
                    Text(change.detail)
                        .font(AxisFont.text(12.5, .medium))
                        .foregroundStyle(Tokens.textMuted2)
                        .lineSpacing(3)
                }

                Spacer(minLength: 8)
                Text(Self.shortDate.string(from: change.date))
                    .font(AxisFont.text(11.5, .semibold))
                    .foregroundStyle(Tokens.textMuted)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.vertical, 15)
            .padding(.horizontal, 17)
            .background(Tokens.surface, in: RoundedRectangle(cornerRadius: Tokens.rCardSm, style: .continuous))
            .contentShape(RoundedRectangle(cornerRadius: Tokens.rCardSm, style: .continuous))
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .combine)
        .accessibilityHint("Opens the \(change.module.title) dashboard")
    }

    @ViewBuilder
    private func upcomingSection(_ snapshot: TodaySnapshot) -> some View {
        let reminders = snapshot.upcoming
        if reminders.isEmpty {
            HStack(spacing: 12) {
                Image(systemName: upcomingEmptyIcon(snapshot))
                    .font(.system(size: 15, weight: .bold))
                    .foregroundStyle(Tokens.textMuted2)
                    .frame(width: 36, height: 36)
                    .background(.white, in: Circle())
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 3) {
                    Text(upcomingEmptyTitle(snapshot))
                        .font(AxisFont.text(14, .bold))
                        .foregroundStyle(Tokens.ink)
                    Text(upcomingEmptyDetail(snapshot))
                        .font(AxisFont.text(12.5, .medium))
                        .foregroundStyle(Tokens.textMuted2)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.vertical, 14)
            .padding(.horizontal, 15)
            .background(Tokens.surface, in: RoundedRectangle(cornerRadius: Tokens.rRow, style: .continuous))
            .accessibilityElement(children: .combine)
        } else {
            VStack(spacing: 9) {
                ForEach(reminders) { reminder in
                    reminderRow(reminder)
                }
            }
        }
    }

    private func upcomingEmptyIcon(_ snapshot: TodaySnapshot) -> String {
        if hasModuleFailure(snapshot) { return "calendar.badge.exclamationmark" }
        return hasModuleLoading(snapshot) ? "arrow.triangle.2.circlepath" : "calendar.badge.checkmark"
    }

    private func upcomingEmptyTitle(_ snapshot: TodaySnapshot) -> String {
        if hasModuleFailure(snapshot) { return "Some reminders are unavailable" }
        if hasModuleLoading(snapshot) { return "Updating reminders" }
        return "Nothing scheduled yet"
    }

    private func upcomingEmptyDetail(_ snapshot: TodaySnapshot) -> String {
        if hasModuleFailure(snapshot) {
            return "A module could not refresh. Available reminders and progress are still shown above."
        }
        if hasModuleLoading(snapshot) {
            return "Available reminders will appear as each module finishes refreshing."
        }
        return "Upcoming reminders appear after a module has a completed check-in."
    }

    private func hasModuleLoading(_ snapshot: TodaySnapshot) -> Bool {
        snapshot.body.loadState == .loading || snapshot.face.loadState == .loading
    }

    private func hasModuleFailure(_ snapshot: TodaySnapshot) -> Bool {
        if case .failed = snapshot.body.loadState { return true }
        if case .failed = snapshot.face.loadState { return true }
        return false
    }

    private func reminderRow(_ reminder: TodayReminder) -> some View {
        Button {
            navigate(reminder.destination)
        } label: {
            HStack(spacing: 12) {
                VStack(alignment: .leading, spacing: 4) {
                    Overline(reminder.module.title, tint: reminder.module.deepColor)
                    Text(reminder.title)
                        .font(AxisFont.text(14, .bold))
                        .foregroundStyle(Tokens.ink)
                    Text(reminder.detail)
                        .font(AxisFont.text(12.5, .medium))
                        .foregroundStyle(Tokens.textMuted2)
                }
                Spacer(minLength: 8)
                Image(systemName: "chevron.forward")
                    .font(.system(size: 12, weight: .bold))
                    .foregroundStyle(reminder.module.deepColor)
                    .accessibilityHidden(true)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.vertical, 14)
            .padding(.horizontal, 15)
            .background(Tokens.surface, in: RoundedRectangle(cornerRadius: Tokens.rRow, style: .continuous))
            .contentShape(RoundedRectangle(cornerRadius: Tokens.rRow, style: .continuous))
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .combine)
        .accessibilityHint("Opens the \(reminder.module.title) dashboard")
    }

    private func recordHealthCard(_ health: TodayRecordHealth) -> some View {
        HStack(alignment: .top, spacing: 12) {
            Image(systemName: "checkmark.shield")
                .font(.system(size: 15, weight: .bold))
                .foregroundStyle(Tokens.ink)
                .frame(width: 36, height: 36)
                .background(.white, in: Circle())
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 4) {
                Text(health.title)
                    .font(AxisFont.text(14, .bold))
                    .foregroundStyle(Tokens.ink)
                Text(health.detail)
                    .font(AxisFont.text(12.5, .medium))
                    .foregroundStyle(Tokens.textMuted2)
                    .lineSpacing(3)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.vertical, 14)
        .padding(.horizontal, 15)
        .background(Tokens.surface, in: RoundedRectangle(cornerRadius: Tokens.rCardSm, style: .continuous))
        .accessibilityElement(children: .combine)
    }

    private var statusIcon: String {
        guard let snapshot else { return "arrow.triangle.2.circlepath" }
        if snapshot.summary.attentionCount > 0 { return "exclamationmark" }
        if hasModuleLoading(snapshot) { return "arrow.triangle.2.circlepath" }
        return "checkmark"
    }

    @MainActor
    private func refresh(forceBody: Bool = false) async {
        guard !isRefreshing else {
            if forceBody { pendingForceBodyRefresh = true }
            return
        }
        isRefreshing = true
        defer {
            let shouldForceAgain = pendingForceBodyRefresh && !forceBody
            pendingForceBodyRefresh = false
            isRefreshing = false
            if shouldForceAgain {
                Task { await refresh(forceBody: true) }
            }
        }

        let publishProgress = snapshot == nil
        var input = TodaySnapshotInput(
            bodyCadenceResolved: false,
            bodyLoading: true,
            faceLoading: true
        )
        if publishProgress {
            publish(input, animated: false)
        }

        let bodyLibrary = bodyLibrary
        let accountStore = model.store
        await withTaskGroup(of: TodayRefreshResult.self) { group in
            group.addTask { @MainActor in
                await bodyLibrary.load(force: forceBody)
                return .body(
                    sessions: bodyLibrary.sessions,
                    failure: bodyLibrary.loadFailed
                        ? bodyLibrary.errorMessage ?? "Your Body record could not be loaded."
                        : nil,
                    recoveryWarning: bodyLibrary.recoveryWarning,
                    recoveredSessionLossCount: bodyLibrary.recoveredSessionLossCount
                )
            }
            group.addTask {
                guard let accountStore else {
                    return .face(
                        cadenceDays: 14,
                        cadenceResolved: false,
                        bodyGoalCount: 0,
                        skinProfileCount: 0,
                        targets: [],
                        checkIns: [],
                        failure: "Your Face record is not available yet."
                    )
                }
                do {
                    let data = try await accountStore.loadData()
                    return .face(
                        cadenceDays: data.profile?.routine.bodyCadenceDays ?? 14,
                        cadenceResolved: true,
                        bodyGoalCount: data.bodyGoals.count,
                        skinProfileCount: data.skinProfiles.count,
                        targets: data.targets,
                        checkIns: data.checkIns,
                        failure: nil
                    )
                } catch {
                    return .face(
                        cadenceDays: 14,
                        cadenceResolved: false,
                        bodyGoalCount: 0,
                        skinProfileCount: 0,
                        targets: [],
                        checkIns: [],
                        failure: error.localizedDescription
                    )
                }
            }

            for await result in group {
                switch result {
                case .body(let sessions, let failure, let recoveryWarning, let recoveredSessionLossCount):
                    input.bodySessions = sessions
                    input.bodyFailure = failure
                    input.bodyRecoveryWarning = recoveryWarning
                    input.bodyRecoveredSessionLossCount = recoveredSessionLossCount
                    input.bodyLoading = false
                case .face(
                    let cadenceDays,
                    let cadenceResolved,
                    let bodyGoalCount,
                    let skinProfileCount,
                    let targets,
                    let checkIns,
                    let failure
                ):
                    input.bodyCadenceDays = cadenceDays
                    input.bodyCadenceResolved = cadenceResolved
                    input.bodyGoalCount = bodyGoalCount
                    input.skinProfileCount = skinProfileCount
                    input.faceTargets = targets
                    input.faceCheckIns = checkIns
                    input.faceFailure = failure
                    input.faceLoading = false
                }
                if publishProgress {
                    publish(input, animated: true)
                }
            }
        }

        if !publishProgress {
            publish(input, animated: true)
        }
    }

    @MainActor
    private func publish(_ input: TodaySnapshotInput, animated: Bool) {
        let updated = TodaySnapshotBuilder.make(input: input)
        if !animated || reduceMotion {
            snapshot = updated
        } else {
            withAnimation(.easeInOut(duration: 0.2)) {
                snapshot = updated
            }
        }
    }

    @MainActor
    private func refreshAtNextDayBoundary() async {
        guard snapshot != nil else { return }
        let calendar = Calendar.autoupdatingCurrent
        let startOfToday = calendar.startOfDay(for: Date())
        guard let startOfTomorrow = calendar.date(byAdding: .day, value: 1, to: startOfToday) else { return }
        let delay = max(1, startOfTomorrow.timeIntervalSinceNow + 1)
        do {
            try await Task.sleep(nanoseconds: UInt64(delay * 1_000_000_000))
        } catch {
            return
        }
        guard !Task.isCancelled else { return }
        await refresh()
    }

    private static let headerDate: DateFormatter = {
        let formatter = DateFormatter()
        formatter.setLocalizedDateFormatFromTemplate("EEEE d MMMM")
        return formatter
    }()

    private static let shortDate: DateFormatter = {
        let formatter = DateFormatter()
        formatter.setLocalizedDateFormatFromTemplate("MMM d")
        return formatter
    }()
}

private enum TodayRefreshResult: @unchecked Sendable {
    case body(
        sessions: [BodyScanSession],
        failure: String?,
        recoveryWarning: String?,
        recoveredSessionLossCount: Int
    )
    case face(
        cadenceDays: Int,
        cadenceResolved: Bool,
        bodyGoalCount: Int,
        skinProfileCount: Int,
        targets: [FaceTarget],
        checkIns: [FaceCheckIn],
        failure: String?
    )
}

private struct TodayStatusPill: View {
    let label: String
    let systemName: String

    var body: some View {
        Group {
            if #available(iOS 26.0, *) {
                content
                    .axisGlass(.regular, in: Capsule(), fallback: Tokens.surface)
            } else {
                content
                    .background(Tokens.surface, in: Capsule())
            }
        }
        .accessibilityElement(children: .combine)
    }

    private var content: some View {
        HStack(spacing: 6) {
            Image(systemName: systemName)
                .font(.system(size: 11, weight: .bold))
            Text(label)
                .font(AxisFont.text(11.5, .bold))
        }
        .foregroundStyle(Tokens.ink)
        .padding(.horizontal, 13)
        .frame(minHeight: 40)
    }
}

private struct TodayDestinationGlyph: View {
    let tint: Color

    var body: some View {
        Group {
            if #available(iOS 26.0, *) {
                glyph
                    .axisGlass(
                        .regular.tint(tint.opacity(0.22)).interactive(),
                        in: Circle(),
                        // The tint carries the module's identity here, so the
                        // opaque fallback keeps it rather than going neutral.
                        fallback: tint.opacity(0.22)
                    )
            } else {
                glyph
                    .background(tint.opacity(0.14), in: Circle())
            }
        }
    }

    private var glyph: some View {
        Image(systemName: "chevron.forward")
            .font(.system(size: 13, weight: .bold))
            .foregroundStyle(tint)
            .frame(width: 42, height: 42)
    }
}

private extension TodayModuleID {
    var title: String {
        switch self {
        case .body: "Body"
        case .face: "Face"
        }
    }

    var systemName: String {
        switch self {
        case .body: "figure.stand"
        case .face: "face.smiling"
        }
    }

    var accentColor: Color {
        switch self {
        case .body: Module.body.accent.accent
        case .face: Module.face.accent.accent
        }
    }

    var deepColor: Color {
        switch self {
        case .body: Module.body.accent.deep
        case .face: Module.face.accent.deep
        }
    }

    var tintColor: Color {
        switch self {
        case .body: Module.body.accent.tint
        case .face: Module.face.accent.tint
        }
    }

    var destination: TodayDestination {
        switch self {
        case .body: .bodyDashboard
        case .face: .faceDashboard
        }
    }

    var goalDestination: TodayDestination {
        switch self {
        case .body: .bodyGoalSetup
        case .face: .faceGoalSetup
        }
    }

    var startTitle: String {
        switch self {
        case .body: "Choose what you want to track"
        case .face: "Choose something worth noticing"
        }
    }

    var startDetail: String {
        switch self {
        case .body:
            "Set a Body focus such as composition, measurements, symmetry, or posture. Your first Body scan becomes its reference."
        case .face:
            "Set a specific Face focus, then take a repeatable first photo. That photo becomes the reference for future check-ins."
        }
    }
}

private extension TodayAttentionKind {
    var systemName: String {
        switch self {
        case .sourceFailure: "exclamationmark.triangle.fill"
        case .recoveredData: "arrow.counterclockwise.circle"
        case .comparisonFailure: "doc.badge.exclamationmark"
        case .captureQuality: "camera.metering.center.weighted"
        case .overdue: "calendar.badge.exclamationmark"
        case .dueToday: "calendar"
        case .negativeChange: "waveform.path.ecg"
        }
    }
}
