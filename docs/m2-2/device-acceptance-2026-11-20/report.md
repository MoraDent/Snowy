# Physical Android smoke verification — M2.2

Date: 2026-11-20, Africa/Cairo. Owner connected a tablet and explicitly requested running the application. Device: **Samsung SM-T585, Android 8.1.0, ARMv7**. Package `com.example.snowy_clinic.training` was absent before installation; a fresh isolated training installation was used. No original clinic package/data was inspected, migrated, copied or modified. No app-data clearing, uninstall, global setting, production operation, commit/push or Penpot action.

## Finding and fix

The original M2.2 APK installed/launched, but restricted search failed on the actual system SQLite with **parser stack overflow** (`initial-app-runtime.log`, `before-fix-search-error.png`). The prior host suite had not exposed this native compatibility limit.

Fixed `lib/features/training/data/sqlite_training_repository.dart`: normalize phone/name/reference digits in bounded CTE stages, strip phone formatting within SQLite, then return the same four allowlisted candidate fields. Full phone never crosses the restricted read boundary; matching, synthetic-only scope, ordering, parameters and stored values are preserved. No schema/migration/dependency/identity-policy change. Added regression in `test/m1_search_test.dart` covering both digit sets/all digits, formatted phone masking, synthetic-only filtering, unchanged storage and injection text. Prior source/test bytes saved and SHA-256 verified in `.tooling/m22-device-fix-before-20261120`.

## Actually executed on the physical tablet

1. Installed and launched the training package, selected reception and original training organization/branch.
2. Reproduced the native search failure; replaced APK with the focused fix, preserving the new synthetic app's saved branch context.
3. Restricted search succeeded. Created fixture patient **SN-1005** (`patient-saved.png`), searched and selected it. Selection alone did not open a clinical file or book.
4. Explicit booking eligibility -> selected synthetic doctor Salma, original branch, **2026-11-22 09:00 / 30 minutes** -> saved. Local-only confirmation and ID **ae14ada1-1f05-4325-8162-b97c92835c54** appeared (`appointment-saved.png`).
5. Opened daily agenda, selected branch/date; appointment appeared with reference/doctor/time/status only, no full patient details (`agenda-before-restart.png`).
6. Force-stopped package and relaunched. PID changed **4199 -> 6945**; branch context persisted. Reselected reception, branch/date in agenda; the same SN-1005/doctor/time/duration/booked appointment reappeared (`agenda-after-restart.png/xml`). No direct database edits or reads were needed.
7. Attached Flutter to the device and executed hot reload: **Reloaded 0 libraries**, completed in about 2.1 seconds. Discovery also retried obsolete prior-process VM URLs; the active app connected/reloaded. Ended the debug attachment and brought the app to the foreground.

This proves the native registration -> restricted selection -> doctor booking -> agenda -> full process restart persistence smoke subset on this specific tablet. It is **not complete M2.2/M1 device acceptance**, performance testing or production approval. Native cancellation/rescheduling, schedule exceptions, unknown-outcome interruption and the full permission/revocation/device-orientation matrix remain manual acceptance items, with automated regression evidence retained.

## Verification after the fix

- Focused restricted search tests: **18 passed** (`search-regression.log`).
- Full Flutter suite: **232 passed** (`tests.log`).
- Static analysis: **No issues found** (`analyze.log`).
- Both changed Dart files formatted; final format check **0 changes**. `git diff --check` passed.
- Android debug ARMv7 rebuilt successfully (`android-build.log`), updated APK installed and actually exercised. `aapt` identity/ABI and `apksigner` debug signature checks passed.
- Updated APK: `D:\Development\Codex_Software_Studio\03-apps\Snowy\build\app\outputs\flutter-apk\snowy-training-only-m2.2-devicefix-20261120-armeabi-v7a-debug.apk`; 83,379,080 bytes; SHA-256 `fb9c5f1444a9678913979d089b5b1b266c7fb14e5181658123c88a22c675a767`. Original named M2.2 APK retained; this new filename identifies the native search fix.

## Limits and handoff

Windows runtime/clean dependency recreation remain unverified. In-process fixture rights, no production authentication/encryption/cloud sync remain unchanged. No medical/financial transaction was performed. The tablet keeps the synthetic patient and appointment for further review; no promise of full clinical readiness.

Additional modified source files relative to initial M2.2: the repository and regression test named above. README/manual/implementation report gain links to this dated follow-up; evidence files are in this folder. No automatic commit. After separate owner review and explicit staging, a possible command is `git commit -m "fix: support restricted search on older Android SQLite"`; it was not executed.
