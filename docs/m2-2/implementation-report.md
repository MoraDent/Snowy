# Snowy M2.2 — doctor scheduling and appointment agenda

Verification/report date: 2026-11-20, Africa/Cairo. Owner authorization: attachment `b74fa612-34b5-4f0a-84b5-eb5617705988`. Existing M1 baseline: `ba713e5de295fd80dec963ead30459aa9bc829ad`, branch `refactor/clean-architecture`. This is a bounded training implementation, not production acceptance. M2.1 remains uncommitted and preserved. No commit/push, real clinic database access, dependency/global configuration change, Penpot or recovery-artifact mutation.

## Working increment

- The existing restricted patient selection -> explicit appointment eligibility -> AppointmentScreen/Cubit pipeline is reused through a doctor-aware adapter. It adds mandatory explicit doctor selection; selection does not verify identity, grant a profile or save a booking. Original M1 synthetic identity binding is shared without changing its policy. Normal legacy repository writes deny doctorless bookings by default; the explicit compatibility harness retains M2.1 regression coverage.
- Independently granted agenda navigation shows a local-only daily or Monday-start weekly agenda, branch/doctor filters, statuses, availability conflicts and clear loading/empty/denied/error/unknown states. Cards expose local patient reference and scheduling fields only. No full Patient, name/phone/DOB/address, medical/financial data. Old M2.1 bookings stay Unassigned; older branch-unknown appointments remain outside coverage.
- Two fictional doctors with explicit branch membership and potential weekly intervals exercise local cross-branch doctor conflict checks. Schedule editor supports multiple weekly intervals, leave, additional closed days, replacement hours and restore-weekly exceptions. Edits require separate manage authority, reason and optimistic revision. Dirty form context changes offer cancel/discard.
- Separate injected cancel/reschedule grants are validated by the repository on every protected action, bound to valid training actor/context and explicit branch set. Role names alone grant nothing. Reception fixture: agenda/book/cancel/reschedule. Clinician fixture: agenda/reschedule. Manager fixture: agenda/manage/cancel/reschedule. Existing non-granted personas deny. No administrative-profile or clinical permission follows.
- Cancellation and rescheduling require a reason, immutable operation ID and current revision. Original booking rows remain unchanged; append-only changes and transactional old/new audit produce the effective current view. Rescheduling rechecks patient eligibility, doctor membership, intervals and local conflicts. Replayed IDs and canonical booking transport aliases return the existing durable result; changed payload rejects. Replaying a cancelled booking never reactivates it.
- Unknown results lock blind resubmission/navigation/context filters until read-only reconciliation. Stale responses/session invalidation clear protected state; nested change pickers close. After a committed booking, even a typed denial during confirmation is treated as unknown rather than a rollback. An unsent form is not a durable draft/outbox.

No attendance, visit, clinical session, performed treatment, financial charge or cloud acceptance is created. No chair/resource scheduler or production authorization.

## Database: additive v5 -> v6

Eight new tables: `training_doctors`, `doctor_branches`, `doctor_weekly`, `doctor_exceptions`, `scheduling_operations`, `scheduling_aliases`, `booking_doctors`, `booking_changes`. Foreign keys bind doctor membership/branch and original bookings; operation/change references are transactional (deferred operation FK), with unique per-booking revisions, local doctor/latest-change indexes and composite original-booking scope index. `booking_audit` remains mandatory for creation through shared storage.

No old tables/rows are rewritten and no historical doctor/branch provenance is invented. Training doctor/second-branch fixtures are added only for explicitly marked synthetic training stores; no real-data testing. Original patients, IDs, references, counters, identity reviews/audit and clinical fixtures remain. Migration tests use disposable synthetic files and an independently captured pre-M2.2 v5 implementation, compare all prior table rows, verify backups read-only, FK integrity and atomic failure rollback (including schema version/index). Previous v1–v5 regression fixtures still execute. v6 is not safely downgradable by installing an old app; no downgrade provided.

## Approved versus provisional policies

Official Studio `decisions.md`, `permissions.md`, `operations.md` and new `scheduling.md` record only the owner's newly approved scope; earlier historical text is preserved. Training safeguards remain visibly PROVISIONAL: no direct Arrived cancellation (rescheduling also held conservatively), Cancelled terminal, leave flags without auto-cancel, no conflict override, no automatic No-show, late informational and no penalties. Extra days must be regularly closed; overrides replace hours; overlapping/overnight intervals reject and adjacent ranges merge. Bookings fit one uninterrupted interval; patient overlaps and same-branch unassigned legacy overlaps are conservatively blocked. These are not final production scheduling rules.

OPEN: exact real grants/identity/security, resource capacity, concurrent patient rules, schedule-change approval/notification, cross-branch reschedule and travel buffers, timezone/DST, late/no-show/Arrived correction/escalation, cancellation notice/retention, cloud conflict policy. Shared floating wall-clock test times and two-branch potential windows are not proof a doctor can physically work in both branches simultaneously. Patient booking UI remains in the original M1 branch; service/agenda support both training branches, with cross-branch conflicts repository-tested. No cross-branch reschedule UI is claimed.

## Executed verification

Early diagnostic logs retain intermediate fixed failures; the final complete `tests.log` and final analysis/build/restart logs are the authoritative verification results.

- Full Flutter regression: **231 passed** (`tests.log`), including previous 181 M1/M2.1 tests and 50 new tests: 26 scheduling/service/Cubit, 2 independent v5 migration/rollback, 21 widget and 1 actual-SQL end-to-end widget workflow.
- Static analysis: **No issues found** (`analyze.log`), `--no-pub` using existing cached dependencies.
- New coverage includes multiple intervals/exceptions, cross-branch doctor and patient conflicts, concurrent booking/optimistic changes, explicit/default-deny action grants, minimum-disclosure DTO/history projection, immutable original/history/reasons, aliases/same-ID conflicts, audit failure rollback, unknown acknowledgment and post-commit read denial, stale async/session/branch changes, Arrived/Cancelled guards, no automatic No-show, restart and M1 identity/audit preservation.
- Responsive widget coverage: widths 390, 699, 700, 849, 850 and 1100 at text scales 1 and 2, daily/weekly agenda and editor, no overflow. Real SQL widget workflow: restricted selection -> explicit doctor -> save -> weekly agenda -> doctor/time/duration reschedule -> cancel -> manager editor -> store reopen; asserts current revision/history, originals and old clinical counts.
- Rendered previews in `previews/`: saved booking 390, weekly agenda 1100, cancelled agenda 390, schedule editor 390. Actual Flutter test renders with Arabic font, visually inspected; not native screenshots or design approval.

- Formatting: **87 Dart files, 0 changed**, `dart format --output=none --set-exit-if-changed lib test tool` (`format.log`).
- Android: **debug ARMv7 build passed**, `flutter build apk --debug --target-platform android-arm --no-pub` (`android-build.log`). SDK XML version warning was emitted; build completed without changing SDK/OS/global configuration.
- Verified APK: `D:\Development\Codex_Software_Studio\03-apps\Snowy\build\app\outputs\flutter-apk\snowy-training-only-m2.2-armeabi-v7a-debug.apk`; **63,215,907 bytes**; SHA-256 `c5a738f09667256c563650ac26a88b30841511b72dadf18981e56843d9bf762a`. Package `com.example.snowy_clinic.training`, label `Snowy TRAINING ONLY M2.2`, version `0.1.0-training-m2.2`; ZIP contains only `armeabi-v7a` native libraries, Flutter ELF32 ARM machine 40. `aapt` and `apksigner` checks passed (debug certificate, not production signing). See `apk-metadata.json`, `apk-badging.log`, `apk-signature.log`.
- Independent processes: **write 1/1 passed; read 1/1 passed**, separate Flutter test invocations of `tool/m22_restart_probe.dart`, guarded newly-created system-temp `snowy_m22_restart_.../synthetic.sqlite`. Second process reconciles/replays, verifies one original booking/audit, two immutable changes, four operation records, cancelled revision 2, doctor/time/duration and leave persistence, reviewed identity, preserved old clinical counts and FK/integrity checks (`restart-write.log`, `restart-read.log`). These two probe passes are additional to the 231-test suite.
- `git diff --check` passed; index remains empty and HEAD unchanged. No package/lockfile change. `adb-devices.log` has no connected device; `runtime-tool-status.log` records no running DTD app. No native install/hot-reload success claimed.

## Preservation and exact files

See `changed-files.txt` for exact paths relative to pre-M2.2, rather than conflating all uncommitted M2.1/user work with this increment. Intended code/config/README delta: 17 existing files, 15 new Dart files; Studio: 3 additive document updates and 1 new spec. Evidence/docs are listed separately. No source deletions, package/lockfile or global/toolchain changes.

Before changes, source/tests/tools/docs plus relevant Android and Studio documents were captured in `.tooling/m22-before-20261116-220905` with SHA-256 manifest. All 150 manifest files verified. All 47 prior unrelated/user files remain byte-identical against the existing baseline backup; old M2.1 evidence remains unchanged. Historical Studio decision tail and permission/operations prefixes verified. Original Git HEAD/branch and empty index preserved; no reset/clean/history operation. Build output and caches are generated evidence, excluded from source inventory/any future staging.

## Runtime/security limits and next scope

ADB reports no connected device/emulator. Native Android installation/restart acceptance and Windows desktop runtime are **UNVERIFIED**. DTD found no running debug app; hot reload/restart unavailable. Existing cached build dependencies were used; a clean dependency recreation is **not verified**. Prior Windows plugin-symlink OS limitation remains, with no OS/toolchain change attempted.

Production authentication, persistent organization authorization, encryption, tamper-resistant audit and cloud synchronization are absent. Local in-process fixture grants protect the training application contract, not a hostile OS/database operator. Local conflict coverage includes known local assignments only; no central acceptance or real-time remote revocation is claimed.

Proposed M2.3, subject to separate approval: native Android acceptance on disposable device; agreed timezone/travel/branch navigation and scheduling exception policy; then an explicit independently authorized attendance lifecycle/notification scope. Keep clinical finalization, resource scheduling, finance, cloud sync and real identity/security implementation outside that increment unless separately approved. Stop after M2.2 for owner review.

## Reproducing checks and future Git review

From the Snowy directory, use the existing project-local Flutter wrapper. Run tests/analysis/build sequentially, with `--no-pub` as recorded. The restart probe requires a fresh system-temp path containing `snowy_m22_restart_` and ending `synthetic.sqlite`, passed as `M22_DB`, then distinct invocations with `M22_PHASE=write` and `M22_PHASE=read`. Existing local SDK/JDK/Android caches are prerequisites; this is not a clean-room setup claim. See the manual script for device acceptance.

No staging or commit is authorized in this milestone. After separate approval and explicit reviewed staging of M2.1/M2.2 source/docs (excluding APK/cache/logs/user files), a possible terminal commit command is:

```powershell
git commit -m "feat: add training doctor schedules and appointment agenda"
```

The command above was not run. The existing M2.1/unrelated changes require a separate reviewed Git scope; do not use `git add .`.

## Physical-device follow-up — 2026-11-20

Owner subsequently connected Samsung SM-T585 (Android 8.1) and requested execution. Native search exposed a parser-depth incompatibility; a focused bounded-SQL fix and regression were added. **232 tests passed**, analysis clean, updated APK built/installed, synthetic registration/search/doctor booking/agenda and force-stop/relaunch persistence verified on the physical tablet. This supersedes earlier no-device/unverified status only for this smoke subset; complete device acceptance remains pending. See [device report, exact follow-up files, APK hash and screenshots](device-acceptance-2026-11-20/report.md). Original verification logs and named APK remain preserved.

## Complete physical acceptance follow-up — 2026-11-20

The owner requested all remaining physical cases. Samsung SM-T585 / Android 8.1 completed the six functional groups: cancellation/restart, rescheduling/history, hours/leave/override/conflicts, role/context/revocation, repeated operations and controlled pre/post-commit interruptions, live Unknown reconciliation, and orientation. New test-only launcher/regression; 233 tests passed, analysis clean. Normal lib/main.dart APK rebuilt/reinstalled and persisted records rechecked. See [acceptance matrix, device evidence and limitations](physical-acceptance-2026-11-20/acceptance-report.md). No business-rule or production lib changes. Owner approval and non-training gates remain separate.
