import AuthenticationServices
import GoogleSignIn
import SwiftUI

struct WelcomeView: View {
    @EnvironmentObject private var model: AppModel
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @Environment(\.colorScheme) private var colorScheme
    @State private var legalDocument: WelcomeLegalDocument?

    var body: some View {
        ZStack {
            Tokens.bg.ignoresSafeArea()

            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    Spacer(minLength: dynamicTypeSize.isAccessibilitySize ? 12 : 52)

                    Text("AXIS")
                        .font(AxisFont.text(12, .bold))
                        .tracking(1.4)
                        .foregroundStyle(Module.body.accent.deep)

                    Text("See the change.\nKeep the proof.")
                        .font(AxisFont.display(42, .heavy))
                        .tracking(-1.1)
                        .foregroundStyle(Tokens.ink)
                        .fixedSize(horizontal: false, vertical: true)
                        .accessibilityAddTraits(.isHeader)

                    Text("Track your body and face over time with consistent, private check-ins.")
                        .font(AxisFont.text(16, .medium))
                        .lineSpacing(5)
                        .foregroundStyle(Tokens.textMuted2)
                        .fixedSize(horizontal: false, vertical: true)
                        .padding(.bottom, 12)

                    SignInWithAppleButton(.continue) { request in
                        model.prepareAppleRequest(request)
                    } onCompletion: { result in
                        Task { await model.completeAppleSignIn(result) }
                    }
                    .signInWithAppleButtonStyle(colorScheme == .dark ? .white : .black)
                    .frame(height: 54)
                    .frame(maxWidth: Tokens.actionMaxWidth)
                    .frame(maxWidth: .infinity)
                    .disabled(!appleSignInEnabled)
                    .opacity(appleSignInEnabled ? 1 : 0.45)
                    .accessibilityLabel("Continue with Apple")
                    .accessibilityValue(signInAccessibilityValue(for: .apple))

                    GoogleBrandedSignInButton(
                        enabled: googleSignInEnabled
                    ) {
                        Task { await model.signIn(with: .google) }
                    }
                    .frame(height: 54)
                    .frame(maxWidth: Tokens.actionMaxWidth)
                    .frame(maxWidth: .infinity)
                    .opacity(googleSignInEnabled ? 1 : 0.45)
                    .accessibilityLabel("Continue with Google")
                    .accessibilityValue(signInAccessibilityValue(for: .google))

                    if let provider = model.activeSignInProvider {
                        HStack(spacing: 8) {
                            ProgressView()
                                .accessibilityHidden(true)
                            Text("Signing in with \(providerName(provider))…")
                                .font(AxisFont.text(13, .semibold))
                        }
                        .foregroundStyle(Tokens.textMuted2)
                        .frame(maxWidth: .infinity)
                        .accessibilityElement(children: .combine)
                    } else if model.authenticationConfiguration == .checking {
                        HStack(spacing: 8) {
                            ProgressView()
                                .accessibilityHidden(true)
                            Text("Preparing sign in…")
                                .font(AxisFont.text(13, .semibold))
                        }
                        .foregroundStyle(Tokens.textMuted2)
                        .frame(maxWidth: .infinity)
                        .accessibilityElement(children: .combine)
                    }

                    if let issue = model.authenticationConfiguration.issue {
                        Notice(text: issue)
                            .padding(.top, 2)
                    }

                    if let error = model.lastError {
                        Notice(text: error)
                            .padding(.top, 2)
                    }

                    Text("Your scans stay in this account's protected storage on this device. Signing out does not erase them.")
                        .font(AxisFont.text(12, .medium))
                        .lineSpacing(3)
                        .foregroundStyle(Tokens.textFaint)
                        .padding(.top, 4)
                        .fixedSize(horizontal: false, vertical: true)

                    VStack(spacing: 2) {
                        Text("By continuing, you agree to the Axis terms and acknowledge the privacy notice.")
                            .font(AxisFont.text(12, .medium))
                            .multilineTextAlignment(.center)
                            .foregroundStyle(Tokens.textMuted)
                            .fixedSize(horizontal: false, vertical: true)

                        HStack(spacing: 8) {
                            legalButton("Terms", document: .terms)
                            legalButton("Privacy", document: .privacy)
                        }
                        .frame(maxWidth: .infinity)
                    }
                    .frame(maxWidth: Tokens.actionMaxWidth)
                    .frame(maxWidth: .infinity)

                    Spacer(minLength: 28)
                }
                .padding(.horizontal, 24)
                .frame(maxWidth: Tokens.readableMaxWidth, alignment: .leading)
                .frame(maxWidth: .infinity)
            }
            .scrollDismissesKeyboard(.interactively)
            .scrollIndicators(.hidden)
            .scrollBounceBehavior(.basedOnSize)
        }
        .module(.body)
        .sheet(item: $legalDocument) { document in
            WelcomeLegalView(document: document)
        }
    }

    private var appleSignInEnabled: Bool {
        model.authenticationConfiguration.appleSignInReady && model.activeSignInProvider == nil
    }

    private var googleSignInEnabled: Bool {
        model.authenticationConfiguration.googleSignInReady && model.activeSignInProvider == nil
    }

    private func signInAccessibilityValue(for provider: SignInProvider) -> String {
        if model.activeSignInProvider == provider { return "In progress" }
        if model.activeSignInProvider != nil { return "Unavailable while another sign-in is in progress" }

        let isConfigured = provider == .apple
            ? model.authenticationConfiguration.appleSignInReady
            : model.authenticationConfiguration.googleSignInReady
        return isConfigured ? "Available" : "Unavailable"
    }

    private func providerName(_ provider: SignInProvider) -> String {
        provider == .apple ? "Apple" : "Google"
    }

    private func legalButton(_ title: String, document: WelcomeLegalDocument) -> some View {
        Button(title) {
            legalDocument = document
        }
        .font(AxisFont.text(13, .bold))
        .foregroundStyle(Module.body.accent.deep)
        .frame(minWidth: 70, minHeight: 44)
        .contentShape(Rectangle())
    }

}

private enum WelcomeLegalDocument: String, Identifiable {
    case terms
    case privacy

    var id: String { rawValue }
    var title: String { self == .terms ? "Terms" : "Privacy notice" }
    var updated: String { "Last updated August 29, 2026" }
}

private struct WelcomeLegalSection: Identifiable {
    let title: String
    let body: String
    var id: String { title }
}

private struct WelcomeLegalView: View {
    let document: WelcomeLegalDocument
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    Text(document.updated)
                        .font(AxisFont.text(12, .medium))
                        .foregroundStyle(Tokens.textMuted)

                    ForEach(sections) { section in
                        VStack(alignment: .leading, spacing: 7) {
                            Text(section.title)
                                .font(AxisFont.display(20, .heavy))
                                .foregroundStyle(Tokens.ink)
                                .accessibilityAddTraits(.isHeader)
                            Text(section.body)
                                .font(AxisFont.text(15, .regular))
                                .lineSpacing(5)
                                .foregroundStyle(Tokens.textMuted2)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                    }
                }
                .padding(.horizontal, Tokens.screenPad)
                .padding(.vertical, 20)
                .frame(maxWidth: Tokens.readableMaxWidth, alignment: .leading)
                .frame(maxWidth: .infinity)
            }
            .background(Tokens.bg)
            .navigationTitle(document.title)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }
                }
            }
        }
        .module(.body)
    }

    private var sections: [WelcomeLegalSection] {
        switch document {
        case .terms:
            return [
                WelcomeLegalSection(
                    title: "Progress tracking, not medical care",
                    body: "Axis is a personal progress-tracking tool. Its photographs, estimates, model comparisons, and trends are not a diagnosis, treatment recommendation, or substitute for a qualified health professional. Do not use Axis for an emergency or a clinical decision."
                ),
                WelcomeLegalSection(
                    title: "Your content and account",
                    body: "Only add photographs and information that you have the right and consent to use. You are responsible for protecting access to the device, the signed-in provider account, exported files, and any model API key entered in Axis. Apple, Google, Firebase, and Gemini remain subject to their own terms."
                ),
                WelcomeLegalSection(
                    title: "Local data",
                    body: "Scan history is local to the device in this build. It may be lost if the app or device is removed or reset. Signing out keeps that local history; deleting the Axis account is intended to permanently remove the account and its local partition."
                ),
                WelcomeLegalSection(
                    title: "Responsible use",
                    body: "Do not use Axis to violate another person's privacy, applicable law, provider rules, or the security of the service. Features may change while the product is under development."
                )
            ]
        case .privacy:
            return [
                WelcomeLegalSection(
                    title: "What Axis keeps",
                    body: "Axis keeps scans, photographs, goals, preferences, and a user-supplied model key in a local partition on the device. Each partition is associated with the stable Firebase user ID for the signed-in account. This build does not synchronize that history to an Axis server or to Firebase."
                ),
                WelcomeLegalSection(
                    title: "Account information",
                    body: "Apple or Google and Firebase Authentication process the sign-in. Axis receives the resulting Firebase user ID and may receive the name, email address, and provider identity made available by the selected provider. Their privacy terms also apply to that processing."
                ),
                WelcomeLegalSection(
                    title: "Face comparisons",
                    body: "When a person explicitly requests a Face comparison, Axis sends the selected baseline and current photographs, along with the comparison prompt, to Google's Gemini API using the API key supplied in Axis. Body history and unrelated scans are not included in that request. Google's terms and privacy policy govern its processing."
                ),
                WelcomeLegalSection(
                    title: "Sign-out, deletion, and exports",
                    body: "Signing out closes the active partition but leaves its local history for a later sign-in. Deleting the account removes the Firebase identity first, then Axis attempts to erase that account's local partition. If protected files cannot be removed immediately, Axis reports the issue and retries. Clearing device storage can permanently remove local-only history. Exported backups are readable files and should be stored somewhere trusted."
                )
            ]
        }
    }
}

/// Google's own UIKit control provides the approved logo, wording, spacing,
/// and interaction states while SwiftUI owns the surrounding entrance.
private struct GoogleBrandedSignInButton: UIViewRepresentable {
    let enabled: Bool
    let action: () -> Void

    func makeCoordinator() -> Coordinator {
        Coordinator(action: action)
    }

    func makeUIView(context: Context) -> GIDSignInButton {
        let button = GIDSignInButton()
        button.style = .wide
        // Google's light treatment is the neutral branded option; the dark
        // treatment is a fully saturated blue rectangle.
        button.colorScheme = .light
        button.addTarget(context.coordinator, action: #selector(Coordinator.signIn), for: .touchUpInside)
        return button
    }

    func updateUIView(_ button: GIDSignInButton, context: Context) {
        button.isEnabled = enabled
        context.coordinator.action = action
    }

    final class Coordinator: NSObject {
        var action: () -> Void

        init(action: @escaping () -> Void) {
            self.action = action
        }

        @objc func signIn() {
            action()
        }
    }
}
