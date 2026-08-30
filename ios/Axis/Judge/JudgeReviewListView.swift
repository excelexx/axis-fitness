import SwiftUI

/// The verdicts waiting for a reading.
///
/// Entry point into `JudgeVerdictReviewView`. Reached from the agreement
/// screen, which is where a person finds out the agreement rate is empty and is
/// therefore the only place the question "how would I fill it in" is actually
/// being asked.
///
/// **Presents the work as available rather than owed.** No badge, no streak, no
/// "11 to go". A person pushed into producing labels produces labels, not
/// readings, and the whole value of this record is that it was given freely by
/// somebody looking carefully.
struct JudgeReviewListView: View {
    @EnvironmentObject private var model: AppModel

    @State private var pending: [JudgeReviewItem] = []
    @State private var progress: JudgeReviewQueue.Progress?
    @State private var loading = true

    private var accountID: String { model.currentUser?.id ?? "" }

    var body: some View {
        Screen {
            header
            if let progress { progressCard(progress) }

            if loading {
                loadingCard
            } else if pending.isEmpty {
                emptyState
            } else {
                list
            }

            footnote
        }
        .navigationTitle("Read verdicts")
        .navigationBarTitleDisplayMode(.inline)
        .task { await load() }
        // `.task` does not re-run when a pushed review is popped, so without
        // this the row just answered would stay in the list.
        .onAppear { Task { await load() } }
    }

    // MARK: - Sections

    private var header: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Read them yourself")
                .font(AxisFont.display(28))
                .foregroundStyle(Tokens.ink)
                .accessibilityAddTraits(.isHeader)
            Text(
                """
                Axis shows you the two photos and asks what you see, before telling you \
                what it saw. That order is what makes the comparison worth anything — an \
                answer given after seeing the model's is a reaction to it, not a reading.
                """
            )
            .font(AxisFont.text(14, .regular))
            .foregroundStyle(Tokens.textMuted2)
            .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    /// A rule that fills rather than a percentage.
    ///
    /// A percent-complete on this screen would turn a voluntary record into a
    /// bar to finish, which is exactly the pressure that produces careless
    /// labels. A quiet mark of how much has been read carries the same
    /// information without asking for anything.
    private func progressCard(_ progress: JudgeReviewQueue.Progress) -> some View {
        Card {
            VStack(alignment: .leading, spacing: 10) {
                Text(progress.summary)
                    .font(AxisFont.text(15, .semibold))
                    .foregroundStyle(Tokens.ink)
                    .fixedSize(horizontal: false, vertical: true)
                if progress.judged > 0 {
                    GeometryReader { geometry in
                        ZStack(alignment: .leading) {
                            Capsule()
                                .fill(Tokens.ink.opacity(0.08))
                            Capsule()
                                .fill(Tokens.ink.opacity(0.45))
                                .frame(width: geometry.size.width * progress.fraction)
                        }
                    }
                    .frame(height: 4)
                    .accessibilityHidden(true)
                }
            }
        }
        .accessibilityElement(children: .combine)
        .accessibilityLabel(progress.summary)
    }

    private var loadingCard: some View {
        Card {
            Text("Loading…")
                .font(AxisFont.text(14, .regular))
                .foregroundStyle(Tokens.textMuted2)
        }
    }

    private var emptyState: some View {
        Card {
            Text(
                progress?.judged == 0
                    ? """
                    No verdicts on record yet. Add a key under Model comparisons and take a \
                    second photo of something you are tracking, and they will appear here.
                    """
                    : """
                    Every verdict on record has your reading. The agreement screen has the \
                    numbers.
                    """
            )
            .font(AxisFont.text(14, .regular))
            .foregroundStyle(Tokens.textMuted2)
            .fixedSize(horizontal: false, vertical: true)
        }
    }

    private var list: some View {
        VStack(alignment: .leading, spacing: 10) {
            SectionLabel("Waiting for a reading")
            Card {
                VStack(spacing: 0) {
                    ForEach(Array(pending.enumerated()), id: \.element.id) { index, item in
                        if index > 0 {
                            Rectangle()
                                .fill(Tokens.ink.opacity(0.06))
                                .frame(height: 1)
                                .padding(.vertical, 2)
                                .accessibilityHidden(true)
                        }
                        row(item)
                    }
                }
            }
        }
    }

    private func row(_ item: JudgeReviewItem) -> some View {
        NavigationLink {
            ReviewLoader(item: item, accountID: accountID)
        } label: {
            HStack(alignment: .center, spacing: 12) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(item.targetLabel)
                        .font(AxisFont.text(15, .semibold))
                        .foregroundStyle(Tokens.ink)
                        .multilineTextAlignment(.leading)
                    Text(subtitle(for: item))
                        .font(AxisFont.text(12, .regular))
                        .foregroundStyle(Tokens.textMuted2)
                }
                Spacer(minLength: 8)
                Image(systemName: "chevron.right")
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(Tokens.textFaint)
                    .accessibilityHidden(true)
            }
            .frame(minHeight: 44)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(.isButton)
    }

    /// Names the date and the interval and **not the verdict**. A list that
    /// showed each answer would defeat the blinding before the person had
    /// opened anything.
    private func subtitle(for item: JudgeReviewItem) -> String {
        let date = item.currentAt.formatted(date: .abbreviated, time: .omitted)
        guard let interval = item.intervalLabel else { return date }
        return "\(date) · \(interval)"
    }

    private var footnote: some View {
        Text(
            """
            Your readings stay on this device. They are a second opinion, not a correction \
            — people are also wrong about their own faces, and treating a reading as ground \
            truth would swap one unvalidated instrument for another.
            """
        )
        .font(AxisFont.text(12, .regular))
        .foregroundStyle(Tokens.textFaint)
        .fixedSize(horizontal: false, vertical: true)
    }

    private func load() async {
        guard let vault = model.store else {
            loading = false
            return
        }
        pending = await JudgeReviewQueue.pending(accountID: accountID, in: vault)
        progress = await JudgeReviewQueue.progress(accountID: accountID, in: vault)
        loading = false
    }
}

/// Loads one item's photographs, then presents the review.
///
/// Separate from the list so the blobs are read when a review is opened rather
/// than for every row up front — a list of thirty check-ins would otherwise
/// decrypt sixty photographs to render as many chevrons.
private struct ReviewLoader: View {
    let item: JudgeReviewItem
    let accountID: String

    @EnvironmentObject private var model: AppModel
    @State private var images: (reference: Data?, current: Data)?
    @State private var consensus: EnsembleJudge.Consensus?
    @State private var failed = false

    var body: some View {
        Group {
            if let images {
                JudgeVerdictReviewView(
                    item: item,
                    referenceImage: images.reference,
                    currentImage: images.current,
                    consensus: consensus
                ) { direction in
                    Task {
                        await JudgeReviewQueue.record(
                            direction, for: item, accountID: accountID)
                    }
                }
            } else if failed {
                Screen {
                    Notice(
                        text: """
                            The photograph for this check-in could not be opened. It may \
                            have been removed.
                            """
                    )
                }
            } else {
                Screen {
                    Text("Loading…")
                        .font(AxisFont.text(14, .regular))
                        .foregroundStyle(Tokens.textMuted2)
                }
            }
        }
        .task {
            guard let vault = model.store else {
                failed = true
                return
            }
            guard let loaded = await JudgeReviewQueue.images(for: item, in: vault) else {
                failed = true
                return
            }
            images = loaded
            // Looked up after the photographs, because it needs them: the
            // panel's record is keyed on the pair, not on a check-in.
            consensus = await JudgeReviewQueue.consensus(
                for: item, images: loaded, accountID: accountID)
        }
    }
}
