import PhotosUI
import SwiftUI

/// The whole check-in loop on one screen: baseline, comparability gate, judge
/// call, verdict, trend, history, cadence — mirroring `FaceCheck.tsx`.
///
/// This is also the first time the CAMERA half of that flow can run at all.
/// The web build was verified end-to-end through the photo-import path only;
/// neither a browser preview pane nor the iOS Simulator has camera hardware.
/// On a real device this finally exercises `getUserMedia`'s native analogue —
/// live preview, ghost overlay, and the live framing hint — for real.
struct FaceCheckView: View {
    let targetId: String
    var onChanged: () -> Void

    @EnvironmentObject private var model: AppModel
    @StateObject private var camera = CameraController()

    @State private var target: FaceTarget?
    @State private var checkIns: [FaceCheckIn] = []
    @State private var baselineImage: UIImage?
    @State private var busy = false
    @State private var errorText: String?
    @State private var noticeText: String?
    @State private var confirmRemove = false
    @State private var showingKeySheet = false
    @State private var photoPickerItem: PhotosPickerItem?
    @State private var apiKey = ""

    private var baseline: FaceCheckIn? { checkIns.first }
    private var latest: FaceCheckIn? { checkIns.count > 1 ? checkIns.last : nil }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                if let target {
                    viewfinder
                    captureCopy(target: target)
                    actionButtons(target: target)

                    if errorText != nil || noticeText != nil {
                        VStack(alignment: .leading, spacing: 6) {
                            if let errorText { Text(errorText).foregroundStyle(.red) }
                            if let noticeText { Text(noticeText).foregroundStyle(.orange) }
                        }
                        .font(.footnote)
                    }

                    if apiKey.isEmpty {
                        noKeyNotice
                    }

                    if let latestVerdict = latest?.verdict {
                        verdictCard(verdict: latestVerdict, target: target)
                    }

                    trendCard

                    if checkIns.count > 0 {
                        Text(historySummary)
                            .font(.footnote).foregroundStyle(.secondary)
                    }
                    if checkIns.count > 1 {
                        historyStrip
                    }

                    cadenceEditor(target: target)
                    deleteControl(target: target)
                }
            }
            .padding()
        }
        .navigationTitle(target?.label ?? "")
        .navigationBarTitleDisplayMode(.inline)
        .task { await load() }
        .onAppear { camera.start() }
        .onDisappear { camera.stop() }
        .sheet(isPresented: $showingKeySheet, onDismiss: { Task { await loadKey() } }) {
            NavigationStack { ProfileView() }
        }
    }

    // MARK: - Viewfinder

    @ViewBuilder private var viewfinder: some View {
        ZStack(alignment: .bottom) {
            RoundedRectangle(cornerRadius: 16).fill(Color.black)
            if camera.authorizationDenied {
                Text("No camera available here — either this device has none, or permission was refused.")
                    .foregroundStyle(.white).padding().multilineTextAlignment(.center)
            } else {
                CameraPreviewView(session: camera.session)
                    .clipShape(RoundedRectangle(cornerRadius: 16))
                if let baselineImage {
                    Image(uiImage: baselineImage)
                        .resizable().scaledToFill()
                        .opacity(0.4)
                        .clipShape(RoundedRectangle(cornerRadius: 16))
                        .allowsHitTesting(false)
                }
                if let hintText = liveHintText {
                    Text(hintText)
                        .font(.caption.bold())
                        .padding(.horizontal, 14).padding(.vertical, 7)
                        .background(.black.opacity(0.55), in: Capsule())
                        .foregroundStyle(.white)
                        .padding(.bottom, 14)
                }
            }
        }
        .aspectRatio(3.0 / 4.0, contentMode: .fit)
        .frame(maxHeight: 380)
    }

    private var liveHintText: String? {
        guard baselineImage != nil, let live = camera.liveSkinFraction,
              let baselineFraction = baselineSkinFraction,
              let hint = Comparability.framingHint(baselineSkin: baselineFraction, currentSkin: live)
        else { return nil }
        return Comparability.framingHintText(hint)
    }

    @State private var baselineSkinFraction: Double?

    @ViewBuilder
    private func captureCopy(target: FaceTarget) -> some View {
        Text(baseline == nil
             ? "Take your first selfie — this becomes the baseline. If you already have older photos, start from one of those and you can see a comparison straight away instead of waiting."
             : "Line yourself up with the faded photo, then take the shot. Same spot and same light as last time is close enough.")
            .font(.subheadline).foregroundStyle(.secondary)
    }

    @ViewBuilder
    private func actionButtons(target: FaceTarget) -> some View {
        Button {
            shoot(target: target)
        } label: {
            if busy {
                Text("Looking…").frame(maxWidth: .infinity)
            } else {
                Text(baseline == nil ? "Set baseline" : "Check in").frame(maxWidth: .infinity)
            }
        }
        .buttonStyle(.borderedProminent)
        .disabled(busy || !camera.isRunning)

        PhotosPicker(selection: $photoPickerItem, matching: .images) {
            Text(baseline == nil ? "Start from an existing photo" : "Use a photo from your library")
                .frame(maxWidth: .infinity)
        }
        .buttonStyle(.bordered)
        .disabled(busy)
        .onChange(of: photoPickerItem) { _, item in
            guard let item else { return }
            Task {
                if let data = try? await item.loadTransferable(type: Data.self),
                   let image = UIImage(data: data) {
                    await submit(target: target, image: image)
                }
                photoPickerItem = nil
            }
        }
    }

    private var noKeyNotice: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("No model key yet, so check-ins are saved but not compared. The key is yours, stored encrypted on this device.")
                .font(.footnote).foregroundStyle(.secondary)
            Button("Add a model key") { showingKeySheet = true }
                .font(.footnote)
        }
        .padding(12)
        .background(Color(.secondarySystemBackground), in: RoundedRectangle(cornerRadius: 12))
    }

    private func verdictCard(verdict: Verdict, target: FaceTarget) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(describeVerdict(verdict, label: target.label)).font(.headline)

            if weight(of: checkIns) == .single {
                Text(singleReadingCaveat).font(.footnote).foregroundStyle(.secondary)
            }
            if let baseline, let latest, tooSoonToTell(baseline.at, latest.at) {
                Text("That was less than a day after your baseline, which is too soon for a real change.")
                    .font(.footnote).foregroundStyle(.secondary)
            }
            if !verdict.evidence.isEmpty {
                ForEach(verdict.evidence, id: \.self) { Text("• \($0)").font(.footnote) }
            }
            if !verdict.confounds.isEmpty {
                Text("WORTH KNOWING").font(.caption2.bold()).foregroundStyle(.tertiary).padding(.top, 4)
                ForEach(verdict.confounds, id: \.self) { Text("• \($0)").font(.footnote).foregroundStyle(.secondary) }
            }
        }
        .padding(12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color(.secondarySystemBackground), in: RoundedRectangle(cornerRadius: 12))
    }

    @ViewBuilder private var trendCard: some View {
        let trend = summarise(checkIns)
        let trendLine = describeTrend(trend)
        let standingLine = describeStanding(trend)
        if trendLine != nil || standingLine != nil {
            VStack(alignment: .leading, spacing: 4) {
                if let trendLine { Text(trendLine).font(.subheadline.bold()) }
                if let standingLine { Text(standingLine).font(.footnote).foregroundStyle(.secondary) }
            }
            .padding(12)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Color(.secondarySystemBackground), in: RoundedRectangle(cornerRadius: 12))
        }
    }

    private var historySummary: String {
        guard let first = checkIns.first, let last = checkIns.last else { return "" }
        return checkIns.count == 1
            ? "Baseline saved. Your next photo is the first one it can compare against."
            : "\(checkIns.count) check-ins over \(daysBetween(first.at, last.at)) days."
    }

    private var historyStrip: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 10) {
                ForEach(Array(checkIns.reversed().enumerated()), id: \.element.id) { index, checkIn in
                    HistoryThumbnail(
                        checkIn: checkIn, vault: model.vault,
                        isBaseline: index == checkIns.count - 1
                    )
                }
            }
        }
    }

    private func cadenceEditor(target: FaceTarget) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("CHECKING IN").font(.caption2.bold()).foregroundStyle(.tertiary)
            Picker("Cadence", selection: Binding(
                get: { choiceForDays(target.cadenceDays) },
                set: { newChoice in changeCadence(newChoice) }
            )) {
                ForEach(CadenceChoice.allCases) { choice in Text(choice.rawValue).tag(choice) }
            }
            .pickerStyle(.segmented)
        }
    }

    private func deleteControl(target: FaceTarget) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Button(role: .destructive) {
                if confirmRemove { removeTarget() } else { confirmRemove = true }
            } label: {
                Text(confirmRemove
                     ? "Tap again to permanently delete \u{201c}\(target.label)\u{201d}"
                     : "Stop tracking \u{201c}\(target.label)\u{201d} and delete its photos")
                    .font(.footnote)
            }
            if confirmRemove {
                Button("Cancel") { confirmRemove = false }.font(.footnote)
            }
        }
        .padding(.top, 8)
    }

    // MARK: - Data

    @MainActor
    private func load() async {
        guard let vault = model.vault else { return }
        do {
            let targets = try await FaceStore.listTargets(in: vault)
            target = targets.first { $0.id == targetId }
            checkIns = try await FaceStore.listCheckIns(targetId: targetId, in: vault)
            errorText = nil
            noticeText = nil
            confirmRemove = false
            if let baseline = checkIns.first, let jpeg = try? await vault.getBlob(id: baseline.blobId) {
                baselineImage = UIImage(data: jpeg)
                baselineSkinFraction = baselineImage.map { Comparability.liveSkinFraction(of: $0) }
            } else {
                baselineImage = nil
                baselineSkinFraction = nil
            }
        } catch {
            errorText = "Could not load this tracker."
        }
        await loadKey()
    }

    private func loadKey() async {
        guard let vault = model.vault else { return }
        apiKey = (try? await FaceStore.apiKey(in: vault)) ?? ""
    }

    private func shoot(target: FaceTarget) {
        guard let image = camera.capture() else { return }
        Task { await submit(target: target, image: image) }
    }

    @MainActor
    private func submit(target: FaceTarget, image: UIImage) async {
        guard let vault = model.vault, !busy else { return }
        guard let jpeg = image.jpegData(compressionQuality: 0.85) else { return }
        busy = true
        errorText = nil
        noticeText = nil
        defer { busy = false }

        do {
            guard let baseline else {
                let created = try await FaceStore.recordCheckIn(
                    .init(targetId: target.id, jpegData: jpeg, verdict: nil, judgeId: nil, error: nil, metrics: nil, seq: 0),
                    in: vault
                )
                checkIns = [created]
                baselineImage = image
                baselineSkinFraction = Comparability.liveSkinFraction(of: image)
                return
            }

            guard let baselineData = try await vault.getBlob(id: baseline.blobId),
                  let baselineUIImage = UIImage(data: baselineData) else {
                errorText = "The baseline photo could not be read."
                return
            }

            // Gate the PAIR before spending a call on it. Measured on real
            // photos: a framing gap alone makes the judge report a confident
            // direction on skin that has not changed. See Comparability.swift.
            let gate = Comparability.compare(baseline: baselineUIImage, current: image)
            if let warning = gate.warning { noticeText = warning }

            var verdict: Verdict?
            var judgeId: String?
            var judgeError: String?

            if !gate.ok {
                judgeError = gate.reason
            } else if apiKey.isEmpty {
                judgeError = "No model key set yet, so this photo was saved without a verdict. Add one under You."
            } else {
                let judge = GeminiJudge(apiKey: apiKey)
                do {
                    verdict = try await judge.compare(.init(
                        baselineJPEG: baselineData, currentJPEG: jpeg,
                        target: target.label, goal: target.goal,
                        daysApart: daysBetween(baseline.at, Date())
                    ))
                    judgeId = judge.id
                } catch let error as JudgeError {
                    judgeError = error.localizedDescription
                } catch {
                    judgeError = error.localizedDescription
                }
            }

            let created = try await FaceStore.recordCheckIn(
                .init(
                    targetId: target.id, jpegData: jpeg, verdict: verdict, judgeId: judgeId,
                    error: judgeError,
                    metrics: .init(framingRatio: gate.framingRatio, brightnessDelta: gate.brightnessDelta, blocked: !gate.ok, warned: gate.warning != nil),
                    seq: checkIns.count
                ),
                in: vault
            )
            checkIns.append(created)
            if let judgeError { errorText = judgeError }
        } catch {
            errorText = "That photo could not be saved."
        }
    }

    private func changeCadence(_ choice: CadenceChoice) {
        guard let vault = model.vault, var target else { return }
        Task {
            target = try await FaceStore.setCadence(target, days: daysForChoice(choice), in: vault)
            self.target = target
        }
    }

    private func removeTarget() {
        guard let vault = model.vault else { return }
        Task {
            try? await FaceStore.deleteTarget(targetId, in: vault)
            onChanged()
        }
    }
}

private struct HistoryThumbnail: View {
    let checkIn: FaceCheckIn
    let vault: Vault?
    let isBaseline: Bool
    @State private var image: UIImage?

    var body: some View {
        VStack(spacing: 4) {
            Group {
                if let image {
                    Image(uiImage: image).resizable().scaledToFill()
                } else {
                    Color(.tertiarySystemFill)
                }
            }
            .frame(width: 84, height: 112)
            .clipShape(RoundedRectangle(cornerRadius: 10))

            Text(caption).font(.caption2).foregroundStyle(.secondary)
        }
        .task {
            guard let vault, let data = try? await vault.getBlob(id: checkIn.blobId) else { return }
            image = UIImage(data: data)
        }
    }

    private var caption: String {
        let mark: String
        if isBaseline { mark = "base" }
        else if let verdict = checkIn.verdict {
            switch verdict.direction {
            case .improved: mark = "↑"
            case .worse: mark = "↓"
            case .unchanged: mark = "="
            case .unclear: mark = "?"
            }
        } else { mark = "—" }
        let formatter = DateFormatter()
        formatter.dateFormat = "d MMM"
        return "\(mark) \(formatter.string(from: checkIn.at))"
    }
}
