import SwiftUI

struct SkinDashboardView: View {
    let section: AxisTab
    let onRoutine: (String?) -> Void
    var focusedStep: String? = nil
    var onGoal: (String) -> Void = { _ in }
    var onScan: () -> Void = {}
    private let sharedGoalPath: Binding<[SkinGoalRoute]>?
    @State private var localGoalPath: [SkinGoalRoute] = []
    @EnvironmentObject private var model: AppModel
    @EnvironmentObject private var library: SkinDashboardStore
    @Environment(\.scenePhase) private var scenePhase
    @State private var showingProfile = false
    @State private var showingGoal = false
    @State private var period = SkinRoutinePeriod.current()

    init(section: AxisTab, onRoutine: @escaping (String?) -> Void, focusedStep: String? = nil,
         onGoal: @escaping (String) -> Void = { _ in }, onScan: @escaping () -> Void = {},
         goalPath: Binding<[SkinGoalRoute]>? = nil) {
        self.section = section
        self.onRoutine = onRoutine
        self.focusedStep = focusedStep
        self.onGoal = onGoal
        self.onScan = onScan
        sharedGoalPath = goalPath
    }

    var body: some View {
        NavigationStack(path: sharedGoalPath ?? $localGoalPath) {
            ScrollViewReader { proxy in
                ScrollView {
                    VStack(alignment: .leading, spacing: 26) {
                        header
                        if let error = library.error {
                            Notice(text: error)
                            Button("Try again") { Task { await library.reload(in: model.store) } }
                        }
                        if !library.loaded {
                            ProgressView("Loading your skin history…").frame(maxWidth: .infinity, minHeight: 180)
                        } else {
                            switch section {
                            case .today: today
                            case .progress: progress
                            case .routine: routine(proxy: proxy)
                            case .scan: EmptyView()
                            }
                        }
                    }
                    .padding(.horizontal, Tokens.screenPad)
                    .padding(.top, 18)
                    .padding(.bottom, 32)
                    .frame(maxWidth: Tokens.readableMaxWidth, alignment: .leading)
                    .frame(maxWidth: .infinity)
                }
                .scrollIndicators(.hidden)
                .scrollBounceBehavior(.basedOnSize)
                .background(Tokens.bg)
                .toolbar(.hidden, for: .navigationBar)
                .refreshable { await library.reload(in: model.store) }
                .onChange(of: focusedStep, initial: true) { _, id in
                    if let id, id.hasPrefix("evening.") { period = .evening }
                    else if id != nil { period = .morning }
                }
                .navigationDestination(for: SkinGoalRoute.self) { route in
                    SkinGoalDetailView(targetID: route.targetID, onRoutine: onRoutine, onScan: onScan)
                }
            }
        }
        .module(.face)
        .tint(Module.face.accent.accent)
        .sheet(isPresented: $showingProfile, onDismiss: { Task { await library.reload(in: model.store) } }) {
            ProfileView()
        }
        .fullScreenCover(isPresented: $showingGoal) {
            CreateFaceGoalView { _ in Task { await library.reload(in: model.store) } }
        }
        .onChange(of: scenePhase) { _, phase in
            if phase == .active { Task { await library.reload(in: model.store) } }
        }
    }

    private var header: some View {
        HStack(alignment: .center) {
            VStack(alignment: .leading, spacing: 4) {
                if section == .today {
                    Text(Date().formatted(.dateTime.weekday(.wide).month(.abbreviated).day()).uppercased())
                        .font(AxisFont.text(11, .semibold)).foregroundStyle(Tokens.textMuted2)
                }
                Text(section.label).font(AxisFont.display(32, .heavy)).tracking(-0.6)
                    .lineLimit(1).minimumScaleFactor(0.5)
                    .accessibilityAddTraits(.isHeader)
            }
            Spacer()
            Button { showingProfile = true } label: {
                Image(systemName: "person.crop.circle")
                    .font(.system(size: 25, weight: .regular))
                    .foregroundStyle(Module.face.accent.deep)
                    .frame(width: 44, height: 44)
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Profile and settings")
            .accessibilityIdentifier("skin.profile")
        }
    }

    @ViewBuilder private var today: some View {
        goalsSection
        if let routine = library.reading?.routine {
            todayRoutine(routine)
        }
        TimelineView(.periodic(from: .now, by: 60)) { context in nextScan(now: context.date) }
        if let reading = library.reading, let profile = library.profile {
            if let priority = reading.priorities.compactMap({ priority in
                library.savedScores.first { $0.sign == priority.sign }
            }).first {
                VStack(alignment: .leading, spacing: 8) {
                    SectionLabel("Latest update")
                    Text("Your latest scan highlighted \(priority.label.lowercased()).")
                        .font(AxisFont.text(14, .semibold))
                    Text("\(profile.measuredAt.formatted(date: .abbreviated, time: .omitted)) · One reading, not a trend.")
                        .font(AxisFont.text(11.5, .medium)).foregroundStyle(Tokens.textMuted2)
                    NavigationLink {
                        SkinStatDetailView(score: priority, history: library.history, routine: reading.routine,
                                           onViewPlan: { onRoutine($0) })
                    } label: { Text("See reading").font(AxisFont.text(13, .bold)).frame(minHeight: 44) }
                }
            }
        }
    }

    @ViewBuilder private var progress: some View {
        if let profile = library.profile, let reading = library.reading {
            if let type = reading.skinType {
                NavigationLink {
                    SkinTypeDetailView(reading: reading, profile: profile,
                                       onChanged: { Task { await library.reload(in: model.store) } })
                } label: {
                    Label("\(type.primary.label) · Your skin type", systemImage: "drop.fill")
                        .font(AxisFont.text(13, .semibold)).frame(minHeight: 44)
                }.buttonStyle(.plain).foregroundStyle(Module.face.accent.deep)
                    .accessibilityIdentifier("skin.type-summary")
            }
            SkinRadarCard(profile: profile, scores: library.savedScores, history: library.history,
                          routine: reading.routine, onRoutine: onRoutine)
            NavigationLink { SkinAllReadingsView(onRoutine: onRoutine) } label: {
                Label("See all readings", systemImage: "arrow.right").font(AxisFont.text(13, .bold)).frame(minHeight: 44)
            }.buttonStyle(.plain).accessibilityIdentifier("skin.all-readings")
        } else {
            empty(title: "Your progress starts here", detail: "Your first scan creates a starting point for key readings and photo comparisons.")
        }
        goalsSection
        SkinPhotoComparisonPanel(collections: library.collections, vault: model.store)
        if !library.history.isEmpty {
            DisclosureGroup("Scan history · \(library.history.count)") {
                ForEach(Array(library.history.reversed().enumerated()), id: \.offset) { _, profile in
                    HStack {
                        Text(profile.measuredAt.formatted(date: .abbreviated, time: .shortened))
                        Spacer()
                        Text(profile.primary.label).foregroundStyle(Tokens.textMuted2)
                    }.font(AxisFont.text(12, .medium)).padding(.vertical, 8)
                }
            }.font(AxisFont.text(14, .bold))
        }
    }

    private var goalsSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                SectionLabel("Goals")
                Spacer()
                GlassIconButton(systemName: "plus", accessibilityLabel: "Set a goal") { showingGoal = true }
                    .accessibilityIdentifier("skin.add-goal")
            }
            if library.goals.isEmpty {
                VStack(alignment: .leading, spacing: 8) {
                    Text("What would you like to work on?").font(AxisFont.text(16, .bold))
                    Text("Follow a change like breakouts or redness, one check-in at a time.")
                        .font(AxisFont.text(13, .medium)).foregroundStyle(Tokens.textMuted2)
                    Button("Set a goal") { showingGoal = true }.font(AxisFont.text(13, .bold)).frame(minHeight: 44)
                }.padding(16).frame(maxWidth: .infinity, alignment: .leading)
                    .background(Tokens.surface, in: RoundedRectangle(cornerRadius: 20))
            }
            ForEach(library.goals) { collection in
                SkinGoalCard(collection: collection) { onGoal(collection.id) }
            }
        }
    }

    private func todayRoutine(_ routine: SkinRoutine) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            SectionLabel("Today’s routine")
            GlassSegmented(options: SkinRoutinePeriod.allCases, label: \.label, selection: $period,
                           accessibilityLabel: "Today's routine time of day")
            TimelineView(.periodic(from: .now, by: 60)) { context in
                let steps = SkinDailyRoutine.steps(in: routine, period: period, now: context.date)
                let done = steps.filter { SkinDailyRoutine.isComplete(step: $0, period: period, checks: library.checks, now: context.date) }.count
                Text("\(done) of \(steps.count) steps checked off").font(AxisFont.text(12, .medium)).foregroundStyle(Tokens.textMuted2)
                ForEach(Array(steps.enumerated()), id: \.element.id) { index, step in
                    SkinRoutineStepDisclosure(period: period.rawValue, index: index + 1, step: step,
                        routine: routine, scores: library.savedScores, history: library.history,
                        focusedStep: nil, onViewPlan: { onRoutine($0) }, onStepVisible: { _ in },
                        completed: SkinDailyRoutine.isComplete(step: step, period: period, checks: library.checks, now: context.date),
                        onToggle: { Task { await library.toggle(step, period: period, in: model.store) } })
                    .disabled(library.savingChecks.contains(SkinDailyRoutine.key(step: step, period: period)))
                }
            }
        }
    }

    private func nextScan(now: Date) -> some View {
        let next = SkinNextCheckIn(goals: library.goals, latestScan: library.profile?.measuredAt)
        return VStack(alignment: .leading, spacing: 10) {
            SectionLabel("Next check-in")
            Text(next.needsBaseline ? "Let’s set your starting point" : next.isDue(at: now) ? "Your check-in is due" : "You’re all set for now")
                .font(AxisFont.text(17, .bold))
            Text(next.needsBaseline ? "One scan creates your first skin readings and starts your goals."
                 : next.isDue(at: now) ? "Scan once to update your readings and all active goals."
                 : "Next scan · \(next.date?.formatted(.dateTime.weekday(.wide).month(.abbreviated).day()) ?? "When you’re ready")")
                .font(AxisFont.text(13, .medium)).foregroundStyle(Tokens.textMuted2)
            if library.goals.isEmpty && !next.needsBaseline {
                Text("A weekly reminder rhythm. Set a goal to choose your cadence.")
                    .font(AxisFont.text(11.5, .medium)).foregroundStyle(Tokens.textMuted2)
            }
            Button(action: onScan) { Label(next.needsBaseline ? "First scan" : "New scan", systemImage: "camera") }
                .font(AxisFont.text(13, .bold)).buttonStyle(.glass).buttonBorderShape(.capsule)
                .accessibilityIdentifier("skin.next-scan")
        }.padding(18).frame(maxWidth: .infinity, alignment: .leading)
            .background(Module.face.accent.tint, in: RoundedRectangle(cornerRadius: 22))
    }

    @ViewBuilder private func routine(proxy: ScrollViewProxy) -> some View {
        if let routine = library.reading?.routine {
            GlassSegmented(options: SkinRoutinePeriod.allCases, label: \.label,
                           selection: $period, accessibilityLabel: "Routine time of day")
            TimelineView(.periodic(from: .now, by: 60)) { context in
                let steps = SkinDailyRoutine.steps(in: routine, period: period, now: context.date)
                VStack(alignment: .leading, spacing: 12) {
                    Text("\(period.label), made simple.").font(AxisFont.display(24, .heavy))
                    if routine.barrierFirst { Notice(text: "Keep it gentle. This routine focuses on barrier repair.") }
                    ForEach(Array(steps.enumerated()), id: \.element.id) { index, step in
                        SkinRoutineStepDisclosure(
                            period: period.rawValue, index: index + 1, step: step,
                            routine: routine, scores: library.savedScores, history: library.history,
                            focusedStep: focusedStep, onViewPlan: { onRoutine($0) },
                            onStepVisible: { proxy.scrollTo($0, anchor: .center) },
                            completed: SkinDailyRoutine.isComplete(step: step, period: period, checks: library.checks, now: context.date),
                            onToggle: { Task { await library.toggle(step, period: period, in: model.store) } }
                        )
                        .disabled(library.savingChecks.contains(SkinDailyRoutine.key(step: step, period: period)))
                    }
                    Text("Check off steps as you go. Your checklist starts fresh each day.")
                        .font(AxisFont.text(11, .medium)).foregroundStyle(Tokens.textMuted2)
                }
            }
            routineNotes(routine)
        } else {
            empty(title: "A routine that fits your skin", detail: "Take your first skin scan to build a short morning and evening routine.")
        }
    }

    private func empty(title: String, detail: String) -> some View {
        VStack(alignment: .leading, spacing: 16) {
            Image(systemName: "sparkles").font(.system(size: 38)).foregroundStyle(Module.face.accent.deep)
            Text(title).font(AxisFont.display(27, .heavy))
            Text(detail).font(AxisFont.text(15, .medium)).foregroundStyle(Tokens.textMuted2)
            Text("Open the Scan tab when you’re ready.")
                .font(AxisFont.text(13, .bold)).foregroundStyle(Module.face.accent.deep)
        }.padding(.vertical, 30)
    }

    private func routineNotes(_ routine: SkinRoutine) -> some View {
        VStack(alignment: .leading, spacing: 14) {
            if routine.weekVaries {
                RoutineDetailsDisclosure(title: "Weekly schedule") {
                    ForEach(routine.week) { night in
                        Text("\(night.night) · \(night.note)").font(AxisFont.text(13, .medium))
                    }
                }
            }
            RoutineDetailsDisclosure(title: "Product guide") {
                ForEach(routine.shopping) { item in
                    VStack(alignment: .leading, spacing: 5) {
                        Text(item.ingredient.name).font(AxisFont.text(14, .bold))
                        Text(item.look).font(AxisFont.text(13, .medium))
                        Text(item.why).font(AxisFont.text(12, .medium)).foregroundStyle(Tokens.textMuted2)
                    }
                }
            }
            RoutineDetailsDisclosure(title: "Introducing products") {
                ForEach(routine.ramp) { week in
                    Text("Week \(week.week) · \(week.instruction) \(week.watchFor)").font(AxisFont.text(13, .medium))
                }
                ForEach(routine.cautions, id: \.self) { Text($0).font(AxisFont.text(12, .medium)) }
            }
        }
    }
}

struct SkinAllReadingsView: View {
    let onRoutine: (String?) -> Void
    @EnvironmentObject private var library: SkinDashboardStore
    @Environment(\.dynamicTypeSize) private var typeSize
    var body: some View {
        Screen {
            Paragraph("Original concern readings · Lower means less of each concern. The key-readings chart reverses these to make higher better.")
            ForEach(SkinStatGroup.allCases) { group in
                let scores = library.savedScores.filter { group.signs.contains($0.sign) }
                if !scores.isEmpty {
                    SectionLabel(group.title)
                    LazyVGrid(columns: Array(repeating: GridItem(.flexible(), alignment: .top), count: typeSize.isAccessibilitySize ? 1 : 2), spacing: 12) {
                        ForEach(scores) { score in
                        NavigationLink {
                            SkinStatDetailView(score: score, history: library.history, routine: library.reading?.routine,
                                               onViewPlan: { onRoutine($0) })
                        } label: { SkinReadingTile(score: score) }.buttonStyle(.plain)
                        }
                    }
                }
            }
            Text("Readings a scan could not support are unavailable, not zero.")
                .font(AxisFont.text(12, .medium)).foregroundStyle(Tokens.textMuted2)
        }
        .navigationTitle("Skin readings").navigationBarTitleDisplayMode(.inline)
        .toolbar(.visible, for: .navigationBar)
    }
}

private struct SkinReadingTile: View {
    let score: SkinSignScore
    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(score.label).font(AxisFont.text(13, .bold))
                .frame(minHeight: 34, alignment: .topLeading).fixedSize(horizontal: false, vertical: true)
            HStack(spacing: 10) {
                ZStack {
                    Circle().stroke(Tokens.textMuted.opacity(0.15), lineWidth: 7)
                    Circle().trim(from: 0, to: SkinDashboardHistory.ringFraction(score.severity))
                        .stroke(Module.face.accent.deep, style: StrokeStyle(lineWidth: 7, lineCap: .round))
                        .rotationEffect(.degrees(-90))
                }.frame(width: 54, height: 54).accessibilityHidden(true)
                Text("\(score.severity)").font(AxisFont.text(23, .bold)).monospacedDigit()
            }
            Text("How sure · \(Int((min(1, max(0, score.confidence)) * 100).rounded()))%")
                .font(AxisFont.text(10.5, .medium)).foregroundStyle(Tokens.textMuted2)
        }.foregroundStyle(Tokens.ink).padding(15)
            .frame(maxWidth: .infinity, minHeight: 165, alignment: .topLeading)
            .background(Tokens.surface, in: RoundedRectangle(cornerRadius: 20))
            .accessibilityElement(children: .combine)
    }
}
