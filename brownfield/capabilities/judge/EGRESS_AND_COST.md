# Capability dossier — egress and cost accounting

> **Verification status.** `[implementation]` claims derive from
> `ios/Axis/Judge/JudgeImagePipeline.swift`, `JudgeCost.swift`, `JudgeUsage.swift`
> and their tests. **No vendor price is asserted anywhere in this dossier or
> anywhere in the app**, and §4 explains why that is a design decision rather
> than an omission. Provider tiling geometry in §3 is `[vendor]`-sourced from
> published documentation and is now **self-checking in production** — see §5.

## 1. Scope

Covers: what physically leaves the device on a comparison, how much of it there
is, what that costs in tokens, and how the token figure is verified against
reality.

Does **not** cover: what a provider does with the bytes after they arrive. Axis
cannot make a promise on a third party's behalf and does not — see
`WhatGetsSentView`, which says so on the screen.

## 2. The prior state, for contrast `[implementation]`

Before `JudgeImagePipeline`, `FaceCheckView` encoded the capture at
`jpegData(compressionQuality: 0.85)` and the full-resolution result went onto the
wire. On the target device that is a 24-megapixel frame — two to four megabytes,
base64-expanded by a third, twice per comparison.

## 3. What every provider actually does with a large image `[vendor]`

| Provider | Resampling | Token geometry |
| --- | --- | --- |
| Gemini | Tiles on a 768×768 grid | 258 tokens per tile |
| Anthropic | Caps the long edge at 1568px | ≈ area ÷ 750 |
| OpenAI | Fits to 2048, then the short side to 768, then tiles at 512 | 85 base + 170 per tile |

**Every one of them resamples down to under ~2Mpx before the model sees
anything.** A 24Mpx upload is therefore paid for entirely in upload time on a
phone network, for pixels discarded on arrival. This is not a tradeoff; it is
waste with a latency cost attached.

## 4. Three consequences, all implemented `[implementation]`

**Downscale to the largest size the chosen provider retains.** On a
photograph-like frame this is ~75% fewer bytes; on incompressible detail ~30%.
Both are asserted, so the friendly number is not quoted as a floor.

**Make the pair symmetric.** A baseline may be months old, from another device,
through another code path. Two images at different resolutions are a confound
*the app creates itself* — the sharper one reads as the better skin. Both end on
one grid, matched **downward**, because matching upward invents detail and
interpolation artefacts read as texture.

**Guarantee no identifying metadata.** The camera path happened to drop EXIF by
round-tripping through `UIImage`; that was an accident of the implementation and
the library-import path had no such accident. Output is now encoded through
`CGImageDestination` with an explicit property set.

Four traps found while building it, each now with a test:

1. **A key-level metadata check is useless.** `jpegData` writes `{Exif}` and
   `{TIFF}` into every file it makes, containing only `ColorSpace`,
   `PixelXDimension`, `Orientation` and resolution. Rejecting the *block* fails
   on a clean image; allowing it passes on one carrying GPS. The check must be
   on the fields inside.
2. **Scrubbing only on the resize path** lets a small library import walk past
   with its GPS intact — and a library import is exactly what arrives tagged.
3. `0.9 - 0.1 × 4` is `0.5000000000000001`, so a loop guarded on `quality > 0.5`
   lands one step below its own floor.
4. **Quality bottoms out with a detailed frame still over budget**, because
   quality controls how finely detail is coded and not how much of it there is.
   Dimension is the term that always converges, so it gives way next.

## 5. Cost, and the deliberate absence of a price table `[inference]`

`JudgeCost` counts **tokens** and refuses to assert money.

The reasoning, stated so a future agent does not "fix" it by adding a table:
Axis cannot know the price. The key belongs to the person, and what they are
billed depends on free tiers, prepaid credits, negotiated rates, batch
discounts, region, and a published rate that changes without notice. A hardcoded
table would be right for some people, wrong for others, silently stale for
everyone within a quarter — and would carry the authority of a number the app
computed. **A wrong number about money is worse than no number about money.**
Someone who trusts an underestimate and gets a bill has been actively misled by
a feature that existed to reassure them.

Tokens *are* computable, because they are a property of the request. So the app
counts them, shows the arithmetic in the provider's own terms, and lets the
person supply their own rate if they want money.

Two failures found in the simulator rather than by a test, both worth recording
because both are shapes that recur:

- The projection was computed in `.task`, which does not re-run when a pushed
  screen is popped — so a rate entered on the next screen never reached the
  figure above it.
- **1,362 tokens at $0.10/M is ~$0.00014, which a currency formatter renders as
  `$0.00`.** A person reading that concludes the feature is free. This is the
  same misleading underestimate a price table would produce, arriving through
  the *formatter* instead, and it is no less misleading for that. Below one cent
  the figure is now quoted per hundred comparisons. An explicitly-entered zero
  stays zero — "you told me it is free" and "this is too small to show" must not
  collapse into each other.

## 6. The estimate is self-checking `[implementation]`

§3's geometry is `[vendor]`-sourced, which means it is a guess dressed as
arithmetic: rules change, documentation lags, an image at a tile boundary can
round either way.

**Every provider returns the true figure in every response** — `usageMetadata`
for Gemini, `usage` for the other two. `JudgeUsageReader` reads it before the
body is discarded and `JudgeUsageMonitor` records the (predicted, reported)
pair. The estimate stops being a claim and becomes a prediction with a score,
surfaced on the same card as the figures it is about.

`UsageCalibration.summary` is written to be able to say the estimate is wrong,
naming the direction: *"the estimate is running 50% over what the providers
reported. The figures above are overstated by about that much."*

Scoped **per provider**, because the three geometries are unrelated — an error
in one pooled with two accurate ones reads as a small error everywhere rather
than a large error in one place. Median with the worst case alongside, so a
summary that reads well on average cannot hide a case that was badly wrong.

The reader is total: a provider that stops returning usage, or renames the
field, yields `nil` rather than an error. A comparison failing because a
calibration figure was missing would trade the feature for the measurement of
the feature.

## 7. For the next agent

- **`brownfield/benchmarks/results/` has no egress entry.** The byte savings in
  §4 are measured against synthetic fixtures in unit tests, not against real
  captures on a real network. A field measurement of end-to-end comparison
  latency before and after would be cheap and is not done.
- **The calibration record is empty.** Read it after real use. If §3's numbers
  are wrong, that record is where it will show, and the fix is to correct the
  geometry in `JudgeCost` rather than to widen `acceptableError`.
- **Do not add a price table.** If you believe §5 is wrong, argue with §5.
