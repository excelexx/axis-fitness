import SwiftUI

/// What leaves the device when Axis compares two photographs.
///
/// The app asks people to photograph their own face and body over months. The
/// question that deserves a real answer is where those photographs go, and the
/// answer given here is built from the request the app would actually send —
/// see `JudgeRequestInspector` — rather than written next to it and left to
/// drift.
struct WhatGetsSentView: View {
    @EnvironmentObject private var model: AppModel

    @State private var summary: JudgeRequestSummary?
    @State private var demonstration: JudgeImagePipeline.Demonstration?
    @State private var unavailable: String?

    private var accountID: String { model.currentUser?.id ?? "" }

    var body: some View {
        Screen {
            header

            if let summary {
                destinationCard(summary)
                payloadCard(summary)
                if let demonstration { resizeCard(demonstration) }
                headersCard(summary)
            } else if let unavailable {
                Notice(text: unavailable)
            }

            excludedCard
            footnote
        }
        .navigationTitle("What gets sent")
        .navigationBarTitleDisplayMode(.inline)
        .task { load() }
    }

    // MARK: - Sections

    private var header: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("What gets sent")
                .font(AxisFont.display(28))
                .foregroundStyle(Tokens.ink)
                .accessibilityAddTraits(.isHeader)
            Text(
                """
                A Face comparison is the only thing in Axis that leaves your device. \
                This page is built from the request Axis would actually send, not from \
                a description of it.
                """
            )
            .font(AxisFont.text(14, .regular))
            .foregroundStyle(Tokens.textMuted2)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func destinationCard(_ summary: JudgeRequestSummary) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            SectionLabel("Where")
            Card {
                VStack(alignment: .leading, spacing: 8) {
                    Text(summary.destination)
                        .font(AxisFont.text(15, .semibold))
                        .foregroundStyle(Tokens.ink)
                        .textSelection(.enabled)
                    Text("Over HTTPS, using the key you provided. Nothing goes to Axis — there is no Axis server.")
                        .font(AxisFont.text(13, .regular))
                        .foregroundStyle(Tokens.textMuted2)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
        }
    }

    private func payloadCard(_ summary: JudgeRequestSummary) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            SectionLabel("What")
            Card {
                VStack(alignment: .leading, spacing: 14) {
                    ForEach(summary.payload) { item in
                        VStack(alignment: .leading, spacing: 3) {
                            HStack(alignment: .firstTextBaseline) {
                                Text(item.label)
                                    .font(AxisFont.text(15, .semibold))
                                    .foregroundStyle(Tokens.ink)
                                Spacer(minLength: 8)
                                Text(
                                    ByteCountFormatter.string(
                                        fromByteCount: Int64(item.bytes), countStyle: .file
                                    )
                                )
                                .font(AxisFont.text(13, .regular))
                                .foregroundStyle(Tokens.textFaint)
                            }
                            Text(item.detail)
                                .font(AxisFont.text(13, .regular))
                                .foregroundStyle(Tokens.textMuted2)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                        .accessibilityElement(children: .combine)
                    }
                }
            }
            Text("About \(summary.totalBytesLabel) in total for a typical pair of photos.")
                .font(AxisFont.text(12, .regular))
                .foregroundStyle(Tokens.textFaint)
        }
    }

    /// What the photographs look like by the time they are in that payload.
    ///
    /// Numbers measured by running the shipping pipeline, in this process, a
    /// moment ago — see `JudgeImagePipeline.demonstrate`. If the resize were
    /// removed, this section would report no saving rather than continue to
    /// claim one.
    private func resizeCard(_ demo: JudgeImagePipeline.Demonstration) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            SectionLabel("Before they are sent")
            Card {
                VStack(alignment: .leading, spacing: 12) {
                    HStack(alignment: .center, spacing: 10) {
                        measure(demo.originalPixels, demo.originalBytesLabel)
                        Image(systemName: "arrow.right")
                            .font(.system(size: 12, weight: .semibold))
                            .foregroundStyle(Tokens.textFaint)
                            .accessibilityHidden(true)
                        measure(demo.preparedPixels, demo.preparedBytesLabel)
                        Spacer(minLength: 0)
                    }
                    .accessibilityElement(children: .combine)
                    .accessibilityLabel(
                        """
                        \(demo.originalPixels), \(demo.originalBytesLabel), becomes \
                        \(demo.preparedPixels), \(demo.preparedBytesLabel)
                        """
                    )

                    Text(
                        """
                        Photos are resized and re-encoded before they leave, and every \
                        camera tag — where it was taken, when, on what — is dropped in \
                        the process. The service resizes to about this size anyway, so \
                        nothing the judge would have looked at is lost.
                        """
                    )
                    .font(AxisFont.text(13, .regular))
                    .foregroundStyle(Tokens.textMuted2)
                    .fixedSize(horizontal: false, vertical: true)
                }
            }
            Text(demo.caption)
                .font(AxisFont.text(12, .regular))
                .foregroundStyle(Tokens.textFaint)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    private func measure(_ pixels: String, _ bytes: String) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(pixels)
                .font(AxisFont.text(14, .semibold))
                .foregroundStyle(Tokens.ink)
            Text(bytes)
                .font(AxisFont.text(12, .regular))
                .foregroundStyle(Tokens.textFaint)
        }
    }

    private func headersCard(_ summary: JudgeRequestSummary) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            SectionLabel("Request headers")
            Card {
                VStack(alignment: .leading, spacing: 10) {
                    ForEach(summary.headers) { header in
                        HStack(alignment: .firstTextBaseline) {
                            Text(header.name)
                                .font(AxisFont.text(13, .semibold))
                                .foregroundStyle(Tokens.ink)
                            Spacer(minLength: 8)
                            Text(header.value)
                                .font(AxisFont.text(13, .regular))
                                .foregroundStyle(
                                    header.isSecret ? Tokens.textMuted2 : Tokens.textFaint
                                )
                                .multilineTextAlignment(.trailing)
                        }
                        .accessibilityElement(children: .combine)
                    }
                }
            }
        }
    }

    private var excludedCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            SectionLabel("What is not sent")
            Card {
                VStack(alignment: .leading, spacing: 8) {
                    ForEach(JudgeRequestInspector.excluded, id: \.self) { item in
                        HStack(alignment: .firstTextBaseline, spacing: 8) {
                            Text("—")
                                .font(AxisFont.text(14, .regular))
                                .foregroundStyle(Tokens.textFaint)
                                .accessibilityHidden(true)
                            Text(item)
                                .font(AxisFont.text(14, .regular))
                                .foregroundStyle(Tokens.textMuted2)
                                .fixedSize(horizontal: false, vertical: true)
                            Spacer(minLength: 0)
                        }
                    }
                }
            }
        }
    }

    private var footnote: some View {
        Text(
            """
            Once a request arrives, the provider governs what happens to it. Axis cannot \
            make a promise on their behalf, so it does not — read their terms before \
            choosing one. Nothing is sent at all until you set a key and take a second \
            photograph of something you are tracking.
            """
        )
        .font(AxisFont.text(12, .regular))
        .foregroundStyle(Tokens.textFaint)
        .fixedSize(horizontal: false, vertical: true)
    }

    // MARK: - Loading

    /// Rendering and encoding a 12-megapixel frame is real work — tens of
    /// milliseconds at best, and this screen opens instantly today. Measuring
    /// it off the main actor keeps the honest number without paying for it in a
    /// hitch on appearance; the section simply arrives a moment later.
    private func measureResize() {
        let providers = JudgeSettings.providersInUse
        Task.detached(priority: .utility) {
            let measured = JudgeImagePipeline.demonstrate(for: providers)
            await MainActor.run { demonstration = measured }
        }
    }

    @MainActor
    private func load() {
        switch JudgeFactory.make(accountID: accountID) {
        case .failure(let reason):
            unavailable = reason.message
        case .success(let judge):
            guard let built = JudgeRequestInspector.summarize(judge: judge) else {
                unavailable = """
                    The selected judge does not make network requests, so nothing \
                    would leave the device.
                    """
                return
            }
            summary = built
            unavailable = nil
            measureResize()
        }
    }
}
