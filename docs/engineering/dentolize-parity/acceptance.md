# Foundation acceptance · Engineering candidate 20d6798

The implementation commit is `20d6798422aea08c6ab012ffa00bb53285d17fbf`. The initiative baseline is `76e807fd6d3f056976947c1ca7dc85c4c541f2a1`. Engineering commit approved. Owner and device acceptance pending. The three pre-existing tracked workspace edits and untracked Kotlin/refinement evidence stayed outside the commit. [Foundation implementation and exact ownership map](foundation.md)

## Data-model unification and migration

The canonical map documents the currently authoritative writer and identifier per domain. Primary v6, historical appointments/visits, the clinical/finance sidecar v4 and usage store v1 remain physically separate.

1. Inventory source keys, revisions, scope and relationships from synthetic fixtures. Preserve patient identity, file number and creation time, booking operation ID and revisions, encounter ownership, plan-item invoice identity, ledger event IDs and signed monetary direction. Preserve identifiers for replay, refund references, unknown provenance and original timestamps.
2. Propose an additive mapping manifest with a stable source store/version/key and canonical ID. Separate unlinked legacy appointments and visit narratives into an explicit exception report. Require a verified reference before attaching a visit, procedure, invoice or payment. Owner reviews the mapping and authority changes before any cutover design is committed.
3. Dry-run using copies. For primary fresh and v1–v6, exercise every upgrade route. For sidecar v1–v4 exercise draft/history, treatment, ledger and closure preservation. Test usage v1 and multistore snapshots, old identifiers and unknown provenance, duplicates, ambiguous records, date-only values, branch isolation, integer minor units, interrupted staging, idempotent retry and restore to an independent destination.
4. Reconcile source/target counts and keys, revisions, scope, balances per currency, refunds and foreign keys. Every record maps or has a reviewed exception. Require zero orphan links, duplicate actions or unpaid-balance drift. Test read-path compatibility before any authority switch. Keep originals intact. An irreversible conversion or retirement requires explicit owner approval and a documented recovery point.

## M3.2 security gaps

| Gate | Evidence required |
| --- | --- |
| Provider provenance and KDF | OpenSSL publishes 3.5.10 as of 1 December 2026. Verify the signed source archive, publisher key, checksum and native imports. Record KAT, wrong inputs, injected allocation/thread failures, cleanup and repeated calls. Re-run 64 MiB approved Argon2id on Toshiba and the tablet. Published availability permits evaluation. Integration and approval are open. [OpenSSL downloads](https://openssl-library.org/source/) |
| Independent hybrid authority | Prove one issuer per scope and epoch, authoritative time, transfer fencing and revocation across WAN loss, reconnect and restart. A disconnected workstation cannot self-issue or extend a grant. |
| Attempt state and recovery | Verify shared attempt counting across devices and sessions, fifth failure and five-minute lock, restart and clock changes, restore of an older snapshot, authorized reset and recovery after lost device. Produce evidence of external rollback protection. |
| Native key protection | Verify Windows DPAPI behavior under the intended user and actual Toshiba capabilities. Verify Android Keystore API 27 behavior on SM-T585. Include tampering, reinstallation, unavailable keys, secure off-device recovery and plaintext inspection of staging and backups. |
| Protected repository scope | Require independent evidence for Admin, Finance and personal Clinical grants. Bind action, session, device, patient or ledger resource and branch. Test revoked or expired grants, retry, in-flight disclosure, read/export and audit. Training decisions and usage logging are simulated evidence. |
| Release review | Confirm data inventory, restore authorization, dependency/supply-chain review, no secrets in logs or packages, and sign-off of the supported device matrix. Production and real patient data stay gated. |

[Accepted authority design](../m3-2/verification-authority.md) · [Provider gate](../m3-2/openssl-provider-replacement.md) · [Snowy security rules](../../../SECURITY_RULES.md)

## Crowded agenda and index experiment

Windows development host, SQLite FFI and actual repository `agenda()`, including auth and doctor availability. A disposable fixture has 6,000 bookings, 72,000 revisions, two branches, three doctor IDs per branch, up to 120 visible items per week per branch, cancelled appointments and old moves that cross the week boundary. Fixture rows are bulk-inserted for read profiling and do not represent validated clinic activity. Each combination has five warm-ups and 50 measured reads. Run order was existing schema, temporary index, existing schema again. Build activity was present on the development host. These are diagnostic measurements.

| Scope | Returned | Existing p95 across two runs | Temporary index p95 |
| --- | ---: | ---: | ---: |
| Primary branch, week, all doctors | 120 | 35.30–42.81 ms | 11.10 ms |
| Secondary branch, week, all doctors | 120 | 38.67–41.40 ms | 12.64 ms |
| Primary branch, week, doctor B | 40 | 31.76–37.23 ms | 8.97 ms |
| Secondary branch, day, doctor B | 8 | 26.96–27.10 ms | 4.22 ms |

SQLite used `training_booking_interval` for base candidates. The history arm scanned `booking_change_latest`. With the temporary covering index on `booking_changes(start_tick, booking_id)`, the history arm changed to a range search. The filter uses effective appointment start, so indexing the audit creation timestamp would miss the predicate. Both indexed and unindexed runs preserved branch, latest revision, doctor and cancellation outcomes. Keep the current schema for this candidate. Review index adoption after Toshiba measurements, representative revision distribution, write overhead, index size and additive upgrade/restore rehearsals. The experiment measured repository latency only. UI rendering has its own test and budget. [Reproducible test](../../../tool/foundation_agenda_history_profile_test.dart)

## Acceptance packages and installation

Packages are in `build/foundation-acceptance/20d6798`. Source came from the implementation commit archive. The isolated build staging changes Windows application naming and its data directory, plus Android application ID and label. Dependency resolution used the cache, and the resolved lockfile matched the committed package content after newline normalization.

The isolated snapshot passed all 322 tests including the original repository benchmark. The added crowded benchmark and its focused analyzer check also passed. Windows Release, Windows Profile, Windows resize Profile and Android ARMv7 Profile built. The Android compiler logged a Kotlin daemon connection error before completing the APK build. Package inspection and signature verification succeeded. ADB listed no attached devices.

- Windows UAT. Copy the complete `windows-release` directory to the Toshiba, including DLLs and `data`. Run `SnowyClinicalTraining.exe` from that folder. Its training-only path is `%LOCALAPPDATA%\SnowyFoundationAcceptance`. A fresh Windows test account provides an independent first-run test. Use `windows-profile` for timing and repeat critical checks in Release. The Dart payload SHA-256 values are `AE7061F0B984DDB3D95176C8D297502DD15A64F5504A21AAFD060C0105B935E1` (Release) and `31054D76D39E4E9A5F7ED92CD025962EAE434125DE00BF375DB031E460C819A6` (Profile).
- Android UAT and performance. From the Snowy root, connect the tablet and run `adb devices -l`, then `adb install build/foundation-acceptance/20d6798/android-profile/SnowyFoundationTraining-armv7.apk`. Use the local SDK executable if adb is outside PATH. Open **Snowy Foundation Training**. Package ID `com.example.snowy_clinic.foundationacceptance` gives it separate app storage. Leave both existing app packages and data in place. If the same acceptance package ID already exists, record that install state and use a separate test profile for fresh acceptance. The APK has ARMv7, min SDK 24 and a v2 test signature verified for API 27. APK SHA-256 is `C6BB93C6DA4891895969A13D12DA2905A54939D1E9D657B7E8A708034D077353`.

## Owner UAT · Synthetic records only

Use a dedicated kit installation, record build digest and date, and record expected/actual per step.

| Step | Procedure | Expected outcome |
| --- | --- | --- |
| 1 | Windows clinical kit → primary branch → Reception. Start a synthetic manual registration, confirm, record file number, and restart. Enter a distinct name using the same synthetic phone. | The first file is searchable after restart. The new submission is held and receives no second file number. |
| 2 | Choose a future Monday with default hours, doctor A and 09:00 for 30 minutes. Try 08:00 and another booking for the same doctor at 09:05. Move the original to doctor B at 10:00 and mark arrived. | Both invalid attempts are rejected. One original booking ID remains with the final slot and an audit trail. Doctor B sees one arrival and doctor A does not. |
| 3 | In Windows clinical kit select doctor B. Open that arrival, enter a synthetic note, save and wait for Draft saved. Exit, relaunch and resume the same case. Attempt access with the other clinician. | The acknowledged draft is reproduced exactly and from the same visit. The other clinician gets no visit data. Reopen a different visit and confirm no draft text is carried over. |
| 4 | Type an unsaved marker and back out, first cancelling the discard prompt and then discarding. End the session. | Cancel keeps local input. Discard leaves the last acknowledged revision only. Session end removes clinical data. Automated regression covers stale-write rejection. |
| 5 | Add and complete a treatment item. As financial manager issue EGP 200 and pay EGP 75 then 125. Record one receipt and close administratively through Reception. | Outstanding becomes EGP 125 then zero. A repeated command yields no second charge or collection. Administrative closure leaves the balance at zero. Search-only employee sees no ledger. |
| 6 | From the financial training area, confirm backup, then restore and verify the resulting separate location. | Visit revision, invoice and two receipts reconcile with the source. The active installation retains its data. The restore report identifies the separate location. |
| 7 | On Samsung use the Android package to repeat restricted fixture-based registration, search, booking and arrival. Rotate on agenda and appointment details. Disable network and reopen. | Local records persist and Android restores the authorized date and scope. The normal Android runner exposes the training guard for protected clinical and finance operations. Manually entered fixture bypass and finance/backup steps belong to Windows clinical training. |

## Physical test protocol

- Toshiba i5-3230M, 4 GB RAM, HDD and Radeon HD 7500/7600. Record OS/version, driver, resolution/DPI, refresh rate, power, free disk and background load. Test the Profile kit, then repeat critical timings with Release.
- Samsung SM-T585 on Android 8.1/API 27. Record ABI, free storage, battery, power and display settings. Capture the rendered Arabic/English views, light/dark and rotations near a fresh launch, after returning to the app and after process termination. Run network-off registration/booking using the authorized synthetic fixture.
- Run empty, ordinary and crowded weeks with known counts. Collect 10 cold and 10 warm launches, at least 50 repetitions per percentile-based action and 300 frames for ordinary rendering. Report median, p95, p99 when sample size supports it, max and all threshold breaches. Capture process settled RSS and 60 seconds of CPU normalized to total device capacity. Separate repository timing, user-visible time to ready and frame timing. Preserve fixture, screen, filter and branch across repeats.
- Verify cold ≤5 s, warm ≤2 s, details p95 ≤200 ms, week and local navigation p95 ≤250 ms, normal frame total p95 ≤33.3 ms, settled median RSS ≤350 MB and idle CPU ≤3%. For Windows PERF-001 use the existing resize sequence 1024×768 → 1366×768 → 1920×1080 → 1366×768 at 240 ms, two runs per empty/busy scene and at least 64 samples each. Record if a viewport is larger than the physical panel. Resize p95 target ≤100 ms from request to viewport and completed UI frame. Report raster separately. [Measurement definitions](../performance.md) · [Original resize procedure](../../phase1-closure/README.md) · [PERF-001](../technical-debt.md)

The Windows resize kit is `windows-resize-profile` in the package directory. Its probe builds an isolated synthetic scene in a new temporary directory on each run. From that kit directory in PowerShell:

```powershell
$env:SNOWY_WEEKLY_EVIDENCE = Join-Path (Get-Location).Path 'resize-evidence'
$env:SNOWY_BENCH_COUNT = '32'
foreach ($run in 1, 2) {
  $env:SNOWY_BENCH_RUN = [string]$run
  $scenes = if ($run -eq 1) { @('empty','busy') } else { @('busy','empty') }
  foreach ($scene in $scenes) {
    $env:SNOWY_BENCH_SCENE = $scene
    Start-Process -FilePath '.\SnowyClinicalTraining.exe' -WindowStyle Hidden -Wait
  }
}
```

Expect four JSON files. Compute resize duration as `ui_end_us - from_us` per step and report `raster_us` independently. For ordinary non-resize interaction collect Flutter frame timings in the Profile app. Android rotation is a separate test and has no Windows resize threshold. Keep CPU/RSS and UI timing definitions consistent across devices.

The development host probe completed all four runs with 64 resize samples and 128 reported frames per scene. Raw files are in `build/foundation-acceptance/20d6798/development-resize-evidence`. This was a development-host run while regression tests were also active. Reference-device measurements remain open.

## Explicit milestone acceptance

- Owner records pass/fail against the seven UAT steps on the corresponding runner and supplies evidence for each observed result.
- Reference devices complete applicable functional and performance checks. Document any exception through the engineering decision log with a scope, expiry and owner. The existing training-only PERF-001 exception provides no production evidence.
- Engineering and security reviewers accept the mapping and compatibility plan, with reconciliation on disposable copies before irreversible work. M3.2 production verification and any production migration remain separate explicit gates.
- Retain existing parity statuses. No Clinical Complete implementation is started by this acceptance kit.
