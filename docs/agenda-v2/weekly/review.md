# Snowy Agenda V2 — Weekly View review

Date: 2026-11-20, Africa/Cairo. This review builds on the [Daily Refinement](../daily-refinement/review.md) and [M2.2 scheduling contract](../../m2-2/ui-contract.md). Weekly V2 is pending review and acceptance.

## Weekly interaction

In the training app, open the agenda with an explicit agenda grant, choose the branch, and select Week. The existing date and doctor filters work in Week. Previous and Next load the adjacent Monday–Sunday week under the same grant, branch and doctor filter. The displayed range includes both dates and their years.

- At 720 logical pixels of agenda content width, the wide view shows seven chronological date groups on a common time axis. Each populated day shows its relevant doctor columns, and a doctor filter carries the selected doctor across the date groups. Columns scroll horizontally as needed. Appointment positions encode start minute and lengths encode the duration inside that calendar day. Each card retains the original time range. A continuation crossing midnight appears on each day it intersects in the loaded week, including across a month or year boundary.
- Overlapping records for the same doctor and day are placed in separate lanes. Cancelled appointments use a muted appearance and explicit status text when the card can fit it. Tooltip, details and the optional list retain the status for very short appointments. Empty grid space is informational.
- Narrow layouts show the seven dates as controls and render one chronological day list at a time. Day selection uses the already loaded week and issues no extra repository read. A day or week is labelled empty after a successful scoped load.
- The detail pane or bottom sheet reuses the daily controls, grants, audit history, confirmation and unknown-result behavior. Changing day, week, branch or filters clears the prior selection. Revocation and unknown results hide protected details. The UI consumes the existing agenda projection and never adds patient identifiers beyond the authorized local reference.

The calendar, time geometry, appointment tiles, toolbar and detail surface are shared with Daily Refinement. English and Arabic, RTL and LTR, and Light/Dark use the same theme and bilingual resources. The weekly grouping only uses the seven authorized days. The compact layout renders one day's appointments.

## Scope and files

- `lib/features/scheduling/daily_agenda.dart` adds date groups, weekly day selection, per-day geometry and compact weekly cards on the existing calendar renderer.
- `lib/features/scheduling/scheduling_screen.dart` adds the week range controls and connects the current filters, shared details and M2.2 agenda state.
- `lib/features/scheduling/agenda_strings.dart` adds week navigation, day labels and scoped empty copy.
- `test/weekly_agenda_test.dart` verifies a week across December and January, next and previous requests, minute placement, overlaps, splitting at midnight, and mobile selection and access clearing. The M2.2 UI and actual SQLite workflow retain their assertions through the new calendar and details entry points.

The Cubit, repositories, rules, SQLite schema and migrations were not changed. There were no dependency downloads, Windows build, device data operations, staging, commit or push.

## Preview

All screenshots are Flutter widget renders with synthetic fixtures.

- [Desktop week in Arabic](weekly-desktop-ar.png)
- [Desktop week in English dark](weekly-desktop-en-dark.png)
- [Mobile weekly selector and day list](weekly-mobile-ar-dark.png)
- [Mobile appointment details](weekly-mobile-details.png)


## Verification

| Check | Result |
| --- | --- |
| Dart format and analysis | Six files passed the format check. `flutter analyze --no-pub` reported no issues. |
| Full Flutter suite | **244 passed** after the compact card update. Coverage includes the year boundary, proportional placement, overlap lanes, midnight continuation, cancellation labels, scope clearing and the M2.2 SQLite workflow. |
| Visual review | Four Flutter previews with synthetic fixtures. Reviewed the compact mobile layout and confirmed the short cancelled card displays its status in the wide layout. |
| Android build | Gradle `--offline :app:assembleDebug -Ptarget-platform=android-arm` succeeded. Verified package `com.example.snowy_clinic.training`, minimum SDK 24, `armeabi-v7a` only and the M2.2 debug signer. |
| Physical tablet | ADB listed no attached device in the final check on 2026-11-25. Installation, runtime performance and memory use on Android 8.1 remain unverified. |
| Git | `git diff --check` passed. |

APK: `build/app/outputs/flutter-apk/snowy-agenda-weekly-v2-armeabi-v7a-debug.apk` (83,429,360 bytes). SHA-256 `1943b5b642f64f0d30ba4d76083a105526ae876f4ddaa5242d53347baaa31f7d`.

