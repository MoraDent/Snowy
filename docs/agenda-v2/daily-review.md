# Snowy Agenda V2 — daily slice for review

Date: 2026-11-20, Africa/Cairo. This increment starts from [UI Foundation Phase 1](../ui-foundation/phase-1.md) and the [M2.2 training scheduling contract](../m2-2/ui-contract.md). Agenda V2 remains pending review and acceptance.

## Review the daily flow

Open the training app, choose a clinician or a manager with explicit scheduling grants, choose a branch, then keep the Day view selected. Reception can open the same agenda from restricted identity search after choosing its training context.

- The toolbar places branch, doctor, date and view on one row where space permits. It wraps by content width and keeps the compact date and view controls together when text size and width allow.
- At 720 logical pixels of **agenda content** width, the daily view groups starts by hour into doctor columns. It scrolls horizontally when the columns exceed the available width. The route itself scrolls vertically. Rows show exact starts and durations in the cards. The grid spans the loaded appointment hours with surrounding context, and a card's height does not represent its duration. Empty cells are informational and cannot be used to book.
- At narrower widths the daily list sorts by start time, showing the local patient reference, doctor, time, duration and status. Choosing an item opens its current details in the same route, with the existing audit, cancellation and reschedule controls. Audit history appears with the details. The training and local-coverage notes can be expanded.
- The date, controls, appointment labels and status text support Arabic RTL and English LTR in the new day view. Numeric times and dates retain their LTR reading order. The existing business messages, audit entries, schedule editor and action dialogs still use Arabic.
- Loading, rejection, safe recovery and confirmed-empty states share a feedback panel. An empty state appears after a successful scoped load. Branch/filter changes, revocation and unknown outcomes hide protected details. The new view shows only the existing authorized agenda projection.

## Reused behavior and boundaries

The route delegates agenda reads, filters, permission checks, audit, cancellation, rescheduling and recovery to the current M2.2 Cubit and repositories. The booking entry point, session/context validation, training schedules and exceptions, appointment procedures, and persistence all remain in their existing implementations. Schema and migration code, dependencies and the tablet training store were untouched. No Git staging, commit or push.

The current M2.2 weekly cards are still selectable. The new weekly timeline and any verified availability projection are outside this review. This slice does not measure physical Android accessibility, input latency or performance and has no Windows build.

## Screenshots

Flutter widget renders use local fonts and synthetic fixtures. The fixtures exist in the ignored preview harness and are separate from the app.

- [Wide daily timeline, Arabic light](daily-desktop-ar.png)
- [Wide daily timeline, English dark](daily-desktop-en-dark.png)
- [Compact daily list, Arabic dark](daily-mobile-ar-dark.png)
- [Compact appointment details and actions](daily-mobile-details.png)

## Changed source and tests

- `lib/features/scheduling/agenda_toolbar.dart` and `daily_agenda.dart` contain the responsive presentation.
- `lib/features/scheduling/scheduling_screen.dart` connects the existing state, filters and permitted actions to the daily layout and retains the weekly path.
- `test/agenda_v2_test.dart` covers chronological order, horizontal scroll, content width transitions, opening details, revoked access, and loading versus confirmed-empty results.
- Existing `m22_ui_test.dart` action tests now open the daily details before using their original assertions. `ui_foundation_test.dart` checks the localized reference after switching to English.


## Verification

| Check | Result |
| --- | --- |
| Local Dart format check | Six authored Dart files clean. |
| `flutter analyze --no-pub` | No issues found. |
| `flutter test --no-pub --reporter expanded` | **240 passed** on the final source. Includes the actual SQLite M2.2 selection-to-booking, reschedule, cancellation and restart regression, separate grants, uncertain outcomes and migration coverage. |
| Local preview harness | **1 passed** on the final source, producing four screenshots. |
| Local Gradle `--offline :app:assembleDebug -Ptarget-platform=android-arm` | **Passed**. App package `com.example.snowy_clinic.training`, minimum API 24, only `armeabi-v7a`. Debug certificate matches the physical M2.2 baseline. |
| Physical Android | ADB listed no attached device at both checks. No installation or data operation was attempted. |
| Git | `git diff --check` passed. The index had no staged paths. |

APK: `build/app/outputs/flutter-apk/snowy-agenda-v2-daily-armeabi-v7a-debug.apk` (83,407,930 bytes). SHA-256 `0c6ae4f6c6444f7ae6c0a33955e81680da775b07642619cd771ebc2ae6154bdd`. Rechecked the previously delivered UI Foundation and physical M2.2 APK hashes against their earlier values.

