# Design notes

How this build relates to `design_handoff_axis_app`, what was interpreted, and
where it deliberately departs.

## Fidelity

Colours, type scale, weights, spacing, radii and copy come from the handoff.
They live in `src/styles/tokens.css`, mirrored in `tokens.ts` for the few values
JavaScript needs, with a test that fails if the two drift. The device canvas is
390×844; on a phone the app fills the viewport rather than rendering a smaller
phone inside one.

The handoff's rule that there are **no borders and no shadows anywhere** except
the tab-bar hairline is followed exactly. Separation is fill colour only. The one
shadow in the codebase is on the desktop device frame, which is the "phone", not
app content.

Module theming is a pair of classes (`.moduleBody`, `.moduleFace`) that remap
`--accent*`, so a card can be written once and rendered in either module's
colour. Orange and blue are never mixed inside a screen.

## Deviations, and why

**"Only measurements sync" → a claim scoped to the flow it describes.** The
original copy describes a product with a server, and this build has none, so it
first became "Nothing syncs, because there is nowhere to sync to."

That then became false in the other direction. Face check-ins can send a
photograph to a model API, so a blanket "nothing leaves" line would be the same
error with the opposite sign. The copy now names which flow it is about: the
measured-metrics flow on the Body tab uploads nothing, while the You and legal
surfaces state plainly that check-in photos can be sent to Gemini. A privacy
claim in the product's own voice has to survive the product changing under it.

**Hard-coded numbers became computed ones.** The design shows `.486` for the
calf:waist index alongside calves of 38.4 and 38.1 and a waist of 79.1 — which
divide to `.484`. Every number on screen is derived from the record, so the app
shows `.484`. The same applies to the deltas and percentages, which now depend
on the selected range.

**Lesions by zone reads real data.** The design shows four fixed bars. Real zone
mapping needs facial landmarks — the sort of model this build does without — so
the analysis splits the skin bounding box geometrically and stores the counts
with the scan. A scan without a split says so rather than showing an invented
distribution.

**"4 frames · ~90 sec a day" is computed.** With the default poses (2 body, 3
face) the honest figure is 5 frames and about 100 seconds. The sentence keeps
its shape and takes its numbers from the actual capture plan.

**Glyphs became SVG.** The prototype typed `→ ✓ ▶ ↑` as characters, which
render as whatever the fallback font has — the Google Fonts latin subsets do not
include them. They are inline SVG that inherit `currentColor`.

**The status bar shows the real clock,** not 9:41.

**The entrance is account based.** The passphrase setup, lock, and unlock
screens were removed. A signed-out person sees one welcome surface with Apple
and Google; a returning Firebase session is restored before the matching local
data partition is opened.

**The tab bar has four equal destinations.** The handoff's raised centre plus
was removed. Body and Face each own a bounded new-scan action inside their own
screen, so an action never has ambiguous module context.

**Desktop and landscape layouts are bounded.** A phone fills a narrow viewport;
larger viewports centre a 390-point app frame. Primary actions have a useful
maximum width instead of stretching across the full screen.

**Copy was added where the design had no state for it.** An empty Today screen,
a dashboard with no scans, a timeline with fewer than two scans, a capture screen
with no camera, and a scan that could not be measured all needed words. They are
written in the handoff's voice.

## Interpretations the handoff left open

| Question                                          | Decision                                                                                                                                    |
| ------------------------------------------------- | ------------------------------------------------------------------------------------------------------------------------------------------- |
| What "confidence" measures                        | Frame quality: sharpness (Laplacian variance), exposure, clipping and alignment against yesterday's frame, weighted 0.45 / 0.25 / 0.2 / 0.1 |
| What the ratio uses when both calves are measured | The mean — one leg is noisier than the ratio deserves                                                                                       |
| How the inflammation index is composed            | 0–100, weighted to active lesions (55) over redness (30) and PIH (15); "clear or not" is what a user experiences day to day                 |
| What a missed day does to a chart                 | Dropped, not drawn as a zero-height bar. A gap in the record is not a measurement of zero                                                   |
| What a missed day does to a streak                | Breaks it; today not being logged _yet_ does not                                                                                            |
| Which day number the header shows                 | Counted from when tracking started, not from the first scan — miss the first three days and you are on day four                             |
| When the app will estimate a trend                | Three scans, per the empty-state copy. Below that it says how many more are needed                                                          |
| Range switching                                   | Fully wired: 30D / 90D / ALL re-bucket the chart and re-compute every delta                                                                 |

## Not built

- **Reminders do not fire.** The setting is stored and shown; delivering a
  notification at 21:00 needs a service-worker push or a native shell.
- **Goal editing and archiving** have no UI. The model supports both.
- **The second capture frame flows straight through.** The design shows
  "Frame 1 of 2" and then jumps to the readout; this build walks all the poses
  and only then measures, but there is no per-frame review step.
- **Timeline scrubbing** is a play button, not a draggable scrubber.
- **The guided tutorial is deferred.** No coach mark or blocking first-run tour
  ships in this phase. Low-confidence recovery flows and the missed-day /
  streak-break state are still product questions, as the handoff says.
