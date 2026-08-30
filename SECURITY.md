# Security

Axis stores intimate photographs and long-running measurements. Security and
privacy claims must therefore describe the implementation exactly, including
where it stops.

Axis is a native iOS app. It was also a React web app until that implementation
was archived at the `web-final` tag; nothing below describes that code.

## Reporting a vulnerability

Open a private security advisory in the repository under **Security → Advisories
→ Report a vulnerability**. Do not open a public issue for an exploitable
problem. Include reproduction steps, observed behaviour, expected behaviour, and
a proof of concept where possible. There is no bug bounty.

## Current security model

- **Identity.** Firebase Authentication, with Sign in with Apple and Google.
  Axis never handles a password or a passphrase. A restored session is rejected
  unless its providers are `apple.com` or `google.com`.
- **Session validity.** Validated at launch, and again on foreground at most
  every five minutes, so an account revoked from another device stops working
  without waiting for a cold start. A network-only failure keeps the cached
  session rather than signing someone out mid-check-in.
- **Account isolation.** Every Firebase uid gets its own directory at
  `Application Support/Accounts/<sha256(uid)>/`. The directory name is derived,
  so a provider identifier cannot become a path. No store opens before a session
  is restored.
- **Data at rest.** Every write uses `.completeFileProtection`, and both the
  account and photo directories are created asking for the same class — closing
  the window between boot and first unlock. The app target carries
  `com.apple.developer.default-data-protection`.
- **Model provider keys.** Held in the keychain, one item per (account,
  provider), with `kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly`.
  `AfterFirstUnlock` because a comparison can begin while the device is locked;
  `ThisDeviceOnly` so a key does not travel in an encrypted backup. An earlier
  build kept the key in `axis.json`; the migration writes to the keychain before
  clearing the plaintext.
- **Sign-out.** Closes the active partition and retains it for that account's
  next valid session. An in-flight comparison cannot write into a closed
  account: `AccountStoreAccessGate` is invalidated synchronously first, and a
  gate once dead is never reused.
- **Account deletion.** Requires fresh provider authentication. The remote
  identity is deleted first, then only that account's local files, keychain
  items, budget ledger and diagnostics. A blocked local deletion is reported and
  retried at next launch.
- **Network.** The only outbound calls are Firebase Authentication and one model
  provider endpoint per comparison. `ios/Axis/Body/` makes no network calls at
  all. `GeminiJudge`, `OpenAIJudge` and `ClaudeJudge` are the only `URLSession`
  clients in the app besides the Firebase SDK.
- **Images.** A face check-in sends its reference and current frame to the
  chosen provider, over TLS, using the person's own key. Nothing else is sent,
  and nothing reaches Axis. Declared in `PrivacyInfo.xcprivacy` as photographs
  collected for app functionality, not linked to identity, no tracking.
- **Diagnostics.** At most 40 entries per account — outcome, provider, duration.
  No images, no identifiers, never transmitted.
- **Exports.** A Face backup or Body export package contains photographs in
  plaintext and leaves the app's protection boundary. The UI says so. Raw depth
  is off by default in the Body export.

Main implementations: `ios/Axis/Auth/`, `ios/Axis/Vault/AccountStore.swift`,
`ios/Axis/Judge/JudgeCredentials.swift`, `ios/Axis/Body/BodyScanStore.swift`.

## In scope

- Reading one signed-in account's files or keychain items from another account
- Opening scan data before session restoration completes
- Deleting or exposing the wrong partition during sign-out or deletion
- Authentication or session-restoration bypasses, and flaws in the
  reauthentication required before deletion
- A key readable outside the account it belongs to, or surviving that account's
  deletion
- Path traversal through a blob identifier or an account identifier
- Sending an image anywhere other than the provider the person selected
- Incorrect file-protection or backup-exclusion behaviour
- Supply-chain problems in the pinned Swift package dependencies

## Out of scope, or outside the guarantee

- An attacker with an unlocked, signed-in device. There is no second lock.
- Recovering local data through access the operating system has already granted.
  Data at rest is protected by the platform, not by an application-level key.
- A compromised or jailbroken OS, screen recording, or observation of the screen
- Provider outages, or the security properties of Apple, Google, or the model
  provider beyond Axis's integration with them
- Loss of history through device loss, app deletion, or a failed restore. There
  is no cloud backup, and Body scans are not included in the Face export — a
  real gap, recorded as one in the threat model rather than defended here.

## Verification

There is no CI. `make verify` builds the app and runs `AxisTests`, and it is the
only automated check that exists. Security-relevant coverage lives in
`AccountStoreTests` (partitioning, the access gate, traversal), and
`AuthenticationTests` / `AccountLinkingTests` (session lifecycle, deletion
paths, key removal on deletion).

See [`docs/THREAT_MODEL.md`](docs/THREAT_MODEL.md) for trust boundaries and
residual risks, and [`docs/JUDGE.md`](docs/JUDGE.md) for the comparison layer.
