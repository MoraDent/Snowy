# Snowy Agenda V2 — Daily Refinement review

Date: 2026-11-20, Africa/Cairo. This review builds on the [previous daily slice](../daily-review.md) and [M2.2 training scheduling contract](../../m2-2/ui-contract.md). Daily Refinement remains pending review. Weekly V2 remains gated on the daily review.

## Daily interaction

- Wide timeline cards use a common pixels-per-minute scale. Start and end share the hour grid. A 09:40 booking of 45 minutes starts 40 minutes past the 09:00 tick and ends at 10:25. Overlapping entries occupy separate lanes for the same doctor, with horizontal scrolling if needed. Cancelled entries retain their times in a muted, explicitly labelled style. Grid gaps are informational. The visible axis follows the loaded range with surrounding hours. A booking extending past midnight is clipped to its calendar day on the grid and its label and details retain the true next-day end.
- The wide view also offers a list, so very short events can keep their true visual height while full-size list controls remain available for touch and keyboard use. Appointment selection, hover, keyboard focus and cancellation status have distinct presentation.
- At narrower widths the date and current view stay visible and branch and doctor controls sit behind Filters. The selected scope is summarized when collapsed. A branch remains explicitly required before agenda data can load.
- Selecting a booking opens an in-route bottom sheet on narrower layouts. It opens a side panel when the panel fits without removing the wide timeline. Both surfaces rebuild from the current authorized appointment and reuse the M2.2 audit, cancel and reschedule handlers. Closing details leaves the agenda route in place. Branch/filter changes, lost authorization and unknown outcomes hide protected details.
- `agenda_strings.dart` contains the refined day view's English and Arabic copy. Date and time ranges keep a fixed reading order. Patient reference presentation adds bidirectional isolation around the existing identifier. The appointment identifiers, doctor names, business messages, dialog validation and authorization behavior retain their source values.

## Files

- `lib/features/scheduling/daily_agenda.dart` lays out the minute-proportional grid, overlap lanes and compact appointment list.
- `lib/features/scheduling/agenda_toolbar.dart` and `agenda_strings.dart` contain the adaptive filters and bilingual copy.
- `lib/features/scheduling/scheduling_screen.dart` presents the selected appointment in a sheet or pane and reuses the existing M2.2 actions.
- `test/agenda_v2_test.dart` checks minute geometry, adjacent and overlapping blocks, selection across width changes, keyboard activation and authorization clearing. `test/m22_ui_test.dart` opens the compact filters where required. `test/ui_foundation_test.dart` verifies the bilingual reference with its directionality isolation.

No Cubit, repository, schema, migration, dependency or booking rule changed. The existing weekly cards remain available. This review does not introduce availability, editing or booking from open grid space.

## Preview

These are Flutter widget renders with the existing synthetic preview fixture, separate from the training tablet.

- [Desktop timeline](daily-desktop-ar.png)
- [Desktop selection and side panel](daily-desktop-details.png)
- [Desktop English dark](daily-desktop-en-dark.png)
- [Mobile compact toolbar and list](daily-mobile-ar-dark.png)
- [Mobile bottom sheet](daily-mobile-details.png)


## Verification

| Check | Result |
| --- | --- |
| Dart format and local static analysis | Authored files formatted. Final `flutter analyze --no-pub` found no issues. |
| Full suite | **242 passed** using `flutter test --no-pub --reporter expanded`. After a test-only const correction, the final focused Agenda V2 run passed **5 tests**. |
| Synthetic Flutter preview | **1 passed**, generating five Desktop and Mobile screenshots. |
| Offline Android build | Gradle `--offline :app:assembleDebug -Ptarget-platform=android-arm` succeeded. Package `com.example.snowy_clinic.training`, minimum SDK 24, `armeabi-v7a` only. Verified debug signing certificate matches the M2.2 baseline. |
| Physical device | ADB listed no Android device at either check. No installation, tablet data access or physical performance/accessibility test. No live Dart Tooling Daemon session was available for hot reload. |
| Git and historical artifacts | Whitespace check passed. No staged paths, commit or push. The prior Daily V2 and M2.2 physical APK hashes still match their reports. |

APK: `build/app/outputs/flutter-apk/snowy-agenda-daily-refinement-armeabi-v7a-debug.apk` (83,420,822 bytes). SHA-256 `fda4b8f9ee53767a2e8400f8f818c2de196a5ca342f29091cd07e06a5d0525eb`.

