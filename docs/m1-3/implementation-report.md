# Snowy M1.3 implementation and verification

Date: 2026-11-16, Africa/Cairo. Owner authorization: START CODING M1.3. Status: bounded training-only administrative profile implemented; stop for review. No commit/push, Penpot/recovery change, package installation or global tooling change.

## Implemented behavior

The existing Snowy application now has a **separate administrative-read contract, Cubit and screen**, connected to restricted search by an explicit request action. [UI contract](ui-contract.md) records its scope and acceptance evidence.

- Default startup remains the isolated `snowy-training-m12.sqlite` database. SQLite stays at **v4**; LocalDatabase, schema, seeds, migrations, patient/reference/counter rules and default database filename are unchanged. Existing isolated M1.2 training registrations remain usable. Neither `snowy.sqlite` nor the M1.1 database is opened, transferred or migrated by this increment.
- The new `admin-reader` fixture persona has restricted search plus a distinct administrative-read capability. Reception, reviewer, equally scoped alternate, observer, untrusted and unknown personas lack that capability. Administrative read grants neither create/review nor clinical/financial permissions. This is an explicitly labelled simulator, not authenticated staff authorization.
- Selecting a search result still only selects a possible match and does **not** read a profile or verify identity. A separate `طلب عرض الملف الإداري — صلاحية مستقلة` action requests the new route. The route passes only the local reference; no client-supplied verified/authorized flag exists.
- Repository checks run even for direct method/screen calls: the separate capability, eligible synthetic dataset and selected branch/org are checked before patient lookup and again inside the read transaction. The lookup is bound and restricted to the synthetic-patient allowlist. Unauthorized requests return a data-free denial for both existing and missing references.
- A profile becomes available only when its already stored M1.2 synthetic identity context is sufficient: committed operation, current supported fixture/policy version, original training branch provenance, exact current patient/input binding and an existing review, if any, still carrying its supported reviewed decision. A selected seed, UNKNOWN origin, uncommitted request or modified input/policy/provenance/review is not silently treated as resolved.
- This gate is reuse of the existing **synthetic engineering fixture**, not a newly invented real-world evidence rule. No real identifier list, similarity threshold, central identity acceptance, emergency resolution or automatic merge was added.
- The profile DTO contains exactly **name, local reference, birth year and last-four phone digits**. This intentionally stays within the conservative approved identity-result allowlist while broader administrative disclosure remains open. It contains no full Patient, full phone/DOB/address, medical history, visits, plans, balances or financial data.
- Loading, ready, not-found in allowed synthetic coverage, permission-denied, identity-unresolved, context-unavailable and recoverable-error states are explicit. Non-ready states carry no profile DTO. Cubit reload clears previous data immediately, ignores late responses and stops emitting after closure. Replacing the reference/repository replaces the Cubit to prevent reuse of an old grant.
- Successful reads and unresolved outcomes are audited locally using the existing v4 audit table, correlated to the original operation when known. A mandatory read-audit failure prevents returning the profile. No protected values are placed in those audit payloads.
- The legacy full-data screens/repository remain disabled by the unchanged M1.2 default composition. The new screen offers no edit, clinical/financial destination, linking, correction, merge, export, print or emergency activation. The explicit return action restores retained search/selection context.

## Policy and source verification

Read the current M1.1/M1.2 implementation reports and current SnowyDesignStudio decisions, blueprint and PAT-03 controlling identity addendum before coding. Relevant requirements: PI-001 four-field disclosure; PI-002 separation of selection/review/resolution; PI-006 no counting display fields as evidence; PI-007/008 separation of higher-risk authority/alternate/escalation; D-01 separate search/read/create/review/clinical capabilities; D-02 original-context safety. PAT-03 explicitly requires separate read authorization and resolved identity context. The historical profile layout and broader disclosure remain in review, so this implementation adds no extra demographics or clinical entitlement.

No approved policy was reopened or replaced. The owner explicitly authorized this coding increment; that does not resolve production evidence, authentication, grants, retention, legal or clinical validation.

## Exact authored file changes relative to Snowy

Modified:

| File | Change |
|---|---|
| `lib/features/registration/data/sqlite_registration_repository.dart` | Implements the separate AdministrativeProfileRepository; independent read capability, new persona search access, guarded projected read and mandatory audit. Existing registration/review/idempotency methods remain intact. |
| `lib/features/registration/registration_screen.dart` | Announces M1.3, explains continued use of the same training database and offers the new administrative-only fixture persona. |
| `lib/features/training/training_workspace.dart` | Adds the explicit profile request after candidate selection; never opens a profile merely by selecting. Legacy route stays disabled by default. |
| `README.md` | M1.3 usage, scope, training grant and current evidence; earlier milestone documentation retained. |

Created implementation:

- `lib/features/administrative_profile/domain/administrative_profile_repository.dart`
- `lib/features/administrative_profile/cubit/administrative_profile_cubit.dart`
- `lib/features/administrative_profile/administrative_profile_screen.dart`

Created verification sources:

- `test/m13_profile_test.dart` — 16 real SQLite/repository/Cubit tests.
- `test/m13_profile_ui_test.dart` — 18 widget tests, including 6 widths x 2 text scales.
- `test/m13_workflow_test.dart` — real UI -> registration/review -> restricted search -> administrative profile end-to-end test.
- `tool/administrative_profile_restart_probe.dart` — two separate process invocations against a disposable synthetic database.
- `tool/administrative_profile_evidence_test.dart` — actual SQLite-backed Flutter rendering for review.

Created delivery artifacts:

- `docs/m1-3/implementation-report.md`
- `docs/m1-3/ui-contract.md`
- `docs/m1-3/tests.log`
- `docs/m1-3/analyze.log`
- `docs/m1-3/android-build.log`
- `docs/m1-3/restart-write.log`
- `docs/m1-3/restart-read.log`
- `docs/m1-3/visual-evidence.log`
- `docs/m1-3/previews/selected-candidate-390.png`
- `docs/m1-3/previews/administrative-ready-390.png`
- `docs/m1-3/previews/administrative-ready-1100.png`
- `docs/m1-3/previews/administrative-denied-390.png`
- `docs/m1-3/previews/identity-unresolved-390.png`

Ignored/local verification artifacts: `.tooling/m1-3-before/` holds complete pre-edit copies of lib/test/tool plus README and the tracked baseline diff; `.tooling/m13-restart-path.txt` records the generated temporary `snowy_m13_restart_*` database/checkpoint directory. Flutter also updates ignored build/cache outputs, including the APK. These are synthetic fixtures/source snapshots, not backups of any clinic database. No previous source/test/document/recovery file was deleted/reset/staged, and no prior milestone report/image was rewritten.

## Executed checks

Local existing toolchain remains Flutter 3.47.9 / Dart 3.13.7. Used the project wrapper, existing dependencies and --no-pub. No installs or upgrades.

| Check | Actual outcome |
|---|---|
| Pre-edit full regression baseline | PASS, 75 tests. The later emulator-discovery command separately returned unavailable; that does not indicate test failure. |
| Final `flutter.bat test --no-pub` | **PASS, 110 tests**: 75 retained plus 16 profile/repository/Cubit, 18 profile/navigation/layout and 1 complete real-SQLite UI workflow. See tests.log. |
| Final `flutter.bat analyze --no-pub` | PASS, no issues. See analyze.log. |
| Changed Dart formatting | Applied; final no-change check recorded below. |
| Write/read profile restart probe | PASS in two separate Flutter-test processes. The first process exits before the second starts. Stored patient ID/reference/four-field projection, selected context, read audit and idempotent registration remain intact; creator still lacks profile read and seed identity remains unresolved. |
| SQLite-backed preview tool | PASS. Five images, dimensions checked: four 390x1000 and one 1100x1000. The search selection image proves no profile read has occurred; ready/denied/unresolved render the actual repository outcomes. |
| Android ARM debug build | PASS from final application source: `flutter.bat build apk --debug --no-pub --target-platform android-arm`. Other ABIs/release modes not verified. |
| Android device discovery | `flutter.bat devices` listed Windows and Edge only; no Android device. |
| Emulator discovery | `flutter.bat emulators` reported unable to find emulator sources. No emulator/device was installed or configured. |
| Installed Android app run/kill/relaunch | **NOT VERIFIED**: no connected device or existing emulator. Test-host restart evidence is not an installed APK run. |
| Windows application execution/build | NOT RUN in M1.3. The earlier M1.2 symlink/toolchain blocker is historical evidence, not freshly reproduced here. No Windows tooling or global setting was modified. |
| DTD discovery / requested hot reload | Unavailable: no running debug app or DTD; the reload call reported no connection. No success claimed. |

Final APK: `build/app/outputs/flutter-apk/app-debug.apk`, **81,805,569 bytes**, SHA-256 `9527A3E4F2DD3579E42FAC596AA9F3D1AD016108AF5A2516367C41E43FBBCFF4`. Debug synthetic training artifact, not a production release.

The retained suite exercises v1 -> v2 -> v3 -> v4 and v3 -> v4 upgrades using independent synthetic historical fixtures and verified closed-file backups, legacy preservation, rollback, counters, patient relationships, repeated/concurrent/interrupted registration, identity review and audit failure. LocalDatabase and prior tests are unchanged by M1.3; no new schema or migration was needed.

New tests cover authorized/unauthorized/default-denied reads; observer/reviewer/alternate separation; minimum DTO shape; direct-route attempts; selection without read; unknown legacy identity; unavailable/untagged references; absence of clinical/full-phone content; changed identity/policy/origin/review binding; context/dataset denial; mandatory read-audit failure; connection restart; stale Cubit results; replacement of an authorized repository with a denied one; and rendering/semantics at 390/699/700/849/850/1100 with text scales 1/2.

The complete real-SQLite UI test registers a shared-phone case, obtains a separate reviewer decision, resumes with the creator, selects an unresolved seed, receives no profile, then selects the committed new reference and explicitly requests a four-field profile with the administrative persona. A direct reviewer route is denied and no patient is duplicated.

Early harness issues were fixed without removing/weakening assertions: the live bootstrap requires a frame between context restoration and search-Cubit creation; the back action is now explicit and tested. Starting a second Flutter invocation while another process held sqlite3.dll also caused a transient native-assets file-lock failure. Final Flutter tool invocations ran sequentially and all listed final checks passed. The older migration tests intentionally print SQLite collisions to prove rollback; these are expected test evidence, not suite failures.

## Runtime and security limitations

- Role selection is a **training simulator**, not credentials or production authorization. Repository enforcement is real within that composition, but a user can select a simulated persona. Local hostile-user/device security, remote grants, credential verification and revocation freshness remain unimplemented.
- Identity eligibility is exact persisted synthetic fixture binding. It is not a real verification rule or a blanket approval of arbitrary new patients. Any mismatch in the captured input/provenance/policy/review fails closed; even an eventual legitimate demographic change would require a separately approved correction/review design.
- Existing synthetic seed/UNKNOWN records remain unresolved. No old patient was automatically classified, verified, assigned to a branch or given access rights. Broader administrative demographics, real evidence criteria, matching thresholds and authorization policies remain open.
- Local SQLite and audit remain plaintext/mutable by an OS/database owner; no encryption, tamper-proof audit, retention/key policy, centralized identity or cross-device authorization/sync is claimed.
- The API only covers the explicit local training scope. It makes no organization-wide completeness, production cross-branch authorization, clinical entitlement, full-phone, medical-history or financial-access claim. Search and read state never contain full Patient objects through this new route.
- The unchanged legacy full-data APIs are disabled by default and retained only behind trusted developer/test injection. No user-facing legacy enable switch or clinical bypass was added.
- Native installed-device execution/restart, native assistive technology, keyboard/rotation and native font rendering remain unverified. Preview rendering loads a local review font without bundling/installing it; it is not a native typography or license approval claim.
- No Penpot/recovery artifact, global Windows/Flutter/Dart/Codex setting, dependency graph, authentication/backend or imaging engine was changed. No commit/push performed.

## Recommended M1.4 review scope — not started

Prioritize an attached Android test device or already provisioned emulator for installed-app acceptance: same training database through kill/relaunch, requester/reviewer/admin-reader transitions, unknown/error recovery, keyboard/text scaling and restricted-data checks. Then improve pending-review/recovery usability and exercise fixture permission changes/revocation with fail-closed refresh, keeping clinical/financial routes unavailable. Real authentication/grants/evidence/retention and sensitive corrections/linking/emergency work require their separate unresolved decisions. No automatic implementation or phase progression is authorized by this recommendation.

## Final delivery checks

- Formatting check: PASS, 11 changed/new Dart files, zero changes.
- `git diff --check`: PASS; pre-existing CRLF notices are informational.
- Every unrelated prior lib/test/tool file matches its pre-M1.3 snapshot byte for byte. Every unrelated tracked diff section also matches the baseline, including dependency/lockfile and editor/platform work. SQLite schema source and all previous tests/tools remain unchanged.
- Local README/report/UI-contract links resolve. All five PNGs were visually inspected and dimensions verified; no full phone/clinical/financial values appear in profile/denied/unresolved presentation.
- No staging, commit or push. A later commit must review and stage intended changes explicitly because this checkout contains earlier uncommitted/untracked work.
