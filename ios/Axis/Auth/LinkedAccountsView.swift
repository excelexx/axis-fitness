import SwiftUI

/// Which providers can open this account.
///
/// Signing in with Apple and later with Google produces two Firebase uids, and
/// therefore two separate local partitions. Nothing warned about it, nothing
/// could undo it, and the second history started empty — so someone who tapped
/// the other button once, months later, would find their check-ins "gone" when
/// they were simply behind an identity they were no longer using.
///
/// Connecting a provider here attaches it to the account already open. The uid
/// does not change, so the history is the same history; there is just a second
/// way in.
struct LinkedAccountsView: View {
    @EnvironmentObject private var model: AppModel

    @State private var working: SignInProvider?
    @State private var note: String?

    private var linked: Set<String> {
        Set(model.currentUser?.providerIDs ?? [])
    }

    var body: some View {
        Screen {
            VStack(alignment: .leading, spacing: 8) {
                Text("Ways to sign in")
                    .font(AxisFont.display(28))
                    .foregroundStyle(Tokens.ink)
                    .accessibilityAddTraits(.isHeader)
                Text(
                    """
                    Your scans belong to this account, not to the button you used to \
                    open it. Connecting a second provider gives you another way in \
                    without starting a separate history.
                    """
                )
                .font(AxisFont.text(14, .regular))
                .foregroundStyle(Tokens.textMuted2)
            }
            .frame(maxWidth: .infinity, alignment: .leading)

            Card {
                VStack(alignment: .leading, spacing: 0) {
                    ForEach(Array(SignInProvider.allCases.enumerated()), id: \.element.id) { index, provider in
                        if index > 0 {
                            Rectangle()
                                .fill(Tokens.hairline)
                                .frame(height: 1)
                                .accessibilityHidden(true)
                        }
                        row(for: provider)
                    }
                }
            }

            if let note {
                Text(note)
                    .font(AxisFont.text(13, .regular))
                    .foregroundStyle(Tokens.textMuted2)
                    .fixedSize(horizontal: false, vertical: true)
            }

            Text(
                """
                If a provider is already its own Axis account, Axis will not connect it \
                here — doing so would leave that account's history unreachable. Sign in \
                with it directly to use that history instead.
                """
            )
            .font(AxisFont.text(12, .regular))
            .foregroundStyle(Tokens.textFaint)
            .fixedSize(horizontal: false, vertical: true)
        }
        .navigationTitle("Ways to sign in")
        .navigationBarTitleDisplayMode(.inline)
    }

    @ViewBuilder
    private func row(for provider: SignInProvider) -> some View {
        let isLinked = linked.contains(provider.firebaseProviderID)
        let isWorking = working == provider

        HStack(spacing: 12) {
            VStack(alignment: .leading, spacing: 3) {
                Text(provider.displayName)
                    .font(AxisFont.text(15, .semibold))
                    .foregroundStyle(Tokens.ink)
                Text(isLinked ? "Connected" : "Not connected")
                    .font(AxisFont.text(13, .regular))
                    .foregroundStyle(Tokens.textMuted2)
            }
            Spacer(minLength: 8)

            if isLinked {
                Image(systemName: "checkmark.circle.fill")
                    .foregroundStyle(Tokens.ink)
                    .accessibilityHidden(true)
            } else if isWorking {
                ProgressView()
            } else {
                TextButton(title: "Connect") {
                    Task { await connect(provider) }
                }
            }
        }
        .frame(minHeight: 44)
        .accessibilityElement(children: .combine)
        .accessibilityLabel("\(provider.displayName), \(isLinked ? "connected" : "not connected")")
    }

    @MainActor
    private func connect(_ provider: SignInProvider) async {
        working = provider
        defer { working = nil }
        note = nil

        if await model.link(provider) {
            note = "\(provider.displayName) can now open this account."
        } else {
            // A cancellation leaves no error; saying nothing is correct there.
            note = model.lastError
        }
    }
}
