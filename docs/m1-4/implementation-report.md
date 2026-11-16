# Snowy M1.4 implementation and verification

Date: 2026-11-16, Africa/Cairo. Owner authorization: START CODING M1.4. Status: implemented and verified within the local synthetic training scope; stop for owner review. No commit/push, production authentication, cloud sync, Penpot/recovery changes, real-clinic database access, dependency changes or global tooling changes.

## Behavior and policy boundary

The existing Flutter -> Cubit -> repository -> SQLite flow remains. Current M1.1-M1.3 reports and the applicable SnowyDesignStudio blueprint, decision register and PAT-03 identity addendum were read before implementation. D-01 separate permissions, D-02 original-context/unknown-outcome safety and PI-001 four-field disclosure remain the controlling boundaries. No production matching threshold, identity evidence or branch grant was invented.

- A shared in-process training session now notifies active profile/search/registration Cubits of revocation, invalidation or unavailable branch context. They immediately clear protected state and invalidate outstanding response generations. The repository rechecks the session, actor, synthetic eligibility and original branch on protected reads; transactions also gate their returned results against session changes. Late responses cannot rehydrate those views.
- The training toolbar exposes explicit administrative-read revocation, unsupported/lost-context simulation, original-context restoration and session invalidation. Restoration never regrants a revoked administrative capability. Only the original known training branch is restorable; switching to another actual branch remains unsupported. There is no cross-branch authorization or synchronization implementation.
- Administrative reading remains a separate capability. Selection and review do not authorize it, and no clinical/financial capability is added. Invalid, mismatched or unsupported training context fails closed, including direct profile routes. Data is restricted to name, reference, birth year and phone last-four. Existing full-patient routes/repository access remain disabled by default.
- Startup reads durable operations without auto-creating patients. An incomplete operation is held for explicit same-ID resumption. Lost registration acknowledgements reconcile by durable ID or canonical immutable intent. An ID with different input is rejected; the original record is not replaced.
- Review commands use the existing v4 audit primary key as a durable request/revision command correlation. Identical replay returns the saved result without another decision or audit event. Different payloads at the same command revision fail; redundant current-outcome approval is a no-op. Historical random audit IDs remain readable and supported without rewriting them.
- A lost review acknowledgement enters an unknown-result state. Decision buttons and exit/retry paths cannot blindly resend the command. Read-only reconciliation reports applied, not-applied or conflict against saved review/audit state. A new decision, if still appropriate, is explicit after reconciliation.
- SQLite stays **v4**. LocalDatabase, previous migrations, IDs, references, counter allocation, provenance and relationships are unchanged. UNKNOWN legacy provenance is preserved. Tests use temporary synthetic databases only. No original clinic database was opened or migrated.

## Exact authored file changes

Paths below are relative to the Snowy repository, compared with the pre-M1.4 working tree (not just HEAD). Pre-existing tracked/untracked work is preserved. The local pre-edit snapshot is under `.tooling/m1-4-before/`; it is a code snapshot, not a clinic-database backup.

Modified production/source files:

| File | Purpose |
|---|---|
| `lib/app.dart` | M1.4 training application title. |
| `lib/features/administrative_profile/administrative_profile_screen.dart` | Training controls and fresh-read recovery after lost context. |
| `lib/features/administrative_profile/cubit/administrative_profile_cubit.dart` | Immediate session-driven clearing and stale-response rejection. |
| `lib/features/registration/registration_screen.dart` | M1.4 identification, controls and restricted-state handling. |
| `lib/features/registration/cubit/registration_cubit.dart` | Durable outcome reconciliation, startup pending recovery and protected state invalidation. |
| `lib/features/registration/data/sqlite_registration_repository.dart` | Permission/session rechecks, operation recovery and idempotent review audit correlation. |
| `lib/features/training/training_workspace.dart` | Restricted search recovery and training controls. |
| `lib/features/training/cubit/training_cubit.dart` | Candidate/selection clearing and stale search response protection. |
| `android/app/build.gradle.kts` | Dedicated training package/version and explicit ARMv7 ABI. |
| `android/app/src/main/AndroidManifest.xml` | TRAINING ONLY M1.4 launcher label. |
| `android/gradle.properties` | Project-local disabling of automatic ABI overrides in favor of the explicit ARMv7 filter. |
| `README.md` | Current usage, isolation and verification status; historical milestones retained. |

Added source/test/tool files:

| File | Purpose |
|---|---|
| `lib/features/training/domain/training_session.dart` | Observable in-process training authorization/context simulation. |
| `lib/features/training/training_session_controls.dart` | Labelled revocation/context/invalidation controls. |
| `lib/features/registration/domain/operation_recovery_repository.dart` | Separate read-only reconciliation contract/results. |
| `test/m14_hardening_test.dart` | 14 real-SQLite/Cubit recovery, permission and replay regressions. |
| `test/m14_ui_test.dart` | 17 widget/route/viewport/unknown-outcome regressions. |
| `tool/m14_recovery_restart_probe.dart` | Two-process SQLite pending/decision/registration persistence evidence. |
| `tool/m14_runtime_evidence_test.dart` | Actual SQLite-backed Flutter screenshot generation. |

Added delivery files: `docs/m1-4/implementation-report.md`, `hardening-contract.md`, `android-manual-test.md`, `apk-metadata.json`; evidence logs `focused-tests.log`, `tests.log`, `analyze.log`, `format.log`, `restart-write.log`, `restart-read.log`, `visual-evidence.log`, `android-build.log`, `apk-badging.log`, `apk-signature.log`, `adb-devices.log`, `runtime-tool-status.log`, `preservation-check.log`; and the three PNGs in `docs/m1-4/previews/` listed below. Generated APK/build caches are outside the authored source list. No pre-existing file was deleted by M1.4.

## Executed verification

All Flutter commands used the unchanged project-local `.tooling/flutter-sdk/bin/flutter.bat` (Flutter 3.47.9 / Dart 3.13.7). They were run sequentially. No dependency resolution or global tooling replacement was required. The final format check used the same bundled cached Dart executable directly after the wrapper encountered Git SDK ownership checking; no global safe.directory setting was changed.

| Check | Result / evidence |
|---|---|
| Pre-change full regression baseline | 110 tests passed. |
| `flutter test --no-pub test/m14_hardening_test.dart test/m14_ui_test.dart --reporter expanded` | **31 passed**, [focused log](focused-tests.log). |
| `flutter test --no-pub --reporter expanded` | **141 passed**, [full log](tests.log). Includes unchanged registration idempotency, audit, minimum DTO disclosure, direct-route denial, legacy preservation and synthetic v1/v2/v3 -> v4 migration suites. |
| `flutter analyze --no-pub` | **No issues found**, [analysis](analyze.log). |
| `dart format --output=none --set-exit-if-changed` on all 15 authored Dart paths | **0 changed / passed**, [format log](format.log). |
| `flutter test --no-pub tool/m14_recovery_restart_probe.dart --dart-define=M14_DB=<isolated-temp>/restart.sqlite --dart-define=M14_PHASE=write`, followed in a separate invocation by `M14_PHASE=read` | **Both passed**, [write](restart-write.log), [read](restart-read.log). Preserves four seed IDs/references/UNKNOWN contexts; no startup creation; recovers pending and committed review, then explicitly creates SN-1005/SN-1006 once, verifies repeat completion/audit and v4/FKs. This is host SQLite process persistence, not Android runtime persistence. |
| `flutter test --no-pub tool/m14_runtime_evidence_test.dart --reporter expanded` | Passed; [visual log](visual-evidence.log). Actual SQLite profile before/after revocation and context loss, inspected visually. |
| `flutter build apk --debug --target-platform android-arm --no-pub` | **Passed**, [build log](android-build.log). |
| Android build-tools 36.0.0 `aapt dump badging`, `apksigner verify --verbose --print-certs`, ZIP/ELF inspection | Package/label/version, debug signature and **only armeabi-v7a**, ELF32 ARM (40) verified. [Metadata](apk-metadata.json), [badging](apk-badging.log), [signature](apk-signature.log). |
| Project-local `adb devices -l` | Empty attached-device list, [evidence](adb-devices.log). No emulator/device was installed or provisioned. |
| Dart DTD discovery and hot-reload attempt | No DTD/debug process available; reload unavailable, [tool status](runtime-tool-status.log). No successful live-app reload claimed. |
| Windows build/runtime | Not attempted; existing Windows toolchain limitation was not changed. No Windows execution claim. |

New regressions cover active-view revocation, delayed profile/search replies, invalid and mismatched authorization, branch/context loss and restoration, selection clearing, denied direct routes, current-state rereads, operation payload conflicts, concurrent duplicate review commands, duplicate outcomes, lost review acknowledgements, read-only reconciliation, restart pending recovery, no sensitive fields and Arabic RTL widths 390/699/700/849/850/1100 at text scales 1/2. The existing migration and idempotency/audit suites remain passing. No old tests were weakened or removed.

The first training APK build exposed mixed ABI contents: ARM Flutter/sqlite plus ARM64/x86_64 dartjni libraries. It was not accepted as the deliverable. The project-local explicit ABI filter and override flag corrected this; the final rebuilt APK was inspected again and contains ARMv7 only. No Flutter SDK file was edited.

## Android artifact and preview evidence

- Deliverable: `build/app/outputs/flutter-apk/snowy-training-only-m1.4-armeabi-v7a-debug.apk` (identical to final `app-debug.apk`).
- Package `com.example.snowy_clinic.training`; label `Snowy TRAINING ONLY M1.4`; version `0.1.0-training-m1.4`.
- Size: 63,104,371 bytes. SHA-256: `810D24F000F081D8642FAB568A72413A54A75314EDE01E20A0C3AC47EF5C7F45`.
- Debug signed, ARMv7 only. Requires an Android device supporting `armeabi-v7a`. This is not a release/production artifact.
- Separate Android sandbox preserves but does not import earlier `com.example.snowy_clinic` data. Within a given training sandbox, `snowy-training-m12.sqlite` and v4 are unchanged.
- [Manual acceptance instructions](android-manual-test.md) cover the eight requested launch/context/register/search/profile/revoke/close/reopen/persistence steps and additional unknown/context/route cases.

These are Flutter widget-test renders using live synthetic SQLite, **not Android device screenshots**:

![Authorized four-field profile](previews/profile-before-revocation-390.png)
![Immediate restriction after revocation](previews/profile-revoked-390.png)
![Context unavailable without patient content](previews/profile-context-lost-390.png)

## Remaining limits and closure recommendation

**Recommend conditional engineering closure of the initial local training M1 scope, subject to owner review. Installed Android runtime acceptance remains PENDING.** No physical device or running emulator was available, so actual launch, native SQLite behavior, process force-stop/reopen persistence, native fonts/keyboard/rotation and hardware performance were not verified. Run the supplied manual script on the verified APK before closing that gate.

Training authorization is an in-process fixture, not credentials or production staff security. Revocation applies immediately to the current shared simulated session; choosing a role again after restart explicitly creates a new training grant. There is no centrally distributed or persistently enforced production revocation. Arbitrary external database changes do not broadcast session events; protected reads revalidate locally, but no real-time external revocation service is claimed.

Only one training branch is supported. The toolbar simulates losing/changing to an unsupported context and safely restores only the original one; it does not authorize another branch. Legacy UNKNOWN records remain unresolved. The four-field allowlist and synthetic fixture identity gate are deliberately narrow; production matching/evidence and broader administrative disclosure remain open. No untrusted access to the preserved legacy full-data route is enabled.

The SQLite database is not encrypted, and audit durability is local, not tamper-proof or centrally reconciled. Unsaved form input before a durable prepare is not a patient operation. No real cloud synchronization, production login, automatic merging, identity correction/linking, emergency-record activation, clinical or financial workflow is implemented. New package identity means prior Android package data is not automatically available; any later transfer needs independent backup verification and explicit approval.

After M1.4 approval, the next bounded work should first execute installed Android acceptance and investigate any observed failures. Production identity/authentication, external revocation, additional branch grants, encryption, backup/recovery and real sync require separately approved policies and milestones. No automatic M1.5/M2 progression is authorized here.
