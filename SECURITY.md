# Security

Axis stores intimate photographs and longitudinal measurements. This document
describes the protections the native iOS app implements, and the limits of those
protections.

## Reporting a vulnerability

Open a private repository advisory under **Security → Advisories → Report a
vulnerability**. Do not file a public issue for an exploitable problem. Include
reproduction steps, observed and expected behaviour, and a proof of concept when
possible. There is no bug bounty.

## Current security model

- **Identity and sessions.** Firebase Authentication provides Apple and Google
  sign-in. Axis neither handles passwords nor uses Firebase as a scan backend.
  Restored sessions are validated at launch and periodically on foreground.
- **Account isolation.** Each Firebase UID maps to a derived account directory
  under `Application Support/Accounts/<sha256(uid)>/`. A store is not opened
  until the matching session is restored. Signing out closes the active store;
  it does not erase that account's history.
- **Data at rest.** Account and capture files use complete iOS file protection.
  This protects data while the device is locked; it is not Axis encryption.
- **App lock.** A person can opt into Face ID, Touch ID, or device-passcode
  unlock after a configurable background interval. It protects against casual
  access to an unlocked phone, but does not encrypt stored files.
- **Provider keys.** Model-provider API keys are stored per account and provider
  in `ThisDeviceOnly` Keychain items, not in the account JSON or a device backup.
- **Explicit model processing.** A Face comparison sends only its chosen
  reference and current image over TLS to the selected provider (Gemini, OpenAI,
  or Anthropic) using the user's own key. Body scanning makes no network calls.
- **Deletion.** Account deletion requires fresh provider authentication, then
  deletes the remote identity and only the current account's local files,
  keychain items, comparison budget, and diagnostics. A temporarily blocked
  local cleanup is reported and retried.
- **Diagnostics and exports.** Diagnostics are local and bounded. Face backups
  and Body export packages can include plaintext photographs; once exported they
  are outside the app's protection boundary.

Primary implementations are in `ios/Axis/Auth/`, `ios/Axis/Vault/`,
`ios/Axis/Body/`, and `ios/Axis/Judge/`.

## In scope

- Cross-account access, overwrite, or deletion of local files or keychain items
- Opening account data before session restoration is complete
- Authentication, session-revalidation, linked-account, or deletion-flow flaws
- Sending a Body image or Face-comparison image to an unselected destination
- Incorrect file protection, Keychain scope, or backup-exclusion behaviour
- Path traversal through account or blob identifiers
- Supply-chain weaknesses in pinned Swift package dependencies

## Out of scope, or outside the guarantee

- A compromised or jailbroken operating system
- Screen recording, screenshots, or someone observing an unlocked screen
- A model provider's processing once the user explicitly requests a comparison
- Provider availability, policy, or security beyond Axis's integration
- Loss of local history after app deletion, device loss, or failed restore;
  there is no cloud synchronization or automatic recovery
- App-level encryption of local files; platform Data Protection is the boundary

## Verification

Run `make verify` before release. It generates the Xcode project, builds the
simulator target, and runs `AxisTests`. Security-relevant coverage includes
account partitioning and access-gate tests, authentication and deletion tests,
app-lock tests, and provider-key/diagnostics tests.

Before a release, exercise Apple and Google sign-in, cancellation, restoration,
revocation, sign-out, linked accounts, app lock, and account deletion on a
physical device configured for the production Firebase project.

For residual risks and trust boundaries, see
[`docs/THREAT_MODEL.md`](docs/THREAT_MODEL.md). For the comparison layer, see
[`docs/JUDGE.md`](docs/JUDGE.md).
