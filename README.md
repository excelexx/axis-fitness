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

`make skin` is a narrower, faster gate that needs no Xcode at all. Everything in
the skin analysis below the image decoder and the Vision call is arithmetic on a
byte buffer, so it compiles and runs against the macOS SDK that ships with the
Command Line Tools: it typechecks the subsystem, compiles the test suite against
a stubbed XCTest, and runs 47 executed behaviour checks. It is not a substitute
for `make verify`, and it says so.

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
- **Face** owns target creation, face check-ins, and the skin analysis.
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

## Skin analysis

Face check-ins ask whether one thing changed. The skin analysis
(`ios/Axis/Skin/`) asks what the skin is like: a type on four axes, fourteen
individual readings, and a routine built from what was measured.

It runs entirely on the device and sends nothing anywhere. Vision locates the
face; everything after that is arithmetic on a byte buffer.

**What it measures.** Fifty-seven features from the pixels — tone on the ITA°
scale, melanin and haemoglobin as optical densities, sebum as a specular film,
wrinkles as Hessian ridges with a direction, pores and marks as size- and
shape-gated blobs, and the under-eye split three ways into vascular, pigment
and shadow, because those are three different things wearing one name and only
two of them respond to anything.

**What it decides.** Four small networks over those features, one per axis of
the Baumann framework, giving a four-letter code. Only the type head is
nonlinear, because combination skin is high T-zone shine *and* U-zone dryness at
once and no linear function of two features can express that.

**Where the weights came from, plainly.** A simulator of the feature extractor,
not photographs. There is no labelled dermatology dataset here and there is not
going to be one: a corpus of real faces is neither ours to distribute nor
something a user should have to trust. `SkinCorpus` generates features from
latent skin state using the relationships the extractor is built on, plus the
confounds that bite — lighting lifts every shine reading at once, pigment
suppresses measured redness, a soft frame flattens texture — and labels from the
latents by a rule the model never sees. It also separates the underlying type
from the day's state, because sebum swings with the hour and a primer hides oil.
With that gap the type head reaches **87.6% ± 0.3** over five folds; without it,
98%, which would only have meant the simulator was easy.

`make train-skin` regenerates the weights from that corpus, deterministically. A
checked-in model nobody can reproduce is a magic constant.

**What it will not do.**

- It never names a condition. There is no dictionary of condition names in the
  subsystem for it to reach for; readings are described in terms of what was
  measured, and where a pattern is worth an opinion it says so and says what
  that opinion buys.
- It does not check moles. A face scanner is exactly the thing someone would
  assume screens for skin cancer, and this one has no ability to, so it says so
  on every reading.
- It recommends no brands. Concentration, pH and vehicle matter more than the
  name on the bottle and Axis has seen none of them, so it recommends
  ingredients and categories with the INCI names to look for, an evidence tier
  for each, and a plain statement of what it left out and why.
- It refuses frames it cannot measure. Makeup, a beauty filter and soft focus
  all make skin measure better than it is, and a warning beside a skin type and
  a shopping list still puts both on the screen.

**Where real information enters.** Every axis carries a correction control.
Telling the model it was wrong is the only ground truth it will ever see, and it
fine-tunes on this device — hidden layer frozen, loss anchored to the seed
weights, corpus replayed alongside so it keeps working for everything you have
not corrected. Nothing about it is transmitted.

Probabilities are temperature-calibrated on held-out data, and each head has its
own fitted abstention threshold: it answers as often as it can while staying 90%
accurate on what it answers, and says "not clear from this photograph"
otherwise. An axis it will not commit to shows as `?` in the code rather than as
a guess.

## Data and network boundaries

Firebase is used for identity only. It does not receive Axis scans, photos,
measurements, preferences, or backups. On the web those records live in a
separate IndexedDB database for each Firebase UID. On iOS they are stored in an
account-specific directory with complete file protection and are excluded from
device backups where the capture store specifies it.

Face comparisons can send the baseline and current image to Google's Gemini API
when a model key is configured. The skin analysis does not: it runs entirely on
the device and has no network path at all. Browser image ingestion re-encodes images to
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
ios/
  Axis/Skin/  on-device skin analysis: colour, landmarks, regions, texture,
              features, the model and its corpus, signs, type, ingredients,
              routine, guardrails
  Tools/      the skin model's trainer and the gates that need no Xcode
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
- The skin analysis makes no clinical claims either. Its severities are indices
  on the app's own scale, comparable between your own scans and meaningless
  between two people, and its seed model is trained on a documented simulator
  rather than on photographs.

## Licence

MIT — see [`LICENSE`](LICENSE). Bundled fonts are OFL 1.1.
