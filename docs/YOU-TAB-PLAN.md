# Axis You tab implementation plan

Status: implemented and simulator-validated on 2026-08-29

The shipped first pass includes the You overview, profile/focus editors,
account-scoped preference persistence, real per-tracker Face cadence editing,
a clearly labeled Body cadence preference boundary, unit preferences, model-key
settings, account-wide storage reporting, Face backup/restore, and account
controls. Reminder preferences and connected services remain omitted until those
capabilities exist, following the unavailable-capability rule below. The native
project now includes an `AxisTests` target for Body-roadmap persistence and
analysis coverage; broader You-tab persistence scenarios remain future work.

Scope: redesign the native iOS `You` tab as the place where a person teaches Axis about themselves and controls how Axis works for them. This work must not alter the Body tab or its data flow.

## 1. Product role

Each primary tab should answer a different question:

- **Today:** What needs my attention now?
- **Body / Face:** What is changing?
- **You:** How is Axis configured for me?

The You tab is a personal control center, not another dashboard. It should contain stable profile information, intentions, routine configuration, personalization, data controls, and account settings.

Do not add due actions, trend cards, scores, recent evidence, progress narratives, streaks, or recommendations to this tab. Those belong to Today or the relevant module.

## 2. Information architecture

### You root

Present one calm, scrollable overview with these sections:

1. Profile header
2. Your focus
3. Your routine
4. Personalization
5. Data & connections

Put general application settings behind a gear button in the navigation header. Avoid exposing every setting as a full card on the root screen.

### Profile header

Show:

- display name;
- optional profile image or initials;
- a short profile-completion prompt only when information useful to Axis is missing;
- an `Edit profile` affordance.

Do not show lifetime statistics or membership gamification here.

### Your focus

Show the intentions Axis should prioritize, not their performance:

- one primary focus;
- zero or more secondary focuses;
- an `Edit priorities` action.

Example: `Prioritize skin clarity` with `Build strength and definition` as a secondary focus.

The focus editor should support selecting, reordering, and removing goals. Keep the model module-neutral so future goals are not limited to Body and Face.

### Your routine

Summarize the user's configured commitments:

- Face check-in cadence;
- Body scan cadence;
- reminder state;
- a `Manage routine` action.

This section configures the schedule. It must not say that an activity is due or display the next action; Today owns those states.

### Personalization

Provide navigation rows for:

- analysis preferences;
- units and measurements;
- reminder style;
- optional communication or coaching style when the product supports it.

Only request personal attributes when they materially improve analysis or recommendations. Explain why sensitive information is useful before asking for it, and allow the user to skip optional fields.

### Data & connections

Provide navigation rows for:

- photos and stored data;
- backup, restore, and export;
- connected services, with Apple Health shown only when implemented;
- privacy and data handling.

Do not present an unavailable integration as connected or functional. Future integrations may appear only when clearly labeled as unavailable and there is a deliberate product reason to preview them.

### Settings

Move the existing operational controls from `ProfileView` into a separate Settings screen:

- comparison/model key;
- storage usage;
- backup and restore;
- security controls;
- account/sign-out controls when authentication exists;
- help, privacy, terms, and app information.

Preserve model-key, backup, restore, storage, and erase behavior during visual
reorganization. Authentication is now Apple/Google through Firebase; You owns
sign-out and freshly reauthenticated account deletion, while local scan data
remains partitioned by account.

## 3. Navigation model

Use a `NavigationStack` owned by the You tab. The root remains stable when switching tabs.

Suggested destinations:

```swift
enum YouDestination: Hashable {
    case editProfile
    case editFocus
    case manageRoutine
    case analysisPreferences
    case units
    case reminderPreferences
    case dataAndPrivacy
    case settings
}
```

Use standard navigation rows for secondary screens. Reserve filled primary buttons for a setup step that genuinely needs completion; do not make the root screen a collection of competing calls to action.

## 4. Data model

Introduce a small profile/preferences domain separate from scan records:

```swift
struct AxisProfile: Codable, Equatable {
    var displayName: String
    var primaryFocusID: UUID?
    var secondaryFocusIDs: [UUID]
    var unitSystem: UnitSystem
    var analysisPreferences: AnalysisPreferences
    var routine: AxisRoutine
}

struct AxisFocus: Identifiable, Codable, Equatable {
    let id: UUID
    var title: String
    var module: Module?
    var isArchived: Bool
}

struct AxisRoutine: Codable, Equatable {
    var faceCadence: Cadence?
    var bodyCadence: Cadence?
    var remindersEnabled: Bool
}
```

Final field names should reuse existing domain types where they already exist. Do not couple this work to unfinished Body models. Store Body cadence as a preference boundary until the Body implementation exposes a stable interface.

For the first implementation, persist profile preferences locally using the same
account-scoped store boundary as the rest of the app. Avoid scattering individual
settings across `@AppStorage`; expose them through one store so account scoping
and future migration remain possible.

## 5. Screen states

### New or incomplete profile

- Use helpful defaults.
- Show a restrained completion prompt.
- Allow the user to configure focus and routine independently.
- Never block access to the rest of the app because optional profile fields are missing.

### Configured profile

- Show concise values directly on the root screen.
- Use secondary text such as `Every 7 days` or `Metric` so the overview is useful without opening every destination.

### Unavailable capability

- Omit it by default.
- If it must be visible, explain its state explicitly and do not provide a dead control.

### Persistence failure

- Keep the user's draft on screen.
- Show a short inline error and allow retry.
- Do not report success until the profile store confirms the write.

## 6. Visual direction

- Use the existing Axis typography, spacing, cards, and semantic colors.
- Keep the You tab neutral rather than borrowing Body orange or Face blue as its dominant accent.
- Prefer grouped rows and restrained dividers over a stack of large dashboard cards.
- Use clear section labels: `Your focus`, `Your routine`, `Personalization`, and `Data & connections`.
- Maintain 44-point minimum touch targets and support Dynamic Type without truncating selected values.
- Use SF Symbols consistently for navigation rows, but let labels carry the meaning.

Suggested root hierarchy:

```text
You                                            [gear]

[initials]  Alex
            Edit profile

YOUR FOCUS
Skin clarity                                  >
Build strength and definition

YOUR ROUTINE
Face check-in                         Every 7 days
Body scan                            Every 14 days
Manage routine                                >

PERSONALIZATION
Analysis preferences                          >
Units and measurements                 Metric >
Reminder style                                >

DATA & CONNECTIONS
Photos and stored data                        >
Backup and export                             >
Privacy                                       >
```

## 7. Implementation sequence

### Phase 1 — boundaries and persistence

- Inventory existing Face cadence and settings types that can be reused.
- Add `AxisProfileStore` and versioned local persistence.
- Define default profile, focus, routine, and preference values.
- Add unit tests for load, save, defaults, corrupted data, and migration behavior.

### Phase 2 — root screen

- Replace the current utilities-first `ProfileView` with the You overview.
- Add the profile header, focus summary, routine summary, personalization rows, and data rows.
- Add the gear route to Settings.
- Verify that the You tab preserves navigation state when switching tabs.

### Phase 3 — editors

- Implement Edit Profile.
- Implement Edit Priorities.
- Implement Manage Routine.
- Implement Units and Analysis Preferences.
- Persist edits only through `AxisProfileStore`.

### Phase 4 — existing utilities migration

- Move the current model-key controls into Settings.
- Move backup/restore and storage details into Data & Privacy or Settings.
- Keep destructive erase actions visually separated and confirmation-protected.
- Verify all current utility behavior still works.

### Phase 5 — polish and validation

- Test empty, partially configured, configured, and failure states.
- Test Dynamic Type, VoiceOver labels, contrast, reduced motion, and long names.
- Confirm there are no Today-style due or progress components on You.
- Confirm no Body source files or data contracts were changed.

## 8. Acceptance criteria

- A user can understand their focus, routine, and key preferences without opening Settings.
- The root screen contains no progress score, due card, recommendation, trend, or recent-evidence feed.
- Profile, focus, routine, and unit changes persist across relaunches.
- Optional personal information can be skipped.
- Existing backup, restore, comparison key, storage, sign-out, and account-deletion controls remain reachable and functional.
- Destructive controls require confirmation and are not placed beside routine preferences.
- The screen works with no Body scan implementation and does not modify Body-owned files.
- VoiceOver exposes meaningful labels and values for every editable row.
- The layout remains readable at accessibility text sizes.

## 9. Out of scope

- Today dashboard changes;
- Body capture, analysis, history, or fixture replacement;
- Face progress presentation;
- Apple Health implementation;
- cloud sync;
- additional identity providers beyond Apple and Google;
- subscription management;
- progress badges or social profiles.
