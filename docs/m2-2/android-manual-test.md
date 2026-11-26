# M2.2 Android acceptance script — TRAINING ONLY

Follow-up 2026-11-20: the physical Samsung SM-T585 smoke subset (registration/search/booking/agenda/restart) passed after a focused native SQL fix; see [device evidence](device-acceptance-2026-11-20/report.md). The full script below remains an acceptance checklist, not a complete device pass. Use only the separately identified `.training` debug APK and fictional patients. Do not install against clinic data or downgrade a v6 training database. Device installation/runtime and Windows desktop runtime remain UNVERIFIED.

## Preconditions

Use a disposable Android emulator/test device and confirm launcher `Snowy TRAINING ONLY M2.2`, package `com.example.snowy_clinic.training`. The original training organization/branch and doctors are synthetic. No cloud acceptance, production authentication, encryption or real staff rights are implied. Fresh training fixture times are Sun–Thu 09:00–12:00 and 13:00–17:00. Choose a working date with no existing training overlap.

## Booking and agenda

1. Launch the app; choose the reception training persona and original training context.
2. Search/select an existing eligible synthetic identity through restricted search. Selection must not open a patient file or save an appointment. UNKNOWN/unresolved patients must remain blocked.
3. Explicitly request appointment eligibility. Choose doctor, current branch, date, start and duration. Try missing doctor, interval break and a duplicate time; expect validation/conflict without extra records.
4. Save valid booking. Capture local reference and operation ID; confirmation must say local persistence, not central acceptance. Double-tap must not add a second booking.
5. Open doctor agenda, explicitly choose branch/date, toggle daily/weekly and doctor filter. Cards must contain local reference and scheduling data, no patient name, phone, medical history or balance.
6. Try another appointment with the same doctor/time; reject. Different doctor/time may save if patient and availability checks pass. API tests separately cover the second branch; the patient booking entry remains in the original M1 branch. Do not claim this native script verifies cross-branch booking UI.

## Changes and permissions

7. Reschedule a Booked appointment with reason to an available doctor/time. Inspect history: original, previous/new values, branch, actor, timestamp and operation ID remain; appointment ID stable. Try outside hours/conflict, blank reason and stale state; reject safely.
8. Cancel with reason. Card becomes Cancelled; no reactivation through editing; repeating original booking must not reactivate it. No visit/treatment/fees created or deleted. Arrived cancellation guard is fixture-tested; this increment has no arrival UI/API.
9. Switch to explicitly granted clinician persona: agenda/reschedule available, cancel and schedule edit absent/denied. Manager fixture: schedule edit/cancel/reschedule, no implicit booking. Existing non-granted M1 personas must not gain agenda or booking rights. Persona labels alone are not rights.
10. As manager, choose doctor, edit a weekly day with multiple intervals and reason, save. Add leave: existing appointments stay and display availability conflict; no automatic cancellation. Test additional closed weekday, date override and restore weekly (`inherit`). Dirty draft context switch must require cancel/discard.
11. While agenda/dialog is open, invalidate training session/context. Protected data must clear and nested picker/dialog close. Old responses must not repopulate. Changing branch must clear prior agenda before loading new results.

## Restart and unknown outcomes

12. Fully close/relaunch the app, reselect authorized training context and agenda date. Verify saved effective appointment, Cancelled status, schedule exceptions and history. Never retry an unresolved command blindly: use reconciliation; operation ID must stay stable.
13. Interrupt after save only on the disposable test device. On return inspect stored agenda/history and reconcile any retained unknown operation. An unsent form is not a durable draft. An exact repeated command yields its durable result, a changed payload with the same ID rejects.
14. Record device/OS/ABI, APK SHA-256, steps/results/screenshots and any failures. Current automated two-process evidence proves persistence/reconciliation with synthetic SQLite only, not physical Android acceptance.

No global Windows/toolchain changes, cloud sync, real clinic DB, financial transactions or clinical finalization are part of acceptance.
