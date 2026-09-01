# Axis product plan

This document keeps the active implementation direction in one place. The
shipping product is a native SwiftUI iOS app; the archived React app is not an
active delivery target.

## 1. Product priorities

1. Preserve a sensitive, trustworthy personal record.
2. Help people make the next relevant check-in easy to understand.
3. Prefer an honest unavailable state to a made-up measurement.
4. Keep capture, analysis, storage, export, and deletion local and explain the
   one explicit provider boundary for Face comparison.

The app has four equal destinations: Today, Body, Face, and You. There is no
global scan action: capture belongs in the Body or Face destination that gives
the action its meaning.

## 2. Today page

### Role

Today is the person's orientation layer after sign-in. It answers: what changed,
what needs attention, and where should I go next? It is not a scan launcher,
measurement lab, or generic feed.

### Page hierarchy

1. **Header:** personal, date-aware greeting and a concise account/status cue.
2. **Needs attention:** the highest-relevance in-app reminder, such as a due
   Body capture, Face check-in, incomplete comparison, or protected-data action.
3. **Progress overview:** compact Body and Face cards showing the latest usable
   state, not a dense dashboard of every metric.
4. **Recent changes:** a small, explainable view of the latest comparable record
   or an honest empty/unavailable state.
5. **Upcoming and record health:** cadence guidance, gaps, and the next
   best contextual route.

### Ranking rules

- Prioritise a blocked or time-sensitive action over an informational summary.
- Prefer one clear recommendation over several competing CTAs.
- Never mark a scan overdue without a cadence rule and transparent reason.
- Do not call one comparison a trend. A missing record is a gap, not zero.
- Body and Face can each be absent; the surviving module must still make Today
  useful rather than showing a generic empty dashboard.

### Navigation

Today cards push into the relevant Body, Face, or You screen. New scan actions
only appear after entering Body or Face. Primary Today taps always describe their
destination in accessible labels.

### States and acceptance criteria

- No data: explain the role of Body and Face and provide contextual routes.
- Partial data: show the module that exists and the next gentle setup action for
  the other one.
- Nothing due: celebrate a healthy record without inventing urgency.
- Loading/failure: keep navigation available and name the unavailable data.
- Refresh on app activation and date change so reminder copy is not stale.

The first implementation uses a read model derived from local account-scoped
stores. It does not schedule system notifications. Notifications require a
separate consent, scheduling, cancellation, and testing plan.

## 3. Design system and Liquid Glass

Use solid, high-legibility surfaces for scans, charts, export, deletion, privacy
copy, and any state that affects interpretation. Use Liquid Glass sparingly for
tab/navigation surfaces, transient controls, and lightweight overlays. The tab
bar must adapt to light and dark destination backgrounds rather than retain a
dark treatment on a light screen.

Shared components must preserve contrast, reduced-transparency behaviour, Dynamic
Type, VoiceOver labels, and obvious pressed/selected states. The mobile layout is
the baseline; larger or landscape windows gain breathing room rather than a
desktop dashboard full of stretched controls.

## 4. Body roadmap

Body is a capture-quality and visual-history product first. The current foundation
includes guided capture, account-scoped protected storage, dashboards/history,
candidate analysis evidence, export, and deletion. Clearly labelled approximate
wellness estimates may use height plus front/side silhouettes; exact,
tape-equivalent, validated, and longitudinal-change claims remain gated by the protocol in
[`docs/BODY-VALIDATION-PROTOCOL.md`](docs/BODY-VALIDATION-PROTOCOL.md).

The next work is capture hardening, candidate-metric research, preregistration,
blinded repeatability/agreement studies, and metric-by-metric release decisions.
No feature may imply diagnosis, body composition, exact scale, or validated change
without passing those gates. The detailed delivery contract is in
[`docs/BODY-SCAN-PLAN.md`](docs/BODY-SCAN-PLAN.md).

## 5. Storage, account, and provider architecture

Firebase provides Apple/Google identity and session restoration only. A stable
Firebase UID selects the local iOS account partition; it is never replaced by an
email address. Account files use complete Data Protection. Per-account,
per-provider model keys live in `ThisDeviceOnly` Keychain items. Signing out
closes the active partition while retaining it for the same valid account.

Account deletion requires fresh authentication, deletes the remote identity, then
deletes only the current account's local data, keys, budgets, and diagnostics;
blocked local cleanup is visible and retried. Axis has no separate app
passphrase, biometric prompt, or passcode gate; device access controls and
complete Data Protection are the local security boundary.

Face comparison is an explicit, chosen-provider request: only its reference and
current image go to Gemini, OpenAI, or Anthropic over TLS using the user's key.
Body scanning makes no network calls. There is no cloud synchronization, and
exports are plaintext outside Axis's protection boundary.

## 6. Delivery sequence

1. Keep the generated Xcode project and tests healthy with `make verify`.
2. Complete Today read-model, empty/partial states, refresh behavior, and
   accessibility coverage.
3. Harden Body capture and record recovery before releasing any additional
   analysis claim.
4. Execute the Body validation plan before enabling exact, validated, or numeric
   change language; approximate wellness estimates must stay labelled as such.
5. Design system notifications separately from in-app reminders.
6. Reassess cloud sync only with an explicit encrypted-storage, migration,
   account-recovery, and deletion design.

## 7. Non-negotiable release checks

- Run `make verify` and focused tests for changed privacy/auth/capture paths.
- Exercise sign-in, session restoration, sign-out, account deletion,
  capture, export, and provider comparison on a physical device.
- Test shared UI on light and dark destinations, Dynamic Type, and VoiceOver.
- Confirm all user-visible data/measurement claims match the validation status.
- Update [`SECURITY.md`](SECURITY.md) and
  [`docs/THREAT_MODEL.md`](docs/THREAT_MODEL.md) when a data flow changes.
