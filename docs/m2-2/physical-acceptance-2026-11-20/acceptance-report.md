# Snowy M2.2 — Physical device acceptance

Date: 2026-11-20, Africa/Cairo. Device: Samsung SM-T585, Android 8.1.0, 32-bit ARMv7. Scope: owner's Complete Physical Device Acceptance request, existing synthetic patient SN-1005 and preserved training store. This verifies training functionality, not final visual design, production authentication, performance/SLA or Windows runtime.

**Result: all six requested functional groups passed on this device.** Detailed matrix: 19 PASS, 0 FAIL, 1 BLOCKED optional full-database-export diagnostic. Recommend owner acceptance of this bounded training milestone after reviewing the evidence; no automatic production or broader M2 approval.

## Scenario matrix

| ID | Scenario | Result | Device evidence |
|---|---|---|---|
| C01 | Cancel with reason; cancelled agenda persists after restart | **PASS** | [02-cancelled-after-restart](02-cancelled-after-restart.png), [03-cancellation-history](03-cancellation-history.png) |
| R01 | Clinician reschedules doctor/date/time/duration; original/history and restart preserved | **PASS** | [09-rescheduled-clinician](09-rescheduled-clinician.png), [10-reschedule-history](10-reschedule-history.png) |
| V01 | Outside weekly hours rejected | **PASS** | [15-outside-hours-rejected](15-outside-hours-rejected.png) |
| V02 | Existing appointment conflict rejected | **PASS** | [16-conflict-rejected](16-conflict-rejected.png) |
| V03 | Manager leave saved; booking during leave rejected | **PASS** | [13-manager-leave-saved](13-manager-leave-saved.png), [17-leave-rejected](17-leave-rejected.png) |
| V04 | Date override saved; outside override rejected and inside override booked | **PASS** | [14-manager-override-saved](14-manager-override-saved.png), [18-override-hours-rejected](18-override-hours-rejected.png) |
| P01 | Reception books/cancels; clinician reschedules with no cancellation control | **PASS** | [01-cancelled](01-cancelled.png), [06-clinician-agenda](06-clinician-agenda.png) |
| P02 | Manager explicit schedule rights; same title without grants denied | **PASS** | [11-manager-without-grants](11-manager-without-grants.png), [14-manager-override-saved](14-manager-override-saved.png) |
| P03 | Reception has no schedule editing grant | **PASS** | [30-reception-schedule-read-only](30-reception-schedule-read-only.png) |
| P04 | Branch switch and context loss clear prior protected data | **PASS** | [26-branch-b-no-leak](26-branch-b-no-leak.png), [27-context-lost](27-context-lost.png) |
| P05 | Revocation clears agenda and denies reload | **PASS** | [28-authorization-revoked](28-authorization-revoked.png), [29-revocation-denies-reload](29-revocation-denies-reload.png) |
| O01 | Proven post-commit interruption recovers exact durable result | **PASS** | [20-paused-after-commit](20-paused-after-commit.png), [21b-unknown-result-persisted](21b-unknown-result-persisted.png) |
| O02 | Repeated intent and double tap return identical original booking ID | **PASS** | [22-repeated-intent-same-result](22-repeated-intent-same-result.png) |
| O03 | Proven pre-commit process death leaves no partial appointment | **PASS** | [24-paused-before-commit](24-paused-before-commit.png), [25-precommit-rolled-back](25-precommit-rolled-back.png) |
| O04 | Live ACK-loss injection: unknown screen blocks save/back and reconciles without duplicate | **PASS** | [35-test-only-probe-launch](35-test-only-probe-launch.png), [36-live-unknown-result](36-live-unknown-result.png) |
| L01 | Saved booking portrait/landscape | **PASS** | [05-saved-booking-rotation-0](05-saved-booking-rotation-0.png), [05-saved-booking-rotation-1](05-saved-booking-rotation-1.png) |
| L02 | Draft reschedule fields retained across orientation changes | **PASS** | [08-reschedule-draft-rotation-0](08-reschedule-draft-rotation-0.png), [08-reschedule-draft-rotation-1](08-reschedule-draft-rotation-1.png) |
| L03 | Agenda portrait/landscape; original rotation settings restored | **PASS** | [32-final-agenda-rotation-0](32-final-agenda-rotation-0.png), [32-final-agenda-rotation-1](32-final-agenda-rotation-1.png) |
| N01 | Restore normal lib/main.dart APK and recheck original/changed/fault-test appointments | **PASS** | [40-normal-application-restored](40-normal-application-restored.png), [41b-normal-app-same-ack-operation](41b-normal-app-same-ack-operation.png) |
| AUX01 | Optional full database copy / whole database byte comparison | **BLOCKED** | See diagnostic limitation below |

## Durable operation evidence

- Original `ae14ada1-1f05-4325-8162-b97c92835c54`: SN-1005, 22 Nov 09:00, Salma, 30 minutes. Reception cancellation `e4430441-0725-425e-b015-5be37ca3efba`, reason `M22-device-cancel-existing`, persisted. Original creation/history remain; cancelled actions disabled.
- New `cd1dadfa-0928-4523-81e9-72a70e6cf525`: originally 22 Nov 09:08, Salma, 30 minutes; clinician operation `a66114ef-eeab-4c64-b4d1-3be033764002` moved it to 23 Nov 10:00, Omar, 45 minutes. History preserves original and changed values. Final ordinary app still displays this state.
- `63531136-4c1e-43d9-8ea0-aa1ea22e09d8`: 25 Nov 10:00, Omar, 30 minutes. Real Android VM breakpoint at DoctorAppointmentAdapter line 67, after `scheduling.execute` returned its committed receipt but before confirmation returned to Cubit. Read only receipt metadata, then force-stopped process. Restart recovered the same ID; repeated intent/double tap returned that ID. See `20-postcommit-pause-proof.json` and `vm-projected-evidence.json`.
- Interrupted `3c963d5a-dbad-4846-bd24-0f0dbd75abbe`: attempted 25 Nov 10:30. Real VM breakpoint at SqliteSchedulingRepository line 414 inside the transaction, after original booking/audit inserts but before transaction completion. Force-stopped; reopening agenda showed only the previously committed 10:00 appointment, no partial/unassigned 10:30 record. This is device UI evidence, not a whole-database audit. See `24-precommit-pause-proof.json`.
- `fbb03d37-1384-4738-90db-f585e45eb0a8`: 26 Nov 09:00, Salma, 30 minutes. Test-only launcher dropped one successful booking acknowledgment. Actual shipping AppointmentScreen/Cubit displayed Unknown, hid save, blocked back, and reconciled the same durable result with no new request. Normal APK was then rebuilt/reinstalled; its chooser and same booking/history were reverified. Test injection was explicit, not a claimed spontaneous hardware failure.

## Test-only code and verification

Only two new Dart files: `tool/m22_physical_ack_probe.dart` and `test/m22_ack_probe_test.dart`. No production `lib/` code, dependency, schema/migration or business-policy changes in this round. The probe calls the normal SQLite repository first, then drops one acknowledgment; it changes no validation/permission/transaction rule. It requires `--dart-define=M22_PHYSICAL_ACK_PROBE=true` and explicit alternate target, displays a TEST ONLY launch banner, and is not imported by lib/main.dart. Same .training sandbox/v6 store; no clearing, uninstall or reseeding.

The regression verifies a real synthetic SQLite commit, Unknown state, blocked repeat submission, reconciliation, stable result and one booking/creation audit/operation. Full suite **233 passed** (`tests.log`); focused probe **1 passed** (`ack-probe-regression.log`); analysis **No issues found** (`analyze.log`); format **2 files, 0 changed** (`format.log`). Probe and normal ARMv7 builds passed. Probe hot reload completed with 0 changed libraries in ~1.3 seconds. Existing Windows recreation/symlink limits remain; no dependency resolution/global changes.

Probe reproduction (controlled synthetic training device only):

```powershell
./.tooling/flutter-sdk/bin/flutter.bat build apk --debug --target tool/m22_physical_ack_probe.dart --target-platform android-arm --dart-define=M22_PHYSICAL_ACK_PROBE=true --no-pub
```

Normal restoration command actually executed:

```powershell
./.tooling/flutter-sdk/bin/flutter.bat build apk --debug --target lib/main.dart --target-platform android-arm --no-pub
```

The normal APK, not the probe, is installed at handoff. APK details below and `normal-apk-badging.log`, `normal-apk-signature.log`.

Normal APK: `D:\Development\Codex_Software_Studio\03-apps\Snowy\build\app\outputs\flutter-apk\snowy-training-only-m2.2-physical-tested-20261120-armeabi-v7a-debug.apk`

SHA-256: `22e3c9fa7abc01e8ea7e2bf02dd3039627ea2b168f3655a39ec68e8886852369`; 83,382,586 bytes; package `com.example.snowy_clinic.training`, version `0.1.0-training-m2.2`, ARMv7/ELF32 ARM and debug signature verified.

## Findings, repairs and limitations

No new application/business-rule defect was found in this acceptance run. No lib/ patch or migration was needed. The older Android SQLite parser fix was already in the installed baseline and search kept working. New code is a test-only ACK-loss launcher plus its regression; the normal executable has been restored.

Automation issues were corrected in ignored local ADB helpers, not the product: UTF-8 stdin for Arabic labels, waiting for cold startup, scrolling to observed controls and recognizing that the native time-input minute field precedes its hour field. The initial valid booking became 09:08 during time-input setup and was intentionally retained/rescheduled. An early misleading screenshot stem was renamed to `04-new-booking-0908`; no rejected-hours result is claimed for that setup. The real 08:00 rejection is `15-outside-hours-rejected`. Early action-trace errors describe automation lookup/setup failures, not hidden product passes.

History mixes Arabic and LTR fragments and can look awkward; source operation IDs, original/new values and timestamps remained accessible. This is a presentation observation for later UI review, not an approval of the temporary visual design or a reason to change scheduling policy.

The optional complete SQLite/journal backup and whole-database row export was BLOCKED by automatic approval review: not all stored contents were independently proven synthetic and a complete copy could contain patient information. The rejected command did not execute; it was not retried through another route. No device database file was exported or used as a host-side fixture. Instead, all device changes used the app's authorized training workflow and evidence was limited to known synthetic identity/appointment metadata and audit. Whole-database byte comparison is not claimed; the original named appointment and changed histories were checked again after process deaths and normal-app restoration.

This is representative functional acceptance on this specific physical tablet, not an exhaustive device matrix, performance benchmark, production authorization/encryption/tamper-proof audit, cloud synchronization or Windows environment recreation. Existing production/security and scheduling-policy OPEN items remain. No real clinic app/data, Penpot/recovery assets, global Windows/Flutter/Git configuration, business rules, Git index or remotes were changed. No commit/push. Rotation settings were temporarily changed only for the requested device tests and restored to their exact initial values.

## Handoff data and owner decision

Training SN-1005 remains. Known appointments: 22 Nov 09:00 Salma CANCELLED; 23 Nov 10:00 Omar BOOKED 45 minutes; 25 Nov 10:00 Omar BOOKED 30 minutes; 26 Nov 09:00 Salma BOOKED 30 minutes. The interrupted 25 Nov 10:30 attempt did not appear as a partial record. Doctor Omar's training leave on 24 Nov and 10:00-11:00 override on 25 Nov remain for review. Nothing was cleared or hard-deleted.

All six requested workflow groups have executed successfully, including deterministic native pre/post-commit interruptions and an explicitly fault-injected live Unknown state. The normal application is left open on the tablet. Recommendation: owner may accept M2.2's local training physical workflow on this device after reviewing this report; milestone approval remains the owner's decision. The BLOCKED optional complete export is disclosed separately and was not necessary to execute the requested functional cases.

Future Git work requires separate scope/staging approval. A possible command after reviewed staging is `git commit -m "test: verify M2.2 physical device acceptance"`; it was not run.

Final preservation: all 47 pre-existing unrelated/user paths remain SHA-256 identical against the existing baseline manifest. Ordinary APK kernel has no `M22_TEST_ACK_DROPPED` injector sentinel; normal target/restoration verified. See `preservation.json` and `apk-metadata.json`.
