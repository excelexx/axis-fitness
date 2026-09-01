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

`make verify` regenerates the project, runs every standalone gate, builds for
the simulator, and runs the XCTest suite. There is no CI, so run it before
pushing.

Ten of those gates need no Xcode at all. Everything below the image decoder
and the Vision call is arithmetic on a byte buffer, so it compiles and runs
against the macOS SDK that ships with the Command Line Tools — which means the
bulk of the measurement code can be checked on a machine that cannot build the
app:

| Target | What it checks |
| --- | --- |
| `make skin` | The analysis, its screens, its tests, and 78 executed behaviour checks |
| `make quality` | The capture-quality gate — 55 checks, one perturbation per defect |
| `make stats` | ICC, Bland-Altman and repeatability against SciPy — 141 comparisons |
| `make repeatability` | Noise harvesting and the quality calibration — 34 checks, negative-controlled |
| `make vault` | The archive format and snapshot ring against a real directory — 40 checks |
| `make measurand` | The measurement schema — 124 checks, mostly refusals |
| `make questions` | The 172-question corpus, its compiler and the refusal list — 81 checks |
| `make bilateral` | The contralateral comparison, end to end from a real fixture — 62 checks |
| `make control` | The in-frame negative control and enrolment noise floor — 47 checks |
| `make presentation` | Difference magnification and percentile refusals — 42 checks |
| `make record` | Storing observations, and the segmentation rule — 36 checks |
| `make surfaces` | Every screen, against the real design system and APIs |
| `make tests` | The XCTest suites compile against the real APIs |
| `make report` | Prints what this build can and cannot answer |

Together they run **805 executed behaviour checks** across nine harnesses, plus
four compile gates. The most useful of them are the ones that drive a refusal:
that the quality gate reports `notPredictive` when it is buying nothing, that a
question below the noise floor is never answered, that a control that moved
produces no magnified image at all, and that a percentile against a
self-selected population says so.
| `make photos PHOTOS=<dir>` | The whole face pipeline against **real photographs** — invariants, threshold distributions, and a check that no feature is constant across faces. Not in `verify`: no photographs live here |
| `make landmarks PHOTOS=<dir>` | Facial landmark geometry against real photographs. Not in `verify`, same reason |

None of them proves an assertion passes on device; `make verify` remains the
gate. Three of them exist because that distinction was learned the hard way — a
screen that compiled but that nothing presented, a stand-in type that had
drifted from the real one (which let a broken test suite report OK while the
whole XCTest target failed to build), and two hand-maintained lists that were
supposed to agree. See `brownfield/STATE.md`.

`make train-skin` deterministically regenerates the checked-in model weights.

`make report` prints what this build can actually answer, derived from the
question corpus and from which measurement primitives exist rather than
maintained by hand. Today: **13 of 172 questions answerable, 97 in scope, 56
that will never be answered** — because the change asked about is smaller than
the difference between two photos taken a minute apart, or a camera is the wrong
instrument, or answering would be a medical opinion. Those last 56 are not a
backlog.

Open the generated project with:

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
- **Face** owns targets, face check-ins, and the on-device Skin analysis. An
  explicit Face comparison can send the reference and current image to the
  selected model provider.
- **You** contains profile, preferences, storage, exports, sign-out, linked
  accounts, and account deletion.

The comparison and measurement paths are deliberately conservative. Framing
checks reject or warn about mismatched captures; one result is never labelled a
trend; unavailable scale or confidence remains unavailable rather than invented.
Body may show height-scaled silhouette values only as approximate wellness
estimates. Exact, tape-equivalent, validated, and change claims remain
validation-gated; none of these values are clinical claims. See the
[Body plan](docs/BODY-SCAN-PLAN.md) and
[validation protocol](docs/BODY-VALIDATION-PROTOCOL.md).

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

## Data and privacy boundaries

Firebase Authentication supplies identity and session restoration only. Axis does
not upload scans, photographs, measurements, preferences, backups, or model keys
to Firebase. Each Firebase UID gets its own local iOS account directory, protected
with `NSFileProtectionComplete`. Model-provider keys live in per-account,
per-provider Keychain items.

Face comparison is the explicit exception: its chosen reference and current image
go over TLS to the provider selected by the user (Gemini, OpenAI, or Anthropic),
using that person's key. Body scanning and Skin analysis do not make network
calls. Exports are plaintext outside the app's protection boundary and must be
handled carefully.

There is no cloud synchronization or automatic recovery. Signing out retains the
current account's local partition for its next valid session; account deletion
reauthenticates, deletes the remote identity, then deletes only that account's
local files and credentials.

## Repository map

```text
ios/Axis/
  App/       app lifecycle and signed-in routing
  Auth/      Firebase authentication, linked accounts and session monitoring
  Body/      capture, local storage, analysis and export
  Face/      face targets and check-ins
  Bilateral/ contralateral comparison — one frame, no history, no drift
  Control/   in-frame negative control, and the enrolment noise floor
  Judge/     provider requests, budget, cache, diagnostics and results
  Measurand/ what is measured, of what, in what unit, with what uncertainty
  Presentation/  magnified differences and reference distributions
  Record/    the one module that may depend on every other, and nothing on it
  Quality/   capture-quality gate: defects, and what each one invalidates
  Questions/ the 172-question corpus, its compiler, and the refusal list
  Repeatability/  per-user noise harvesting, change reporting, gate calibration
  Skin/      on-device skin measurement, model, routines and safeguards
  Stats/     ICC, Bland-Altman, test-retest repeatability, distributions
  UI/        SwiftUI destinations, dashboard and shared components
  Vault/     account-scoped protected local storage, archive and snapshots
ios/AxisTests/  unit and integration tests
ios/Tools/      standalone verification harnesses and model training
docs/           product, validation, privacy and design documentation
```

### Module layering

The measurement modules depend on each other in one direction only, and the
compiler enforces it — `MeasurementStore` began life in `Measurand/` and did not
build there, which was the right answer arriving as an error rather than as a
review comment.

```text
Record/          may depend on everything; nothing may depend on it
  ↑
Presentation/    how a result is shown
Questions/       the corpus, the compiler, the plan runner
Bilateral/       left versus right, in one frame
Control/         the negative control and changepoint detection
  ↑
Repeatability/   per-user noise, change reporting, gate calibration
Quality/         capture defects, and what each invalidates
  ↑
Measurand/       the schema: what is measured, of what, in what unit
Stats/           distributions, ICC, agreement, repeatability
```

Two rules make the arrow hold. `Measurand/` and `Stats/` import Foundation and
nothing else, so a schema cannot depend on the things written against it. And
where a join is needed between two layers, it lives on the side that owns the
domain vocabulary — `SkinQualityBridge` is in `Skin/` rather than `Quality/`,
because `Quality/` knows about rasters and defects and would work unchanged for
a body or hair surface.

The archived React implementation is available at the `web-final` tag. It is not
part of the shipping app or its security model.

## Release boundaries

- Verify live Apple and Google sign-in on a physical device with the production
  Firebase configuration before release.
- Scan history does not synchronize across devices; export is the portability
  mechanism.
- The Body measurement system is an evolving, validation-gated feature.
- Skin severities are non-clinical indices for comparing one person's own scans;
  the seed model is trained on the documented simulator, not photographs.

See [`SECURITY.md`](SECURITY.md) and
[`docs/THREAT_MODEL.md`](docs/THREAT_MODEL.md) for the current guarantees and
residual risks.

## Licence

MIT — see [`LICENSE`](LICENSE). Bundled fonts are OFL 1.1.
