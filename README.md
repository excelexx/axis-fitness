# Axis

Name something you want to keep an eye on — "my acne", "under-eye puffiness" —
take a selfie, and every later selfie is compared against that first one. Axis
tells you which way it is going, and refuses to guess when it cannot tell.

There is no account and no backend of ours. Photographs and verdicts are
encrypted at rest with a passphrase only you know, and the app can reach exactly
one external origin: the model that does the comparing. That exception is a
single named host in `src/security/egress.ts`, matched by the CSP and by a
build-time check on the bundle — everything else is still refused.

**This is a change from what Axis used to be.** It previously did all its
measurement on-device with classical image processing and reached nothing at
all. Judging open-ended visual change is the product, no on-device model can do
it, and pretending otherwise would have been the dishonest option. Your
check-in photographs are sent to Google's Gemini API and not stored there.

Built from the `design_handoff_axis_app` design package: ten screens, exact
tokens, high fidelity.

---

## Run it

```bash
npm install
npm run dev
```

Then open <http://127.0.0.1:5173>. On first launch you set a passphrase and
choose whether to start with 34 days of generated sample history (there is
nothing to look at otherwise). Nothing is ever seeded behind your back.

```bash
npm run verify   # format, lint, types, tests, build, egress check
npm run test     # 184 tests
npm run build    # production bundle + host header config
```

Requires Node 20.11 or newer. Web Crypto needs a secure context, so the app runs
on `localhost` or over HTTPS — not over plain HTTP on a LAN address.

## What is real, and what is not

The comparison is a real call to a real model, and the interesting engineering
is in refusing to believe it too readily.

**The judge** (`src/judge/`) sends the baseline and the new photo to Gemini and
gets back a direction, a magnitude, a confidence and — the part that matters —
the confounds it noticed. Measured behaviour, not assumption: on two real
photographs of the same unchanged skin taken from different distances, it
reported "improved, noticeable, 0.85" one way round and "worse, noticeable,
0.85" the other, listing the distance difference in its own confounds both
times. Hardening the prompt to forbid that changed nothing. It gives a _real_
four-week treatment response the same confidence it gives that artefact, so
confidence cannot be used to tell them apart.

Everything below exists because of that:

- **A framing gate** (`src/face/comparability.ts`) blocks a pair shot from very
  different distances before a call is made, and warns on a mild one. It gates
  on how much of the frame is skin, not on brightness — brightness cannot
  separate the two classes, and the file records the measurements proving it.
- **Live framing guidance** nudges you closer or further while the viewfinder is
  open, because preventing the mismatched capture beats rejecting it afterwards.
- **One comparison is never called a trend.** A lone verdict is shown with a
  caveat; a direction is only named once a run of readings agrees.
- **Refusals are first class.** Too soon after the baseline, too different a
  photo, or a model that declines — each says so plainly instead of producing a
  number.

**Goal parsing** (`src/goals/`) is a lexicon and a rule set, and still drives
the older measured-metrics flow on the Body tab. It is worse than a
language model at unusual phrasings and better at everything that matters here:
deterministic, offline, sub-millisecond, and incapable of inventing a metric the
app cannot measure. The rules that carry the product idea:

- Negation collapses to _hold_, never to _decrease_. "Without increasing my
  waist" asks for a flat waist; promising to shrink it would be inventing a goal
  the user did not state.
- Two parts moving in opposite directions is a ratio question, so calf-up plus
  waist-flat is promoted to the calf:waist index rather than tracked as two
  unrelated numbers.
- When nothing maps to something measurable, it says so and gives an example
  instead of producing a confident plan for a goal it did not understand.

**Measurement** (`src/analysis/`) is classical image processing on the device.
Body: separate the subject from the background per row, take the width of the
run through the middle of the frame, read it at three heights, and convert to a
circumference with Ramanujan's ellipse approximation. Skin: a YCbCr skin gate,
then blobs in the high-pass of the redness channel for lesion count, mean
redness over skin for the redness index, locally-dark skin for PIH, and inverse
high-pass energy for texture.

Three honest limits, enforced in code rather than described in prose:

| Limit                                                 | What the app does                                                                                                                              |
| ----------------------------------------------------- | ---------------------------------------------------------------------------------------------------------------------------------------------- |
| A photo has no scale, so centimetres need a reference | Without a one-off tape calibration, centimetres are withheld and only the scale-free **ratios** are reported — with the reason shown on screen |
| A silhouette needs a background to stand out from     | No subject found means no measurement recorded, not a confident wrong number                                                                   |
| Zone mapping needs facial landmarks                   | Zones are split geometrically from the skin bounding box, and the UI says it is an approximation                                               |

These are photographic measurements, not clinical ones. What makes them useful
is that they are computed the same way every day, so the _trend_ is real even
where an absolute value is only an index. That is also why the readout leans on
a fitted slope rather than a day-over-day delta: a one-day change is mostly
posture, hydration and where the camera was standing.

## How it is put together

```
src/
  analysis/   image measurement — pixels, quality, body, face, scan assembly
  domain/     types, metric catalogue, series maths, validators, readout, CSV
  goals/      the local goal parser and its lexicon
  security/   crypto, passphrase policy, egress guard
  storage/    IndexedDB wrapper, encrypted vault, typed repository
  state/      store, navigation, auto-lock, photo decryption hook
  screens/    the ten screens plus setup and unlock
  ui/         device shell, tab bar, shared components, icons
  sample/     reproducible demo history
tools/        CSP definition, build-time egress check
```

Layers only depend downwards. Nothing above `storage/` touches crypto; nothing
above `analysis/` touches pixels; `analysis/` works on plain rasters, so it runs
in a test with no browser at all.

## Security

The short version:

- **Encrypted at rest.** PBKDF2-HMAC-SHA-256 at 600 000 iterations derives a
  non-extractable AES-256-GCM key. Every record and photograph is sealed
  individually with a fresh 96-bit IV, and the additional authenticated data
  binds each ciphertext to its collection and id, so an attacker with write
  access to IndexedDB cannot move a valid ciphertext onto a different record.
- **One permitted destination.** `fetch`, `XMLHttpRequest`, `WebSocket`,
  `EventSource` and `sendBeacon` are wrapped at startup. `fetch` may reach
  `generativelanguage.googleapis.com` and nothing else; the other four are
  refused outright, including to that host. Lint bans naming the globals
  elsewhere, the CSP `connect-src` lists the same single origin, and a
  build-time check fails the bundle on any other. A lookalike host such as
  `…googleapis.com.evil.test` is still blocked, and there is a test for it.
- **Strict CSP.** `default-src 'none'`, Trusted Types required, no inline script
  or style in production. Fonts are self-hosted so the policy can stay that
  tight. The same definition emits the dev-server headers and the `_headers` /
  `vercel.json` for deployment.
- **Locking.** Idle auto-lock and lock-on-hide drop the key and clear the
  working set. Wrong unlock guesses are throttled on an escalating schedule.
- **Backups.** Export writes every tracker, check-in and photograph to one JSON
  file, and restore merges it back — additively, so restoring an old file can
  never destroy history that is already there. The file is _not_ encrypted, and
  the app says so where you press the button.
- **Photographs.** Every image is re-encoded through a canvas, which strips
  EXIF — including the GPS coordinates a camera-roll photo usually carries.
- **Exports.** CSV fields that begin `=`, `+`, `-`, `@` or a tab are neutralised,
  because goal text is user-typed and a spreadsheet treats those as formulas.

Details and the residual risks in [`docs/THREAT_MODEL.md`](docs/THREAT_MODEL.md);
reporting in [`SECURITY.md`](SECURITY.md).

## Fidelity to the design

Colours, type, spacing and radii are the handoff's values, kept in one token
file with a test that fails if the TypeScript copy drifts from the CSS. Where
the design and honesty disagreed, honesty won — each deviation is listed with
its reason in [`docs/DESIGN-NOTES.md`](docs/DESIGN-NOTES.md).

## Not built

Reminders do not fire (a scheduled local notification needs a service-worker
push or a native shell), the ghost overlay uses the previous frame rather than a
tuned opacity ramp, goal editing and archiving have no UI, and there is no
multi-device story by construction. `docs/DESIGN-NOTES.md` covers the rest.

## Licence

MIT — see [`LICENSE`](LICENSE). Bundled fonts are OFL 1.1.
