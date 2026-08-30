# Handoff

**Audience: an agent picking up work in this repository.** This file states what
changed, what is safe to assume, and what will mislead you if you assume it.
Read `CLAUDE.md` first for the routing table; this file is the delta.

Written after the iOS-only migration. If `git log` shows commits after
`feat(judge): make the model bake-off repeatable`, treat the "In flight" section
as possibly stale and verify against the code.

---

## 1. Orient in 60 seconds

```bash
make verify                    # must pass before you claim anything works
make app                       # prints the .app path for the simulator
git log --oneline -15
```

The app runs with **no configuration**. Debug builds sign in to a fixed local
account. Launch it and look at it — do not reason about the UI from source.

Repository shape:

```
ios/Axis/          the app          ios/AxisTests/   the only automated gate
ios/project.yml    XcodeGen spec    Makefile         the only build entry point
docs/              reasoning        brownfield/      research corpus, not shipped
```

---

## 2. What is no longer true

Assume any document not listed in §6 predates these changes.

| Was | Is now |
| --- | --- |
| React web app in `src/`, shipped alongside iOS | Archived at tag `web-final`. Deleted from `main`. |
| GitHub Actions CI (`ci.yml`, `codeql.yml`, `dependabot.yml`) | Deleted. `make verify` is the only gate. |
| `npm run verify` | `make verify` |
| Deployment target iOS 17.0 | iOS 26.0. Zero `#available` guards exist; do not add one. |
| `project.pbxproj` tracked in git | Generated, gitignored. Run `xcodegen`. |
| `DEVELOPMENT_TEAM` hardcoded in `project.yml` | Per-developer `ios/Configs/Signing.local.xcconfig`, gitignored. |
| `enum Tab` in `AxisApp.swift` | `enum AxisTab` — SwiftUI's `Tab` builder shadows the old name. |
| API key in `AccountStoreData.apiKey` (plaintext JSON) | Keychain, per account and provider. The field still exists for decoding old records and is blanked on migration. |
| One provider (Gemini), constructed inside `FaceCheckView` | Three providers behind `VisualJudge`, selected in settings, constructed in `JudgeFactory`. |
| Session validated only at launch | Also on foreground, every 5 min (`SessionMonitor`). |
| Apple + Google sign-in created two disjoint accounts | `AuthenticationService.link(_:)`, surfaced at You → Ways to sign in. |
| App had no icon and no privacy manifest | Both present. |

---

## 3. Invariants — breaking these is a defect, not a style choice

Each is enforced by a test. If your change makes one fail, the change is wrong,
not the test.

| Invariant | Enforced by |
| --- | --- |
| `temperature: 0` on every provider | `testGeminiSendsBothImagesAndAskesForDeterministicJSON` |
| Magnitude is nil when direction is `unchanged` or `unclear` | `testMagnitudeIsDroppedForUnchangedAndUnclear` |
| Confidence is clamped to `0...1` and never rendered as a number | `testConfidenceIsClampedIntoRange`, `testConfidenceIsAlwaysALabelNeverABareNumber` |
| A direction below 0.5 confidence is stated as a lean, not a result | `testADirectionBelowTheThresholdIsStatedAsALeanNotAResult` |
| No provider key appears in any user-facing string | `testTheKeyIsNeverRenderedAnywhereInTheSummary` |
| Two accounts cannot read each other's files or keychain items | `testTwoAccountsDoNotShareData`, `testKeysAreScopedPerAccount` |
| An invalidated store refuses reads and writes | `testAnInvalidatedStoreRefusesReads/Writes` |
| Account deletion removes keychain items and ledger | `testDeletingAnAccountClearsItsStoredKeys` |
| A cache hit never consumes the daily budget | `testACacheHitDoesNotConsumeTheDailyBudget` |
| A failed judge is not counted as a dissenting judge | `testAFailedJudgeIsExcludedRatherThanCountedAsDisagreement` |
| A tie produces no majority | `testATieHasNoMajority` |

---

## 4. Judge layer — the parts you will get wrong

Full reasoning in `docs/JUDGE.md`. The short version:

- **`FaceJudgeRunner.run` is the only entry point** and is non-throwing. A
  failed comparison is not a failed check-in: the photo is saved with the reason
  attached. Do not add a `throws`.
- **`JudgePrompt.version` must be bumped if the prompt text changes.** Verdicts
  written under different prompt versions are different measurements. The cache
  key includes it, so a bump correctly misses rather than serving a stale
  answer.
- **OpenAI reports a refusal with a 200 status** in a `refusal` field. Status
  codes alone are not enough.
- **Anthropic has no `response_format`** — the schema is a forced tool, and the
  verdict is the `tool_use` block's `input`.
- **There is deliberately no automatic provider fallback.** A verdict from a
  model the person did not choose is not the measurement they asked for. Do not
  add one "for reliability".
- **`ScriptedJudge` (debug only) answers offline and deterministically.** Use it
  to exercise every verdict rendering and failure branch with no key and no
  network: You → Model comparisons → Offline judge.

---

## 5. In flight / not done

Ordered by how likely you are to trip over them.

1. **`ios/Axis/Body/**` has no judge and must not get one** until
   `docs/BODY-SCAN-PLAN.md` Phase C–E produce a validation claim. Wiring one in
   routes around the release gate.
2. **Body scans, profile preferences and model keys are not in any export.**
   Only Face history is. This is the largest practical data-loss risk in the
   product and is recorded as a gap, not a decision, in `docs/THREAT_MODEL.md`.
3. **The default-model choice is unreproduced.** `gemini-3.5-flash-lite` is
   default on the strength of one hand-run comparison whose sample is not
   preserved. `JudgeEvaluation` is the harness that fixes this; it has never
   been run on real photographs. See `brownfield/capabilities/judge/JUDGE.md` §7.
4. **No Liquid Glass adoption.** Deployment target is iOS 26 and the APIs are
   available (`glassEffect`, `GlassEffectContainer`, `.buttonStyle(.glass)`,
   `scrollEdgeEffectStyle`, `tabViewBottomAccessory` — all verified present in
   the 26.5 SDK). The tab bar renders as system glass because the opaque
   override was removed; no custom surface adopts it yet. Note `plan.md:176` and
   `docs/DESIGN-NOTES.md:14` still state "no borders and no shadows anywhere,
   separation by fill colour only", which contradicts glass. **That contradiction
   is unresolved — resolve it deliberately before adopting glass broadly.**
5. **No dark mode.** `Tokens` in `Theme.swift` are raw sRGB literals with no
   dark variants. `Tokens.ink` serves two incompatible roles — text colour and
   dark emphasis fill — across ~89 sites, and splitting those is the real cost.
6. **No reduce-motion handling.** Nine unconditional animations, most in
   `BodyView.swift`. Reduce-transparency handling becomes mandatory the moment
   manual `.glassEffect` ships.
7. **8 stale `dependabot/*` branches on origin.** They can never merge now.

---

## 6. Documents that are current

Everything else in the repository predates the migration — check before trusting.

| Document | Covers |
| --- | --- |
| `CLAUDE.md` | Routing, ownership, build, traps. Start here. |
| `docs/JUDGE.md` | Comparison layer end to end |
| `SECURITY.md`, `docs/THREAT_MODEL.md` | Trust boundaries, and three gaps recorded as gaps |
| `docs/FIREBASE_SETUP.md` | Only needed for real identity on a device |
| `brownfield/capabilities/judge/JUDGE.md` | The judge as a research surface: what is measured, what is not |
| `README.md` | Build and run |
| This file | The delta |

`docs/BODY-SCAN-PLAN.md` and `docs/YOU-TAB-PLAN.md` were current as of their own
"last updated" lines and were not touched by this work.

---

## 7. Before you say you are done

```bash
make verify
```

Then launch in the simulator and look at the screen you changed. Both are
required. There is no CI, no reviewer bot, and no second pair of eyes on your
diff before it reaches `main` — the only thing standing between a mistake and
everyone else's working tree is you having actually run it.

If you added a persisted field, confirm an older record still decodes. If you
changed anything a person reads, check it at one accessibility text size up.
