import SwiftUI

private struct TrackerRow: Identifiable {
    var target: FaceTarget
    var checkIns: [FaceCheckIn]
    var headlineText: String
    var cadenceInfo: CadenceInfo
    var id: String { target.id }

    var latest: FaceCheckIn? { checkIns.last }
}

private struct LocalHistoryFailure: View {
    let message: String
    let retry: () -> Void
    @Environment(\.accent) private var accent

    var body: some View {
        Card(style: .tint) {
            VStack(alignment: .leading, spacing: 8) {
                Text("Local history unavailable")
                    .font(AxisFont.display(18, .heavy))
                Text(message)
                    .font(AxisFont.text(13, .medium))
                    .fixedSize(horizontal: false, vertical: true)
                Button("Try again", action: retry)
                    .font(AxisFont.text(13.5, .bold))
                    .foregroundStyle(accent.deep)
                    .frame(minWidth: 96, minHeight: 44, alignment: .leading)
                    .contentShape(Rectangle())
                    .buttonStyle(.glass)
                    .buttonBorderShape(.capsule)
            }
        }
    }
}

/// The daily orientation surface.
///
/// Today deliberately leads with meaning rather than measurements: the next
/// useful action, what the history supports saying, and why Axis is or is not
/// confident yet. Counts sit underneath as evidence, never as the headline.
private struct LegacyTodayDashboardView: View {
    let accountID: String
    var openBody: () -> Void
    var openFace: () -> Void

    @EnvironmentObject private var model: AppModel
    @AppStorage private var completedFirstFocusCoach: Bool
    @State private var rows: [TrackerRow] = []
    @State private var bodyGoals: [BodyGoal] = []
    @State private var loaded = false
    @State private var loadError: String?
    @State private var showingCreateGoal = false
    @State private var opensBodyAfterGoalCreation = false

    init(
        accountID: String,
        openBody: @escaping () -> Void,
        openFace: @escaping () -> Void
    ) {
        self.accountID = accountID
        self.openBody = openBody
        self.openFace = openFace
        _completedFirstFocusCoach = AppStorage(
            wrappedValue: false,
            "axis.today.first-focus-coach.\(AccountStore.accountKey(for: accountID))"
        )
    }

    private var dueRows: [TrackerRow] {
        rows.filter { $0.cadenceInfo.state != .waiting }
    }

    private var completedToday: [TrackerRow] {
        rows
            .filter { row in
                guard let latest = row.latest else { return false }
                return Calendar.current.isDateInToday(latest.at)
            }
            .sorted { ($0.latest?.at ?? .distantPast) > ($1.latest?.at ?? .distantPast) }
    }

    private var focus: TrackerRow? {
        dueRows.first ?? rows.max { left, right in
            (left.latest?.at ?? left.target.createdAt) < (right.latest?.at ?? right.target.createdAt)
        }
    }

    private var showsFirstFocusCoach: Bool {
        loaded
            && loadError == nil
            && rows.isEmpty
            && bodyGoals.isEmpty
            && !completedFirstFocusCoach
    }

    var body: some View {
        NavigationStack {
            Screen {
                todayHeader

                if !loaded {
                    loadingState
                } else if let loadError {
                    LocalHistoryFailure(message: loadError) {
                        Task { await reload() }
                    }
                } else if rows.isEmpty && bodyGoals.isEmpty {
                    firstRun
                } else if rows.isEmpty {
                    bodyGoalOverview
                } else {
                    dailyAgenda
                    if let focus {
                        progressStory(focus)
                        evidence(for: focus)
                        noticed(for: focus)
                    }
                }
            }
            .navigationBarHidden(true)
            .allowsHitTesting(!showsFirstFocusCoach)
            .accessibilityHidden(showsFirstFocusCoach)
            .fullScreenCover(
                isPresented: $showingCreateGoal,
                onDismiss: finishGoalCreation
            ) {
                CreateFaceGoalView(
                    showsModulePicker: true,
                    onBodyCreated: { goal in
                        bodyGoals.removeAll { $0.id == goal.id }
                        bodyGoals.insert(goal, at: 0)
                        opensBodyAfterGoalCreation = true
                    }
                ) { _ in
                    reload()
                }
            }
            .task { await reload() }
            .refreshable { await reload() }
        }
        .overlay {
            if showsFirstFocusCoach {
                FirstFocusCoachOverlay(
                    openBody: {
                        completedFirstFocusCoach = true
                        openBody()
                    },
                    openFace: {
                        completedFirstFocusCoach = true
                        openFace()
                    }
                )
                .transition(.opacity)
            }
        }
        .axisAnimation(.easeInOut(duration: 0.22), value: showsFirstFocusCoach)
        .module(.body)
    }

    private var todayHeader: some View {
        VStack(alignment: .leading, spacing: 7) {
            HStack(alignment: .center) {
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

                Spacer(minLength: 12)

                if loaded && !rows.isEmpty {
                    HStack(spacing: 6) {
                        if dueRows.isEmpty {
                            Image(systemName: "checkmark")
                                .font(.system(size: 12, weight: .bold))
                            Text("On track")
                        } else {
                            Text("\(dueRows.count)")
                                .font(AxisFont.display(20, .heavy))
                            Text("due")
                        }
                    }
                    .font(AxisFont.text(11, .bold))
                    .foregroundStyle(Module.body.accent.deep)
                    .padding(.horizontal, 14)
                    .frame(height: 42)
                    .background(Module.body.accent.tint, in: Capsule())
                    .accessibilityElement(children: .combine)
                }
            }

            if loaded, let focus {
                Text("Day \(journeyDay) · Focus: \(focus.target.label)")
                    .font(AxisFont.text(13, .medium))
                    .foregroundStyle(Tokens.textMuted2)
                    .lineLimit(2)
            }
        }
    }

    private var loadingState: some View {
        VStack(spacing: 10) {
            RoundedRectangle(cornerRadius: Tokens.rCard, style: .continuous)
                .fill(Tokens.surface)
                .frame(height: 126)
            RoundedRectangle(cornerRadius: Tokens.rTile, style: .continuous)
                .fill(Tokens.surface)
                .frame(height: 142)
        }
        .accessibilityElement()
        .accessibilityLabel("Loading today's dashboard")
    }

    private var firstRun: some View {
        VStack(alignment: .leading, spacing: 12) {
            Button {
                showingCreateGoal = true
            } label: {
                VStack(alignment: .leading, spacing: 11) {
                    Overline("Start here", tint: .white)
                    Text("Choose something\nworth noticing")
                        .font(AxisFont.display(28, .heavy))
                        .tracking(-0.6)
                        .foregroundStyle(.white)
                    Text("Choose a Face or Body focus. Your first matching scan becomes the reference, and Axis helps you repeat it consistently.")
                        .font(AxisFont.text(13.5, .medium))
                        .lineSpacing(5)
                        .foregroundStyle(.white)
                    HStack {
                        Text("Set my first focus")
                            .font(AxisFont.display(16, .heavy))
                        Spacer()
                        Image(systemName: "arrow.right")
                            .font(.system(size: 16, weight: .bold))
                            .frame(width: 44, height: 44)
                            .foregroundStyle(Module.body.accent.deep)
                            .background(.white, in: Circle())
                    }
                    .foregroundStyle(.white)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(18)
                .background(
                    Module.body.accent.deep,
                    in: RoundedRectangle(cornerRadius: Tokens.rCard, style: .continuous)
                )
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Set my first focus")

            Button(action: openBody) {
                HStack {
                    VStack(alignment: .leading, spacing: 3) {
                        Text("Interested in body tracking?")
                            .font(AxisFont.text(14, .bold))
                            .foregroundStyle(Tokens.ink)
                        Text("Explore the guided Body module")
                            .font(AxisFont.text(12.5, .medium))
                            .foregroundStyle(Tokens.textMuted)
                    }
                    Spacer()
                    Image(systemName: "arrow.right")
                        .font(.system(size: 14, weight: .bold))
                        .foregroundStyle(Module.body.accent.deep)
                }
                .padding(.vertical, 15)
                .padding(.horizontal, 17)
                .background(Tokens.surface, in: RoundedRectangle(cornerRadius: Tokens.rCardSm, style: .continuous))
            }
            .buttonStyle(.plain)
        }
    }

    private var bodyGoalOverview: some View {
        VStack(alignment: .leading, spacing: 12) {
            SectionLabel("Body focus")

            if let goal = bodyGoals.first {
                Card(style: .tint) {
                    VStack(alignment: .leading, spacing: 7) {
                        Overline("Body goal", tint: Module.body.accent.deep)
                        Text(goal.label)
                            .font(AxisFont.display(22, .heavy))
                            .foregroundStyle(Tokens.ink)
                            .fixedSize(horizontal: false, vertical: true)
                        Text("\(goal.category.displayName) · \(goal.cadence.displayName)")
                            .font(AxisFont.text(13, .medium))
                            .foregroundStyle(Tokens.textMuted2)
                    }
                }
            }

            PrimaryButton(title: "Open Body", action: openBody)

            TextButton(title: "Add a Face goal") {
                showingCreateGoal = true
            }
        }
    }

    @ViewBuilder
    private var dailyAgenda: some View {
        SectionLabel("Today's focus")

        if let primary = dueRows.first {
            Button(action: openFace) {
                primaryAction(primary)
            }
            .buttonStyle(.plain)

            ForEach(Array(dueRows.dropFirst())) { row in
                Button(action: openFace) {
                    secondaryAction(row)
                }
                .buttonStyle(.plain)
            }
        } else {
            Card(style: .tint) {
                HStack(spacing: 13) {
                    Image(systemName: "checkmark")
                        .font(.system(size: 15, weight: .bold))
                        .foregroundStyle(.white)
                        .frame(width: 36, height: 36)
                        .background(Module.body.accent.accent, in: Circle())
                    VStack(alignment: .leading, spacing: 3) {
                        Text("You're caught up")
                            .font(AxisFont.display(18, .heavy))
                        Text("Nothing needs another photo today.")
                            .font(AxisFont.text(12.5, .medium))
                            .opacity(0.78)
                    }
                }
            }
        }

        ForEach(completedToday) { row in
            Button(action: openFace) {
                completedAction(row)
            }
            .buttonStyle(.plain)
        }

    }

    private func primaryAction(_ row: TrackerRow) -> some View {
        HStack(alignment: .center, spacing: 14) {
            VStack(alignment: .leading, spacing: 6) {
                Overline(row.cadenceInfo.state == .noBaseline ? "Set your baseline" : "Check-in due", tint: .white)
                Text(row.target.label)
                    .font(AxisFont.display(24, .heavy))
                    .foregroundStyle(.white)
                    .lineLimit(2)
                Text(row.cadenceInfo.state == .noBaseline
                     ? "One photo · about 30 sec"
                     : "Repeat the same view · about 30 sec")
                    .font(AxisFont.text(13, .medium))
                    .foregroundStyle(.white)
            }
            Spacer(minLength: 4)
            Image(systemName: "arrow.right")
                .font(.system(size: 17, weight: .bold))
                .foregroundStyle(Module.face.accent.accent)
                .frame(width: 44, height: 44)
                .background(.white, in: Circle())
        }
        .padding(.vertical, 17)
        .padding(.horizontal, 18)
        .background(Module.face.accent.accent, in: RoundedRectangle(cornerRadius: Tokens.rCard, style: .continuous))
        .accessibilityElement(children: .combine)
        .accessibilityLabel("\(row.target.label), \(row.cadenceInfo.label)")
        .accessibilityHint("Opens the Face tab, where you can start this check-in")
    }

    private func secondaryAction(_ row: TrackerRow) -> some View {
        HStack(spacing: 12) {
            VStack(alignment: .leading, spacing: 4) {
                Text(row.target.label)
                    .font(AxisFont.display(18, .heavy))
                    .foregroundStyle(Tokens.ink)
                Text(row.cadenceInfo.label)
                    .font(AxisFont.text(12.5, .medium))
                    .foregroundStyle(Tokens.textMuted)
            }
            Spacer()
            Image(systemName: "arrow.right")
                .font(.system(size: 14, weight: .bold))
                .foregroundStyle(.white)
                .frame(width: 34, height: 34)
                .background(Module.face.accent.accent, in: Circle())
        }
        .padding(.vertical, 15)
        .padding(.horizontal, 18)
        .background(Tokens.surface, in: RoundedRectangle(cornerRadius: Tokens.rCardSm, style: .continuous))
        .accessibilityElement(children: .combine)
        .accessibilityLabel("\(row.target.label), \(row.cadenceInfo.label)")
        .accessibilityHint("Opens the Face tab, where you can start this check-in")
    }

    private func completedAction(_ row: TrackerRow) -> some View {
        HStack(spacing: 12) {
            VStack(alignment: .leading, spacing: 4) {
                Text(row.target.label)
                    .font(AxisFont.display(18, .heavy))
                    .foregroundStyle(Tokens.ink)
                if let latest = row.latest {
                    Text("Checked in \(Self.clock.string(from: latest.at))")
                        .font(AxisFont.text(12.5, .medium))
                        .foregroundStyle(Tokens.textMuted)
                }
            }
            Spacer()
            Image(systemName: "checkmark")
                .font(.system(size: 14, weight: .bold))
                .foregroundStyle(.white)
                .frame(width: 34, height: 34)
                .background(Module.face.accent.accent, in: Circle())
        }
        .padding(.vertical, 15)
        .padding(.horizontal, 18)
        .background(Tokens.surface, in: RoundedRectangle(cornerRadius: Tokens.rCardSm, style: .continuous))
        .accessibilityElement(children: .combine)
        .accessibilityHint("Opens this progress in the Face tab")
    }

    private func progressStory(_ row: TrackerRow) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            SectionLabel("Your progress")
                .padding(.bottom, 10)

            Button(action: openFace) {
                VStack(alignment: .leading, spacing: 9) {
                    Overline(row.target.label, tint: Module.face.accent.light)
                    Text(storyTitle(for: row))
                        .font(AxisFont.display(25, .heavy))
                        .tracking(-0.45)
                        .foregroundStyle(.white)
                        .fixedSize(horizontal: false, vertical: true)
                    Text(storyDetail(for: row))
                        .font(AxisFont.text(13.5, .medium))
                        .lineSpacing(5)
                        .foregroundStyle(Tokens.onInk)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.vertical, 17)
                .padding(.horizontal, 18)
                .background(Tokens.ink, in: RoundedRectangle(cornerRadius: Tokens.rTile, style: .continuous))
            }
            .buttonStyle(.plain)
            .accessibilityElement(children: .combine)
            .accessibilityLabel("\(row.target.label). \(storyTitle(for: row)). \(storyDetail(for: row))")
            .accessibilityHint("Opens the Face tab to view the full history for \(row.target.label)")
        }
    }

    private func evidence(for row: TrackerRow) -> some View {
        let observedDays = observationDays(for: row)
        let comparable = row.checkIns.filter { $0.verdict != nil }.count

        return VStack(alignment: .leading, spacing: 10) {
            SectionLabel("Evidence so far")
            HStack(spacing: 10) {
                evidenceTile(
                    value: "\(row.checkIns.count)",
                    label: row.checkIns.count == 1 ? "check-in" : "check-ins"
                )
                evidenceTile(
                    value: comparable == 0 ? "—" : "\(comparable)",
                    label: comparable == 1 ? "comparable read" : "comparable reads",
                    tinted: true
                )
            }
            if observedDays > 0 {
                Text("Observed across \(observedDays) \(observedDays == 1 ? "day" : "days"). The story above is limited to what those check-ins support.")
                    .font(AxisFont.text(12, .medium))
                    .foregroundStyle(Tokens.textMuted)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.bottom, 4)
            }
        }
    }

    private func evidenceTile(value: String, label: String, tinted: Bool = false) -> some View {
        VStack(alignment: .leading, spacing: 5) {
            Text(value)
                .font(AxisFont.display(31, .heavy))
                .tracking(-0.7)
                .foregroundStyle(tinted ? Module.face.accent.accent : Tokens.ink)
            Text(label)
                .font(AxisFont.text(12, .semibold))
                .foregroundStyle(tinted ? Module.face.accent.deep.opacity(0.72) : Tokens.textMuted)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.vertical, 15)
        .padding(.horizontal, 16)
        .background(
            tinted ? Module.face.accent.tint : Tokens.surface,
            in: RoundedRectangle(cornerRadius: Tokens.rTile, style: .continuous)
        )
        .accessibilityElement(children: .combine)
    }

    private func noticed(for row: TrackerRow) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            SectionLabel("What Axis noticed")
            Card(style: .tint, radius: Tokens.rCardSm) {
                HStack(alignment: .top, spacing: 12) {
                    Image(systemName: noticeIcon(for: row))
                        .font(.system(size: 14, weight: .bold))
                        .foregroundStyle(Module.body.accent.deep)
                        .frame(width: 32, height: 32)
                        .background(.white.opacity(0.72), in: Circle())
                    Text(noticeText(for: row))
                        .font(AxisFont.text(13.5, .medium))
                        .lineSpacing(4)
                        .foregroundStyle(Module.body.accent.deep)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
        }
    }

    private func storyTitle(for row: TrackerRow) -> String {
        guard !row.checkIns.isEmpty else { return "Start with a reference" }
        guard row.checkIns.count > 1 else { return "Your baseline is ready" }

        switch summarise(row.checkIns).direction {
        case .better: return "Moving in the right direction"
        case .worse: return "Worth a closer look"
        case .flat: return "Holding steady for now"
        case .unknown: return "Building a reliable signal"
        }
    }

    private func storyDetail(for row: TrackerRow) -> String {
        if row.checkIns.isEmpty {
            return "Your first photo establishes the view Axis will compare against. Nothing is estimated before that reference exists."
        }
        if row.checkIns.count == 1 {
            return "One more comparable check-in is needed before Axis can describe a direction. Keep the distance and light similar."
        }
        return row.headlineText
    }

    private func noticeText(for row: TrackerRow) -> String {
        if let latest = row.latest, latest.error != nil {
            return "Your last photo was saved, but it could not be compared. The history is intact; the next comparable check-in can still continue the record."
        }
        if let metrics = row.latest?.metrics, metrics.blocked || metrics.warned {
            return "Framing or light changed on the last check-in. Match your earlier distance next time so capture conditions do not masquerade as progress."
        }
        switch row.cadenceInfo.state {
        case .noBaseline:
            return "The first check-in is for orientation, not a score. Use a view you can comfortably repeat."
        case .due:
            return "A check-in is useful now. Use the same spot and light; repeatability matters more than making the photo look perfect."
        case .waiting:
            return "\(row.cadenceInfo.label). Checking again too soon is more likely to show capture noise than a meaningful change."
        }
    }

    private func noticeIcon(for row: TrackerRow) -> String {
        if row.latest?.error != nil { return "exclamationmark" }
        if let metrics = row.latest?.metrics, metrics.blocked || metrics.warned {
            return "camera.metering.center.weighted"
        }
        return row.cadenceInfo.state == .waiting ? "clock" : "viewfinder"
    }

    private var journeyDay: Int {
        guard let start = rows.map(\.target.createdAt).min() else { return 1 }
        let calendar = Calendar.current
        let days = calendar.dateComponents(
            [.day],
            from: calendar.startOfDay(for: start),
            to: calendar.startOfDay(for: Date())
        ).day ?? 0
        return max(1, days + 1)
    }

    private func observationDays(for row: TrackerRow) -> Int {
        guard let first = row.checkIns.first, let last = row.checkIns.last else { return 0 }
        return max(1, Calendar.current.dateComponents(
            [.day],
            from: Calendar.current.startOfDay(for: first.at),
            to: Calendar.current.startOfDay(for: last.at)
        ).day.map { $0 + 1 } ?? 1)
    }

    @MainActor
    private func reload() async {
        guard let vault = model.store else { return }
        do {
            let targets = try await FaceStore.listTargets(in: vault)
            let savedBodyGoals = try await BodyGoalStore.list(in: vault)
            var built: [TrackerRow] = []
            for target in targets {
                let checkIns = try await FaceStore.listCheckIns(targetId: target.id, in: vault)
                built.append(TrackerRow(
                    target: target,
                    checkIns: checkIns,
                    headlineText: headline(for: checkIns, label: target.label),
                    cadenceInfo: cadence(for: target, checkIns: checkIns, now: Date())
                ))
            }
            rows = built.sorted { byUrgency($0.cadenceInfo, $1.cadenceInfo) }
            bodyGoals = savedBodyGoals
            loadError = nil
            loaded = true
        } catch {
            loadError = "Today's record could not be loaded."
            loaded = true
        }
    }

    private func reload() {
        Task { await reload() }
    }

    private func finishGoalCreation() {
        guard opensBodyAfterGoalCreation else { return }
        opensBodyAfterGoalCreation = false
        completedFirstFocusCoach = true
        openBody()
    }

    private static let headerDate: DateFormatter = {
        let formatter = DateFormatter()
        formatter.setLocalizedDateFormatFromTemplate("EEE d MMM")
        return formatter
    }()

    private static let clock: DateFormatter = {
        let formatter = DateFormatter()
        formatter.timeStyle = .short
        formatter.dateStyle = .none
        return formatter
    }()
}

/// Account-scoped first-run guidance. This overlay belongs to the Today
/// content, not the app shell, so the native tab bar remains visible and
/// usable while the rest of Today is intentionally unavailable.
private struct FirstFocusCoachOverlay: View {
    var openBody: () -> Void
    var openFace: () -> Void

    var body: some View {
        ZStack {
            Color.black.opacity(0.58)
                .ignoresSafeArea(edges: .top)

            VStack(spacing: 18) {
                Spacer()

                VStack(alignment: .leading, spacing: 8) {
                    Overline("Start here", tint: Module.body.accent.deep)
                    Text("Set your first focus")
                        .font(AxisFont.display(27, .heavy))
                        .tracking(-0.5)
                        .foregroundStyle(Tokens.ink)
                    Text("Choose Body for full-body progress or Face for something specific you want to watch.")
                        .font(AxisFont.text(13.5, .medium))
                        .lineSpacing(4)
                        .foregroundStyle(Tokens.textMuted2)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(18)
                .background(.white, in: RoundedRectangle(cornerRadius: Tokens.rCard, style: .continuous))
                .padding(.horizontal, 18)

                Spacer()

                HStack(alignment: .bottom, spacing: 0) {
                    Color.clear
                        .frame(maxWidth: .infinity, minHeight: 88)

                    destinationPointer(
                        title: "Body",
                        tint: Module.body.accent.accent,
                        action: openBody
                    )

                    destinationPointer(
                        title: "Face",
                        tint: Module.face.accent.accent,
                        action: openFace
                    )

                    Color.clear
                        .frame(maxWidth: .infinity, minHeight: 88)
                }
                .padding(.horizontal, 4)
                .padding(.bottom, 7)
            }
        }
        .accessibilityElement(children: .contain)
        .accessibilityLabel("Choose your first focus. Select Body or Face below.")
    }

    private func destinationPointer(
        title: String,
        tint: Color,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            VStack(spacing: 7) {
                Image(systemName: "arrow.down")
                    .font(.system(size: 17, weight: .heavy))
                    .foregroundStyle(tint)
                    .frame(width: 46, height: 46)
                    .background(.ultraThinMaterial, in: Circle())
                    .overlay(Circle().stroke(.white.opacity(0.5), lineWidth: 0.75))
                Text(title)
                    .font(AxisFont.text(12.5, .bold))
                    .foregroundStyle(.white)
            }
            .frame(maxWidth: .infinity, minHeight: 88)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Open \(title)")
        .accessibilityHint("Dismisses this guide and opens the \(title) tab")
    }
}

/// Which slice of the trackers a list is showing.
///
/// Today answers "what should I do now"; the module tab answers "what am I
/// watching". Same rows, different question, so the same list serves both
/// rather than two screens drifting apart.
enum TrackerScope {
    case due, all

    var title: String { self == .due ? "Today" : "Face" }
    var module: Module { self == .due ? .body : .face }
}

struct TrackerListView: View {
    let scope: TrackerScope

    @EnvironmentObject private var model: AppModel
    @State private var rows: [TrackerRow] = []
    @State private var loaded = false
    @State private var loadError: String?
    @State private var showingCreateGoal = false
    @State private var scanTargetId: String?
    @State private var showingScanTargetPicker = false
    @State private var showingNoGoalAlert = false
    @State private var latestSkinCode: String?

    private var visible: [TrackerRow] {
        scope == .all ? rows : rows.filter { $0.cadenceInfo.state != .waiting }
    }

    var body: some View {
        NavigationStack {
            Screen {
                Overline("Axis", tint: scope.module.accent.deep)
                ScreenTitle(scope.title)

                // Skin analysis answers a different question from a tracker:
                // what the skin is like, rather than whether one goal changed.
                if scope == .all {
                    faceActions

                    NavigationLink {
                        SkinView()
                    } label: {
                        skinCard
                    }
                    .buttonStyle(.plain)
                    .accessibilityHint("Opens your skin type, readings and routine")
                }

                if !loaded {
                    ProgressView("Opening Face history…")
                        .font(AxisFont.text(13, .medium))
                        .frame(maxWidth: .infinity, minHeight: 96)
                } else if let loadError {
                    LocalHistoryFailure(message: loadError) {
                        Task { await reload() }
                    }
                } else if rows.isEmpty {
                    emptyState
                } else if visible.isEmpty {
                    Card {
                        VStack(alignment: .leading, spacing: 6) {
                            Text("Nothing due")
                                .font(AxisFont.display(18, .heavy))
                            Text("Everything you are watching has been checked in recently. Coming back too soon mostly produces \u{201c}no change\u{201d}.")
                                .font(AxisFont.text(13, .medium))
                                .foregroundStyle(Tokens.textMuted2)
                        }
                    }
                } else {
                    ForEach(visible) { row in
                        NavigationLink {
                            FaceCheckView(targetId: row.target.id, onChanged: reload)
                        } label: {
                            trackerCard(row)
                        }
                        .buttonStyle(.plain)
                        .accessibilityElement(children: .combine)
                        .accessibilityLabel("\(row.target.label), \(row.cadenceInfo.label)")
                        .accessibilityHint("Opens the scan history and check-in camera")
                    }
                }
            }
            .navigationBarHidden(true)
            .fullScreenCover(isPresented: $showingCreateGoal) {
                CreateFaceGoalView { _ in
                    reload()
                }
            }
            .navigationDestination(item: $scanTargetId) { targetId in
                FaceCheckView(targetId: targetId, onChanged: reload)
            }
            .confirmationDialog(
                "Choose a goal to scan",
                isPresented: $showingScanTargetPicker,
                titleVisibility: .visible
            ) {
                ForEach(rows) { row in
                    Button(row.target.label) {
                        scanTargetId = row.target.id
                    }
                }
                Button("Cancel", role: .cancel) {}
            } message: {
                Text("Your new photo will be added to the goal you choose.")
            }
            .alert("Set a goal first", isPresented: $showingNoGoalAlert) {
                Button("Set a goal") { showingCreateGoal = true }
                Button("Not now", role: .cancel) {}
            } message: {
                Text("A scan needs a goal so Axis knows which progress history it belongs to.")
            }
            .task { await reload() }
            .refreshable { await reload() }
        }
        .module(scope.module)
    }

    private var skinCard: some View {
        Card(style: .tint) {
            VStack(alignment: .leading, spacing: 4) {
                Text("Skin analysis")
                    .font(AxisFont.display(20, .heavy))
                Text(skinSubtitle)
                    .font(AxisFont.text(13, .medium))
                    .foregroundStyle(Tokens.textMuted2)
            }
        }
    }

    private var skinSubtitle: String {
        guard let code = latestSkinCode else {
            return "No reading yet — scan on bare skin to build one"
        }
        return "\(code) · type, fourteen readings and a plan"
    }

    private var faceActions: some View {
        ViewThatFits(in: .horizontal) {
            HStack(spacing: 11) {
                scanAction
                goalAction
            }

            VStack(spacing: 10) {
                scanAction
                goalAction
            }
        }
        .padding(.bottom, 2)
        .accessibilityElement(children: .contain)
    }

    private var scanAction: some View {
        Button(action: startScan) {
            HStack(spacing: 9) {
                Image(systemName: "plus")
                    .font(.system(size: 15, weight: .heavy))
                    .frame(width: 34, height: 34)
                Text("New scan")
                    .font(AxisFont.text(14, .bold))
            }
            .frame(maxWidth: .infinity, minHeight: 52)
            .padding(.horizontal, 11)
            .contentShape(RoundedRectangle(cornerRadius: Tokens.rCardSm, style: .continuous))
        }
        .buttonStyle(.glassProminent)
        .buttonBorderShape(.roundedRectangle(radius: Tokens.rCardSm))
        .tint(Module.face.accent.accent)
        .disabled(!loaded || loadError != nil)
        .accessibilityLabel("New Face scan")
        .accessibilityHint("Choose the goal this scan should update")
    }

    private var goalAction: some View {
        Button {
            showingCreateGoal = true
        } label: {
            HStack(spacing: 8) {
                Image(systemName: "scope")
                    .font(.system(size: 15, weight: .bold))
                Text("Set a goal")
                    .font(AxisFont.text(14, .bold))
            }
            .foregroundStyle(Module.face.accent.deep)
            .frame(maxWidth: .infinity, minHeight: 52)
            .padding(.horizontal, 11)
            .contentShape(RoundedRectangle(cornerRadius: Tokens.rCardSm, style: .continuous))
        }
        .buttonStyle(.glass)
        .buttonBorderShape(.roundedRectangle(radius: Tokens.rCardSm))
        .disabled(!loaded || loadError != nil)
        .accessibilityHint("Creates something new to track without opening the camera")
    }

    private func startScan() {
        switch rows.count {
        case 0:
            showingNoGoalAlert = true
        case 1:
            scanTargetId = rows[0].target.id
        default:
            showingScanTargetPicker = true
        }
    }

    private func trackerCard(_ row: TrackerRow) -> some View {
        Card {
            VStack(alignment: .leading, spacing: 6) {
                HStack(alignment: .firstTextBaseline) {
                    Text(row.target.label)
                        .font(AxisFont.display(20, .heavy))
                        .foregroundStyle(Tokens.ink)
                    Spacer()
                    if row.cadenceInfo.state != .waiting {
                        Chip(row.cadenceInfo.state == .noBaseline ? "Start" : "Due")
                    }
                }
                Text(row.headlineText)
                    .font(AxisFont.text(13.5, .medium))
                    .foregroundStyle(Tokens.textMuted2)
                    .frame(maxWidth: .infinity, alignment: .leading)
                if row.cadenceInfo.state == .waiting {
                    Text(row.cadenceInfo.label)
                        .font(AxisFont.text(12, .medium))
                        .foregroundStyle(Tokens.textFaint)
                }
            }
        }
    }

    private var emptyState: some View {
        VStack(alignment: .leading, spacing: 12) {
            Card(style: .tint) {
                VStack(alignment: .leading, spacing: 8) {
                    Text("Set a goal, then add your first scan")
                        .font(AxisFont.display(20, .heavy))
                    Text("Choose something specific, such as acne or under-eye puffiness. Your first scan becomes the reference, and every later one is compared against it.")
                        .font(AxisFont.text(13.5, .medium))
                }
            }
        }
    }

    @MainActor
    private func reload() async {
        guard let vault = model.store else {
            loadError = "This account's local record is unavailable."
            loaded = true
            return
        }
        loaded = false
        loadError = nil
        do {
            let targets = try await FaceStore.listTargets(in: vault)
            var built: [TrackerRow] = []
            for target in targets {
                let checkIns = try await FaceStore.listCheckIns(targetId: target.id, in: vault)
                built.append(TrackerRow(
                    target: target,
                    checkIns: checkIns,
                    headlineText: headline(for: checkIns, label: target.label),
                    cadenceInfo: cadence(for: target, checkIns: checkIns, now: Date())
                ))
            }
            rows = built.sorted { byUrgency($0.cadenceInfo, $1.cadenceInfo) }
            latestSkinCode = try await SkinStore.latest(in: vault)?.code
            loadError = nil
            loaded = true
        } catch {
            loadError = error.localizedDescription
            loaded = true
        }
    }

    private func reload() {
        Task { await reload() }
    }
}

private enum GoalCreationModule: String, CaseIterable, Identifiable, Hashable {
    case face
    case body

    var id: String { rawValue }
    var title: String { self == .face ? "Face goal" : "Body goal" }
    var module: Module { self == .face ? .face : .body }
}

struct CreateFaceGoalView: View {
    @EnvironmentObject private var model: AppModel
    @Environment(\.dismiss) private var dismiss
    @State private var selectedModule: GoalCreationModule = .face
    @State private var faceLabel = ""
    @State private var bodyLabel = ""
    @State private var faceCategory: FaceTrackingCategory = .acne
    @State private var bodyCategory: BodyGoalCategory = .bodyComposition
    @State private var faceCadence: CadenceChoice = .everyThreeDays
    @State private var bodyCadence: BodyGoalCadence = .everyTwoWeeks
    @State private var isSaving = false
    @State private var errorMessage: String?
    @FocusState private var labelIsFocused: Bool
    /// The edit button scales in, which is what Reduce Motion asks not to
    /// happen.
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    private let showsModulePicker: Bool
    private let onBodyCreated: (BodyGoal) -> Void
    private let onCreated: (String) -> Void

    init(
        showsModulePicker: Bool = false,
        onBodyCreated: @escaping (BodyGoal) -> Void = { _ in },
        onCreated: @escaping (String) -> Void
    ) {
        self.showsModulePicker = showsModulePicker
        self.onBodyCreated = onBodyCreated
        self.onCreated = onCreated
    }

    var body: some View {
        NavigationStack {
            ZStack {
                Tokens.bg.ignoresSafeArea()

                Screen {
                    HStack {
                        GlassIconButton(
                            systemName: "chevron.left",
                            accessibilityLabel: "Close new goal"
                        ) {
                            dismiss()
                        }
                        .disabled(isSaving)

                        Spacer()
                    }

                    if showsModulePicker {
                        modulePicker
                    }

                    Overline(selectedModule.title, tint: accent.deep)
                    ScreenTitle("Track something new")

                    categoryPicker
                    goalField
                    cadencePicker

                    if let errorMessage {
                        Text(errorMessage)
                            .font(AxisFont.text(12.5, .medium))
                            .foregroundStyle(.red)
                            .accessibilityLabel("Could not create goal. \(errorMessage)")
                    }

                    PrimaryButton(title: "Save goal", busy: isSaving, action: create)
                        .disabled(isSaving || trimmedLabel.isEmpty)
                        .padding(.top, 4)
                }
                .scrollDismissesKeyboard(.interactively)
                .toolbar {
                    ToolbarItemGroup(placement: .keyboard) {
                        Spacer()
                        Button("Done") {
                            finishLabelEditing()
                        }
                        .font(AxisFont.text(14, .bold))
                    }
                }
            }
            .navigationBarHidden(true)
        }
        .presentationBackground(Tokens.bg)
        .interactiveDismissDisabled(isSaving)
        .module(selectedModule.module)
        .onChange(of: selectedModule) { _, _ in
            finishLabelEditing()
            errorMessage = nil
        }
    }

    private var modulePicker: some View {
        GlassSegmented(
            options: GoalCreationModule.allCases,
            label: { $0.title },
            selection: $selectedModule,
            accessibilityLabel: "Goal type"
        )
        .frame(maxWidth: Tokens.actionMaxWidth)
        .frame(maxWidth: .infinity)
        .disabled(isSaving)
        .accessibilityValue(selectedModule.title)
    }

    @ViewBuilder
    private var categoryPicker: some View {
        switch selectedModule {
        case .face:
            faceCategoryPicker
        case .body:
            bodyCategoryPicker
        }
    }

    private var faceCategoryPicker: some View {
        VStack(alignment: .leading, spacing: 7) {
            fieldLabel("What type of change?")

            Menu {
                ForEach(FaceTrackingCategory.allCases) { option in
                    Button {
                        faceCategory = option
                    } label: {
                        if option == faceCategory {
                            Label(option.displayName, systemImage: "checkmark")
                        } else {
                            Text(option.displayName)
                        }
                    }
                }
            } label: {
                dropdownLabel(faceCategory.displayName)
            }
            .buttonStyle(.glass)
            .buttonBorderShape(.roundedRectangle(radius: Tokens.rCardSm))
            .accessibilityLabel("Type of Face goal")
            .accessibilityValue(faceCategory.displayName)
        }
    }

    private var bodyCategoryPicker: some View {
        VStack(alignment: .leading, spacing: 7) {
            fieldLabel("What type of change?")

            Menu {
                ForEach(BodyGoalCategory.allCases) { option in
                    Button {
                        bodyCategory = option
                    } label: {
                        if option == bodyCategory {
                            Label(option.displayName, systemImage: "checkmark")
                        } else {
                            Text(option.displayName)
                        }
                    }
                }
            } label: {
                dropdownLabel(bodyCategory.displayName)
            }
            .accessibilityLabel("Type of Body goal")
            .accessibilityValue(bodyCategory.displayName)
        }
    }

    private var goalField: some View {
        VStack(alignment: .leading, spacing: 8) {
            fieldLabel("What do you want to watch?")

            HStack(alignment: .bottom, spacing: 10) {
                TextField(
                    "",
                    text: activeLabel,
                    prompt: Text(examplePrompt).foregroundStyle(Tokens.textFaint),
                    axis: .vertical
                )
                .font(AxisFont.text(16, .medium))
                .foregroundStyle(Tokens.ink)
                .textInputAutocapitalization(.sentences)
                .lineLimit(2...4)
                .submitLabel(.done)
                .focused($labelIsFocused)
                .onSubmit { finishLabelEditing() }
                .frame(maxWidth: .infinity, minHeight: 62, alignment: .topLeading)
                .accessibilityLabel(selectedModule == .face ? "Face goal" : "Body goal")

                if !trimmedLabel.isEmpty {
                    Button {
                        finishLabelEditing()
                    } label: {
                        Image(systemName: "checkmark")
                            .font(.system(size: 15, weight: .heavy))
                            .frame(width: 44, height: 44)
                    }
                    .buttonStyle(.glassProminent)
                    .buttonBorderShape(.roundedRectangle(radius: 14))
                    .tint(accent.accent)
                    .accessibilityLabel("Finish editing \(selectedModule.title.lowercased())")
                    .transition(.axis(.scale.combined(with: .opacity), reduceMotion: reduceMotion))
                }
            }
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 14)
        .frame(maxWidth: .infinity, minHeight: 116, alignment: .topLeading)
        .background(Tokens.surface, in: RoundedRectangle(cornerRadius: Tokens.rCardSm, style: .continuous))
        .contentShape(Rectangle())
        .onTapGesture {
            labelIsFocused = true
        }
        .axisAnimation(.easeOut(duration: 0.18), value: trimmedLabel.isEmpty)
    }

    @ViewBuilder
    private var cadencePicker: some View {
        switch selectedModule {
        case .face:
            SectionLabel("How often")
            GlassSegmented(
                options: CadenceChoice.allCases,
                label: { $0.rawValue },
                selection: $faceCadence,
                accessibilityLabel: "Face check-in cadence"
            )
            Text(faceCadence == .daily
                 ? "Skin rarely changes overnight, so expect a lot of \u{201c}no change\u{201d}."
                 : "You can change your mind later.")
                .font(AxisFont.text(12, .medium))
                .foregroundStyle(Tokens.textMuted)

        case .body:
            VStack(alignment: .leading, spacing: 7) {
                fieldLabel("How often?")

                Menu {
                    ForEach(BodyGoalCadence.allCases) { option in
                        Button {
                            bodyCadence = option
                        } label: {
                            if option == bodyCadence {
                                Label(option.displayName, systemImage: "checkmark")
                            } else {
                                Text(option.displayName)
                            }
                        }
                    }
                } label: {
                    dropdownLabel(bodyCadence.displayName)
                }
                .accessibilityLabel("Body check-in cadence")
                .accessibilityValue(bodyCadence.displayName)
            }

            Text("This is a reminder rhythm, not a promise that every scan will show a measurable change.")
                .font(AxisFont.text(12, .medium))
                .foregroundStyle(Tokens.textMuted)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    private func fieldLabel(_ text: String) -> some View {
        Text(text)
            .font(AxisFont.text(12, .bold))
            .tracking(0.35)
            .foregroundStyle(Tokens.textMuted)
    }

    private func dropdownLabel(_ title: String) -> some View {
        HStack(spacing: 10) {
            Text(title)
                .font(AxisFont.text(15, .bold))
                .foregroundStyle(Tokens.ink)
            Spacer()
            Image(systemName: "chevron.up.chevron.down")
                .font(.system(size: 12, weight: .bold))
                .foregroundStyle(accent.deep)
        }
        .padding(.horizontal, 16)
        .frame(maxWidth: .infinity, minHeight: 52)
        .background(Tokens.surface, in: RoundedRectangle(cornerRadius: Tokens.rCardSm, style: .continuous))
        .contentShape(Rectangle())
    }

    /// The whole card has a tap gesture to focus the field. Repeating the
    /// dismissal on the next main-loop turn ensures a tap on the trailing
    /// checkmark wins even if the parent card also receives that same tap.
    private func finishLabelEditing() {
        labelIsFocused = false
        DispatchQueue.main.async {
            labelIsFocused = false
        }
    }

    private var accent: AccentSet {
        selectedModule.module.accent
    }

    private var activeLabel: Binding<String> {
        selectedModule == .face ? $faceLabel : $bodyLabel
    }

    private var trimmedLabel: String {
        let label = selectedModule == .face ? faceLabel : bodyLabel
        return label.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private var examplePrompt: String {
        switch selectedModule {
        case .body:
            return bodyCategory.examplePrompt
        case .face:
            switch faceCategory {
            case .acne: return "Example: acne around my jawline"
            case .inflammation: return "Example: puffiness after waking up"
            case .redness: return "Example: redness around my cheeks"
            case .texture: return "Example: skin texture on my forehead"
            case .underEye: return "Example: under-eye puffiness"
            case .custom: return "Example: a change I want to notice"
            }
        }
    }

    private func create() {
        guard !isSaving, !trimmedLabel.isEmpty else { return }
        guard let store = model.store else {
            errorMessage = "This account's local record is unavailable."
            return
        }

        let module = selectedModule
        let label = trimmedLabel
        isSaving = true
        errorMessage = nil

        Task { @MainActor in
            defer { isSaving = false }
            do {
                switch module {
                case .face:
                    let target = FaceStore.createTarget(
                        label: label,
                        goal: .decrease,
                        cadenceDays: daysForChoice(faceCadence),
                        category: faceCategory
                    )
                    try await FaceStore.saveTarget(target, in: store)
                    onCreated(target.id)

                case .body:
                    let goal = BodyGoalStore.create(
                        label: label,
                        category: bodyCategory,
                        cadence: bodyCadence
                    )
                    try await BodyGoalStore.save(goal, in: store)
                    onBodyCreated(goal)
                }
                dismiss()
            } catch {
                errorMessage = error.localizedDescription
            }
        }
    }
}
