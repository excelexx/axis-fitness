# Axis

Axis is a native SwiftUI app for tracking visible body and face changes over
time. It compares each capture to the person's own history, surfaces trends and
reminders on Today, and withholds claims when captures are not comparable enough.

The four primary destinations are **Today**, **Body**, **Face**, and **You**.
Today is a dashboard for due activity, recent progress, and record health; new
scans start in Body or Face, where their context is clear.

## Run the iOS app

Requires Xcode 26 or newer. The project is generated from `ios/project.yml`:

```bash
brew install xcodegen
make verify
```

`make verify` regenerates the project, builds for the simulator, and runs the
test suite. Open the generated project with:

```bash
cd ios && xcodegen generate && open Axis.xcodeproj
```

Set a development signing team in a local, ignored file:

```bash
cp ios/Configs/Signing.local.xcconfig.example ios/Configs/Signing.local.xcconfig
```

Without Firebase configuration, debug builds use a local development account so
the app remains explorable. Adding `GoogleService-Info.plist` to
`ios/Axis/Resources/` enables the real Apple and Google provider configuration;
see [`docs/FIREBASE_SETUP.md`](docs/FIREBASE_SETUP.md).

## Product behavior

- **Today** summarizes what needs attention, the latest Body and Face activity,
  and useful dashboard context. It does not start scans.
- **Body** owns body-scan setup, guided capture, protected history, analysis,
  comparison, export, and deletion.
- **Face** owns targets and face check-ins. An explicit comparison can send the
  reference and current image to the selected model provider.
- **You** contains profile, preferences, storage, exports, sign-out, linked
  accounts, account deletion, and app-lock settings.

The comparison and measurement paths are deliberately conservative. Framing
checks reject or warn about mismatched captures; one result is never labelled a
trend; unavailable scale or confidence remains unavailable rather than invented.
Body measurements are validation-gated and are not clinical claims. See the
[Body plan](docs/BODY-SCAN-PLAN.md) and
[validation protocol](docs/BODY-VALIDATION-PROTOCOL.md).

## Data and privacy boundaries

Firebase Authentication supplies identity and session restoration only. Axis does
not upload scans, photographs, measurements, preferences, backups, or model keys
to Firebase. Each Firebase UID gets its own local iOS account directory, protected
with `NSFileProtectionComplete`. Model-provider keys live in per-account,
per-provider Keychain items.

Face comparison is the explicit exception: its chosen reference and current image
go over TLS to the provider selected by the user (Gemini, OpenAI, or Anthropic),
using that person's key. Body scanning does not make network calls. Exports are
plaintext outside the app's protection boundary and must be handled carefully.

There is no cloud synchronization or automatic recovery. Signing out retains the
current account's local partition for its next valid session; account deletion
reauthenticates, deletes the remote identity, then deletes only that account's
local files and credentials.

## Repository map

```text
ios/Axis/
  App/       app lifecycle and signed-in routing
  Auth/      Firebase authentication, linked accounts, session and app lock
  Body/      capture, local storage, analysis and export
  Face/      face targets and check-ins
  Judge/     provider requests, budget, cache, diagnostics and results
  UI/        SwiftUI destinations, dashboard and shared components
  Vault/     account-scoped protected local storage
ios/AxisTests/  unit and integration tests
docs/           product, validation, privacy and design documentation
```

The archived React implementation is available at the `web-final` tag. It is not
part of the shipping app or its security model.

## Release boundaries

- Verify live Apple and Google sign-in on a physical device with the production
  Firebase configuration before release.
- Scan history does not synchronize across devices; export is the portability
  mechanism.
- The Body measurement system is an evolving, validation-gated feature.

See [`SECURITY.md`](SECURITY.md) and
[`docs/THREAT_MODEL.md`](docs/THREAT_MODEL.md) for the current guarantees and
residual risks.

## Licence

MIT — see [`LICENSE`](LICENSE). Bundled fonts are OFL 1.1.
