# Snowy UI Foundation — Phase 1

Date: 2026-11-20, Africa/Cairo. The first slice is the existing M2.2 training scheduling route. See the [M2.1 implementation report](../m2-1/implementation-report.md), [M2.2 implementation report](../m2-2/implementation-report.md), and [physical acceptance matrix](../m2-2/physical-acceptance-2026-11-20/acceptance-report.md). The physical report documents the baseline on SM-T585, with 19 passed scenarios and one blocked auxiliary export.

## Navigation and feature map

| Destination | Current wiring | Further decisions or services |
| --- | --- | --- |
| Dashboard | Legacy local summaries remain in the explicitly enabled test harness. The training application opens the persona chooser. | Define permitted summary projections, scope and freshness before making a dashboard available. |
| Appointments / Calendar | Existing M2.2 daily/weekly agenda, filters, history and separate cancel/reschedule actions. New booking still begins with eligible patient selection. | Production scheduling limits, capacity, time zones, arrival and synchronization remain open. |
| Patients | Limited local search, training registration and an independently gated administrative view. | Durable organization-wide identity, broader verification/review and clinical permissions require approved policy and services. |
| Doctors & Schedules | Existing schedule tab and local fixture doctors. Editing remains an independently granted action. | Production clinician management, membership and grants remain open. |
| Branch Management | Existing local branch context selection and separately scoped agenda filter. | Branch creation, operational settings and production access administration need policy and services. |
| Settings & Permissions | Session controls and explicit training grants remain in their original flows. The pilot adds session-local appearance and shell language. | Production authorization and permission administration need approved identity, scoped grants and audit. |

## Implementation boundary

Reuse the existing Material theme, training entry points, scheduling screen, Cubits, repositories, session controls, schedule editor, dialogs and permission checks. The desktop shell uses directional navigation at 850 logical pixels and inline destinations below 850. The wider view places navigation before the working area visually and keeps the agenda body mounted across resizing. Both layouts call the same draft-discard guard and obey the existing pending/denied states.

The teal-based palette, spacing, title size and dimensions are pilot values. Appearance uses the system brightness initially and can be overridden within the agenda route. Arabic is the default. English switches the shell labels and direction. Existing workflow content and dialogs retain their Arabic RTL presentation. No preferences are written to the training store. The design uses Material controls and system fonts.


## Verification and handoff

- Baseline focused suite before changes: **25 passed**. Final full Flutter suite: **236 passed** with `--no-pub`. The focused shell test and synthetic preview harness also passed separately, together with clean static analysis and format checks on all four authored Dart files.
- The focused test checks that language, appearance and width changes retain the selected branch and visible agenda without repository writes. Existing M2.2 regression coverage includes booking, rescheduling, cancellation, independent grants, context invalidation and recovery of uncertain operations.
- Android debug build passed using cached Gradle with `--offline`, targeting `android-arm` and `lib/main.dart`. APK: `build/app/outputs/flutter-apk/snowy-ui-foundation-phase-1-armeabi-v7a-debug.apk`. Package `com.example.snowy_clinic.training`, minimum SDK 24, `armeabi-v7a` only, 83,390,634 bytes. SHA-256 `67650f001634a7088ac5735db42efadd801ee0d9110eba79e0801caae9814e7b`. Signature matches the saved physical M2.2 baseline APK, whose own hash still matches the acceptance report.
- Review images use the real Flutter widgets with a synthetic test fixture and local review fonts. [Wide Arabic light](agenda-desktop-ar.png), [wide English shell dark](agenda-desktop-en-dark.png), [compact Arabic dark](agenda-mobile-ar-dark.png).
- This increment was not installed on the tablet. Physical rotation, accessibility/input and performance on the new APK remain unverified, as does Windows runtime. The existing M2.2 device report remains baseline evidence. Device data, database code, schema, dependencies and the Git index were untouched.

Open the training build, choose the clinician or branch manager with explicit grants, then select a branch. Reception can also reach the agenda from restricted search after choosing its training context. Theme and language controls are in the agenda app bar.

