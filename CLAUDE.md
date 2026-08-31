# Working in this repository

**Audience: the coding agent working in this repo.** Read the routing table
below and open what it names before editing. The rules here are load-bearing;
several encode failures that have already happened and cost time.

## Routing — read this before you edit

| If you are about to touch | Read first | Non-negotiable |
| --- | --- | --- |
| `ios/Axis/Body/**`, `ios/Axis/UI/Body*.swift` | `docs/BODY-SCAN-PLAN.md` §1–2 | Never display a metric without a validation claim. Never convert missing data to zero. |
| `ios/Axis/Judge/**`, `FaceJudgeRunner.swift` | `docs/JUDGE.md`, `brownfield/capabilities/judge/` | Bump `JudgePrompt.version` if you edit the prompt text. Keep `temperature: 0`. |
| Anything about egress, image size, or cost | `brownfield/capabilities/judge/EGRESS_AND_COST.md` | **Do not add a vendor price table.** §5 explains why the app counts tokens and asks the person for their own rate. If you disagree, argue with §5 rather than adding one. |
| Anything about asking several models | `brownfield/capabilities/judge/ENSEMBLE_ADJUDICATION.md` | Agreement may only ever *lower* confidence, never raise it — §3.2, and a test enforces it. The disagreement rate is `NOT MEASURED`; take the reading before building on top. |
| Anything reporting a rate about the judge | `brownfield/capabilities/judge/MEASURING_THE_JUDGE.md` | **Never pool across instruments** — a model plus a prompt version. Go through `JudgeInstrument`; there is no "all" option and adding one is the defect §5 describes. Never call any of it accuracy. |
| `ios/Axis/Auth/**`, `AppModel.swift` | `SECURITY.md`, `docs/THREAT_MODEL.md` | Never log or render a token, key, or account identifier. |
| `ios/Axis/Vault/AccountStore.swift` | `docs/THREAT_MODEL.md` | Every write keeps `.completeFileProtection`. New persisted fields are optional-with-default, **and must be added to `VaultArchive.exportedFields` or `excludedFields`** — `make vault` fails until one of them names it. |
| `ios/Axis/Refusals/**`, `ios/Axis/UI/RefusalsView.swift` | `brownfield/reports/CONSUMER_REFRAME.md` §2.1 | The list is derived from `snr = "U"` in `question_corpus.py` and `make refusals` checks both directions. Never add or drop an entry without the corpus row that justifies it. |
| `ios/Axis/Bilateral/**`, `ios/Axis/UI/SymmetryView.swift` | This file, "Comparing left against right" | Never widen `BilateralMeasure.hasGroundedNoiseModel` without a **measured** noise figure from `make photos`. A symmetric face must produce no findings, and an injected one must survive a 6% exposure change. |
| `ios/Axis/Questions/**`, `ios/Axis/UI/Questions*.swift` | This file, "The question catalogue" | `QuestionCatalogue.generated.swift` is **generated** — edit the corpus, then `python3 ios/Tools/generate_questions.py --write`. Never widen `QuestionPrimitive.availability` or `QuestionSite.availability` without a `witness` type that exists. Answerability is derived from **both**; there is no way to mark a question answerable by hand and adding one is the defect. |
| `ios/Axis/Repeatability/**` | `brownfield/STATE.md`, last entry | A pair only counts if the app asked for it. Never harvest test-retest pairs out of timestamps: an unprompted rescan is conditioned on the person distrusting the first reading, and the bias is unbounded. |
| `ios/Axis/UI/{Theme,Components}.swift` | `plan.md` §4, `docs/DESIGN-NOTES.md` | Shared by three modules. Announce before changing. |
| `ios/project.yml` | This file, "Traps" | Shared. `SWIFT_ACTIVE_COMPILATION_CONDITIONS` replaces the default — keep `DEBUG`. |
| `brownfield/**` | `brownfield/README.md`, `brownfield/DOSSIER_TEMPLATE.md` | Provenance or it did not happen. Never write a vendor number as a fact. |
| Anything, before claiming done | This file, "Build and verify" | `make verify` must pass — **all of it, including `make test`.** A green `make tests` is not the same gate; see "Traps". |

## Things that are true and that you will otherwise assume wrongly

- **There is no CI.** Nothing checks your work but you.
- **`project.pbxproj` is generated and gitignored.** Run `xcodegen` (or any
  `make` target) after every pull, or Xcode will not see new files.
- **Adding a Swift file requires no project edit.** `project.yml` globs the
  directory.
- **Firebase is not configured and does not need to be.** Debug builds sign in
  to a local development account automatically.
- **`src/` does not exist.** The web app was archived at the `web-final` tag. A
  document mentioning `src/`, `npm`, `vite`, or CI is stale — fix it or flag it.
- **Three people work here concurrently.** Check the ownership table before
  editing outside your area.

---

Axis is a native iOS app that tracks visible change in a person's face and body
over time. It compares a new photograph against that person's own history and
**declines to make a claim when the images are not comparable enough**. That
last part is the product, not a caveat — most of the rules below exist to
protect it.

There was also a React web app. It is archived at the `web-final` tag and is not
maintained. If you find a `src/`, `tools/`, `package.json` or CI reference in a
document, that document is stale — say so or fix it.

## Build and verify

There is **no CI**. `make verify` is the only automated gate that exists, and it
runs when someone runs it.

```bash
make verify          # xcodegen + build + AxisTests
make build
make test
make app             # prints the built .app path, for the simulator
```

**`xcodegen` must run before every build.** `ios/Axis.xcodeproj/project.pbxproj`
is generated from `ios/project.yml` and is gitignored, so a pull that brings in
someone else's new Swift file leaves your project stale until it regenerates.
Every `make` target depends on `gen` for this reason. If a file "doesn't exist"
according to Xcode, this is why.

`ios/project.yml` globs `sources: - path: Axis`, so **adding a Swift file needs
no project change at all.** Just create it.

Signing is per-developer and gitignored:

```bash
cp ios/Configs/Signing.local.xcconfig.example ios/Configs/Signing.local.xcconfig
```

## Running the app

Firebase is not configured in this repo and does not need to be. A debug build
signs in to a fixed local development account (`MockAuthenticationService`), so
every tab is reachable with no Firebase project. Dropping a real
`GoogleService-Info.plist` into `ios/Axis/Resources/` switches to real Apple and
Google sign-in with no code change; the development account is compiled out of
release builds entirely.

Use the iOS Simulator tooling to look at the app rather than asking the user to
check. iPhone 17 Pro, iOS 26.5.

## Who owns what

Three people work in this repo concurrently. Stay inside your area; the design
system was **deliberately forked three ways** so this is possible — see the
comment at `ios/Axis/UI/BodyDashboardScreens.swift:49`.

| Area | Files |
|---|---|
| Judge / AI | `ios/Axis/Judge/**`, `ios/Axis/Face/FaceJudgeRunner.swift`, `ios/Axis/Auth/**`, `ios/AxisTests/Judge*`, `ios/AxisTests/Auth*` |
| Face / UI | `ios/Axis/Face/**` (except the runner), `ios/Axis/UI/{Today,FaceCheck,Welcome,Camera,Components,Theme}*.swift` |
| Body | `ios/Axis/Body/**`, `ios/Axis/UI/Body*.swift` |

Shared, change only by agreement: `ios/project.yml`,
`ios/Axis/App/{AxisApp,AppModel}.swift`, `ios/Axis/Vault/AccountStore.swift`,
`ios/Axis/UI/ProfileView.swift`.

`ios/AxisTests/` is **one compilation unit**. Two files defining `makeImage()`
is a hard compile error that blocks every test in the target, not just the two
that collide. Prefix every test helper with its owner: `Judge*`, `Auth*`,
`Face*`, `Body*`.

## Traps that have already cost time

- **`enum Tab` shadows SwiftUI's `Tab` builder** on iOS 26. The app's is named
  `AxisTab` for this reason. Do not rename it back.
- **`SWIFT_ACTIVE_COMPILATION_CONDITIONS` replaces the default.** `project.yml`
  sets `DEBUG AXIS_MOCK_AUTH` on the debug config. If you edit that line and drop
  `DEBUG`, every `#if DEBUG` in the app silently stops firing — no error.
- **`CODE_SIGNING_ALLOWED=NO` leaves the app with no entitlements**, so the
  keychain refuses every write and the credential tests fail for a reason that
  has nothing to do with them. The `Makefile` uses ad-hoc signing
  (`CODE_SIGN_IDENTITY=-`, empty team) instead, which needs no team and still
  gets a working keychain.
- **A non-optional method does not witness an optional protocol requirement.**
  Swift will quietly use the default implementation instead. This bit
  `VisualJudge.outboundRequest(for:)`; there is a test asserting each adapter
  answers through the protocol rather than falling through.
- **Compilation conditions must match on both targets.** `AXIS_MOCK_AUTH` is
  set on `Axis` *and* `AxisTests`. When it was on the app only, every
  `#if AXIS_MOCK_AUTH` test silently did not compile — 9 of them — and a test
  could not reset a setting the app it imports still honoured, so state left by
  a manual simulator run leaked into the suite.
- **A target may have only one `settings:` key in `project.yml`.** YAML keeps
  the last one and discards the earlier silently. If a build setting appears to
  have no effect, check for a second `settings:` block further down the target.
- **`XCTAssertEqual` and `XCTAssertThrowsError` take non-async autoclosures.**
  `AccountStore` is an actor, so hoist the `await` into a `let` first.
  `AccountStoreTests` has an `assertThrows` helper for the throwing case.
- **The test host shares `UserDefaults.standard` with the installed app.** A
  setting changed by hand in the simulator becomes the state the next
  `xcodebuild test` starts from. Seven tests failed exactly once immediately
  after a panel was configured by hand, and passed on every run before and
  after. `JudgeSettings.store` is injectable for this reason — point it at a
  private suite in `setUp` and restore it in `tearDown`. Do not remove it.
- **`JudgeProvider.rawValue` is not the judge id prefix.** The case is `openAI`,
  every OpenAI adapter writes `"openai:"`. Use `JudgeModel.judgeIdentifier` for
  anything keyed on a `VisualJudge.id`, and `JudgeModel.id` only for the
  catalogue. Two of three providers spell them identically, so a test over one
  provider passes while the third silently files records under a name nothing
  reads back.
- **The quality suite is fast only because `boxBlur` is a running-window sum.**
  It used to be O(pixels x radius), which put one `QualityAssessor.assess` at
  24.7s in a Debug build and `QualityGateTests` at 9.4 minutes — long enough to
  trip the test runner's timeout and report eight failures that pass when
  re-run alone. It is 1.83s and 65s now. If you rewrite that filter, keep
  `testBoxBlurMatchesNaiveEdgeClampedReference` passing: it checks the
  edge-clamped semantics against the naive version, including a radius larger
  than the image.
- **A `Tools/*Shim.swift` stand-in is a second copy of a type declaration, and
  it drifts.** `check-tests.sh` compiles the XCTest suites against the shims,
  not the real types, so a shim that has drifted lets a test compile that Xcode
  rejects. This happened: `FaceTarget.name` became `label` and `FaceCheckIn`
  gained required `seq`/`at`, `make tests` printed OK, and `make test` could not
  build the target — which, because `AxisTests` is one compilation unit, meant
  none of the 849 tests had run. `make shims` compares shims to the real
  declarations now. **A green `make tests` is not a green `make test`.**
- **A screen that compiles is not a screen anyone can reach.**
  `check-surfaces-ui.sh` typechecks views; it cannot see that nothing presents
  one. `VaultBackupView` and `MeasurementTrustView` were both built, documented,
  recorded as shipped, and presented by nothing — while the data-loss gap the
  first one closes stayed open in the app. `make reachable` asserts every
  `struct …View: View` is constructed somewhere. When you add a screen, wire it
  in the same change.
- **`SkinGeometry.noseTip` is not on the facial midline.** Measured over nine
  real faces, it sits up to **0.34 interocular units** off a midline the brow,
  mouth and chin find to within 0.02 — Vision's `noseCrest` drifts steadily
  off-centre as it descends, so no point along it is a midline and no constant
  in front of the offset fixes it. It is a fine estimate of the nose's
  *height*, which is all `SkinFrame.noseV` asks. **Never use it as a horizontal
  reference.** Two separate yaw estimators were built on it and both were
  wrong; `QualityFraming.estimateYaw` flagged six of six front-on photographs
  as "Head turned". Pose comes from `VNFaceObservation.yaw` now — coarse
  (0/±45/±90) and calibrated, which beats fine and wrong.
- **A confidence built as a weighted sum has a floor it cannot fall below.**
  `SkinAnalysis`'s was `0.35·frameQuality + 0.25·landmarkConfidence + …`, and
  `landmarkConfidence` is pinned at 1.000 by Vision on every real face — so a
  quarter of the number was a constant, and a reading with a third of the face
  occluded was offered at 88%. `SkinSigns.score` had already been fixed for
  exactly this and carries the reasoning; the level above it had not.
  **Coverage multiplies, it does not add.** To test one, degrade a frame so it
  is *sharp but incomplete* — blur is blocked by the reliability gate first, and
  sliding the frame just moves the face within it.
- **A fixture can only exercise what it can draw, and `SkinFixture` could not
  draw a vessel or a nasolabial fold.** Both detectors were therefore untested;
  one was broken (`vesselDensity`'s ridge threshold sat at 0.60 when
  deliberately drawn vessels peak at 0.585 — unreachable for any input) and one
  was fine. Before concluding a detector is silent, **check the fixture can
  present it with the thing**, and place the drawing from the region geometry:
  a nasolabial fold drawn beside the nostril sits outside the ellipse
  `SkinRegions` samples and reads as a detector that barely responds.
- **Every skin test asserts a *relative* property, so an absolute-scale bug is
  invisible to all of them.** "More shadow scores higher" is satisfied
  perfectly by two saturated values. `eyeBagShadow` was
  `clamp01(dip / max(1, unit * 0.06))` — a luminance dip in 0..255 divided by a
  pixel length — so it read exactly 1.000 on every real face and added a
  constant 40 severity points to `eyeBags`, telling all nine test faces they had
  moderate under-eye puffiness. **Check absolute ranges against real faces:**
  `make photos PHOTOS=<dir>` fails if any feature is constant across them, with
  opt-out by name and a reason. It is currently empty but for
  `landmarkConfidence`, which Vision pins at 1.00 itself.
- **`SkinFixture` cannot catch a pose bug.** It draws the nose exactly on the
  midline and both pupils at the same height, so a broken midline reference
  reads as zero and a doubled roll conversion reads as zero times 57.3. Both
  shipped. For anything about pose, symmetry or roll, use
  `make landmarks PHOTOS=<dir>` (`Tools/InspectLandmarks.swift`) against real
  photographs, and write the regression test with a hand-built
  `SkinFacePoints` that is rolled or displaced — see `SkinPoseTests`.
- **Vision's face landmarks do not run in the iOS Simulator at all.** Every
  `VNDetectFaceLandmarksRequest` there fails with `com.apple.Vision` code 9,
  *"Could not create inference context"* — the model cannot be loaded. So
  `SkinLandmarks.locate`, and everything above it (`SkinScanView`,
  `SymmetryView`, the whole Skin readout), can only be exercised end-to-end on
  a device. The same call works on macOS, which is why `verify-skin.sh` and
  `verify-bilateral.sh` can drive it: **to check face code against real
  photographs, write a `Tools/Verify*.swift` harness rather than tapping
  through the simulator.** Note the error is a bridged `NSError`, so
  `error as? LocalizedError` is nil and a naive fallback message will blame the
  user's photograph for an environment failure — `SymmetryView.message(for:)`
  separates the two.
- **A typed navigation path silently swallows `NavigationLink(value:)`.**
  `ProfileView`'s stack is `@State private var path: [YouDestination]`, a
  homogeneous path. A value link carrying any other type appends nothing and
  logs nothing — the row just does not respond. This shipped in `QuestionsView`
  and `make reachable` stayed green throughout, because the destination screen
  is *mentioned* either way; the gate says so in its own closing line. Inside
  that stack, push with `NavigationLink { destination } label:` instead, or add
  a case to `YouDestination`. **Tap the row in the simulator before calling a
  screen wired.**
- **`.task` does not re-run when a pushed screen is popped.** Anything a
  detail screen can change needs `.onAppear` as well, or the parent keeps
  rendering the previous configuration. Cost a real bug on the usage card.
- **A currency formatter renders sub-cent amounts as `$0.00`.** On this surface
  that reads as "free" and is the exact misleading underestimate the cost model
  exists to prevent. `JudgeCost.Projection` quotes a batch below one cent.

## Conventions

**Comments explain why, not what.** This codebase is unusually good at this and
it is worth preserving. A comment that restates the code is noise; a comment
recording a measurement, a rejected alternative, or a hazard is the reason the
next person does not undo the fix. Look at `Template.swift` or
`Comparability.swift` before writing a new one.

**Forward compatibility is versioned, not inferred.** `AccountStoreData`
preserves an unknown `profile` payload verbatim **only when its `version`
exceeds `AxisProfile.currentVersion`**. At a known version, unknown fields are
dropped. If you add a field you want older builds to keep, bump the version.
Both halves are asserted in `AccountStoreTests`.

**Optional-with-default on every new persisted field.** Records written by
older builds, and backups exported from the retired web app, still have to
decode. See `FaceModels.swift:139`.

**Never convert missing data to zero or a placeholder number.** Missing,
rejected or unvalidated data is shown as unavailable or withheld. This is stated
as a product contract in `docs/BODY-SCAN-PLAN.md` and enforced by the release
gate in `BodyAnalyzedMetric`.

**Accessibility is not a later pass.** All three font ramps pass `relativeTo:`,
`isAccessibilitySize` drives real layout reflow in ~12 views, and VoiceOver
labels are descriptive rather than filler. Match that standard.

## The question catalogue

`brownfield/expansion/question_corpus.py` classifies 172 real questions. The app
consumes it from both ends and the two halves have to stay disjoint:

| | Rows | Where | Gate |
|---|---|---|---|
| Refused | 26, `snr = "U"` | `Axis/Refusals/` | `make refusals` |
| Offered | 84, the corpus's own `mvp` predicate | `Axis/Questions/` | `make questions` |

Three rules, each with a gate behind it:

1. **`QuestionCatalogue.generated.swift` is generated.** Eighty-four rows of
   eleven classification fields is past where hand transcription is checkable by
   reading it. `make questions` regenerates and diffs byte-for-byte. To accept a
   corpus change: `python3 ios/Tools/generate_questions.py --write`.
2. **Answerability is derived from two axes, never asserted.**
   `Question.answerability` is the weakest of every `QuestionPrimitive` under it
   **and** its `QuestionSite`. The second axis was missing at first and the
   catalogue overclaimed by half: it reported *can I lift my arm higher* as
   answerable on the strength of a landmark primitive whose witness finds faces.
   A primitive is only ever available for some anatomy. Nothing in the catalogue
   can raise either.

   Today: **9 ready, 31 narrowed, 44 blocked**, and every ready question is
   about a face — the only subject Axis sees without a caveat.
3. **A capability must name a type that exists.** Every `present` or
   `restricted` primitive carries a `witness` — a declaration under `ios/Axis/`
   — and the gate greps for it. Without that, renaming `ChangeReport` would
   leave eleven questions still claiming Axis can answer them and nothing would
   report it.

The counts are asserted as literals in `QuestionCatalogueTests` and
`Tools/VerifyQuestions.swift` on purpose: they are the product's claim about
itself, and any edit that moves them should have to be acknowledged.

Only twenty-four of the eighty-four are about a face at all. That is the honest
shape of a face app pointed at a corpus of questions about whole people, and it
is worth knowing before proposing to "unblock" anything.

## Comparing left against right

`ios/Axis/Bilateral/` is `P12` — the contralateral pair. It compares the two
sides of one face within a single photograph, which is why it needs no
between-session registration and why all eighteen corpus questions that use it
carry `snr = "D"`.

**The trap is concluding that one frame means no gating.** It does not. A
ten-degree head turn manufactures about 6% of apparent asymmetry through
perspective alone — larger than the ~3.4 mm lay perceptual threshold — so the
gates are the feature and the measurement is the short part.

Three rules:

1. **A symmetric face must produce no findings.** `make bilateral` runs the
   whole engine over `SkinFixture`, which is drawn symmetric, and fails if
   anything is reported. It caught two real defects on the way in; both are
   written up in `BilateralControl` and `BilateralMeasure`.
2. **`SkinRegions` overlaps on purpose; the control must not.** A pixel goes to
   every region whose ellipse holds it, which is right for the skin readout and
   wrong for a control. Use `BilateralRegions` for anything comparing pairs, and
   **do not narrow `SkinRegions`** — `SkinWeights` is trained on a simulator of
   the extractor that measures over those masks.

3. **Judge a measurement against its own control.** `BilateralControl` takes the
   spread of the *same statistic* across the other region pairs, scaled by each
   pair's sample size. Borrowing a floor from a different statistic understated
   it by an order of magnitude and put findings on a symmetric face.
4. **Nothing is compared today.** `hasGroundedNoiseModel` is false for every
   measurement, so `P12` is `.absent` and eighteen questions are blocked. Each
   was withdrawn for its own measured reason — read that property's
   documentation before re-enabling anything. The engine still *reads* every
   pair, so restoring a noise model re-enables a comparison without rebuilding
   it.

   The finding that settled it: an injected flush of −2.32 index points reads
   as −0.14 at +6% exposure and −3.30 at −6%. Two of the three unblockers are
   now built — `BilateralRegions` gives the control disjoint masks, and
   `refuseAboveClippedShare` refuses saturated skin — and neither made it
   shippable. What is left is a real test-retest figure from prompted duplicate
   captures.

   Note what the gates now cost: of nine ordinary camera-roll photographs,
   **none** is eligible for a bilateral colour comparison. A feature this
   demanding has to ask for its own photographs.

5. **Compare a log-domain quantity by subtraction, a linear one by ratio.**
   `BilateralMeasure.ComparisonBasis`. An optical density already cancels
   exposure under subtraction and stops doing so the moment you divide by a
   mean that moves with it.

6. **Verify against photographs, not the fixture.** `make photos PHOTOS=<dir>`.
   Every substantive finding in this module came from it, and none of them
   could have come from `SkinFixture`. Its positive control — inject a known
   asymmetry, require it to be found and to survive a small re-take — is the
   one check a pipeline that reports nothing cannot pass.

The module never names an anatomical side. `BilateralSide` is frame-relative
and a person marks their own side through `BilateralSubject` — see that file
for why.

## Where the reasoning lives

| Document | What it covers |
|---|---|
| `docs/JUDGE.md` | The comparison layer: providers, prompt versioning, caching, keys, why there is no automatic fallback |
| `docs/BODY-SCAN-PLAN.md` | The Body release contract and validation gates. **Read section 1 before touching anything in `ios/Axis/Body/`.** |
| `docs/YOU-TAB-PLAN.md` | What the You tab is for, and what is deliberately not in it |
| `SECURITY.md`, `docs/THREAT_MODEL.md` | Trust boundaries, and the three gaps recorded as gaps |
| `docs/FIREBASE_SETUP.md` | Only needed for real identity on a device |
| `plan.md`, `docs/DESIGN-NOTES.md` | The visual system and its deviations |
| `brownfield/` | Research corpus. Not shipped. Read `brownfield/README.md` for its rules before adding to it. |

## The one rule that outranks the others

Axis holds intimate photographs and tells people whether their body is changing.
Both halves of that make overclaiming the central risk: a confident wrong answer
is worse than no answer, and a privacy claim that is *nearly* true is worse than
none. When you are unsure whether something is supported by the evidence, say
less. There is prior art for this everywhere in the codebase — the comparability
gate, the reference epochs, the withheld Body metrics, the confidence bands in
`VerdictNarrator`, the `JudgeRequestInspector` that derives its privacy claims
from the request rather than describing them.
