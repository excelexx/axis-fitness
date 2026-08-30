import AuthenticationServices
import GoogleSignIn
import SwiftUI

struct WelcomeView: View {
    @EnvironmentObject private var model: AppModel

    var body: some View {
        ZStack {
            Tokens.bg.ignoresSafeArea()

            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    Spacer(minLength: 52)

                    Text("AXIS")
                        .font(AxisFont.text(12, .bold))
                        .tracking(1.4)
                        .foregroundStyle(Module.body.accent.accent)

                    Text("See the change.\nKeep the proof.")
                        .font(AxisFont.display(42, .heavy))
                        .tracking(-1.1)
                        .foregroundStyle(Tokens.ink)

                    Text("Track your body and face over time with consistent, private check-ins.")
                        .font(AxisFont.text(16, .medium))
                        .lineSpacing(5)
                        .foregroundStyle(Tokens.textMuted2)
                        .padding(.bottom, 12)

                    SignInWithAppleButton(.continue) { request in
                        model.prepareAppleRequest(request)
                    } onCompletion: { result in
                        Task { await model.completeAppleSignIn(result) }
                    }
                    .signInWithAppleButtonStyle(.black)
                    .frame(height: 54)
                    .disabled(
                        !model.authenticationConfiguration.appleSignInReady ||
                        model.activeSignInProvider != nil
                    )
                    .opacity(
                        model.authenticationConfiguration.appleSignInReady &&
                        model.activeSignInProvider == nil ? 1 : 0.45
                    )

                    GoogleBrandedSignInButton(
                        enabled: model.authenticationConfiguration.googleSignInReady &&
                            model.activeSignInProvider == nil
                    ) {
                        Task { await model.signIn(with: .google) }
                    }
                    .frame(height: 54)
                    .opacity(
                        model.authenticationConfiguration.googleSignInReady &&
                        model.activeSignInProvider == nil ? 1 : 0.45
                    )

                    if model.activeSignInProvider != nil {
                        HStack(spacing: 8) {
                            ProgressView()
                            Text("Signing in…")
                                .font(AxisFont.text(13, .semibold))
                        }
                        .foregroundStyle(Tokens.textMuted2)
                        .frame(maxWidth: .infinity)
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

                    Spacer(minLength: 28)
                }
                .padding(.horizontal, 24)
                .frame(maxWidth: 520, alignment: .leading)
                .frame(maxWidth: .infinity)
            }
        }
        .module(.body)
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
        button.colorScheme = .dark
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
