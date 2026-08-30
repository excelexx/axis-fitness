# Threat model

Axis is a native iOS app. The previous React app is archived at the `web-final`
tag and is not part of this model.

## Protected data

1. Body and face photographs, including Face references used for comparisons.
2. Measurements, quality signals, comparisons, dates, goals, preferences, and
   longitudinal history.
3. Firebase identity/session state and per-account model-provider API keys.

Photographs are the highest-impact asset: they can identify a person, may be
intimate, cannot be rotated, and become more sensitive as a long-running series.

## Architecture and trust boundaries

```text
Apple / Google
      │ identity through Firebase Authentication
      ▼
signed-in Axis app ── Firebase UID ── account-scoped local files
      │                                Application Support/Accounts/<sha256(uid)>
      │                                NSFileProtectionComplete
      ├─ optional device-owner app lock (Face ID, Touch ID, or passcode)
      ├─ Keychain: one provider key per account and provider, ThisDeviceOnly
      └─ explicit Face comparison ── chosen provider over TLS
                                   Gemini | OpenAI | Anthropic
```

Firebase is an identity boundary, not a scan backend. The matching account store
opens only after session restoration. Signing out closes it without deleting it.
Account deletion reauthenticates, deletes the remote identity, and then removes
only that account's local files, keys, budget record, and diagnostics.

No routine Body data leaves the device. A Face comparison intentionally sends its
chosen reference and current image to the selected provider. That provider is in
the trust boundary for those images; Axis has no server and does not receive them.

## Adversaries and coverage

| Adversary | Coverage |
| --- | --- |
| Different Axis account on the same device | Covered by UID-derived directories, per-account Keychain scope, and access-gated store opening. |
| Someone holding a locked iPhone | Protected at rest by complete file protection and Keychain accessibility. |
| Someone holding an unlocked, signed-in iPhone | Partly covered if the owner enabled App Lock; otherwise they can use the app. |
| Someone observing a screen or recording it | Not covered. |
| Network attacker | TLS protects provider traffic; provider compromise is outside this code's control. |
| Model provider | Deliberately trusted only for images in an explicit comparison. |
| Compromised dependency | Partly mitigated by pinned packages and review; code runs with app authority. |
| Compromised or jailbroken OS | Not covered. |

## Residual risks

**Local files are not application-encrypted.** File protection and device access
controls are the security boundary. The optional app lock reduces casual use of an
already-unlocked phone; it does not encrypt files or defend against a compromised
OS.

**There is no cloud backup or sync.** Firebase names a local partition but does
not copy it. App deletion, device loss, or failed restore can lose history. Face
backup and Body export are recovery/portability mechanisms, but are plaintext and
must be safeguarded after export.

**Sessions persist across launches.** This makes ordinary use viable. Restored
sessions are revalidated at launch and periodically on foreground, but an
unlocked device may still resume an account until the app lock or provider state
intervenes.

**Account deletion crosses systems.** Remote identity deletion happens before
local cleanup. If local removal is temporarily blocked, Axis reports the state
and retries. This avoids erasing usable local data when provider reauthentication
fails, but means cleanup is not instant in every state.

**Images leave the device only for requested Face comparison.** The provider sees
the selected reference and current frame and governs processing there. Firebase
never receives these images. Body scans make no network calls.

**Provider keys remain usable in-process.** `ThisDeviceOnly` Keychain storage
keeps them out of portable backups and account JSON, but a compromised app or OS
that can make requests as Axis may obtain them.

**Diagnostics are local and bounded.** They record limited comparison outcomes,
provider, and duration without images or identifiers. They are for debugging,
not analytics.

## Release checks

- Test sign-in, cancellation, restoration, revocation, sign-out, linked accounts,
  account deletion, and app lock on a physical device.
- Sign in as two accounts and confirm neither can read, export, or delete the
  other's files or provider keys.
- Confirm complete file protection and intended backup-exclusion behaviour.
- Verify a Body flow makes no network request and a Face comparison targets only
  the provider the user selected.
- Confirm exported packages carry plaintext-warning copy.
- Run `make verify` before release and review security-sensitive changes.
