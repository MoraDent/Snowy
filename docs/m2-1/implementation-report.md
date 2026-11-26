# Snowy M2.1 implementation and verification

Date: 2026-11-16, Africa/Cairo. Scope: owner-authorized START CODING M2.1, local synthetic training appointment booking. Baseline: `ba713e5de295fd80dec963ead30459aa9bc829ad`, branch `refactor/clean-architecture`. No commit/push, Penpot interaction, global settings/toolchain change, dependency change or clinic database access. Stop for review after this increment.

## Working workflow

1. Start `Snowy M2.1 — TRAINING ONLY`; choose the existing reception training persona and original training organization/branch. Existing persisted training data remains in `snowy-training-m12.sqlite` within the separate training application sandbox.
2. Use the existing minimum-disclosure local identity search and select a possible candidate. Selection alone still does not verify identity, open a profile or book.
3. Explicitly request `طلب حجز موعد — فحص أهلية مستقل`. The appointment repository validates its distinct fixture booking capability and original branch, then reuses M1's persisted synthetic identity-binding checks. No administrative profile read or clinical grant occurs. Missing, UNKNOWN legacy, archived, changed or unresolved identities are refused.
4. Select the current training branch explicitly, choose date/start time and duration, then save. Confirmation states local persistence, not central acceptance, with the local patient reference and stable operation ID. Date/operation text uses LTR inside the RTL screen; operation IDs are selectable.
5. Reopening the appointment route retrieves this patient's new local bookings. Saving the same immutable intent, including after restart with a new transport ID, returns the original operation instead of adding another booking/audit.

The screen has eligibility/loading, ready/empty, validation/error, saving, saved, unknown/reconciliation and denied states. Dirty unsent form exit offers cancel/discard. Unknown/submitting blocks back navigation and blind resubmission. Session/context change immediately clears protected state; response generations and a final repository session check prevent late results from restoring it. After pending context loss, restore the original context and reconcile before leaving. No unsent draft persistence is claimed.

A booked appointment creates **no arrival, visit, clinical session, performed treatment, consent, charge, stock movement or central acceptance**. The old `PatientAppointment` model, legacy appointments/visits and guarded legacy screens remain unchanged; there is no fabricated branch/duration backfill or automatic merged calendar.

## Approved versus temporary policy

Read the current SnowyDesignStudio blueprint/decisions, permissions, J-04 journey, APT inventory, screen handoff contract, PAT-01/PAT-03 and ORG-01 contracts, offline, operations and clinical-event boundaries. D-01 permission separation, D-02 unknown-result/original-context safety, D-10 limitations and PI-001 minimum disclosure remain controlling. The APT entries are inventory, not approved detailed booking wireframes. This owner instruction authorizes the bounded engineering increment; no design/policy approval is inferred from inventory.

Detailed clinician/resource capacity, concurrent slots, availability, override, cancellation/reschedule/no-show and scheduling timezone policies remain OPEN. The permitted conservative **training policy only** is one local lane for all NEW bookings in the single original branch: reject overlapping [start,end) intervals, allow adjacency, no override. It does not establish actual clinician/resource availability. Legacy appointment branch/duration is unknown, so legacy rows remain untouched and outside the declared lane coverage. The UI discloses this restriction.

Engineering fixture validation is years 2020-2100, minute precision and duration 1-480 minutes, not final production limits. Past dates are allowed for synthetic exercises. Date/time is a floating branch wall-clock value stored without an offset; a UTC container is used only for interval arithmetic, not to claim a resolved instant. Real timezone/DST behavior remains unverified. Arabic digits normalize using the existing helper. Audit timestamps are real UTC instants.

The booking capability is explicitly granted only to the simulated reception actor; admin-reader/reviewer/observer/untrusted/unknown actors do not inherit it. No production role policy, authentication, remote authorization, encryption or cross-device revocation is implemented. A new role choice remains a new explicit simulation session.

## SQLite v5 and operation safety

Strictly additive v4 -> v5 migration, with earlier v1/v2/v3/v4 steps preserved:

| Added structure | Guarantees |
|---|---|
| `training_bookings` | Stable operation primary key; patient FK; branch/org composite FK; immutable local reference/time/duration/actor/UTC creation metadata; end > start and bounded duration; unique branch/patient/start/duration intent. |
| `training_booking_interval` index | Supports branch-scoped interval checks. |
| `booking_audit` | Booking-operation FK and unique operation event; actor/org/branch/action/reason/UTC metadata; no full patient/evidence payload. |

The SQLite transaction validates permission/context and the current synthetic identity, resolves exact operation or canonical intent replay, checks overlap, inserts booking and mandatory audit, then revalidates context. Concurrent conflicting transactions cannot both create a lane booking. Conflicting input under an existing operation ID is rejected. Audit failure rolls back the booking. A context change after commit can produce an unknown acknowledgement, so the UI reconciles before an explicit retry.

Committed booking rows are the durable operation results. There is no cloud outbox or separately durable unsent transport journal: a crash before commit leaves no booking, while canonical intent uniqueness protects a lost transport ID after a successful commit. Read-only reconciliation returns the stored result or not-found without resubmitting. The UI keeps its original command while a result is unknown.

No patient IDs/references/counters, reviews/audits, old appointment/visit rows or provenance are rewritten. Legacy UNKNOWN is preserved. v5 has no destructive downgrade path; do not install an older schema-v4 binary over v5 data as an assumed rollback. All verification databases were isolated synthetic temporary files; no clinic database was read, copied or migrated.

## Exact authored source changes

Modified existing files (13):

| Repository-relative file | Change |
|---|---|
| `README.md` | M2.1 navigation, training policy, additive schema and limits. |
| `android/app/build.gradle.kts` | Training version name `0.1.0-training-m2.1`; existing training package/ARMv7 policy retained. |
| `android/app/src/main/AndroidManifest.xml` | Launcher label `Snowy TRAINING ONLY M2.1`. |
| `lib/app.dart` | M2.1 training title. |
| `lib/data/local_database.dart` | Additive v5 booking/audit schema and interval index. |
| `lib/features/registration/data/sqlite_registration_repository.dart` | Extract shared identity eligibility from the existing profile read; independent booking capability and guarded identity resolver. Existing administrative disclosure/permission behavior preserved. |
| `lib/features/registration/registration_screen.dart` | Compose appointment repository with the same explicit training session; M2.1 landing label. |
| `lib/features/training/training_workspace.dart` | Inject appointment repository and explicit request action after restricted candidate selection. |
| `test/m12_migration_test.dart` | Successful old-v3 upgrade expects the current schema; rollback still expects v3. |
| `test/m13_profile_test.dart` | Reopen expectation follows current schema. Profile security assertions unchanged. |
| `test/repository_test.dart` | Remove additive booking tables only in the existing disposable simulated-v1 fixture before lowering its version. |
| `tool/administrative_profile_restart_probe.dart` | Current schema expectation; original persistence assertions retained. |
| `tool/m14_recovery_restart_probe.dart` | Current schema expectation; original recovery assertions retained. |

Added implementation/verification sources (10):

- `lib/features/appointments/appointment_repository.dart` — booking input, minimum booking DTO, failure and contract.
- `lib/features/appointments/sqlite_appointment_repository.dart` — protected transactional booking, overlap, replay, reconciliation and list.
- `lib/features/appointments/appointment_cubit.dart` — submission, recovery and protected state handling.
- `lib/features/appointments/appointment_screen.dart` — RTL form, validation, local confirmation and retrieved bookings.
- `test/fixtures/v4_database.dart` — independent schema-v4 source snapshot from the approved baseline; class renamed only, separate from current onCreate.
- `test/m21_booking_test.dart` — 21 actual SQLite/Cubit booking/security/concurrency/recovery tests.
- `test/m21_migration_test.dart` — 2 independent v4 preservation/rollback tests with byte-verified synthetic backups.
- `test/m21_booking_ui_test.dart` — 16 widget/Cubit tests, including 12 width/text-scale combinations.
- `test/m21_workflow_test.dart` — actual SQL-backed search selection -> booking UI -> save -> persistence-layer restart; optional preview generation.
- `tool/m21_restart_probe.dart` — independent write/read process persistence and replay probe.

Added human-authored delivery documents: this report, [UI/policy contract](ui-contract.md) and [manual Android acceptance script](android-manual-test.md). Generated evidence consists of `changed-files.txt`, the logs/metadata below and two PNGs under `previews/`. No new source deletion, package or lockfile change. Exact inventory is [changed-files.txt](changed-files.txt).

All 47 pre-existing unrelated/user paths were SHA-256 checked against the verified earlier backup and remain unchanged. Every pre-M2 lib/test/tool file still exists, with changes restricted to the ten reviewed existing Dart paths. The original unstaged VS Code change and excluded instruction/evidence files are preserved. Local pre-edit source snapshots are under `.tooling/m21-before-20261116-211514/` and `.tooling/m21-android-before-*`; these are source snapshots, not clinic-database backups. HEAD remains the approved M1 baseline; index remains empty.

## Executed verification

Existing Flutter 3.47.9 / Dart 3.13.7 and project-local tools, unchanged dependency graph. Flutter commands ran sequentially. No dependency install/upgrade or global SDK configuration was needed.

| Check | Final result |
|---|---|
| `flutter test --no-pub --reporter expanded --dart-define=M21_PREVIEW=true` | **181 passed**: previous 141 regressions plus 40 new tests. [Final log](tests.log). |
| `flutter analyze --no-pub` | **No issues found**, [log](analyze.log). |
| `dart format --output=none --set-exit-if-changed lib test tool` | **72 files, 0 changed**, [log](format.log). |
| Separate `flutter test --no-pub tool/m21_restart_probe.dart --dart-define=M21_DB=<isolated-temp>/synthetic.sqlite --dart-define=M21_PHASE=write` and `M21_PHASE=read` invocations | **Both passed**. [Write](restart-write.log), [read](restart-read.log). Same operation/audit after process restart; repeated canonical intent creates nothing new. |
| Independent historical migrations | v1/v2/v3 -> current regression suites pass; exact baseline-v4 -> v5 preserves all snapshotted patient/visit/appointment/counter/provenance/registration/review/audit values; injected mid-v5 DDL failure preserves v4 and rolls back new table/index. Synthetic backup bytes/FKs verified before upgrade; reopen and FK/integrity checks pass. |
| Booking tests | Valid/invalid date/duration/operation, unresolved/missing/archived/changed patient, invalid branch, default-deny roles, context loss, external stored-context loss, overlap/adjacency across patients, concurrent identical/conflicting submissions, conflicting operation payload, audit failure rollback and lost-ack reconciliation. |
| UI and disclosure | Direct denied route exposes no reference/form; Arabic duration; safe selection-to-booking with zero administrative reads; stale eligibility reply; unknown-result navigation/retry guard; 390/699/700/849/850/1100 widths at scales 1/2 without Flutter exceptions. |
| `flutter build apk --debug --target-platform android-arm --no-pub` | **Passed**, [build log](android-build.log). |
| APK package/version/label, signature, ZIP native ABI and Flutter ELF | Verified; [metadata](apk-metadata.json), [badging](apk-badging.log), [signature](apk-signature.log). |
| `adb devices -l` | No attached Android device, [log](adb-devices.log). Native installed-app/restart acceptance remains **UNVERIFIED**. |
| DTD / hot reload | Discovery found no running app/DTD; reload attempt unavailable. [Status](runtime-status.log). No live runtime success claimed. |
| Formatting, original-work preservation and whitespace | Passed; [preservation](preservation-check.log). |

Earlier development-only test harness/typing failures were corrected; the linked final full-suite and analysis logs are authoritative. Earlier focused logs are retained locally as intermediate evidence, not substitutes for the final run.

The APK is `build/app/outputs/flutter-apk/snowy-training-only-m2.1-armeabi-v7a-debug.apk`, package `com.example.snowy_clinic.training`, label `Snowy TRAINING ONLY M2.1`, version `0.1.0-training-m2.1`. Debug signed, ARMv7/armeabi-v7a only; Flutter ELF32 ARM verified. Size **83,206,810 bytes**; SHA-256 **D35947304E10AB41DA7DA68861E4804089C364FC48FFFE892BD8608781EA049E**. This is a training debug artifact, not a release/production build.

SQLite-backed Flutter test previews were generated and inspected; these are **not native Android screenshots**:

![Booking form at 390 logical pixels](previews/booking-form-390.png)
![Locally saved booking at 390 logical pixels](previews/booking-saved-390.png)

## Remaining limits and recommended M2.2

M1 remains conditionally closed at the engineering level. M2.1 is delivered for review, not automatic closure or progression. Installed Android launch/force-stop persistence, native keyboard/rotation/accessibility and Windows execution remain unverified. Windows symlink support previously blocked clean offline dependency recreation; that OS setting was not changed and a clean-room rebuild is **NOT verified** here. The successful build uses the existing local SDK/JDK/Android/Gradle/Pub caches. Preview tools also use local Arial/MaterialIcons for review only; no font asset was bundled. Local tools/caches and generated APKs are not source dependencies committed by this task.

Production authentication, persisted/distributed revocation, encryption, tamper-proof audit, secure backup, cloud acceptance/sync and operational cross-branch rights are absent. Physical access to the unencrypted local database is not prevented by UI guards. Only the single original training branch and exact synthetic identity fixtures are supported. Real identity evidence/matching, clinician/resource availability/capacity, simultaneous slots/override, timezone/DST, cancellation/rescheduling/no-show, legacy appointment classification and production booking limits require review. No automatic clinical/financial effects were added.

Recommended next bounded M2.2: first execute the supplied Android acceptance script, then obtain scheduling-policy choices and implement an authorized branch agenda plus reasoned, original-linked cancellation/reschedule with durable operation recovery. Keep arrival/visit/session/treatment/financial events separate. No automatic M2.2 implementation, commit or push is authorized by this report.
