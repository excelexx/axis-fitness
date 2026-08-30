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
struct TodayDashboardView: View {
    var openBody: () -> Void

    @EnvironmentObject private var model: AppModel
    @State private var rows: [TrackerRow] = []
    @State private var loaded = false
    @State private var loadError: String?
    @State private var showingCreate = false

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
                } else if rows.isEmpty {
                    firstRun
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
            .sheet(isPresented: $showingCreate) {
                CreateTrackerView { _ in reload() }
            }
            .task { await reload() }
            .refreshable { await reload() }
        }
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
                showingCreate = true
            } label: {
                // A full-bleed accent plate the width of the screen shouts at
                // someone who has not yet decided to do anything. The accent
                // now carries the eye through the overline and the arrow
                // instead of through a wall of colour, and the surround is the
                // ordinary card surface.
                VStack(alignment: .leading, spacing: 11) {
                    Overline("Start here", tint: Module.body.accent.deep)
                    Text("Choose something\nworth noticing")
                        .font(AxisFont.display(28, .heavy))
                        .tracking(-0.6)
                        .foregroundStyle(Tokens.ink)
                    Text("Your first photo becomes the reference. Axis will help you repeat the view and tell you when the evidence supports a direction.")
                        .font(AxisFont.text(13.5, .medium))
                        .lineSpacing(5)
                        .foregroundStyle(Tokens.textMuted2)
                    HStack {
                        Text("Set my first focus")
                            .font(AxisFont.display(16, .heavy))
                            .foregroundStyle(Tokens.ink)
                        Spacer()
                        Image(systemName: "arrow.right")
                            .font(.system(size: 16, weight: .bold))
                            .frame(width: 44, height: 44)
                            .foregroundStyle(.white)
                            .background(Module.body.accent.accent, in: Circle())
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(18)
                .background(
                    Tokens.surface,
                    in: RoundedRectangle(cornerRadius: Tokens.rCard, style: .continuous)
                )
                // One accent rule rather than an accent field. Enough to mark
                // this as the primary thing on the screen without owning it.
                .overlay(alignment: .leading) {
                    RoundedRectangle(cornerRadius: 2, style: .continuous)
                        .fill(Module.body.accent.accent)
                        .frame(width: 4)
                        .padding(.vertical, 18)
                        .padding(.leading, 1)
                        .accessibilityHidden(true)
                }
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

    @ViewBuilder
    private var dailyAgenda: some View {
        SectionLabel("Today's focus")

        if let primary = dueRows.first {
            NavigationLink {
                FaceCheckView(targetId: primary.target.id, onChanged: reload)
            } label: {
                primaryAction(primary)
            }
            .buttonStyle(.plain)

            ForEach(Array(dueRows.dropFirst())) { row in
                NavigationLink {
                    FaceCheckView(targetId: row.target.id, onChanged: reload)
                } label: {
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
            NavigationLink {
                FaceCheckView(targetId: row.target.id, onChanged: reload)
            } label: {
                completedAction(row)
            }
            .buttonStyle(.plain)
        }

    }

    private func primaryAction(_ row: TrackerRow) -> some View {
        HStack(alignment: .center, spacing: 14) {
            VStack(alignment: .leading, spacing: 6) {
                Overline(
                    row.cadenceInfo.state == .noBaseline ? "Set your baseline" : "Check-in due",
                    tint: Module.face.accent.deep
                )
                Text(row.target.label)
                    .font(AxisFont.display(24, .heavy))
                    .foregroundStyle(Tokens.ink)
                    .lineLimit(2)
                Text(row.cadenceInfo.state == .noBaseline
                    ? "One photo · about 30 sec"
                     : "Repeat the same view · about 30 sec")
                    .font(AxisFont.text(13, .medium))
                    .foregroundStyle(Tokens.textMuted2)
            }
            Spacer(minLength: 4)
            Image(systemName: "arrow.right")
                .font(.system(size: 17, weight: .bold))
                .foregroundStyle(.white)
                .frame(width: 44, height: 44)
                .background(Module.face.accent.accent, in: Circle())
        }
        .padding(.vertical, 17)
        .padding(.horizontal, 18)
        .background(Tokens.surface, in: RoundedRectangle(cornerRadius: Tokens.rCard, style: .continuous))
        .accessibilityElement(children: .combine)
        .accessibilityLabel("\(row.target.label), \(row.cadenceInfo.label)")
        .accessibilityHint("Opens the check-in camera")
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
        .accessibilityHint("Opens the check-in camera")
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
        .accessibilityHint("Opens the check-in history")
    }

    private func progressStory(_ row: TrackerRow) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            SectionLabel("Your progress")
                .padding(.bottom, 10)

            NavigationLink {
                FaceCheckView(targetId: row.target.id, onChanged: reload)
            } label: {
                VStack(alignment: .leading, spacing: 9) {
                    Overline(row.target.label, tint: Module.face.accent.deep)
                    Text(storyTitle(for: row))
                        .font(AxisFont.display(25, .heavy))
                        .tracking(-0.45)
                        .foregroundStyle(Tokens.ink)
                        .fixedSize(horizontal: false, vertical: true)
                    Text(storyDetail(for: row))
                        .font(AxisFont.text(13.5, .medium))
                        .lineSpacing(5)
                        .foregroundStyle(Tokens.textMuted2)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.vertical, 17)
                .padding(.horizontal, 18)
                .background(Tokens.surface, in: RoundedRectangle(cornerRadius: Tokens.rTile, style: .continuous))
            }
            .buttonStyle(.plain)
            .accessibilityElement(children: .combine)
            .accessibilityLabel("\(row.target.label). \(storyTitle(for: row)). \(storyDetail(for: row))")
            .accessibilityHint("Opens the full history for \(row.target.label)")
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
        .background(Tokens.surface, in: RoundedRectangle(cornerRadius: Tokens.rTile, style: .continuous))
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
                        .background(Module.body.accent.tint, in: Circle())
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
    @State private var showingCreate = false
    @State private var createdTargetId: String?
    @State private var latestSkinCode: String?

    private var visible: [TrackerRow] {
        scope == .all ? rows : rows.filter { $0.cadenceInfo.state != .waiting }
    }

    var body: some View {
        NavigationStack {
            Screen {
                Overline("Axis", tint: scope.module.accent.deep)
                ScreenTitle(scope.title)
                PrimaryButton(title: "New face scan") { showingCreate = true }
                    .disabled(!loaded || loadError != nil)
                    .padding(.bottom, 2)

                // Skin analysis is a different question from a tracker — "what
                // is my skin like" rather than "has this one thing changed" —
                // so it sits above the list rather than inside it.
                if scope == .all {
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
            .sheet(isPresented: $showingCreate) {
                CreateTrackerView { targetId in
                    createdTargetId = targetId
                    reload()
                }
            }
            .navigationDestination(item: $createdTargetId) { targetId in
                FaceCheckView(targetId: targetId, onChanged: reload)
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

    /// Honest about a tab that has never been scanned, rather than implying a
    /// reading is waiting behind it.
    private var skinSubtitle: String {
        guard let code = latestSkinCode else {
            return "No reading yet — scan on bare skin to build one"
        }
        return "\(code) · type, fourteen readings and a plan"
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
                    Text("Name something you want to keep an eye on")
                        .font(AxisFont.display(20, .heavy))
                    Text("\u{201c}my acne\u{201d}, \u{201c}under-eye puffiness\u{201d}. Your first photo becomes the reference, and every later one is compared against it.")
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
            // Cheap: one decode of the account record, already in memory from
            // the calls above, and it keeps the card honest about whether there
            // is a reading behind it.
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

struct CreateTrackerView: View {
    @EnvironmentObject private var model: AppModel
    @Environment(\.dismiss) private var dismiss
    @State private var label = ""
    @State private var cadenceChoice: CadenceChoice = .everyThreeDays
    @State private var isSaving = false
    @State private var errorMessage: String?
    var onCreated: (String) -> Void

    var body: some View {
        NavigationStack {
            Screen {
                ScreenTitle("Track something new")

                FieldCard(label: "What do you want to watch?") {
                    TextField("my acne", text: $label)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                }

                SectionLabel("How often")
                Segmented(
                    options: CadenceChoice.allCases,
                    label: { $0.rawValue },
                    selection: $cadenceChoice,
                    accessibilityLabel: "Check-in cadence"
                )
                Text(cadenceChoice == .daily
                     ? "Skin rarely changes overnight, so expect a lot of \u{201c}no change\u{201d}."
                     : "You can change your mind later.")
                    .font(AxisFont.text(12, .medium))
                    .foregroundStyle(Tokens.textMuted)

                if let errorMessage {
                    Text(errorMessage)
                        .font(AxisFont.text(12.5, .medium))
                        .foregroundStyle(.red)
                        .accessibilityLabel("Could not create tracker. \(errorMessage)")
                }

                PrimaryButton(title: "Start tracking", busy: isSaving, action: create)
                    .disabled(isSaving || label.trimmingCharacters(in: .whitespaces).isEmpty)
                    .padding(.top, 4)

                TextButton(title: "Cancel") { dismiss() }
                    .disabled(isSaving)
            }
            .navigationBarHidden(true)
        }
        .module(.face)
    }

    private func create() {
        guard !isSaving else { return }
        guard let vault = model.store else {
            errorMessage = "This account's local record is unavailable."
            return
        }
        let target = FaceStore.createTarget(label: label, goal: .decrease, cadenceDays: daysForChoice(cadenceChoice))
        isSaving = true
        errorMessage = nil
        Task { @MainActor in
            defer { isSaving = false }
            do {
                try await FaceStore.saveTarget(target, in: vault)
                onCreated(target.id)
                dismiss()
            } catch {
                errorMessage = error.localizedDescription
            }
        }
    }
}
