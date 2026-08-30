# Axis

A goal-driven body and face scan tracker. You state a goal in plain language,
Axis works out what to measure, and you photograph the relevant areas each day.
It charts the trend per module and tells you what it means.

The face module goes further: it works out your skin type on four axes, scores
fourteen individual signs — oil, dryness, dehydration, redness, reactivity,
breakouts, pores, uneven tone, dark circles, under-eye puffiness, three areas of
line structure, and jawline definition — and builds a routine from what it
measured, down to what to look for on the label and which nights to use it.

Everything runs on the device. There is no account, no server and no analytics,
and nothing is ever sent to a model service — the one model in the app is 13 kB
of weights, trained by a script in this repository and executed locally.
Measurements and photographs are encrypted at rest with a passphrase only you
know, and the app refuses to make a network request to any other origin — a
control enforced in three places, not a promise in a README.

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
npm run verify     # format, lint, types, tests, build, egress check
npm run test       # 503 tests
npm run build      # production bundle + host header config
npm run train:skin # retrain the skin model and rewrite its weights
```

Requires Node 20.11 or newer. Web Crypto needs a secure context, so the app runs
on `localhost` or over HTTPS — not over plain HTTP on a LAN address.

## What is real, and what is not

The brief describes an AI that parses goals and extracts measurements from
photographs. Nothing here calls an API, and almost none of it uses a model at
all — which changes what each part can honestly claim, so each part says.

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

**Skin typing** (`src/face/`) does use a model — a small one, trained here, with
its weights checked in and its training script in the repository. That is a
change from the rest of the app and worth being precise about:

- It is four small networks over fifty-seven hand-computed features, not a
  convolutional network over pixels. The whole thing is 13 kB of weights and
  runs in well under a millisecond.
- Its seed weights were trained on a **simulator of the feature extractor**,
  not on photographs. There is no labelled dermatology dataset here and there
  will not be one: a corpus of real faces is neither mine to distribute nor
  something a user should have to trust. `src/face/model/corpus.ts` generates
  features from latent skin state using the relationships the extractor is
  built on, plus the confounds that actually bite — lighting lifts every shine
  reading at once, pigment suppresses measured redness, a soft frame flattens
  texture — and labels from the latents by a rule the model never sees.
- The corpus separates the _type_ from the _day_. Sebum swings with the hour,
  a cold week dries everyone out, a primer hides oil and a moisturiser hides
  dryness. With that gap the type head reaches **87.6% ± 0.3** over five folds;
  without it, 98%, which would only have meant the simulator was easy.
- Probabilities are temperature-calibrated on held-out data (ECE 0.011–0.019),
  and each head has its own fitted abstention threshold: it answers as often as
  it can while staying 90% accurate on what it answers, and says "not clear
  from this photograph" otherwise.
- The real signal enters through **your corrections**. Telling it that a reading
  was wrong fine-tunes the model on this device — hidden layer frozen, loss
  anchored to the seed weights, corpus replayed alongside so it keeps working
  for everything you have not corrected. Nothing about it is transmitted,
  because there is nowhere for this app to transmit to.

**Measurement** (`src/analysis/`, `src/face/`) is classical image processing on
the device.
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
  face/       skin analysis — colour science, landmarks, regions, texture,
              features, signs, skin type, ingredients, routine, guardrails
  face/model/ the classifier, its corpus, its trainer and its weights
  domain/     types, metric catalogue, series maths, validators, readout, CSV
  goals/      the local goal parser and its lexicon
  security/   crypto, passphrase policy, egress guard
  storage/    IndexedDB wrapper, encrypted vault, typed repository
  state/      store, navigation, auto-lock, photo decryption hook
  screens/    the ten screens plus setup and unlock
  ui/         device shell, tab bar, shared components, icons
  sample/     reproducible demo history
tools/        CSP definition, build-time egress check, skin-model trainer
```

Layers only depend downwards. Nothing above `storage/` touches crypto; nothing
above `analysis/` touches pixels; `analysis/` and `face/` work on plain rasters,
so they run in a test with no browser at all. `face/featureSchema.ts` and
`face/model/` deliberately import nothing from the image pipeline, which is what
lets the trainer run under Node without dragging a browser's worth of code
behind it.

## What the skin analysis will not do

It does not name a condition. There is no dictionary of condition names in the
codebase for it to reach for: readings are described in terms of what was
measured — "redness concentrated over the cheeks and nose with visible fine
vessels" — and where a pattern is worth a professional's opinion, it says so and
says what that opinion buys.

It does not check moles. A face scanner is exactly the thing someone would
assume screens for skin cancer, and this one has no ability to, so it says so
where a person would otherwise assume otherwise.

It recommends no brands. Concentration, pH and vehicle matter more than the name
on the bottle and Axis has seen none of them, so it recommends ingredients and
categories with the INCI names to look for, an evidence tier for each, and a
plain statement of what it left out and why.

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
