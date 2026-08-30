# Threat model

## Protected data

1. Body and face photographs captured over time.
2. Measurements, comparisons, quality signals, and longitudinal history.
3. Goals, profile details, preferences, and model credentials.

Photographs are the highest-value data: they identify a person, can be intimate,
and cannot be rotated like a credential.

## Architecture and trust boundaries

```text
Apple / Google
      │ identity through Firebase Authentication
      ▼
authenticated app ── Firebase UID ── account-scoped local store
      │                                  │
      │                                  ├─ web: IndexedDB
      │                                  └─ iOS: protected local files
      │
      └─ explicit face comparison ── Gemini API (when configured)
```

Firebase is an identity boundary, not a scan-data backend. The app restores and
validates the Firebase session before opening the corresponding UID's local
partition. Signing out closes that partition. Account deletion reauthenticates,
deletes the identity, and then removes only the matching local data.

The browser runtime permits same-origin assets plus the narrowly listed Firebase
Authentication and Gemini origins. WebSocket, EventSource, and `sendBeacon`
remain cross-origin denied.

## Adversaries and coverage

| Adversary                                          | Coverage                                                                                                 |
| -------------------------------------------------- | -------------------------------------------------------------------------------------------------------- |
| Another Axis user in the same browser/device       | Covered by UID-partitioned storage and auth-gated opening                                                |
| Someone holding a locked iPhone                    | iOS account files use complete file protection                                                           |
| Someone with an unlocked device or browser profile | Not covered; they can use the active app and local platform access                                       |
| Malicious website                                  | Same-origin storage, CSP, Trusted Types, and frame restrictions reduce exposure                          |
| Browser extension with host permissions            | Not covered; it can inspect an authenticated page and its storage                                        |
| Network attacker                                   | TLS protects provider calls; a compromised host or provider remains outside this code's control          |
| Compromised dependency                             | Partly covered by strict egress, CSP, dependency audit, and CI; bundled code executes with app authority |
| Compromised operating system                       | Not covered                                                                                              |

## Residual risks

**Web data at rest is plaintext to the browser.** Removing the passphrase also
removed the application encryption key and lock boundary. IndexedDB isolation is
per browser origin and UID, but anyone who can read that browser profile or run
code with its authority can recover the records. Device encryption, OS login,
and browser protections are the applicable controls.

**Authentication does not create cloud backup.** A Firebase identity identifies
the local partition; it does not upload or synchronize it. Browser eviction,
site-data clearing, app deletion, or device loss can destroy history. Axis asks
for persistent browser storage and exposes backup/export controls, but cannot
guarantee either.

**Provider sessions persist.** Firebase local persistence is intentional so a
returning person does not have to sign in every launch. Access to an unlocked
browser profile can therefore be enough to resume the last session. Both apps
force provider-token validation when restoring a session; the web app also
revalidates periodically on foregrounding. A network failure falls back to the
last cached valid identity.

**Account deletion spans two systems.** Axis deletes the freshly
reauthenticated Firebase identity before local data. If local deletion is
temporarily blocked, the app reports it and retries; browser site-data controls
remain the final recovery path, with an explicit warning that they erase every
local Axis account partition in that browser. This ordering avoids erasing
valid history when the identity provider refuses deletion.

**Images can leave the device for comparison.** A face check-in can send its
baseline and current frame to Gemini over TLS. Google governs processing at that
boundary. Firebase does not receive those images. The egress guard limits where
the web app can send requests but cannot constrain code or infrastructure
outside the shipped client.

**Model credentials are local but not secret from the runtime.** A user-supplied
Gemini key is stored in that account's local partition and must be readable to
make the request. A compromised browser, extension, or device can obtain it.

**Backups are plaintext.** JSON backups include photographs. CSV exports and
backup files leave the application's local-storage boundary and inherit the
security of the destination chosen by the user.

**In-memory and on-screen data is exposed to the active platform.** Captured
frames, decoded images, and measurements exist in memory while used. Screenshots,
screen recording, accessibility inspection, process compromise, and physical
observation are not prevented.

**Account identifiers affect privacy.** Email, display name, provider identity,
and Firebase UID are available to the authenticated client. Logs and diagnostics
must not include tokens, photos, model keys, or scan payloads.

## Release checks

- Exercise Apple and Google sign-in, cancellation, restoration, revocation,
  sign-out, and account deletion on the production domain and a real iPhone.
- Switch between two accounts and prove neither can read or delete the other's
  local partition.
- Verify iOS file protection and Body backup exclusion on a device.
- Run the web egress, CSP, no-key, injection, import, and export tests.
- Review provider privacy terms and public product copy before each release.
