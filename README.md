# Axis

Axis helps someone track visible changes in their body and face over time. A
capture is compared with that person's own history, and Axis declines to make a
claim when the images are not comparable enough.

The app has four primary destinations: **Today**, **Body**, **Face**, and
**You**. New-scan actions belong to Body and Face; there is no global centre
action. The entrance is account based: people continue with Apple or Google,
and Firebase Authentication restores the session on later launches. There is no
Axis passphrase or lock screen.

Scan history remains local to the device and is partitioned by Firebase user
ID. Signing out closes that account's local store without deleting it. Deleting
an account requires fresh provider authentication, deletes the Firebase
identity, and then attempts to remove only that account's local partition. Axis
reports and retries a local cleanup that is temporarily blocked.

## Run the iOS app

Requires Xcode 26 or newer. The Xcode project is generated, not committed, so
generate it first:

```bash
brew install xcodegen
make verify
```

`make verify` regenerates the project, builds for the simulator and runs the
test suite. There is no CI — this is the only gate, so run it before you push.

To open the app in Xcode:

```bash
cd ios && xcodegen generate && open Axis.xcodeproj
```

Set your own signing team once, in a file git ignores:

```bash
cp ios/Configs/Signing.local.xcconfig.example ios/Configs/Signing.local.xcconfig
```

Without Firebase configuration the app signs in to a local development account
so every tab is reachable. Drop a real `GoogleService-Info.plist` into
`ios/Axis/Resources/` and it switches to real Apple and Google sign-in with no
code change; [`docs/FIREBASE_SETUP.md`](docs/FIREBASE_SETUP.md) has the full
setup. The development account is compiled out of release builds.

## The archived web app

Axis began as a React web app that reached feature parity with the native app.
It was retired so there is one implementation rather than two drifting copies.
It remains at the `web-final` tag:

```bash
git show web-final:src/judge/gemini.ts
```

## Product behavior

- **Today** summarizes due and recent activity.
- **Body** owns body-scan setup, capture, history, analysis, comparison, export,
  and deletion.
- **Face** owns target creation and face check-ins.
- **You** contains profile, preferences, backup/export, storage, sign-out, and
  account deletion.
- The first-run tutorial is intentionally deferred. Signing in opens the normal
  signed-in experience directly.

The comparison path is deliberately conservative. Framing checks reject or warn
about mismatched captures; a single verdict is not called a trend; unavailable
scale or confidence is shown as unavailable rather than invented. The Body
roadmap and validation contract are documented in
[`docs/BODY-SCAN-PLAN.md`](docs/BODY-SCAN-PLAN.md) and
[`docs/BODY-VALIDATION-PROTOCOL.md`](docs/BODY-VALIDATION-PROTOCOL.md).

## Data and network boundaries

Firebase is used for identity only. It does not receive Axis scans, photos,
measurements, preferences, or backups. On the web those records live in a
separate IndexedDB database for each Firebase UID. On iOS they are stored in an
account-specific directory with complete file protection and are excluded from
device backups where the capture store specifies it.

Face comparisons can send the baseline and current image to Google's Gemini API
when a model key is configured. Browser image ingestion re-encodes images to
strip EXIF metadata. The runtime egress guard and Content Security Policy limit
cross-origin traffic to the Gemini endpoint and the Firebase Authentication
origins needed by configured builds.

The web store is **not application-level encrypted**. Its protection comes from
the browser, operating system, and device access controls. Backups are plaintext
and should be handled accordingly. See [`SECURITY.md`](SECURITY.md) and
[`docs/THREAT_MODEL.md`](docs/THREAT_MODEL.md) for the exact guarantees and
residual risks.

## Repository map

```text
src/
  auth/       Firebase-independent auth boundary and Firebase implementation
  analysis/   local image measurement and capture-quality logic
  domain/     types, validation, series, readouts, and exports
  face/       face history, comparison, and backup behavior
  judge/      Gemini comparison client
  security/   egress and Trusted Types controls
  storage/    account-scoped IndexedDB persistence
  state/      signed-in application and navigation state
  screens/    web screens
  ui/         shell, tab bar, components, and icons
ios/          native SwiftUI app and tests
tools/        CSP and production bundle checks
```

The web layout fills a phone viewport and is capped to a phone-sized frame on
larger displays. Primary actions use bounded, content-appropriate widths instead
of stretching across a desktop or landscape screen.

## Current release boundaries

- Live Apple and Google sign-in require the project's real Firebase, Apple, and
  Google provider configuration and must be exercised on the production domain
  and a physical device before release.
- Scan history does not sync between devices; export/backup is the portability
  mechanism.
- Face comparison uses a user-supplied Gemini key. The Body measurement system
  is an evolving, explicitly validation-gated feature and does not make clinical
  claims.

## Licence

MIT — see [`LICENSE`](LICENSE). Bundled fonts are OFL 1.1.
