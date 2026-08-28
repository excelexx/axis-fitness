# Bundled fonts

Both families are self-hosted rather than loaded from Google's CDN. That is a
security decision, not a performance one: it lets the Content-Security-Policy
say `font-src 'self'` and `default-src 'none'`, so the running app has no
reason — and no permission — to talk to any other origin.

| File | Family | Subset | Axes |
|---|---|---|---|
| `bricolage-grotesque-latin.woff2` | Bricolage Grotesque | latin | `opsz 12..96`, `wght 200..800` |
| `bricolage-grotesque-latin-ext.woff2` | Bricolage Grotesque | latin-ext | same |
| `instrument-sans-latin.woff2` | Instrument Sans | latin | `wght 400..700` |
| `instrument-sans-latin-ext.woff2` | Instrument Sans | latin-ext | same |

Both are variable fonts, so the design's 600/700/800 and 400/500/600/700 weights
come out of one file per subset.

Licensed under the SIL Open Font License 1.1 — see `OFL-BricolageGrotesque.txt`
and `OFL-InstrumentSans.txt`. Upstream:
<https://github.com/ateliertriay/bricolage> and
<https://github.com/Instrument/instrument-sans>.
