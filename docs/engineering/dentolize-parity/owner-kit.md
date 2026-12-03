# Foundation owner kit · 3 December 2026

**Ready for synthetic owner UAT and reference-device testing. Final milestone acceptance remains open.** This kit uses application commit `20d6798422aea08c6ab012ffa00bb53285d17fbf` and acceptance preparation commit `c2d9457a7749e7e5162e6a12d4eef9b1378e6ef2`. The exact application snapshot passed 322 automated tests. [Full acceptance checklist](acceptance.md) · [Canonical ownership map](foundation.md)

## Start here

1. **Toshiba.** Copy the complete kit folder to a writable local folder under a Windows test account. From that folder run `powershell -NoProfile -File .\run_foundation_acceptance.ps1`. The training app stores its synthetic data under the test account's `%LOCALAPPDATA%\SnowyFoundationAcceptance`. Follow checklist steps 1–6.
2. **Samsung SM-T585.** Connect the tablet to the PC over USB, enable USB debugging and authorize that PC when the tablet prompts. Run `powershell -NoProfile -File .\run_foundation_acceptance.ps1 -Mode Android -AdbPath <path-to-adb.exe>`. On the Snowy PC use `.tooling\android-sdk\platform-tools\adb.exe` from the repository root. The launcher verifies the APK hash and selects a single authorized device. Open **Snowy Foundation Training**, then follow checklist step 7. Existing app installs and data stay in place.
3. **Physical measurements.** On Toshiba run the launcher with `-Mode WindowsProfile` for ordinary execution and `-Mode Resize` for the automated four-run resize suite. Quit other apps and preserve the resulting timestamped evidence directory. On Samsung use the installed Profile package and the physical checklist. Record the exact Windows version/driver and Samsung OS/ABI, screen and power state.
4. **Return evidence and acceptance decision.** For each step send the build hash, device, expected result, observed result, and Pass/Fail/Unavailable. Include the four resize JSONs, performance sample counts and any deviations from the reference procedure. The engineer checks thresholds, then the owner signs or returns the milestone. Synthetic data only.

| Result to record | Required evidence |
| --- | --- |
| Windows steps 1–6 and Android step 7 | One result per step. Record file number, workflow scope and the synthetic expected balance. |
| Approved device budgets | Startup cold/warm, appointment details and week navigation, ordinary frames, settled resource use and Toshiba resize, per the existing protocol. |
| Readiness decision | Signed owner UAT, reference-device results and review of deviations. Production authorization and data migration retain separate approval gates. |

## Recovered Windows UI profile

Development PC only. Two runs per scene, 32 resize requests and 64 reported Flutter frames per run. Nearest rank, no sample exclusion, milliseconds. Regression tests were active during the probe. With 64 requests nearest-rank p99 is the maximum. Raster/build/total span cover frames during resize.

| Scene and duration | Samples | p50 | p95 | p99 | Max |
| --- | ---: | ---: | ---: | ---: | ---: |
| Empty · request through UI frame | 64 | 76.300 | 175.477 | 307.161 | 307.161 |
| Empty · raster | 128 | 36.900 | 66.082 | 76.619 | 200.010 |
| Empty · Flutter build | 128 | 0.213 | 11.017 | 14.061 | 14.335 |
| Empty · total frame | 128 | 43.779 | 81.594 | 82.711 | 215.049 |
| Busy · request through UI frame | 64 | 91.007 | 207.790 | 742.637 | 742.637 |
| Busy · raster | 128 | 41.046 | 75.894 | 107.394 | 124.719 |
| Busy · Flutter build | 128 | 0.284 | 6.792 | 14.337 | 17.390 |
| Busy · total frame | 128 | 48.034 | 82.052 | 114.910 | 131.666 |

Both development scenes exceeded the approved resize p95 of 100 ms. The mixed-load run is diagnostic. PERF-001 remains open and the temporary training exception retains its existing limits. Toshiba still needs the controlled runs. The ordinary 33.3 ms frame budget applies to ordinary interaction. [Approved performance budgets](../performance.md) · [Original debt and exception](../technical-debt.md)

## Experimental index

Three indexed and three baseline copies of the same v6 fixture with 72,000 historical revisions. Each copy warmed up with ten operations, then recorded 100 samples per write type. Measurements include transaction commit. Append writes a scheduling operation and a revision. The direct update is a diagnostic for index maintenance. The application uses append-only revisions. Times in milliseconds, nearest rank.

| Scenario | Samples | p50 | p95 | p99 | Max |
| --- | ---: | ---: | ---: | ---: | ---: |
| Append, current schema | 300 | 119.375 | 200.382 | 242.429 | 264.244 |
| Append, experimental index | 300 | 123.402 | 203.083 | 274.857 | 344.796 |
| Direct update, current schema | 300 | 97.820 | 169.081 | 212.287 | 239.289 |
| Direct update, experimental index | 300 | 96.640 | 183.413 | 239.932 | 270.415 |
| Additive `CREATE INDEX` transaction | 3 | 298.187 | 355.125 | 355.125 | 355.125 |

Each index added 1,634,304 bytes to a 23,162,880-byte v6 file, about 7.1%. The three DDL timings characterize this fixture only. Foreign keys, integrity checks and resulting revision rows matched across the six copies. User-schema version and files were outside the experiment.

Recovered query measurements below are repository calls, each with 50 samples per run. The two current-schema repetitions are reported separately as a range, and p99 equals max at this sample count. SQLite changed its revision arm from a scan to a covering range search on effective start tick.

| Returned scope | Current p50 | Current p95 | Current p99 and max | Indexed p50 | Indexed p95 | Indexed p99 and max |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| Primary week, 120 | 32.817–33.830 | 35.300–42.811 | 38.126–44.754 | 9.939 | 11.100 | 15.443 |
| Secondary week, 120 | 31.182–31.828 | 38.668–41.401 | 44.537–51.784 | 10.366 | 12.638 | 15.963 |
| Primary week, doctor B, 40 | 26.897–29.234 | 31.764–37.229 | 36.510–38.587 | 6.665 | 8.967 | 9.791 |
| Secondary day, doctor B, 8 | 25.100–25.348 | 26.964–27.099 | 27.781–38.539 | 3.036 | 4.216 | 4.425 |

The index buys substantial repository headroom at this history size, with storage and write-tail cost. Defer adoption until the Toshiba end-to-end budget and representative booking patterns justify an additive schema release. [Write and DDL probe](../../../tool/foundation_index_cost_test.dart) · [Read probe](../../../tool/foundation_agenda_history_profile_test.dart)

## Synthetic mapping rehearsal

The passing rehearsal created a training primary v6 store and clinical/finance v4 sidecar through repositories. It separately upgraded an authored v2 historical fixture to v6 and checked the original patient, visit, appointment and counter rows exactly. The isolated read-only export preserved source keys and verified booking, arrival revision, patient identity, visit ownership, plan-to-invoice linkage, payment and refund reference. The legacy visit and booking stayed as two explicitly unlinked records. The source files were byte-identical before and after the export.

The destination mapping manifest retained all 28 rows. Simulated interruption left zero rows and replay added zero duplicates. EGP 200.00 invoiced, EGP 75.00 paid and EGP 5.00 refunded reconciled to EGP 130.00 outstanding. The rehearsal exercises the manifest, preserved rows and transaction boundary. Production schema cutover, role switching, all historical combinations in one cross-store operation and a real-data retirement decision remain separate work. Existing upgrade and backup regressions complement this case. [Rehearsal](../../../tool/foundation_migration_rehearsal_test.dart) · [Compatibility matrix](acceptance.md#data-model-unification-and-migration)

## M3.2 provider evaluation

| Candidate | Evidence and decision |
| --- | --- |
| OpenSSL 3.5.10 LTS | Official release listing and Apache-2.0 license checked. The tagged Argon2 source clears allocated memory on the reviewed fill failure path. EVP_KDF exposes the accepted four lanes with a separately selected thread count. Published Windows build notes establish a toolchain path. Signed archive validation, exact native binaries, ARMv7 API 27 linkage, fault-injection, independent vectors, cleanup and reference-device latency/RSS still need runtime evidence. Candidate for isolated validation. [Release and license](https://www.openssl-library.org/source/) · [Tagged failure cleanup](https://github.com/openssl/openssl/blob/openssl-3.5.10/providers/implementations/kdfs/argon2.c#L1028-L1038) · [Argon2 API](https://docs.openssl.org/3.5/man7/EVP_KDF-ARGON2/) |
| libsodium | ISC license and documented Windows/Android build support. The reviewed high-level Argon2id API fixes parallelism at one lane. The accepted Snowy format uses four lanes, so this API would require a separate format decision and compatibility evidence. [Install targets](https://doc.libsodium.org/installation) · [License](https://github.com/jedisct1/libsodium/blob/master/LICENSE) · [Argon2id implementation](https://github.com/jedisct1/libsodium/blob/master/src/libsodium/crypto_pwhash/argon2/pwhash_argon2id.c#L156-L161) |
| Prior libargon2 trial | Existing approval record excludes the 20190702 provider. Historical vectors and binary performance remain evidence for that trial. [Provider decision](../m3-2/pin-provider-security-gate.md) |

Require signed source provenance, exact Argon2id version/memory/iterations/lanes/salt/output, vetted key custody, scope binding, five-attempt lock and restart rollback resistance. On Toshiba verify DPAPI under the intended test user. On API 27 verify Keystore key properties and availability on the actual Samsung. Verify authenticated independent recovery and revocation after lost device, stale backup and authority transfer. Provider KAT, malformed inputs, concurrent calls, failure cleanup and native runtime tests remain distinct from the existing Dart authorization tests. [DPAPI behavior](https://learn.microsoft.com/en-us/windows/win32/api/dpapi/nf-dpapi-cryptprotectdata) · [Android Keystore](https://developer.android.com/privacy-and-security/keystore) · [Accepted verification authority](../m3-2/verification-authority.md)

On development Windows, DPAPI CurrentUser recovered a synthetic message and rejected a modified protected blob. All 13 focused M3.2 tests passed, covering scoped grants, attempt counting, revocation and test-ledger rollback denial. The exact OpenSSL 3.5.10 native build was unavailable in the checked workspace. The source review and DPAPI smoke leave exact-provider runtime approval, real authority durability and reference-device key validation open.

## Blockers and deferred work

- **Synthetic milestone acceptance.** Owner UAT, Toshiba and Samsung physical checks, and reference PERF-001 evidence remain open. The training exception is already documented. The development result calls for attention to resize, and confers no device acceptance.
- **Production release.** M3.2 approval, platform key protection and recovery, production privacy evidence and the canonical cutover plan remain open. Review and approve a concrete reversible compatibility plan before scheduling any production migration.
- **Deferred independently.** Leave the experimental index out of the shipped schema while its reference-device benefit and broader upgrade/restore costs are reviewed. Keep actual canonical unification beyond the dry run, with a separate decision before changing write authority. The interactive 2D chart and other parity work remain outside this milestone.
