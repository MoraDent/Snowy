# Snowy TRAINING ONLY M1.4 — manual Android acceptance

Status: **manual installed-device verification PENDING**. These are expected outcomes, not a passed device test. Automated Flutter/SQLite evidence is documented separately.

## Build and installation boundary

- Expected launcher label: `Snowy TRAINING ONLY M1.4`.
- Dedicated package: `com.example.snowy_clinic.training`; namespace/activity remain under the existing source package.
- Expected version name: `0.1.0-training-m1.4` (based on the current project version).
- Debug training APK: `build/app/outputs/flutter-apk/app-debug.apk`, ARMv7/`armeabi-v7a`. Device must support this ABI. Other ABIs are not established by this build.
- Use a dedicated test device or existing test emulator. Enter synthetic fixtures only. Do not uninstall/clear storage of any clinic application, copy a clinic database, or test with real patient records.
- The new `.training` package has a separate Android data sandbox. Earlier `com.example.snowy_clinic` app data is preserved but **not imported** into this installation. This is deliberate isolation, not data loss or migration.
- If installing with adb, first confirm the exact package/ABI on the artifact inspection log, then use the project-local adb and this training APK only. No device was installed/configured automatically by this milestone.

## Short acceptance script

Record device model, Android version, supported ABIs, APK hash, tester/date and observed results for each step. If a step cannot be exercised, mark it pending/failed; do not infer success from the APK build.

1. **Launch.** Open `Snowy TRAINING ONLY M1.4`. Confirm the landing screen says `TRAINING ONLY` and identifies role simulation. No patient profile opens automatically.
2. **Choose training context.** Select `موظف تسجيل تدريبي`, then the single known local training organization/branch if no selection is saved. Confirm local-only coverage. This is not a production login or central branch grant.
3. **Register synthetic data.** Open registration and choose `أدلة مستقلة صناعية — سجل جديد`. Save once. Record the operation ID and local reference. Expect `محفوظ محليًا — غير مسجل مركزيًا`. Repeated taps/return/reopen must not create another record for the same immutable fixture intent. On a reused training installation, the original canonical operation may be returned.
4. **Search.** Return to the role chooser and choose `قراءة إدارية فقط — شخصية تدريب`. Search the recorded reference/name. Results show name/reference/birth year/last-four phone only. Select the candidate; **no profile should open** yet.
5. **Read with the separate permission.** Press `طلب عرض الملف الإداري — صلاحية مستقلة`. Expect only the four allowed fields and training/local-only labels. No full phone/DOB/address, medical visits, treatment plans, balance or financial content. Open a seed reference such as `SN-1001` separately and expect `الهوية غير مؤكدة`, not a confirmed ordinary profile.
6. **Revoke while open.** In the open profile, press `سحب صلاحية القراءة الإدارية الآن`. Expect immediate removal of the patient card/reference and a permission-denied message. Back/forward or another explicit read with this same session must remain denied. A late loading response must not restore the card. There is no in-session regrant button.
7. **Fully stop and reopen.** Return to the launcher, force-stop **only** `com.example.snowy_clinic.training`, then reopen it. Do not clear its storage. Expect the role chooser, not restored protected patient content. Choosing a role explicitly issues a **new simulation session**; the prior session's revocation is not a production-wide permanent revocation service.
8. **Confirm persistence and pending recovery.** As the creator, reopen saved operations. Confirm the same original reference/operation and saved branch; no duplicate patient was created on startup. For a pending case, submit `شخص صناعي مختلف بهاتف مشترك — يحتاج مراجعة`, record its operation/review IDs, close/reopen, and confirm the request is still held/pending without automatic patient creation. A prepared-but-interrupted operation must be offered for explicit same-ID resume, not automatically resubmitted.

## Additional hardening checks

- **Unknown outcome:** if the process is stopped during a save/decision, revisit the durable operation/request after reopening. Display its actual stored state/audit before any explicit action. A locally committed patient/decision must be reconciled, not submitted blindly again. If the timing does not reproduce the unknown state, mark that manual scenario unverified; the separate-process automated probe covers deterministic cases.
- **Routine review:** as the reviewer/alternate, review the shared-phone fixture. Review alone creates no patient or read grant. Repeat the same review outcome: revision/audit must not duplicate. A conflicting payload for the same request revision must fail. The creator then explicitly resumes the existing registration.
- **Lost context:** while a profile/search is active, press `محاكاة تغيير/فقد سياق الفرع`. Expect all candidate/selected/profile content to disappear. Restore only the original training context, then request a fresh read/search. No other branch is authorized and no patient provenance changes. This simulates an unavailable/unsupported context; it is not a multi-branch synchronization implementation.
- **Authorization invalidation:** press `إبطال جلسة التدريب`; subsequent protected reads/routes must deny. Start a new role session explicitly if continuing tests.
- **Protected routes:** use the search/request route as reception/reviewer/search-only; the administrative profile must deny. Review approval never grants administrative or clinical access.
- **Layout:** test phone/tablet, rotation, keyboard, RTL/mixed references and large system text. Automated logical-width/text-scale tests do not replace these native observations.

## Recording and closure

Attach observed screenshots/logs for ready, revoked, lost-context, pending-after-restart and reconciled outcomes. Record failures and retain the synthetic installation for investigation; do not delete a database as a recovery method. M1 may receive **conditional engineering closure only**, with installed Android runtime acceptance still pending until this script is actually executed successfully and reviewed. No production/clinical readiness or verified Windows execution follows from this script or the automated tests.
