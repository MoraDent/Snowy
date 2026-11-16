# Snowy M1.1 implementation and verification

Date: 2026-11-16, Africa/Cairo. Scope: the owner's attached START CODING / M1.1 request. This implements only its five bounded parts, not all later M1 acceptance criteria in the broader proposal. Stop for review after M1.1. No commit or push performed.

## Outcome and user workflows

- Default application composition opens a dedicated local **synthetic training** database, `getApplicationSupportDirectory()/snowy-training-m1.sqlite`. The startup screen explains this before selection. It does not open, copy or upgrade the existing `snowy.sqlite` clinic database. Existing LocalDatabase callers retain the original default filename.
- Startup goes through TrainingCubit -> TrainingRepository -> SQLite, with loading, choose-branch, ready and recoverable-error states. There is one fixture organization and one fixture branch. Explicit selection persists; close/reopen restores it. No automatic selection, production authentication, central membership or permission grant is inferred.
- The default workspace is restricted local candidate search. It supports existing normalized name/reference/phone matching, displays LOCAL COVERAGE ONLY, and warns that coverage includes unknown-origin local records and does not establish absence at another branch.
- IdentityCandidate contains exactly name, stable local reference, birth year and last-four phone digits. The SQL SELECT itself projects only these values; a complete phone may participate in a bound WHERE expression but is never materialized in this search repository. No Patient, full DOB, address, visits, appointment details or financial content enters CandidateState. Local references are not globally unique identity proof.
- Choosing a candidate only shows a separate possible-match/unverified state. It does not open a profile, confirm identity, link or merge records. No production evidence rule or document requirement is invented.
- Existing patient creation/editing/profile/dashboard functionality is preserved behind a separate explicit **full training data management** action and warning. No selected candidate is passed to that route. A visible training banner explains full-data access. This is a synthetic-data legacy workflow, **not** an administrative permission system or an authorized production profile. Real clinic data must not be used here.
- Legacy PatientsCubit and DashboardCubit providers remain lazy. The default restricted workspace never reads them. Tests substitute full-record repositories that throw on any list/profile/visit/appointment access and prove zero such reads during search and candidate selection.
- Branch changing is not offered inside the ready workspace or open editor. Existing editor dirty-exit and duplicate-tap guards remain unchanged. Durable operation reconciliation is deferred to a later increment.

## Exact authored file changes, relative to Snowy

Modified existing working-tree files (including files that were already untracked):

| File | Change |
|---|---|
| `lib/app.dart` | Dedicated training database, injectable TrainingRepository, default TrainingWorkspace; preserve existing repository ownership and Cubit/navigation composition. Non-SQLite test repositories retain the existing UI harness when no training repository is injected. |
| `lib/data/local_database.dart` | Add filename option, schema version 3 and ordered additive migration. |
| `lib/features/patients/data/sqlite_patient_repository.dart` | Atomically insert provenance metadata with a new patient; existing read/update API remains compatible. |
| `test/repository_test.dart` | Update the original simulated-v1 regression fixture to remove additive v3 tables before lowering its disposable schema; retain existing data-preservation assertions and expect the current schema version. Independent historical fixtures are also added below. |
| `README.md` | Document startup, dedicated database, restricted/full training boundary and schema v3; preserve earlier documentation. |

Created:

| File | Purpose |
|---|---|
| `lib/features/training/domain/training_repository.dart` | Minimal candidate DTO, training branch value and repository contract. |
| `lib/features/training/data/sqlite_training_repository.dart` | SQLite branch selection/restore and allowlisted local search projection. |
| `lib/features/training/cubit/training_cubit.dart` | Bootstrap, persisted selection, restricted search and stale-result protection. |
| `lib/features/training/training_workspace.dart` | RTL startup, restricted search, possible-match feedback and explicit legacy training route. |
| `test/fixtures/historical_database.dart` | Independently authored synthetic v1/v2 DDL and verified pre-upgrade backups. |
| `test/m1_migration_test.dart` | Six tests for fresh creation, both upgrade paths, rollback and relationship/transaction integrity. |
| `test/m1_search_test.dart` | Seventeen contract, SQL, Cubit and widget tests including semantics disclosure and responsive layout. |
| `docs/m1-1/implementation-report.md` | This delivery and limitations record. |
| `docs/m1-1/previews/search-390.png` | Synthetic Flutter widget rendering at phone width. |
| `docs/m1-1/previews/search-1100.png` | Synthetic Flutter widget rendering at wide width. |

Local ignored verification artifacts: `.tooling/m1-1-before/` holds copies of the five pre-edit files listed above, `status.txt` and `tracked-baseline.patch`; `.tooling/m1_preview_test.dart` renders the screenshots. Build/test tools also write ignored `.dart_tool`, `.tooling` cache and `build` outputs. These are not source deliverables or backups of any clinic database. The preview harness uses the locally installed Arial font and the cached MaterialIcons font without copying font files into the repository.

No Design Studio, Penpot or recovery files were edited. No source reset/deletion/staging, dependency graph/lockfile change, SDK edit, global configuration change, install/upgrade, Git commit or remote push was performed. Git's ownership exception was command-scoped only.

## Schema v3 and migration behavior

The original patients, counters, visits and appointments tables and the v2 patients_name index remain intact.

| New table/index | Contract |
|---|---|
| organizations | Local fixture ID/name, is_training constrained to 1. No central identity binding. |
| branches | Local ID/name, organization FK; composite UNIQUE(id, organization_id). |
| local_branch_context | One optional singleton selection; required branch/org composite FK and training marker. This is device-local selection only. |
| patient_context | One metadata row per existing patient at migration; patient FK, nullable organization/origin branch, provenance and metadata recording time. UNKNOWN requires both scope columns NULL. TRAINING_ORIGIN requires both populated and valid org/branch FKs. |
| patient_context_origin | Index on organization_id/origin_branch_id. |

- Version 1 -> 2 -> 3 and 2 -> 3 run through the real ordered upgrade callback. Fresh creation follows existing v1 creation/seed plus both upgrades. Seed is never run on upgrades or reopen.
- All migrated patient provenance is UNKNOWN, including seed-like IDs; selecting the training branch never updates those rows. The timestamp records creation of the new metadata, not a historical care date or an identity review.
- A new patient created through the retained training workflow receives TRAINING_ORIGIN only when a persisted training context exists in the same transaction; otherwise its origin stays UNKNOWN. An edit leaves its provenance untouched. No existing clinical row is rewritten or re-attributed.
- Patient ID, local SN reference, creation/update values, optional values, archive status, clinical/appointment relationships and non-default file counters are preserved. Local UUIDs and SN numbers do not prove organization-wide identity.
- sqflite's transactional creation/upgrade callbacks provide atomic migration; no nested upgrade transaction, destructive downgrade, delete-on-failure or reseed recovery is added. Failure leaves the previous schema version/data intact and is surfaced to the UI.
- Patient insert, file-counter increment and new metadata insert share one transaction. A forced metadata failure rolls all three back.
- Before each upgrade fixture, its connection is closed, an independent file copy is compared byte for byte, and its version plus PRAGMA integrity_check/foreign_key_check are verified through a read-only connection. Tests operate only on disposable synthetic temporary files. No clinic database was accessed.

## Executed verification

Local SDK: Flutter 3.47.9 stable / Dart 3.13.7. Existing package constraints: Dart ^3.9.0 / Flutter >=3.35.0. Existing Java 17 and Android SDK 36 are available. No packages were added or upgraded; all Flutter commands used the project-local wrapper and --no-pub where supported.

| Check | Actual result |
|---|---|
| Baseline `flutter.bat analyze --no-pub` | PASS, no issues. |
| Baseline `flutter.bat test --no-pub` | PASS, 13 existing tests. |
| `dart.exe format` on the changed Dart sources/tests | Executed; final formatting check recorded separately below. |
| Focused migration + repository suite | PASS, 11 tests. |
| Full `flutter.bat test --no-pub` | PASS, 36 tests (13 retained + 6 migration + 17 restricted-search). |
| Final restricted-search rerun after analyzer API cleanup | PASS, 17 tests. |
| Final `flutter.bat analyze --no-pub` | PASS, no issues. An earlier deprecated test API warning was corrected. |
| `flutter.bat build apk --debug --no-pub --target-platform android-arm` | PASS; current output `build/app/outputs/flutter-apk/app-debug.apk`. SDK XML-version warning remains; no toolchain upgrade was attempted. Only this ABI/build mode is established. |
| `flutter.bat build windows --debug --no-pub` | FAILED: plugin build requires Windows symlink support. Doctor independently reports missing MSVC/CMake/Windows SDK components. No settings or toolchain changed. |
| `flutter.bat doctor -v` / `flutter.bat devices` | Ran. No Android device connected; Windows and Edge listed. Web is outside this native SQLite increment. |
| DTD discovery and requested hot reload | Unavailable: no running debug app/DTD process. Hot-reload call reported no DTD connection; no success claimed. |
| Native launch and full process restart | NOT RUN: Windows build blocked; no Android device. SQLite close/reopen tests are not a substitute for device process-restart evidence. |
| Widget screenshots | Rendered successfully and visually inspected at 390 and 1100 pixels using synthetic repository fixtures. Not native screenshots or clinical validation. |
| `git diff --check` | PASS; only existing CRLF conversion notices. Final source/metadata review recorded below. |

Migration tests assert all original values, unchanged IDs/references/counter, archived/null/filled cases, linked records, no reseed, v3 indexes, FK/integrity PRAGMAs, second reopen and counter continuation. A synthetic pre-existing table-name collision intentionally fails after the first additive DDL; both historical-version tests verify full schema/version/data rollback. The expected SQLite error printed during these tests is injected evidence, not a suite failure.

Search tests cover normalized Arabic/Persian digits and formatted partial phone lookup, bound malicious-looking input, persisted context, bootstrap/select/search failure and retry, stale asynchronous responses, selection reset, the four-field-only contract, zero full-record repository reads and semantics allowlisting. The new search renders without Flutter exceptions at widths 390/699/700/849/850/1100 and text scales 1/2. Existing form/search/edit/navigation/dirty-exit regression tests remain intact. Early development failures in the new test harness (missing model import, semantics disposal and scrolling) were corrected; final suites pass.

## Compatibility risks and unverified work

1. The isolated training file is an explicit behavior change: old clinic records will not appear in default startup. No data was moved or deleted. An actual clinic-file upgrade needs a separately reviewed independent backup and recovery check; current migration evidence uses synthetic historical fixtures only.
2. Old v2 binaries cannot open a v3 file without downgrade support. Do not point an old application at the upgraded file; there is no automatic down migration or restoration/reconciliation workflow.
3. The old full-data training management workflow intentionally retains its existing full profile, saved visits and identity edits. Its warning is not access control. Administrative/clinical permissions, independent identity verification, restricted correction, audit, durable registration operation reconciliation and review holds are later M1 work, not implemented by M1.1. This build is not suitable for real patient use.
4. Search is local-installation-wide, including records whose historical organization/branch is unknown. It is not real cross-branch search, branch-access filtering, canonical identity matching, cloud sync or LAN continuity. No legal/fiscal/clinical validation is claimed.
5. Search currently has no pagination or performance evidence for large databases; normalization expressions can scan local rows. Candidate projection and state are minimized, but this is not a production scaling claim.
6. No Android device execution/restart, Android ARM64/x86_64 build, native accessibility/device keyboard, Windows native runtime or imaging evidence is established. Widget text/layout/semantics checks do not prove all native behavior.
7. The screenshot harness uses a locally available font solely for review. No new font asset/license or native-font equivalence is claimed. No stable golden baseline was approved.
8. This is one training organization/branch fixture. Context switching, central provisioning, production authorization and real identity-evidence criteria remain unavailable.

## Recommended M1.2 review scope

First attach an Android test device and demonstrate isolated synthetic startup, selection, patient creation and full process restart with the current APK; verify the saved context and original/new provenance. Then implement separately injected synthetic administrative-read versus clinical-read capabilities, while keeping the full legacy workflow explicitly training-only. Add the bounded registration operation/review-hold contracts and failure reconciliation from the broader M1 proposal only after reviewing that next increment. Real identifier evidence combinations and production grants remain undecided; do not invent them. No automatic phase progression or Penpot work.

## Final artifact and preservation checks

- Final `dart.exe format --output=none --set-exit-if-changed` covered 11 changed/new Dart files: PASS, zero changes.
- Final `git diff --check`: PASS. The pre-existing CRLF notices are not whitespace errors.
- Compared every unrelated tracked diff section with the saved pre-edit patch: unchanged. Existing dependency/lockfile, VS Code, shared widget, dashboard and legacy patient-screen edits remain the owner's prior changes.
- Android ARM debug APK: 81,743,355 bytes. SHA-256: `CCBAF16C93221754FEBFCFE236068F43EC891A6B714511B583588F0B404792AA`.
- Reviewed both generated PNGs: Arabic RTL, readable local-coverage warnings, four-field candidate presentation and explicit full-training route. These images do not establish native persistence or authentication.
