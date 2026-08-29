# Threat model

## What is being protected

1. **Photographs of the user's body and face**, taken daily, over months.
2. **Measurements derived from them**, which are a health record in everything
   but name.
3. **The goals**, which are free text and often state something the user would
   not say out loud.

Photographs are the highest-value item: they identify the person, they are
intimate, and they cannot be rotated like a password.

## Who we are defending against

| Adversary                                 | Capability                         | Covered?                                                                                    |
| ----------------------------------------- | ---------------------------------- | ------------------------------------------------------------------------------------------- |
| Someone who picks up an unlocked phone    | Full UI access                     | Partly — idle auto-lock and lock-on-hide shorten the window                                 |
| Someone who picks up a locked phone       | Offline access to IndexedDB        | Yes — everything at rest is AES-256-GCM under a stretched passphrase                        |
| Forensic extraction of the device         | Raw storage, unlimited time        | Yes for content; record count, collection names and sizes leak                              |
| A malicious or compromised website        | Cross-origin scripting, redressing | Yes — same-origin storage, `frame-ancestors 'none'`, no third-party frames                  |
| A network attacker between user and host  | Interception, injection            | Yes for data (nothing is sent); a hostile host could still serve bad code                   |
| A compromised dependency                  | Arbitrary code in the bundle       | Partly — install scripts disabled, one runtime dependency, egress guard, CSP, CodeQL, audit |
| A browser extension with host permissions | Full page access                   | **No** — an extension can read the DOM of an unlocked app                                   |
| A compromised operating system            | Everything                         | **No**                                                                                      |

## Trust boundaries

```
     ┌─────────────────────────────────────────────┐
     │ Browser tab (origin)                        │
     │                                             │
     │  React UI ── store ── repository ── vault ──┼──▶ IndexedDB (ciphertext)
     │      │                                │     │
     │      └── analysis (pixels, in memory) ┘     │
     │                                             │
     │  egress guard ──fetch, one host only──────── │──▶ Gemini API
     │  egress guard ✕──────────────────────────── │──▶ any other origin
     └─────────────────────────────────────────────┘
```

Everything inside the tab is trusted while unlocked. Two boundaries matter: the
disk, crossed only as ciphertext, and the network, crossed by exactly one kind
of request to exactly one host.

## Residual risks, stated plainly

**Metadata at rest.** The database reveals how many records exist, which
collection each belongs to, and roughly how large each is. Encrypting the
collection index would cost the ability to query by collection; the leak is a
count and a name, not content.

**Key material in memory.** The AES key is a non-extractable `CryptoKey`, so
script cannot read its bytes, but a memory dump of the process while unlocked is
outside what the platform lets us defend. `wipe()` overwrites key-adjacent
buffers before dropping them, which narrows the window without closing it.

**Passphrase strength.** 600 000 PBKDF2 iterations make offline guessing
expensive per candidate, not impossible. A six-character passphrase still falls.
The setup screen refuses weak entries and explains why, which is the only lever
an app with no server-side rate limit has.

**Photographs reach a third party.** This is the largest change to this document
and it is a real reduction in what Axis promises. Judging visible change needs a
model that cannot run on the device, so each check-in sends the baseline and the
new photo to Google's Gemini API over TLS. Consequences, stated rather than
softened:

- Those images leave the encrypted vault to be sent. Encryption at rest protects
  the disk, not this.
- What Google does with them is governed by their terms, not by this codebase.
  Axis does not store them anywhere itself: the request is made and the response
  is kept, and there is no backend of ours holding either.
- The exposure is per check-in, not the whole history. Only the baseline and the
  photo being judged are sent.
- The guard is narrow on purpose. Only `fetch`, only
  `generativelanguage.googleapis.com`; XHR, WebSocket, EventSource and
  sendBeacon are refused even to that host, so a compromised dependency cannot
  reuse the exception as a general channel. A lookalike host does not match, and
  a test covers it.
- The API key is inlined into the client bundle by Vite and is therefore readable
  by anyone who loads the app. Acceptable for local development; **not**
  acceptable for a public deployment, which needs a proxy holding the key. This
  is the single largest gap between this build and something shippable.

**Backups are plaintext.** Export writes photographs and verdicts to unencrypted
JSON so the file stays readable without this app. That is a deliberate trade for
portability, and it means a backup on disk has none of the vault's protection.
The UI says so at the point of export.

**No recovery.** There is deliberately no escrow, no reset and no backup key. A
forgotten passphrase means the record is unrecoverable. That is the correct
trade for this data, and it is said plainly before the vault is created.

**Extensions.** A browser extension with host permissions can read an unlocked
page. Nothing a web app does prevents this. A native shell with OS-level
keychain and biometric unlock is the real answer, and it is out of scope here.

**Hostile host.** Because this is a web app, whoever serves it can serve
different code tomorrow. Subresource integrity does not help for the entry
document. Users who need to defend against that should build and serve the app
themselves, which the repository supports.

**Timing.** The unlock path derives a key before it can tell whether the
passphrase is right, so the timing of a failure does not leak much. Comparisons
of stored secrets use a constant-ish comparison, but JavaScript offers no real
timing guarantees — the sensitive comparison is AES-GCM tag verification in the
platform, which is the right place for it.

**Photographs on screen.** While unlocked, decrypted frames exist as blob URLs
for as long as the component showing them is mounted. They are revoked on
unmount and are same-origin only, but they are plaintext in the page for that
period, by necessity.

**Trusted Types.** The CSP requires Trusted Types for script sinks and allows
exactly one policy name, `axis-sw`, which accepts exactly one URL (the service
worker). Installing a permissive `default` policy would have been easier and
would have quietly re-opened every sink in the page; anything else that reaches
for a script sink now throws.

## Design decisions that follow from this model

- **No sync, no account, no telemetry.** Not features that were dropped — their
  absence is the mitigation for the largest class of risk.
- **The egress guard is code, not policy.** A reviewer should not have to read
  every future commit to be confident nothing was added that phones home.
- **Photographs are optional.** Turning off photo storage keeps the
  measurements, which are the smaller and less identifying half of the record.
- **Decrypted data never crosses a layer it does not need to.** The analysis
  code takes rasters, the screens take domain objects, and only the vault sees
  both plaintext and storage.
