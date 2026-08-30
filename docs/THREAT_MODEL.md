# Threat model

Axis is a native iOS app. It was also a React web app until that implementation
was archived at the `web-final` tag; this document describes only what ships.

## Protected data

1. Body and face photographs captured over time.
2. Measurements, comparisons, quality signals, and longitudinal history.
3. Goals, profile details, preferences, and model provider keys.

Photographs are the highest-value item. They identify a person, they are often
intimate, they cannot be rotated like a credential, and — because the product is
a series — the loss of the series is itself a harm, not only its disclosure.

## Architecture and trust boundaries

```text
Apple / Google
      │  identity, via Firebase Authentication
      ▼
signed-in app ── Firebase uid ── account-scoped local files
      │                             (Application Support/Accounts/<sha256(uid)>/)
      │                             NSFileProtectionComplete
      │
      ├─ keychain ── one API key per (account, provider)
      │              kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly
      │
      └─ one explicit face comparison ── the chosen model provider, over TLS
                                          (Gemini | OpenAI | Anthropic)
```

Firebase is an identity boundary, not a backend for scans. The session is
restored and validated before the matching account directory is opened. Signing
out closes that directory without deleting it. Account deletion reauthenticates
with the provider, deletes the remote identity, then removes only that
account's local files, keychain items, budget ledger and diagnostics.

Nothing is uploaded. There is no Axis server.

## Adversaries and coverage

| Adversary | Coverage |
|---|---|
| Another Axis account on the same device | Covered. Files are partitioned by `sha256(uid)`, keychain items are scoped per account and provider, and no store opens before a session is restored. |
| Someone holding a locked iPhone | Covered at rest. Account files are `NSFileProtectionComplete`; keychain items are `AfterFirstUnlockThisDeviceOnly`. |
| Someone holding an unlocked, signed-in iPhone | **Not covered.** They can use the app. There is no second lock; the passphrase gate was removed with the web app. |
| An attacker restoring an encrypted device backup elsewhere | Partly covered. Keychain items are `ThisDeviceOnly` and do not travel. Photographs do, unless excluded. |
| Network attacker | TLS protects provider calls. A compromised provider is outside this code's control. |
| A model provider | **In the trust boundary by design** for comparison images only. See below. |
| Compromised dependency | Partly covered. Firebase and GoogleSignIn are pinned by `Package.resolved` and execute with app authority. There is no automated dependency audit since CI was removed. |
| Compromised or jailbroken OS | Not covered. |
| Someone reading the screen | Not covered. Screenshots, screen recording and observation are not prevented. |

## Residual risks

**Local data is not application-encrypted.** Removing the passphrase removed the
app-level key. Protection is the platform's: file protection, device passcode,
Secure Enclave. Anyone who can read the container on an unlocked device can read
the records. This is a deliberate trade — an app-level key that the app itself
must hold to function protects against a narrower set of attackers than it
appears to, and it cost a lock screen on every launch.

**There is no cloud backup.** A Firebase identity names the local partition; it
does not copy it. Deleting the app, losing the device, or a failed restore
destroys the history. Face history has an export; **Body scans, profile
preferences and model keys are not in it.** For an app whose value is a series
that cannot be recreated, this is the largest practical risk to a user, and it
is a gap rather than a decision.

**Sessions persist across launches.** Firebase keeps a session so a returning
person does not sign in every time. Access to an unlocked device is therefore
enough to resume. The session is revalidated with the provider at launch and,
since `SessionMonitor`, on foreground at most every five minutes — a revoked or
deleted account stops working without waiting for a cold start. A network-only
failure deliberately keeps the cached session rather than signing someone out
mid-check-in.

**Account deletion spans two systems.** The remote identity is deleted first,
after fresh provider authentication, then local files. If local removal is
blocked — typically a locked device — the app says so and retries at next
launch. Deleting remote-first avoids destroying valid history when the provider
refuses.

**Images leave the device for comparison, and only then.** A face check-in sends
its reference and current frame to the provider the person chose, using the
person's own key. That provider governs processing at that boundary. Firebase
never receives images. Body scans are never sent anywhere — `ios/Axis/Body/`
makes no network calls at all. The privacy manifest declares photographs as
collected for this reason.

**A model key is readable by the app that uses it.** It lives in the keychain
rather than in `axis.json`, which removes it from the account directory, from
anything that copies that directory, and from a device backup. It must still be
readable in-process to sign a request, so a compromised app or OS can obtain it.

**Exports are plaintext.** Face backups and Body export packages contain
photographs and leave the app's protection boundary entirely. Once written, they
inherit whatever protects the destination. Raw depth is off by default in the
Body export because it is both sensitive and useful only to specialist tools.

**Diagnostics are local and bounded.** `JudgeDiagnostics` keeps at most 40
entries per account: outcome, provider, duration. No images, no identifiers,
nothing transmitted. It is a debugging aid, not analytics.

**No automated gate.** CI was removed with the web app. `make verify` — build
plus `AxisTests` — is the only check, and it runs only when someone runs it.

## Release checks

- Apple and Google sign-in, cancellation, restoration, revocation, sign-out and
  account deletion, on a real device against the production Firebase project.
- Sign in as two accounts; prove neither can read or delete the other's files or
  keychain items.
- Revoke a session on a second device; confirm the first stops working on
  foreground rather than at next launch.
- Confirm file protection on device, and that Body capture files are excluded
  from backup.
- Delete an account; confirm the account directory, keychain items, ledger and
  diagnostics are all gone.
- Re-read the chosen providers' privacy terms, and the in-app copy that
  describes where images go.
