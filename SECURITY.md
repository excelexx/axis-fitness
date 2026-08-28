# Security

Axis stores daily photographs of someone's body and a long record of
measurements taken from them. That is the most sensitive category of data a
consumer app handles, so the security posture is part of the product rather than
a layer on top of it.

## Reporting a vulnerability

Open a private security advisory on the repository
(**Security → Advisories → Report a vulnerability**). Please do not open a
public issue for anything exploitable.

Include what you did, what happened, and what you expected. A proof of concept
against a local build is ideal. There is no bug bounty.

Expect an acknowledgement within a week. Fixes for anything that exposes stored
data land before anything else.

## Scope

In scope:

- Recovering plaintext measurements or photographs without the passphrase
- Bypassing the unlock throttle, the auto-lock, or the vault's AAD binding
- Getting data off the device — any path that defeats the egress guard or the CSP
- Script execution in the page (XSS, Trusted Types bypass, sink injection)
- CSV or export payloads that execute in a spreadsheet or shell
- Supply-chain issues in the dependency tree or the CI workflows

Out of scope:

- Anything requiring an already-unlocked device in the attacker's hands
- Brute-forcing a weak passphrase the user chose (see the strength policy)
- Denial of service against the user's own browser storage
- Missing headers on a deployment that ignores the shipped `_headers` file

## Controls, in short

| Control                                                                             | Where                                             |
| ----------------------------------------------------------------------------------- | ------------------------------------------------- |
| PBKDF2-HMAC-SHA-256, 600 000 iterations, non-extractable AES-256-GCM key            | `src/security/crypto.ts`                          |
| Per-record fresh IV, AAD bound to collection and id                                 | `src/storage/vault.ts`                            |
| Escalating unlock throttle, persisted                                               | `src/storage/vault.ts`                            |
| Idle auto-lock, lock on hide, key dropped on lock                                   | `src/state/useAutoLock.ts`, `src/state/store.tsx` |
| Egress guard over fetch/XHR/WebSocket/EventSource/sendBeacon                        | `src/security/egress.ts`                          |
| Build-time proof the bundle names no other origin                                   | `tools/check-no-egress.mjs`                       |
| CSP `default-src 'none'` + Trusted Types, one definition, three outputs             | `tools/csp.ts`                                    |
| Runtime validation of everything decrypted or imported                              | `src/domain/schema.ts`                            |
| EXIF and GPS stripped by canvas re-encode                                           | `src/media/image.ts`                              |
| CSV formula-injection neutralisation                                                | `src/domain/csv.ts`                               |
| Lint bans eval, innerHTML, dangerouslySetInnerHTML, network primitives, Math.random | `eslint.config.js`                                |
| SHA-pinned actions, least-privilege workflows, CodeQL, npm audit                    | `.github/workflows/`                              |

### A note on CodeQL

The CodeQL workflow analyses every push and pull request, and weekly on a
schedule. Uploading its results needs code scanning enabled on the repository —
free on public repositories, part of GitHub Advanced Security on private ones.
While this repository is private without GHAS, the analysis runs and the upload
step fails. That is deliberate: a security job that reports success while
recording nothing is worse than one that says it could not finish.

## Cryptographic details

- **KDF**: PBKDF2-HMAC-SHA-256, 600 000 iterations, 16-byte CSPRNG salt.
  Argon2id would resist GPU cracking better, but needs WebAssembly that the CSP
  would have to permit; 600 000 is the OWASP 2023 figure for PBKDF2-SHA-256.
- **Cipher**: AES-256-GCM, 96-bit IV from `crypto.getRandomValues` per seal,
  128-bit tag. An IV is never reused under a key — GCM leaks the key stream if
  one is.
- **Key handling**: derived with `extractable: false`, held only in memory,
  dropped on lock. JavaScript cannot guarantee the engine has not copied buffers
  it no longer references; that residual is in the threat model.
- **Verifier**: unlocking decrypts a known constant. A wrong passphrase fails the
  GCM tag check, so there is no separate comparison to get wrong.
- **Passphrase policy**: minimum 10 characters, an embedded blocklist, and a
  structural entropy estimate. Scores below "fair" are refused at setup.

## What this does not protect against

Written out in full in [`docs/THREAT_MODEL.md`](docs/THREAT_MODEL.md). The short
list: an attacker who controls the browser or the device while the vault is
unlocked, a malicious extension with host access, and a passphrase the user
chose badly or wrote down. There is no key escrow and no recovery — a forgotten
passphrase means the record is gone, which is stated plainly at setup.
