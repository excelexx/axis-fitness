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
