# Data Durability and Recovery — Gap Fill

Targets the LOW-saturation area named in `expansion/MISSING_CATEGORIES_AND_SATURATION.md` §5.1
("Data durability: storage eviction, backup, key loss, portability"). That section already
established, and this document does not re-derive: the WebKit 2020/2023 blog citations, the MDN
`persist()` baseline note, the `grep` confirming `navigator.storage.persist()` is never called in
`src/`, and the `grep` confirming zero backup/recovery/escrow files exist in the corpus. This
document verifies the claim against primary sources one level deeper (bug tracker, not just blog),
extends to Android Chrome and the Storage Buckets API, prices out realistic quota consumption,
maps the File System Access / OPFS support matrix, and does the key-loss research the corpus
flagged as living in USENIX SOUPS / IEEE S&P rather than arXiv.

Accessed date for every citation below is 2026-08-28 unless stated otherwise.

---

## 1. THE CLAIM, VERIFIED — and sharpened

**Original claim:** the app stores multi-year encrypted history in IndexedDB, never calls
`navigator.storage.persist()`, and on iOS Safari non-installed origins get all script-writable
storage deleted after seven days of non-interaction; installed origins are best-effort and can
still be LRU-evicted under pressure.

**Verdict: CONFIRMED, and worse than the blog post alone implies.**

### 1.1 The seven-day rule is real, current, and has a documented failure mode in `persist()` itself

- **[independent]** WebKit, "Full Third-Party Cookie Blocking and More" (`webkit.org/blog/10218/`,
  2020, accessed 2026-08-28): "deleting all of a website's script-writable storage after seven
  days of Safari use without user interaction on the site." Covers IndexedDB, LocalStorage,
  Media keys, SessionStorage, Service Worker registrations, and Cache. This is Intelligent
  Tracking Prevention (ITP), not a storage-quota mechanism — it fires regardless of how much
  quota is used.
- **[independent]** WebKit, "Updates to Storage Policy" (`webkit.org/blog/14403/`, 2023-08-10,
  accessed 2026-08-28), applies to **Safari 17.0 / iOS 17 / iPadOS 17 / macOS Sonoma**: reframes
  storage into **best-effort** (default; not guaranteed, evictable) and **persistent** (granted by
  heuristic, "not cleared except by explicit user action"). Eviction happens "when exceeding the
  overall quota, when the system is under storage pressure, or when the site has not been
  interacted with by the user for some time," ordered by **LRU**. This 2023 post does not restate
  or repeal the 2020 seven-day ITP timer — it is a separate, additional mechanism layered on top
  (confirmed by WebKit bug 209563 below, where the two are discussed as coexisting as late as
  2023).
- **The exemption, at the source, not just the blog.** WebKit bug tracker,
  `bugs.webkit.org/show_bug.cgi?id=209563` ("Support longterm persistent storage"), accessed
  2026-08-28, status **NEW / unresolved**, last activity **2025-07-24**:
  - **Comment 10** (John Wilander, WebKit ITP lead, 2021-08-12): home-screen web apps are
    filed under "**Home Screen Web Application Domain Exempt From ITP**."
  - **Comment 14** (John Wilander, 2023-11-04): the same exemption extends to **macOS Dock web
    apps** as of Safari 17.
  - This is a stronger citation than the blog post alone: it is the WebKit engineer who owns ITP,
    on the record, on the bug that exists specifically because third-party password managers
    (1Password, Dashlane) and note apps (Simplenote, Learnbeat) reported exactly this failure mode
    in 2020.
- **The sharpened, previously-undocumented finding: `persist()` has been reported broken in
  ordinary (non-installed) Safari tabs.** Same bug, **Comment 12** (Andy, "Sqrte Tasks",
  2023-10-27): "`StorageManager.persist()`… Safari seems to grant persistence through this API,
  [but] ITP still blows away the site's data after 7 days… No workaround exists for desktop
  Safari except PWA installation." Comment 15 (2023-11-06) asks for official docs and gets none
  in the thread. **The bug remains open (status NEW) as of the last recorded activity,
  2025-07-24.** UNVERIFIED whether this is fixed in Safari versions released after that date —
  no WebKit changelog entry closing it was found.
- **Practical reading for this product:** the corpus's action item #1 ("call `persist()` on vault
  creation") is necessary but, on the documented evidence, **not sufficient** on Safari unless the
  app is also installed to the home screen / Dock. Installation is the only mechanism with an
  on-the-record engineer confirmation of exemption; `persist()` alone in a bare Safari tab has an
  open, unresolved bug report claiming it does not stop the seven-day wipe. **The onboarding
  requirement should be stated as "install to home screen," not "grant persistent storage," with
  `persist()` as a defense-in-depth call made regardless.**

### 1.2 Quota figures, current, per browser (MDN, `Storage_quotas_and_eviction_criteria`, accessed 2026-08-28)

| Browser | Best-effort quota | Persistent quota | Proactive (non-interaction) eviction | `persist()` UX |
|---|---|---|---|---|
| **Safari** (macOS 14+/iOS 17+, browser context) | ~60% of disk, org-wide cap 80% | Same ceiling, but exempt from LRU | **Yes — 7 days**, ITP-driven, ~exempt only if home-screen/Dock installed (§1.1) | Silent auto grant/deny by heuristic |
| **Safari, WKWebView-embedded** (not this product's context but relevant if ever wrapped) | ~15% of disk, org-wide cap 20% | same as browser if added to Home Screen | same 7-day rule | same |
| **Chrome/Chromium (incl. Android)** | 60% of disk | 60% of disk (no separate ceiling) | **No** proactive non-interaction timer — eviction is LRU-under-pressure only | Silent auto grant/deny by heuristic (§1.3) |
| **Firefox** | min(10% of disk, 10 GiB) per site-group | up to 50% of disk, capped 8 TiB | No proactive timer | **Explicit permission prompt** to the user |

**[independent]** MDN also confirms: eviction deletes an origin's data **as a whole** — IndexedDB,
Cache API, OPFS all go together, there is no partial eviction.

### 1.3 Android Chrome's eviction policy, and what `persist()` grants there

- **No seven-day non-interaction wipe.** Chrome's proactive eviction is LRU-under-storage-pressure
  only — there is no ITP-equivalent calendar timer on Android Chrome. **[independent]**
  (MDN + Chromium storage-pressure docs, accessed 2026-08-28).
- **[independent]** `web.dev/articles/persistent-storage` (Google Chrome team, accessed
  2026-08-28) and `chromium.org/developers/design-documents/site-engagement/`: Chrome auto-grants
  `persist()` (no prompt) based on a **Site Engagement Score** heuristic — satisfied by any of:
  the site is bookmarked (and the browser has fewer than 5 bookmarks total — an odd, narrow
  condition), the site has high engagement, the site is **added to home screen**, or the site has
  notification permission granted. If none apply, the grant is **silently denied** and can be
  re-requested later under the same heuristic.
- **Net effect for this product on Android:** installing to home screen is again the reliable
  lever — it both raises engagement score (helping `persist()` succeed) and is one of the
  heuristic's explicit trigger conditions. Same operational answer as iOS, arrived at through a
  different mechanism (engagement scoring, not a hard calendar exemption).

### 1.4 What `persist()` actually grants, summarized across platforms, and when it is refused

| Platform | What granted `persist` means | When refused |
|---|---|---|
| Safari | Exempt from LRU storage-pressure eviction; **evidence is mixed on whether it also stops the 7-day ITP timer in a non-installed tab** (§1.1) | Heuristic-driven, undocumented; Home Screen install is the one confirmed trigger |
| Chrome/Android | Exempt from LRU storage-pressure eviction | Engagement score too low, not bookmarked/installed, no notification grant |
| Firefox | Exempt from the 10 GiB best-effort ceiling; raised to up to 8 TiB | **User explicitly declines the permission prompt** — the only browser where refusal is a conscious user act, not a silent heuristic |

None of the three browsers document a persistent grant as immune to **user-initiated** clearing
("Clear browsing data") — persistence only protects against the browser's own automatic eviction,
never against the person at the keyboard.

---

## 2. Storage Buckets API — status, and whether it helps

- **[independent]** `developer.chrome.com/docs/web-platform/storage-buckets` (Chrome DevRel,
  accessed 2026-08-28): ships as of **Chromium 122**, described by Chrome's own team as
  **"experimental and Chrome-specific."** It lets an origin create multiple named buckets, each
  with its own `durability` (`'strict'` vs `'relaxed'`) and its own `persisted` flag, so the
  browser can evict one bucket (e.g., a thumbnail cache) while sparing another (e.g., the vault)
  instead of the current all-or-nothing per-origin eviction.
- **No evidence found of Safari or Firefox shipping or publicly committing to it.** No WPT
  interop signal, no WebKit or Mozilla position was located in this pass — treat as **Chrome-only,
  not Baseline, UNVERIFIED for any other engine**.
- **Verdict for this product: does not help today.** The product's hard cross-platform requirement
  (iOS Safari) is exactly the engine where Storage Buckets does not exist. Adopting it would only
  protect the Chrome/Android path and would need a full IndexedDB-only fallback anyway. **Not
  recommended as a dependency; worth revisiting if WebKit ever implements it, since the
  strict-durability + explicit-persisted bucket model is a good conceptual match for "vault data
  must survive, thumbnail cache may not."**

---

## 3. Quota estimation and realistic cost of a multi-year history

- `navigator.storage.estimate()` returns `{usage, quota}` in bytes on all three engines (MDN,
  accessed 2026-08-28) and is the correct, currently-unused (per the corpus's `grep`) mechanism to
  surface "you are approaching your device's storage limit" before the browser decides for the
  user via LRU eviction.
- **Realistic disk-relative quota, computed from §1.2's percentages:** on a phone with 64 GB free
  (a conservative low end for a several-year-old device), Safari's ~60%/80%-of-disk ceiling and
  Chrome's 60% ceiling both land near **35–40 GB** of theoretical headroom for the *entire
  browser's* storage across all origins — this product's slice of that is not the constraint;
  competing origins and OS free-space pressure are.
- **What years of encrypted progress photographs actually cost — [inference], not a benchmark
  number, shown as arithmetic so it can be checked:**
  - A single capture session under the product's own principle of low friction is a small number
    of frames per site (assume 2–4 photos) at typical phone camera output, ~3–8 MB per JPEG at
    full resolution (12–48 MP class sensors, 2024–2026 phones).
  - Weekly cadence, 3 photos/session, 5 MB/photo average: **15 MB/week ≈ 780 MB/year** of raw
    image data before encryption overhead.
  - AES-GCM/AEAD ciphertext overhead is a small, fixed per-record tag (~16 bytes) — encryption
    does not meaningfully inflate image payloads; the dominant cost is the images themselves, not
    the cryptography.
  - **Five years at that cadence: ≈ 3.9 GB.** Even a materially heavier protocol — daily photos,
    4 images/session, 8 MB/photo — is **≈ 58 GB over five years**, which is at or past the
    practical headroom estimated above on a constrained device and would need either
    server-side-free client-side downsampling/compression policy or user-visible quota warnings
    well before then.
  - **Conclusion: quota is not the binding constraint for the stated cadence (longitudinal
    tracking, not daily selfies) at any realistic multi-year horizon, but the app has no
    instrumentation today (`estimate()` is never called per the corpus's `grep`) to detect the
    heavier-usage tail that would hit it, nor a compression/retention policy for when it does.**

---

## 4. Backup, export, and the File System Access / OPFS matrix

- **File System Access API (`showOpenFilePicker`/`showSaveFilePicker`/`showDirectoryPicker`) —
  iOS Safari absence CONFIRMED.** **[independent]** MDN `File_System_API`, caniuse
  `mdn-api_file_system_access`, and testmuai's compatibility summary (all accessed 2026-08-28)
  agree: these pickers ship in Chromium-based browsers (Chrome/Edge/Opera desktop and Android)
  but **not in Safari on macOS, iPadOS, or iOS, and not in Firefox** — both of the latter expose
  **only** the Origin Private File System (OPFS), never the user's real disk. This means a
  "save an encrypted export to a file the user picks" flow is a **Chromium-only** feature; the
  cross-platform-safe export mechanism is a plain `<a download>` blob (works everywhere,
  including iOS Safari, at the cost of landing in the general Files/Downloads area rather than a
  location the user chose) or a native OS share sheet if ever wrapped as an installed PWA with
  the Web Share API's file-sharing variant.
- **Origin Private File System (OPFS).** Supported on Safari since **15.2+** (per the same
  sources), and on Chrome/Firefox. OPFS is origin-private, invisible to the user's real file
  system, and — critically — **subject to the exact same per-origin eviction rules already
  described in §1**, because it is evicted as part of the origin's data as a unit. OPFS is not a
  durability mechanism; it is a faster/lower-level storage backend with the identical eviction
  exposure as IndexedDB. It does not solve backup; it is a candidate location to *store* an
  export before the user is prompted to move it off-device.
- **Design implication:** a zero-egress product's only non-self-defeating backup path is a
  **user-initiated encrypted export file** the user explicitly saves outside the origin — to
  Files/iCloud Drive/Google Drive/a USB stick/another device — via the platform's native
  save/share mechanism, not an automatic cloud sync (which would violate the no-egress
  commitment) and not reliance on OPFS/IndexedDB persistence alone (which the rest of this
  document shows is not guaranteed). This is also, as the corpus's §5.1 already noted, the GDPR
  data-portability answer, and it is currently unimplemented (`grep` found zero files matching
  "backup," "export," or "recovery code" in the whole corpus and, separately, in `src/`).
  **Concretely: an "Export encrypted backup" action that serializes the vault to a single
  passphrase-encrypted file (a standard, versioned container format — key-derivation parameters,
  ciphertext, integrity tag) and hands it to the browser's native download/share affordance,
  and a matching "Import backup" that decrypts and merges it back into IndexedDB, is deliverable
  on every target platform including iOS Safari, using only APIs already in universal use
  (Blob, `<a download>`, `<input type="file">`), and needs no File System Access API and no OPFS.**

---

## 5. Key loss — the design space, evidence-based

The app derives a vault key from a passphrase with **no recovery path** (confirmed by the
corpus's `grep`: zero hits for "recovery," "escrow," "key share" anywhere in `src/` or the
23,000+ line corpus). This section surveys what the field actually does, per the SOUPS/S&P
literature the corpus flagged as unindexed by arXiv, and what deployed E2EE products do in
practice.

### 5.1 How often people actually lose access — real numbers

- **[paper]** Höltervennhoff et al., "A Mixed-Methods Study on User Experiences and Challenges of
  Recovery Codes for an End-to-End Encrypted Service," **USENIX Security 2024**
  (`usenix.org/conference/usenixsecurity24/presentation/h%C3%B6ltervennhoff`, accessed
  2026-08-28). Survey of **281 users** of Tutanota (E2EE email) plus qualitative analysis of
  **197 Reddit support threads**. Key numbers:
  - Only **14.8%** of users stored their recovery code in **more than one location** — the large
    majority have exactly one copy or none, i.e., a single point of failure on top of a single
    point of failure.
  - **~12%** of users incorrectly believed the service provider (Tutanota) could still help them
    regain access if the recovery code were lost — a **false mental model of E2EE guarantees**
    that directly predicts under-saving of the recovery code.
  - Reddit support threads document real cases of users who lost password, second factor, and
    recovery code simultaneously, at which point the paper is explicit that **no recovery is
    possible by design** — this is the E2EE guarantee working exactly as intended, and exactly as
    catastrophic for the user.
  - **REPEATABILITY / base-rate note:** the paper does not report a clean population-level
    "X% of all users eventually lose access" statistic — it is a survey of active/surviving users
    plus a qualitative sample of people who already hit the failure, so it cannot be read as an
    incidence rate. **No published population-level key-loss incidence rate was found.**
- **[paper]** Schechter, Egelman & Reeder, "It's Not What You Know, but Who You Know: A Social
  Approach to Last-Resort Authentication" (**CHI 2009**; foundational, pre-dates SOUPS/S&P
  framing but is the paper every later social-recovery design cites) — proposed the trustee/
  threshold model (a minimum number of designated contacts must each vouch before recovery
  succeeds) that Apple's Recovery Contact and Bitwarden's discussed Shamir-based emergency access
  both descend from. Cited via multiple downstream SOUPS papers; primary text not independently
  re-fetched this pass — **UNVERIFIED beyond citation chain**, flagged rather than asserted as
  read.
- **[independent]** Meta/WhatsApp's key-recovery infrastructure paper, Connell et al., "Secret
  Key Recovery in a Global-Scale End-to-End Encryption System," **USENIX OSDI 2024**
  (`usenix.org/conference/osdi24/presentation/connell`, accessed 2026-08-28) — describes SVR3, an
  Oblivious-Pseudo-Random-Function-based, hardware-enclave-backed PIN recovery service operated
  by Meta for WhatsApp backups, splitting trust across three enclave vendors so that no single
  operator (including Meta) can brute-force the PIN. This is a **server-assisted** recovery design
  and is instructive precisely because it is the opposite of the no-egress commitment this
  product has made — it is not directly adoptable, but its threat model (recovery must not create
  a low-entropy PIN-guessing oracle) is directly relevant to any weaker-than-passphrase local
  recovery code this product might add.

### 5.2 What deployed products actually do — kept as contradicting evidence, not collapsed to one answer

| Product | Mechanism | Recoverable if primary secret lost? |
|---|---|---|
| **Signal** | Secure Value Recovery (SVR): PIN-derived key wraps a master key escrowed in SGX enclaves on Signal's servers; guess count is hardware-rate-limited via SGX+Raft. **[vendor]** (`signal.org/blog/improving-registration-lock/`, Signal Wiki, accessed 2026-08-28) | Yes, via low-entropy PIN, but **only because it is server-assisted** — directly incompatible with no-egress. |
| **1Password** | Master password **+** a separately-generated, high-entropy **Secret Key** printed in an Emergency Kit; both required to decrypt. Recently added account-recovery codes as an additional path. **[vendor]** (1Password Support, AlternativeTo news summary, accessed 2026-08-28) | Only if the user separately preserved the Emergency Kit/Secret Key/recovery code outside the product — same "did the user actually save the second artifact" problem Höltervennhoff documents. |
| **Bitwarden** | Emergency Access (a designated contact can request access after a waiting period the owner can reject) shipped; **community has repeatedly proposed Shamir Secret Sharing for master-password recovery, not shipped** as of this pass. **[vendor]/[anecdotal]** (Bitwarden Community Forum threads, accessed 2026-08-28) | No native forgot-password recovery; Emergency Access is a *different* problem (disclosure to a survivor/delegate), not self-recovery. |
| **Apple Advanced Data Protection (iCloud)** | Recovery Contact (a trusted person's device can issue you a recovery code) **or** a 28-character Recovery Key, chosen by the user; Apple explicitly cannot help if both are unavailable. **[vendor]** (Apple Support `109345`, accessed 2026-08-28): *"If you can't provide your recovery key, you'll be locked out of your account permanently."* | Only via a mechanism the user must proactively set up; otherwise explicitly, permanently, no. |
| **Standard Notes** | None. **[vendor]** (Standard Notes Help, accessed 2026-08-28): *"password resets are simply not possible."* Sole path is delete-and-restart with no data. | No. |
| **Obsidian Sync** | None for the remote encrypted vault; **local** copies on already-paired devices remain readable (the local-first property saves you here) but no new device can join and the old encrypted remote copy is dead. **[vendor]** (Obsidian Help, accessed 2026-08-28) | Partially — only because sync is local-first, not because of any recovery mechanism. **This is the single most relevant precedent for this product's architecture** (§6). |

**Pattern across all seven products surveyed:** every product that ever recovers a lost key does
so by escrowing trust in *something else* — a server-held enclave secret (Signal), a
separately-printed artifact the user must independently safeguard (1Password, Apple), or a
designated human (Apple, Bitwarden's proposal). **There is no example of a zero-server,
zero-additional-artifact, fully self-contained recovery mechanism in deployed use.** The ones with
genuinely no recovery path (Standard Notes) say so as an explicit, marketed trade-off, not an
oversight.

### 5.3 Passkeys + the WebAuthn PRF extension — the modern candidate, support matrix checked carefully

The PRF extension lets a passkey deterministically derive a symmetric secret (rather than only
authenticate), which is the mechanism several 2024–2026 products use to let a passkey — instead of
a passphrase — be the vault key source, with the passkey's own platform sync (iCloud Keychain,
Google Password Manager) providing key portability without the app ever touching a server.

- **[independent]** Corbado, "Passkeys & WebAuthn PRF for End-to-End Encryption" (accessed
  2026-08-28, article dated ~March 2026) plus corroborating language surfaced independently in a
  separate search pass: **platform-authenticator PRF is supported on Safari 18+ (macOS and
  iOS/iPadOS) only when the passkey is in iCloud Keychain** — Apple's WebAuthn implementation
  **does not pass PRF extension data to or from an external/roaming authenticator** (e.g., a
  YubiKey) on iOS/iPadOS, so hardware-key-sourced PRF is unavailable on Apple's mobile platforms
  regardless of Safari version. Chrome Android has the most complete story: **all passkeys stored
  in Google Password Manager support PRF by default**, across Chrome, Edge, and Samsung Internet.
  Firefox has PRF on desktop (macOS since ~139) but **not yet on Firefox for Android**.
  **Specific version numbers in the Corbado source (e.g., "Chrome 147," "Safari 18.4 fixed a
  CDA data-loss bug") come from a single vendor blog summarized by an automated fetch and should
  be treated as [independent]/UNVERIFIED at the point-version level — the qualitative shape
  (Apple: iCloud-Keychain-only, no external authenticators; Android: broadest support; Firefox
  Android: none) was corroborated by a second, independent search and is held with higher
  confidence than the exact version numbers.**
- **Net assessment: PRF is real, shipping, and the right direction, but not yet a safe sole key
  source for a cross-platform product that must work on iOS Safari.** It is viable *today* as an
  **additional, optional** unlock path layered over the passphrase (a passkey-derived convenience
  unlock, with the passphrase remaining the recovery-of-last-resort and the thing that must be
  written down), not as a replacement, because: (a) it depends on the user's platform keychain
  sync already working, which is exactly the kind of assumption that fails silently for the
  non-technical users most likely to also lose a passphrase; (b) losing the device *and* not
  having keychain sync configured (e.g., iCloud Keychain declined) reproduces the exact
  unrecoverable state this document is trying to avoid, just with an extra step; (c) it does
  **not** by itself solve social/threshold recovery — it is a different key source, not a backup
  for that key source.

### 5.4 OS keychain integration

- The **Web Credential Management API** and OS keychain integration for web apps (as opposed to
  native apps) is limited to password/passkey credential storage, not general-purpose secret
  storage for an arbitrary derived vault key. There is no cross-browser API that lets a PWA store
  an arbitrary symmetric key directly in the OS keychain the way a native app can (Keychain
  Services on iOS/macOS, Keystore on Android) — the closest analog available to a PWA is exactly
  the passkey/PRF path in §5.3, which routes the "OS keychain" benefit through WebAuthn rather
  than a direct keychain API. **No direct browser-exposed OS-keychain-for-arbitrary-secrets API
  was found for PWAs; treat as absent, not merely unresearched.**

### 5.5 Recommended recovery architecture for this product

Given (a) the no-egress commitment rules out server-escrow (Signal's SVR3 model) outright, (b)
the survey above shows every recoverable deployed product relies on a second artifact or a
trusted human, and (c) Höltervennhoff shows users reliably under-save a single recovery artifact:

1. **Passphrase remains the primary key source** (already implemented, already gated at a
   reasonable entropy floor per `src/security/passphrase.ts`). No change.
2. **Add a recovery code at vault creation, generated locally, shown once, and the UI must force
   an explicit "I have saved this elsewhere" acknowledgment before proceeding** — this is a
   direct, evidence-based response to the 14.8%-multi-location-save finding: don't just display
   the code, make the single-save failure mode harder to fall into by prompting for *where* it
   was saved (print / password manager / write down) rather than a bare checkbox, since a bare
   checkbox is what the 12%-false-belief and single-copy-save users already click through today
   in the products studied.
3. **Do not implement social/threshold (Shamir) recovery in v1.** It is the theoretically correct
   answer for a zero-server product (split the key among contacts the user already trusts, no
   server needed) but Bitwarden's multi-year, still-unshipped community discussion of exactly
   this feature is itself evidence of real implementation and UX difficulty (revocation, contact
   churn, threshold choice, what happens when a contact loses their share). Flag as a **v2
   candidate**, not a v1 requirement — shipping a half-implemented trust-splitting scheme is worse
   than shipping none.
4. **Offer the encrypted export file (§4) explicitly as the backup-of-last-resort, independent of
   passphrase memory** — if the user forgets the passphrase but retains an export made under a
   *remembered* passphrase, they have not lost anything (the export is symmetric with the live
   vault, not an escape hatch from forgetting the key itself, but it does solve the storage-
   eviction and device-loss cases, which are the more probable failure mode than pure passphrase
   amnesia given the passphrase strength meter already in place).
5. **Offer passkey/PRF as an optional convenience unlock, never as the sole key source**, per
   §5.3 — and explicitly do **not** wire it to biometrics as a compelled-access bypass, consistent
   with the corpus's existing privacy-persona finding that biometric unlock regresses legal
   defensibility.
6. **State plainly, in-product, at vault creation, what is genuinely unrecoverable** (§7) —
   Standard Notes' explicit, marketed honesty about this is the right posture, not a liability.

---

## 6. Local-first architecture and multi-device without a server

- **[paper]** Kleppmann, Wiggins, van Hardenberg, McGranaghan, "Local-First Software: You Own
  Your Data, in Spite of the Cloud," Onward! 2019 (`inkandswitch.com/essay/local-first/`,
  accessed 2026-08-28) — the founding essay of the term. Its seven ideals (no spinners, work
  offline, multi-device, collaboration, availability, security/privacy by construction, ownership)
  map closely onto this product's own stated principles, and its central proposed mechanism for
  multi-device sync **without a server** is CRDTs (Conflict-free Replicated Data Types), which
  merge concurrent edits deterministically without a central arbiter.
- **[inference] Fit for this product is limited, not absent.** This product's data model is
  effectively **append-only, single-writer-at-a-time measurement events** (a new capture, a new
  derived metric) rather than the concurrently-edited documents CRDTs were designed for
  (Kleppmann's own follow-on work, Automerge, targets JSON documents with rich concurrent
  editing). An append-only log of timestamped, content-addressed capture records has a much
  simpler multi-device merge rule than general CRDTs need: **union of records by content hash,
  ordered by capture timestamp, with the registration/statistics layer already required (per the
  corpus's established findings) to be robust to gaps and re-ordering anyway.** Full CRDT
  machinery (vector clocks, tombstones, causal broadcast) would be import weight and complexity
  spent on a conflict shape (concurrent edits to the *same* record) this product's write pattern
  does not produce. **Recommendation: borrow local-first's transport-agnostic-sync idea (sync via
  the same encrypted export file, moved by any channel — AirDrop, a cable, a user's own cloud
  drive — never a product-run server) without adopting a general CRDT library as a dependency.**
- This is also the precedent Obsidian Sync's failure mode (§5.2) illustrates in the wild: because
  each device holds a full local-first copy, losing the *sync* key does not lose the *device's*
  data — only the ability to add new devices to that data. The same property falls out for free
  if this product's multi-device story (if it ever has one) is "export from device A, import on
  device B," which is also exactly the zero-egress-compatible backup mechanism recommended in §4.

---

## 7. What the user must accept as unrecoverable

Stated explicitly, per the rules of this document, rather than left implicit:

1. **If the passphrase is lost, the recovery code (§5.5.2) is lost, and no encrypted export made
   under a different, remembered passphrase exists, the multi-year measurement history is
   permanently and by-design unrecoverable.** This is not a bug to fix later; it is the direct,
   necessary consequence of true zero-knowledge, zero-egress encryption, and it is what every
   comparable product in §5.2 that offers this guarantee also accepts.
2. **On iOS Safari, if the app is used only in-browser (never installed to the Home Screen) and
   the user does not open it for seven days, the vault is expected to be deleted by Safari itself
   — before any passphrase is ever forgotten.** This is not a hypothetical edge case; it is
   documented, current WebKit behavior with an on-the-record engineer confirmation of the
   installed-app exemption and an unresolved bug report questioning whether `persist()` alone
   is sufficient without installation. **Home Screen installation must be a hard onboarding
   gate, not an optional tip**, until and unless WebKit closes bug 209563 with a stronger
   guarantee.
3. **Even installed, best-effort-mode storage on every platform surveyed can be evicted under
   genuine device storage pressure**, and no browser guarantees otherwise short of a
   user-explicit, heuristic-gated `persist()` grant that the user never sees or confirms. A
   device that is nearly full for other reasons (photos, apps, OS updates) can silently take this
   product's data with it.
4. **No amount of client-side engineering makes multi-device use free.** Without a server
   (ruled out by the no-egress commitment) and without adopting a general sync protocol, moving
   history to a second device is a manual export/import step the user must remember to perform;
   there is no ambient, automatic multi-device continuity available to a true zero-egress design.

---

## Sources (all accessed 2026-08-28 unless noted)

- WebKit, "Full Third-Party Cookie Blocking and More" — https://webkit.org/blog/10218/
- WebKit, "Updates to Storage Policy" — https://webkit.org/blog/14403/
- WebKit bug 209563, "Support longterm persistent storage" — https://bugs.webkit.org/show_bug.cgi?id=209563
- Apple Developer Forums thread 710157, "Safari iOS PWA Data Persistence Beyond 7 Days" — https://developer.apple.com/forums/thread/710157
- MDN, "Storage quotas and eviction criteria" — https://developer.mozilla.org/en-US/docs/Web/API/Storage_API/Storage_quotas_and_eviction_criteria
- MDN, "StorageManager: persist() method" — https://developer.mozilla.org/en-US/docs/Web/API/StorageManager/persist
- web.dev, "Persistent storage" — https://web.dev/articles/persistent-storage
- Chromium, "Site Engagement" design doc — https://www.chromium.org/developers/design-documents/site-engagement/
- Chrome for Developers, "Not all storage is created equal: introducing Storage Buckets" — https://developer.chrome.com/docs/web-platform/storage-buckets
- MDN, "File System API" / OPFS — https://developer.mozilla.org/en-US/docs/Web/API/File_System_API
- Höltervennhoff et al., USENIX Security 2024 — https://www.usenix.org/conference/usenixsecurity24/presentation/h%C3%B6ltervennhoff
- Connell et al., "Secret Key Recovery in a Global-Scale End-to-End Encryption System," USENIX OSDI 2024 — https://www.usenix.org/conference/osdi24/presentation/connell
- Schechter, Egelman & Reeder, CHI 2009, social/threshold last-resort authentication (cited via downstream literature; not independently re-fetched this pass)
- Signal, "Improving Registration Lock with Secure Value Recovery" — https://signal.org/blog/improving-registration-lock/
- Apple Support 109345, "Set up a recovery key for your Apple Account" — https://support.apple.com/en-us/109345
- Standard Notes Help, "I've forgotten my password. What should I do?" — https://standardnotes.com/help/6/i-ve-forgotten-my-password-what-should-i-do
- Obsidian Help, "Security and privacy" (Sync) — https://obsidianmd-obsidian-help.mintlify.app/sync/security
- Bitwarden Community Forum, "Enhancing emergency access with Shamir Secret Sharing" — https://community.bitwarden.com/t/enhancing-emergency-access-with-shamir-secret-sharing/17134
- Corbado, "Passkeys & WebAuthn PRF for End-to-End Encryption" — https://www.corbado.com/blog/passkeys-prf-webauthn
- Kleppmann, Wiggins, van Hardenberg, McGranaghan, "Local-First Software," Onward! 2019 — https://www.inkandswitch.com/essay/local-first/
- Repo evidence: `src/storage/idb.ts`, `src/security/passphrase.ts` (read directly this pass, confirm no `persist()` call and no recovery-code mechanism exist in the current implementation)
