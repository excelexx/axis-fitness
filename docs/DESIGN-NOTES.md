# Design notes

## Fidelity

Axis is a native SwiftUI app built around a calm, personal record rather than a
clinical dashboard. The design system uses clear hierarchy, generous spacing,
soft surfaces, and module-specific accents without presenting Body or Face output
as more certain than the evidence allows. The phone-first layout remains bounded
and readable in wider or landscape environments.

The bottom tab bar has four equal destinations: Today, Body, Face, and You. Its
surface adapts to the screen behind it—light on light content, dark on dark
content—so navigation belongs to the current module rather than fighting it.
Liquid Glass is reserved for transient controls and navigation affordances;
history, measurements, and privacy decisions remain solid and legible.

## Deliberate product decisions

**Today is an orientation surface, not a capture launcher.** It ranks relevant
reminders, recent activity, progress context, and record health. It routes to
Body or Face for a new scan, preserving the context and explanation of that
action.

**Body and Face own capture.** A new Body scan or Face check-in begins inside
that destination. There is no raised global plus action with ambiguous intent.

**Account identity and local data are separate.** Apple and Google through
Firebase establish the account. Photos, measurements, preferences, and history
stay in the account-scoped local store. Face comparison is a separate, explicit
provider request; Body capture makes no network calls.

**Uncertainty is a first-class state.** A low-quality, incomparable, too-soon,
or unvalidated result is shown as such, with a clear recapture or wait action.
Charts do not turn missing records into zeroes, and one comparison is not called
a trend.

**Axis has no separate app lock.** Apple or Google authentication establishes the
account session; device access controls and iOS file protection secure local
data. Axis does not ask for another passphrase, biometric check, or passcode.

## Current boundaries

- System notifications/reminders are not yet a shipping scheduling feature;
  Today can surface in-app due states.
- Body numeric measurements and longitudinal change remain validation-gated.
- There is no cloud sync or automatic recovery; exports are plaintext outside
  Axis's storage protection.
- The first-run tutorial is deferred in favour of direct access to the signed-in
  experience.

## Design rules that must survive future work

1. Never manufacture a measurement, trend, confidence, or diagnosis.
2. Put sensitive-data decisions in plain language beside the action that causes
   them.
3. Keep primary actions contextual, bounded, and reachable with one hand.
4. Make loading, empty, unavailable, and failure states intentional screens—not
   blank spaces or disabled mysteries.
5. Test both light and dark modules so shared navigation and overlays preserve
   contrast.
