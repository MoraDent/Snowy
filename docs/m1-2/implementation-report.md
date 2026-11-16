# Snowy M1.2 implementation and verification

Date: 2026-11-16, Africa/Cairo. Owner authorization: START CODING M1.2. Status: implemented bounded training-only increment; stop for owner review. No commit, push, Penpot/recovery action or global settings change.

## What works

The existing Flutter/Cubit/SQLite application now provides a durable synthetic patient-registration and routine duplicate-review journey. [Engineering UI contracts](ui-contracts.md) document the implemented subset and its limits.

1. Default startup explicitly announces a **new isolated synthetic database**, `getApplicationSupportDirectory()/snowy-training-m12.sqlite`. It does not open or transfer records from `snowy-training-m1.sqlite` or `snowy.sqlite`. The M1.1 code/history and previous files are preserved. A fresh known synthetic seed is the only automatic source of training eligibility; an upgrade never certifies old data based on a filename or UI label.
2. The training workbench selects a visibly simulated persona: reception, reviewer, equally scoped alternate, search-only observer or untrusted. Repository guards validate the fixture capability, eligible dataset and selected organization/branch. This is not authentication or production staff authorization.
3. The creator enters the existing shared PatientForm or loads a fixed synthetic scenario. Existing field validation is retained; exact production required fields remain OPEN. Successful verification is possible only for a versioned synthetic case exactly bound to its immutable input. Dependent, altered, unconfigured or higher-risk cases cannot become eligible by ticking a box or counting displayed fields.
4. Preparation persists an operation ID, requesting actor/org/branch, immutable canonical input, fixture/policy version and audit before final completion. A potential match becomes a durable pending review; absent/insufficient evidence escalates and holds creation. No patient row or counter allocation is made while held.
5. Potential-match detection reuses the existing local name/phone search and unions its results. No similarity threshold or production matching policy was invented. A shared phone is only a reason to hold, never proof of identity. Coverage is local and synthetic-accessible only, not organization-wide.
6. Review queue and candidate contracts return only name, stable local reference, birth year and last-four phone digits plus operation/review metadata. No Patient, full phone/DOB/address, medical/visit or financial information enters the review/search UI state. Requesters' own unsent form naturally displays their entered synthetic input; reviewers never receive that form payload.
7. Authorized routine reviewers/alternates record a justified synthetic disposition using optimistic revisions. reviewed/rejected/escalated are distinct and durable. A reviewer cannot register a patient; a reviewed request does not auto-create or imply verified real identity. Disagreement stays held; production resolution rules are unconfigured. Unavailable-reviewer escalation can be handled only by the equally scoped fixture alternate.
8. The creator resumes the **same** operation. Completion rechecks context, fixture policy version/input and candidate snapshot inside one transaction. Changed candidates invalidate prior review. Successful completion writes the patient, original-context provenance, synthetic membership, SN counter, committed outcome and mandatory audit together. Rejection, unknown evidence, disagreement or unsupported risk blocks creation.
9. Same-ID retries return the original outcome; different transport IDs with the identical canonical fixture intent recover a single canonical operation. This deduplicates registration requests, not patient identities. Interrupted preparation and committed-but-unacknowledged completion can be reconciled after process restart. The UI blocks exit/new submission while saving or unknown and retains form input.
10. Higher-risk identity linking, emergency-record linking, corrections, merge and clinical/financial access remain explicitly unavailable.

## Legacy full-data isolation

M1.1's label/warning was not a permission boundary. M1.2 default composition now constructs SqlitePatientRepository with `allowLegacyAccess: false`, guarding **all six** legacy list/profile/visit/appointment/create/update methods before any database access. The full-management UI action is disabled, with an additional method-level guard; no candidate is handed to it. New routes use RegistrationRepository only.

The old screens/forms/repository API remain available solely through explicit trusted developer injection for synthetic regression harnesses (`allowLegacyHarness: true` and a test-owned repository). That flag has no user-facing runtime toggle. Existing legacy workflow assertions remain intact. Someone able to modify the application binary or database is outside this local engineering boundary: no real authentication, encrypted storage or hostile-device security is claimed.

## Approved policy check

Before implementation, reviewed SnowyDesignStudio's current decisions, blueprint, PAT-02 addendum, screen contract and M1 proposal. Controlling clauses: PI-001 four-field disclosure; PI-002 authorized justified duplicate review; PI-006 independent risk-aware evidence, with real evidence combinations still OPEN; PI-007 higher-risk authority/independence; PI-008 equal alternate and hold on absence/disagreement; D-01 separation of search/read/create/review; D-02 original-context/unknown-outcome safety. No production identifier list, similarity score, legal rule, fiscal policy or emergency bypass was invented. Synthetic fixture behavior is not approval of any real-world evidence combination.

## SQLite v4, preserving v3

An ordered **additive** 3 -> 4 migration introduces:

| Structure | Purpose/constraints |
|---|---|
| training_runtime | One eligibility marker, default 0 on upgrade. A fresh explicitly synthetic database may set it to 1 only after its known seed is created. |
| synthetic_patients | Patient-FK allowlist. Fresh synthetic seed and successful M1.2 training registrations only; no backfill for old v3 records. |
| registration_operations | Immutable operation ID/requester/org/branch/input/evidence case/policy version; ready/held/committed, unique resulting patient FK, timestamps and composite branch/org FK. Exact canonical fixture-intent UNIQUE constraint prevents equivalent repeated submissions. |
| identity_reviews | Unique operation FK; request ID; pending/reviewed/rejected/escalated; reason/evidence/candidate-reference metadata; reviewer, disposition, revision and timestamp. |
| registration_audit | Operation FK when applicable, actor/context/action/reason/UTC time; no raw patient/evidence payload. |
| indexes | Operation requester/branch/time and audit operation/time indexes; prior indexes preserved. |

Original patient IDs, SN references, values, child relationships, counters, organizations/branches and provenance are unchanged by migration. Existing UNKNOWN provenance stays UNKNOWN. No reseed or destructive downgrade/recovery handler is added. sqflite's transactional upgrade callback rolls the whole step back on failure. An old v3 binary cannot open a v4 file; retain a verified pre-upgrade backup for any future real migration plan. Actual clinic-file upgrades were not attempted.

Independent synthetic v1/v2 fixtures still test ordered upgrades through v3 into the current schema. A separately authored v3 fixture tests complete preservation, context/provenance/counters, refusal to certify legacy data, FK/integrity checks and injected mid-v4 rollback. Closed-file backups are compared byte for byte and checked read-only before upgrade tests. No clinic database was used.

## Exact source/test/document changes relative to Snowy

Modified existing working-tree files:

| File | Change |
|---|---|
| `lib/app.dart` | Default isolated M1.2 composition; deny legacy repository access; explicit trusted test-harness opt-in. |
| `lib/core/common_widgets.dart` | PatientForm blocked-without-spinner state and explicit new-registration presentation for prefilled fixtures; preserve existing form behavior. |
| `lib/data/local_database.dart` | Additive v4 plus fresh-only synthetic eligibility/membership. |
| `lib/features/patients/data/sqlite_patient_repository.dart` | Guard all legacy APIs; unchanged compatible API and default for explicitly injected legacy regression tests. |
| `lib/features/training/data/sqlite_training_repository.dart` | Reuse allowlisted query against a DatabaseExecutor inside registration transactions; optional synthetic-membership restriction. |
| `lib/features/training/training_workspace.dart` | Expose scoped M1.2 actions, keep full-management route disabled by default. |
| `test/m1_migration_test.dart` | Expect current schema while retaining original preservation/rollback assertions. |
| `test/repository_test.dart` | Remove additive v4 test tables before the existing disposable simulated-v1 downgrade fixture. |
| `test/patient_ui_test.dart` | Explicitly opt trusted synthetic legacy harness into the unchanged old functionality checks. |
| `test/m1_search_test.dart` | Explicit legacy-harness opt-in in its legacy-boundary regression only; restricted-search assertions unchanged. |
| `README.md` | Current M1.2 usage, isolation, security and evidence; retain M1.1 as historical documentation. |

Created implementation:

- `lib/features/registration/domain/registration_repository.dart`
- `lib/features/registration/data/sqlite_registration_repository.dart`
- `lib/features/registration/cubit/registration_cubit.dart`
- `lib/features/registration/registration_screen.dart`

Created verification sources:

- `test/m12_registration_test.dart` — 19 real SQLite/Cubit tests.
- `test/m12_migration_test.dart` — 2 independent v3 upgrade/rollback tests.
- `test/m12_ui_test.dart` — 17 widget tests, including 6 widths x 2 text scales.
- `test/m12_sql_ui_test.dart` — actual UI -> Cubit -> SQLite -> reviewer -> creator end-to-end test, with a live test clock for FFI I/O.
- `test/fixtures/v3_database.dart`
- `test/registration_support.dart` — deterministic UI-only fake; it is not SQL persistence evidence.
- `tool/registration_restart_probe.dart` — write/read in separate test processes.
- `tool/registration_evidence_test.dart` — actual SQLite-backed screen rendering; local Arial/MaterialIcons loading for review only, no font asset copied/installed.

Created delivery documentation/artifacts:

- `docs/m1-2/implementation-report.md`
- `docs/m1-2/ui-contracts.md`
- `docs/m1-2/tests.log`
- `docs/m1-2/analyze.log`
- `docs/m1-2/android-build.log`
- `docs/m1-2/windows-build.log`
- `docs/m1-2/restart-write.log`
- `docs/m1-2/restart-read.log`
- `docs/m1-2/visual-evidence.log`
- `docs/m1-2/previews/registration-form-390.png`
- `docs/m1-2/previews/registration-saved-390.png`
- `docs/m1-2/previews/registration-held-390.png`
- `docs/m1-2/previews/review-pending-1100.png`
- `docs/m1-2/previews/review-reviewed-1100.png`

Ignored/local generated artifacts: `.tooling/m1-2-before/` holds selected pre-edit source/test/README copies plus `tracked-baseline.patch`; `.tooling/m12-restart-path.txt` records the disposable restart database location; a temporary `snowy_m12_restart_*` directory retains the synthetic database/checkpoint between the two process invocations. Existing build/cache directories were updated by tooling. These are neither clinic backups nor committed source. No prior tracked/untracked file was deleted/reset/staged. No dependencies/lockfile/global settings/SDK installation were changed. Git safe.directory exceptions were command-scoped.

## Executed verification and evidence

Existing local toolchain: Flutter 3.47.9 / Dart 3.13.7. Used the project-local wrapper, --no-pub and the existing installed dependencies. No installs/upgrades.

| Verification | Result |
|---|---|
| Pre-edit M1.1 baseline full suite | PASS, 36 tests. |
| Final full `flutter.bat test --no-pub` | PASS, **75 tests**: 36 retained + 19 registration + 2 v3 migration + 17 UI + 1 real SQLite UI journey. See tests.log. |
| `flutter.bat analyze --no-pub` | PASS, no issues. See analyze.log. |
| Changed Dart formatting | Applied; final no-change check recorded below. |
| Separate-process restart probe, write then read | PASS twice. The first process exits before the second starts. Preserves patient identity/values, selected branch, held request/decision and audit; retries the committed operation and resumes the reviewed operation without duplication. See restart-write/read logs. |
| SQLite-backed visual evidence tool | PASS. Five images at verified 390x1000 or 1100x1000. Captures actual form/save/hold/review state on temporary synthetic SQLite, not hand-drawn mockups. |
| `flutter.bat build apk --debug --no-pub --target-platform android-arm` | PASS from final application code; `build/app/outputs/flutter-apk/app-debug.apk`. Other ABIs/release modes not verified. |
| `flutter.bat devices` | Windows/Edge only; no Android device. No APK install/native Android run or Android process-restart claim. |
| `flutter.bat build windows --debug --no-pub` | FAILED: plugins require symlink support. No system setting changed and no successful Windows app execution claimed. |
| DTD discovery / hot reload attempt | Unavailable: no running debug app or DTD. Requested reload reported no connection. |

APK: **81,792,220 bytes**, SHA-256 `E34BA4D9B7BE49711F516293397D72E6946FFC868CE0F13027C0D48A38652354`. Debug training artifact, not a production release.

The real SQLite tests cover invalid input; concurrent/double-click/same-ID/equivalent-new-ID requests; interrupted preparation; lost committed acknowledgement; audit-trigger rollback; immutable input; shared-phone candidates; unresolved blocking; unauthorized and alternate review; rejection/escalation/disagreement/stale revision; changed candidate sets/policy version; unavailable high-risk actions; scoped access; untagged-record exclusion; and durable audit. Expected injected SQLite table collisions in migration tests are rollback evidence, not test-suite failures.

During development, corrected import/test-clock/scrolling harness issues and removed analyzer warnings. The actual-UI verification also checks canonical empty optional form values and ensures a prefilled synthetic scenario is shown as new registration, not editing an existing patient. No failing test was removed, skipped or weakened to achieve the final results. Reviewable screenshots are Flutter test-host rendering with a local review font; they do not establish native device typography/accessibility, authentication, central identity or clinical validity.

## Remaining security/identity limitations

- This is a training workbench. Anyone operating it can choose a simulated persona; it is not a credentialed or hostile-user security system. The repository guards and disabled full-data routes enforce the engineering boundary, not real staff authentication or central grants.
- The app cannot certify arbitrary imported/old data as synthetic. Old v3 files remain ineligible for these new workflows after upgrade, even if named like a training file. No automatic move/import, data deletion or clinic upgrade occurred.
- Production identifier independence, sensitive-risk criteria, actual matching thresholds, reviewer independence/availability/routing, disagreement resolution, authentication/revocation and real authorization remain OPEN. Only immutable synthetic catalog cases can complete; arbitrary/modified cases remain held. reviewed never means centrally verified.
- SQLite operation inputs are local plaintext synthetic demographics. Audit is local and mutable by a database owner; timestamps are not independently trusted. Encryption, retention, secure evidence storage, tamper resistance and hostile-device protection are not implemented.
- Search is local synthetic coverage only and has no organization-wide completeness, central identity uniqueness or large-database performance guarantee. Local UUID/SN references are not globally authoritative.
- Registration-intent deduplication depends on the same ID or the exact canonical fixture input/evidence case. Semantically similar but changed input is a separate held request, not an automatic identity merge. No durable registration draft editing, withdrawal/cancellation, cross-device concurrency or sync is claimed.
- No medical/financial profile, identity edit/link/merge, restricted emergency record or clinical/financial/inventory finalization was enabled by M1.2.
- Test-host process restarts are executed evidence; installed Android app restart and Windows native execution remain unverified. No Android device was available, and Windows still requires an external toolchain/settings fix. No global fix was attempted.

## Recommended M1.3 scope — not started

First demonstrate this APK on an attached isolated Android test device, including kill/relaunch, recovery and requester/reviewer/resume behavior. Then add a separately scoped administrative-only patient overview with explicit read capability and default-denied clinical/financial content, plus review/operation usability improvements. Resolve real evidence/grant/retention and authentication boundaries before any production identity workflow. Keep high-risk linking/correction/emergency work blocked until its independent requirements are approved. No automatic phase progression or Penpot work.

## Final preservation and delivery checks

- `dart.exe format --output=none --set-exit-if-changed`: PASS, 22 changed/new Dart files, zero formatting changes.
- `git diff --check`: PASS. Existing CRLF conversion notices are informational.
- Every unrelated tracked diff section was compared with the pre-M1.2 baseline patch and is unchanged, including dependencies/lockfile, VS Code and prior dashboard/patient-screen work.
- Local Markdown links in README and both M1.2 reports were checked and resolve.
- PNG dimensions verified directly: three images 390x1000 and two images 1100x1000. All five were visually inspected. The separate screenshots and probes passed; none constitutes installed Android/Windows runtime evidence.
- No commit or push performed. Because this checkout includes substantial prior uncommitted/untracked work, any later commit must review and stage the intended files/dependencies explicitly; no blanket staging was performed.
