# Security

Axis stores intimate photographs and long-running measurements. Security and
privacy claims must therefore describe the implementation exactly.

## Reporting a vulnerability

Open a private security advisory in the repository under **Security →
Advisories → Report a vulnerability**. Do not open a public issue for an
exploitable problem. Include reproduction steps, observed behavior, expected
behavior, and a local proof of concept when possible. There is no bug bounty.

## Current security model

- **Identity:** Firebase Authentication handles Apple and Google sign-in. Axis
  never handles a password or passphrase.
- **Account isolation:** every Firebase UID has a separate local data partition.
  The app opens no scan store until authentication has restored a user.
- **Sign-out:** closes the active partition but retains it for that account's
  next valid session.
- **Account deletion:** requires fresh provider authentication. The remote
  identity is deleted before Axis erases only that UID's local history. Bounded
  retries cover a temporarily open IndexedDB handle.
- **Web storage:** IndexedDB records are not application-level encrypted. They
  rely on the browser, operating system, and device access controls.
- **iOS storage:** account files use complete file protection, making them
  unavailable while the device is locked. Body capture files are excluded from
  backups by the capture store.
- **Network:** the web egress guard wraps `fetch`, XHR, WebSocket, EventSource,
  and `sendBeacon`. Configured builds allow Firebase Authentication API/redirect
  origins and the Gemini model endpoint; other cross-origin destinations are
  rejected. The CSP and production bundle checks enforce the same boundary.
- **Web injection controls:** production uses a strict CSP and Trusted Types;
  lint rules forbid unsafe DOM sinks and direct network primitives elsewhere.
- **Images and exports:** browser image ingestion re-encodes images to remove
  EXIF/GPS metadata, and CSV export neutralizes spreadsheet formulas.
- **Backups:** a backup contains scans and photographs in plaintext. The UI
  states this; users must protect exported files themselves.

The main implementations are in `src/auth/`, `src/storage/accountStore.ts`,
`src/security/egress.ts`, `src/security/trustedTypes.ts`,
`ios/Axis/Vault/AccountStore.swift`, and `ios/Axis/Body/BodyScanStore.swift`.

## In scope

- Accessing one signed-in account's local data through another account
- Opening scan data before authentication restoration completes
- Deleting or exposing the wrong account partition during sign-out or deletion
- Authentication/session-restoration bypasses and deletion reauthentication
  flaws
- Unapproved data egress or a bypass of the CSP/Trusted Types boundary
- XSS, unsafe DOM sinks, malicious imports, and CSV formula injection
- Incorrect iOS file-protection or backup-exclusion behavior
- Supply-chain problems in dependencies or CI

## Out of scope or outside the guarantee

- An attacker controlling an unlocked device, browser profile, operating system,
  or extension with host permissions
- Recovery of plaintext IndexedDB through access already granted by the browser
  or operating system; web data is not application-level encrypted
- Denial of service against local browser storage
- Headers omitted by a deployment that ignores the checked-in hosting config
- Provider outages or security properties of Apple, Google, Firebase, or Gemini
  outside Axis's integration

See [`docs/THREAT_MODEL.md`](docs/THREAT_MODEL.md) for trust boundaries and
residual risks.
