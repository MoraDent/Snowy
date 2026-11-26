# Manual M2.1 Android acceptance (PENDING)

Use only the separately packaged TRAINING ONLY app and synthetic fixtures. Do not copy any clinic database. No device runtime success is inferred from host tests/build.

1. Launch `Snowy TRAINING ONLY M2.1`, select the reception training persona and the single training organization/branch.
2. If no eligible synthetic identity exists, register the unchanged `independent-new` fixture using the existing registration workflow. Save its SN reference.
3. Return to restricted search and select that reference. Check that selection alone creates nothing and exposes only the existing four-field identity projection.
4. Request `طلب حجز موعد — فحص أهلية مستقل`. Confirm training/local-only scheduling coverage and eligibility before the form appears. A seed UNKNOWN record such as SN-1001 must be refused.
5. Explicitly select the current training branch, choose date/time and enter a duration from 1 to 480 minutes. Save once. Confirm locally saved/non-central wording and operation ID. Repeated taps must not create duplicates.
6. Create an overlapping new booking and expect the training-lane conflict. Try the previous booking's exact ending time and expect adjacency to be allowed. No override or real clinician availability is promised.
7. Force-stop ONLY `com.example.snowy_clinic.training` without clearing storage; reopen and explicitly select the persona/context/patient again. Verify the same booking/operation and audit remain. Requesting the identical intent again must return the original operation.
8. If an interrupted outcome is reproduced, use safe query before any explicit retry. Unknown state must block blind submission/back navigation. Lose/restore the original simulated branch context and verify protected content clears, then reloads only after validation.
9. As admin-reader/reviewer/observer/untrusted, verify booking is unavailable/denied. Confirm no attendance, visit, clinical-session, treatment or charge was created.

Record device/Android/ABI/APK SHA-256, date, tester and observed screenshots. Native runtime, process restart, keyboard, rotation and accessibility remain pending until actually performed. Windows symlink support/environment recreation and production security/encryption remain outside this milestone.
