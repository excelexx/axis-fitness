import SwiftUI

/// Entering the rate your own account is charged.
///
/// The framing of this screen is the whole point of it. Every other number in
/// Axis is something the app measured; this is the one number it is asking a
/// person for, because it is the one number it has no business asserting. So
/// the copy never says "the price" — it says the rate *you* are charged, and
/// the resulting figure is attributed back to what was entered here every time
/// it appears.
///
/// Optional throughout. Someone who never opens this screen still gets the
/// token count, which is the honest part; the money is a convenience layered on
/// top of it and is absent rather than guessed.
struct JudgeRateView: View {
    @Environment(\.dismiss) private var dismiss

    @State private var drafts: [JudgeProvider: Draft] = [:]

    /// What is in the fields, as typed.
    ///
    /// Held as strings rather than as `Double?` so a half-typed "0." is not
    /// destroyed on every keystroke, and so an unparseable entry can be shown
    /// as unparseable rather than silently becoming zero — a rate of zero would
    /// report every comparison as free.
    private struct Draft: Equatable {
        var input = ""
        var output = ""
        var enteredAt: Date?

        var isEmpty: Bool {
            input.trimmingCharacters(in: .whitespaces).isEmpty
                && output.trimmingCharacters(in: .whitespaces).isEmpty
        }

        var parsed: JudgeCost.Rate? {
            guard
                let input = Double(input.trimmingCharacters(in: .whitespaces)),
                let output = Double(output.trimmingCharacters(in: .whitespaces)),
                input >= 0, output >= 0
            else { return nil }
            return JudgeCost.Rate(
                inputPerMillion: input,
                outputPerMillion: output,
                enteredAt: enteredAt ?? Date()
            )
        }

        /// Typed something, but not something that parses. Distinct from empty:
        /// empty means "no rate", this means "check what you typed".
        var isInvalid: Bool { !isEmpty && parsed == nil }
    }

    var body: some View {
        Screen {
            header
            ForEach(JudgeProvider.allCases) { provider in
                providerCard(provider)
            }
            footnote
        }
        .navigationTitle("Your rates")
        .navigationBarTitleDisplayMode(.inline)
        .task { load() }
        .onDisappear { save() }
    }

    // MARK: - Header

    private var header: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("What your key costs you")
                .font(AxisFont.display(28))
                .foregroundStyle(Tokens.ink)
                .accessibilityAddTraits(.isHeader)
            Text(
                """
                Axis counts the tokens a comparison uses, because that is a property of \
                the request. What you are charged for them is a property of your account \
                — free tiers, credits and negotiated rates all differ — so if you want \
                the token count turned into money, the rate has to come from you.
                """
            )
            .font(AxisFont.text(14, .regular))
            .foregroundStyle(Tokens.textMuted2)
            .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    // MARK: - Per provider

    private func providerCard(_ provider: JudgeProvider) -> some View {
        let draft = drafts[provider] ?? Draft()

        return VStack(alignment: .leading, spacing: 10) {
            SectionLabel(provider.displayName)
            Card {
                VStack(alignment: .leading, spacing: 12) {
                    rateField(
                        "Input, per million tokens",
                        text: binding(for: provider, \.input)
                    )
                    rateField(
                        "Output, per million tokens",
                        text: binding(for: provider, \.output)
                    )

                    if draft.isInvalid {
                        Text("That is not a number Axis can read. Use digits and a decimal point.")
                            .font(AxisFont.text(12, .regular))
                            .foregroundStyle(Tokens.warn)
                            .fixedSize(horizontal: false, vertical: true)
                    } else if let entered = draft.enteredAt, !draft.isEmpty {
                        Text(staleness(entered))
                            .font(AxisFont.text(12, .regular))
                            .foregroundStyle(Tokens.textFaint)
                            .fixedSize(horizontal: false, vertical: true)
                    } else {
                        Text("Find these on \(provider.keyOrigin), under pricing or billing.")
                            .font(AxisFont.text(12, .regular))
                            .foregroundStyle(Tokens.textFaint)
                            .fixedSize(horizontal: false, vertical: true)
                    }

                    if !draft.isEmpty {
                        TextButton(title: "Clear", role: .destructive) {
                            drafts[provider] = Draft()
                            JudgeCost.Rates.set(nil, for: provider)
                        }
                    }
                }
            }
        }
    }

    private func rateField(_ label: String, text: Binding<String>) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 12) {
            Text(label)
                .font(AxisFont.text(14, .regular))
                .foregroundStyle(Tokens.ink)
            Spacer(minLength: 8)
            TextField("—", text: text)
                .font(AxisFont.text(15, .semibold))
                .foregroundStyle(Tokens.ink)
                .multilineTextAlignment(.trailing)
                .keyboardType(.decimalPad)
                .frame(maxWidth: 110)
                .accessibilityLabel(label)
        }
        .frame(minHeight: 44)
    }

    /// Says how old the entry is, in the same terms the projection uses.
    ///
    /// A rate somebody typed nine months ago is not wrong, but it is not
    /// current either, and the difference between those two is exactly what a
    /// person needs to know before trusting a figure derived from it.
    private func staleness(_ entered: Date) -> String {
        let age = Date().timeIntervalSince(entered)
        guard age > JudgeCost.Rate.stalenessInterval else {
            return "Entered \(entered.formatted(date: .abbreviated, time: .omitted))."
        }
        return """
            Entered \(entered.formatted(date: .abbreviated, time: .omitted)) — more than \
            three months ago. Worth checking against your provider's billing page.
            """
    }

    private var footnote: some View {
        Text(
            """
            Nothing here is sent anywhere, and Axis never sees a bill. These are used only \
            to turn a token count into a figure on the usage screen, and every figure that \
            results says it came from a rate you entered.
            """
        )
        .font(AxisFont.text(12, .regular))
        .foregroundStyle(Tokens.textFaint)
        .fixedSize(horizontal: false, vertical: true)
    }

    // MARK: - Binding

    /// One binding factory rather than six bindings.
    ///
    /// Writing through a key path keeps the `enteredAt` bookkeeping in a single
    /// place: editing either field restamps the entry, because a rate half
    /// updated from a nine-month-old one is not nine months old any more.
    private func binding(
        for provider: JudgeProvider,
        _ field: WritableKeyPath<Draft, String>
    ) -> Binding<String> {
        Binding(
            get: { (drafts[provider] ?? Draft())[keyPath: field] },
            set: { updated in
                var draft = drafts[provider] ?? Draft()
                guard draft[keyPath: field] != updated else { return }
                draft[keyPath: field] = updated
                draft.enteredAt = Date()
                drafts[provider] = draft
            }
        )
    }

    // MARK: - Loading and saving

    private func load() {
        for provider in JudgeProvider.allCases {
            guard let rate = JudgeCost.Rates.rate(for: provider) else { continue }
            drafts[provider] = Draft(
                input: Self.format(rate.inputPerMillion),
                output: Self.format(rate.outputPerMillion),
                enteredAt: rate.enteredAt
            )
        }
    }

    /// Saved on the way out rather than on each keystroke.
    ///
    /// Typing "1" on the way to "1.25" would otherwise store a rate five times
    /// too low and, for the moment it existed, report five times too little.
    /// An entry that does not parse is **left alone**, not cleared.
    ///
    /// Someone who mistypes over a rate they entered months ago should not
    /// silently lose it — and there is nowhere to tell them, because this runs
    /// as the screen leaves. The field itself already says the number cannot be
    /// read, while it is still on screen and still fixable, which is the only
    /// moment the message is any use.
    private func save() {
        for provider in JudgeProvider.allCases {
            let draft = drafts[provider] ?? Draft()
            if draft.isEmpty {
                JudgeCost.Rates.set(nil, for: provider)
                continue
            }
            guard let rate = draft.parsed else { continue }
            JudgeCost.Rates.set(rate, for: provider)
        }
    }

    /// Trailing zeros removed, because "0.10" and "0.1" are the same rate and
    /// one of them looks like it was typed by a machine.
    private static func format(_ value: Double) -> String {
        let formatter = NumberFormatter()
        formatter.minimumFractionDigits = 0
        formatter.maximumFractionDigits = 6
        formatter.numberStyle = .decimal
        formatter.usesGroupingSeparator = false
        return formatter.string(from: NSNumber(value: value)) ?? "\(value)"
    }
}
