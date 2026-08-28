# Axis

A goal-driven body and face scan tracker. You state a goal in plain language,
Axis works out what to measure, and you photograph the relevant areas each day.
It charts the trend per module and tells you what it means.

Everything runs on the device. There is no account, no server, no analytics and
no model API. Measurements and photographs are encrypted at rest with a
passphrase only you know, and the app refuses to make a network request to any
other origin — a control enforced in three places, not a promise in a README.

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

The brief describes an AI that parses goals and extracts measurements from
photographs. This build does both of those things **without a model and without
an API call**, which changes what they can honestly claim.

**Goal parsing** (`src/goals/`) is a lexicon and a rule set. It is worse than a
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
- **No egress.** `fetch`, `XMLHttpRequest`, `WebSocket`, `EventSource` and
  `sendBeacon` are wrapped at startup and refuse any cross-origin destination;
  lint bans naming them elsewhere; a build-time check fails the bundle if it
  references another origin.
- **Strict CSP.** `default-src 'none'`, Trusted Types required, no inline script
  or style in production. Fonts are self-hosted so the policy can stay that
  tight. The same definition emits the dev-server headers and the `_headers` /
  `vercel.json` for deployment.
- **Locking.** Idle auto-lock and lock-on-hide drop the key and clear the
  working set. Wrong unlock guesses are throttled on an escalating schedule.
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
