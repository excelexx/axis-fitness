import SwiftUI

/// What Axis can answer, what it cannot, and what would unlock the rest.
///
/// ## Why show this to anyone
///
/// Because the honest numbers are unflattering and hiding them is how a product
/// starts believing its own roadmap. `CapabilityReport` derives everything from
/// the corpus and from which primitives actually exist, so when a primitive
/// lands the numbers move on their own and when one is claimed and is not there
/// the numbers say so.
///
/// The distinction this screen is most careful about is between *cannot yet*
/// and *never will*. Fifty-six of the corpus's questions will never be answered
/// — the effect is smaller than the noise, or a camera is the wrong instrument,
/// or answering would be a medical claim — and presenting those as a backlog
/// would be a promise nobody can keep.
struct RoadmapView: View {
    private let summary = CapabilityReport.summary()
    private let blocking = CapabilityReport.blockingPrimitives()
    private let domains = CapabilityReport.byDomain()

    var body: some View {
        Screen {
            ScreenTitle("What Axis can answer")

            Paragraph(
                "Axis works from a catalogue of \(summary.total) questions people "
                + "actually ask about their own bodies, each classified by whether "
                + "a photograph could answer it at all.")

            counts
            neverSection
            nextSection
            domainSection
        }
    }

    private var counts: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 10) {
                StatTile(value: "\(summary.answerable)",
                         caption: "answerable today", style: .accent)
                StatTile(value: "\(summary.blockedOnPrimitives)",
                         caption: "in scope, not built yet")
            }
            HStack(spacing: 10) {
                StatTile(value: "\(summary.singleFrame)",
                         caption: "need no history at all")
                StatTile(value: "\(summary.refused)",
                         caption: "will never be answered")
            }
        }
    }

    /// Kept separate from the backlog on purpose. These are not "not yet".
    private var neverSection: some View {
        Card(radius: Tokens.rCardSm) {
            VStack(alignment: .leading, spacing: 6) {
                Overline("Why some questions will never be answered", muted: true)
                Text(
                    "For \(summary.refused) of them the change being asked about "
                    + "is smaller than the difference between two photos taken a "
                    + "minute apart, or a camera is simply the wrong instrument, "
                    + "or answering would be a medical opinion. Better software "
                    + "does not change any of those.")
                    .font(AxisFont.text(13, .medium))
                    .foregroundStyle(Tokens.textMuted)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    @ViewBuilder
    private var nextSection: some View {
        if let next = CapabilityReport.nextPrimitive() {
            VStack(alignment: .leading, spacing: 10) {
                SectionLabel("What would unlock the most")
                Card(style: .accent) {
                    VStack(alignment: .leading, spacing: 8) {
                        Text(next.primitive.label.capitalized)
                            .font(AxisFont.text(16, .semibold))
                        Text("Would answer \(next.unlocks) more questions on its "
                             + "own, and contributes to others.")
                            .font(AxisFont.text(13, .medium))
                            .foregroundStyle(Tokens.textMuted)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }

                ForEach(Array(blocking.prefix(5)), id: \.primitive) { entry in
                    HStack {
                        Text(entry.primitive.label)
                            .font(AxisFont.text(13, .medium))
                        Spacer()
                        Text("\(entry.blocks)")
                            .font(AxisFont.text(13, .semibold))
                            .monospacedDigit()
                            .foregroundStyle(Tokens.textMuted)
                    }
                }

                // Blocking count and unlock count are different numbers, and
                // reporting the first as the second is the flattering error.
                Text("The numbers on the right are how many questions each one "
                     + "stands in the way of — most questions need several, so "
                     + "they do not add up.")
                    .font(AxisFont.text(12, .medium))
                    .foregroundStyle(Tokens.textFaint)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    private var domainSection: some View {
        VStack(alignment: .leading, spacing: 8) {
            SectionLabel("By subject")
            ForEach(domains.prefix(10), id: \.domain) { entry in
                Card(radius: Tokens.rRow) {
                    HStack {
                        Text(entry.domain.label)
                            .font(AxisFont.text(14, .medium))
                        Spacer()
                        Text("\(entry.answerable)/\(entry.total)")
                            .font(AxisFont.text(13, .semibold))
                            .monospacedDigit()
                        if entry.refused > 0 {
                            Text("· \(entry.refused) never")
                                .font(AxisFont.text(12, .medium))
                                .foregroundStyle(Tokens.textFaint)
                        }
                    }
                }
            }
        }
    }
}
