# Foundation stabilization · 3 December 2026

Owner approved foundation work on the existing branch. The immutable planning snapshot is 76e807fd6d3f056976947c1ca7dc85c4c541f2a1. Three existing tracked edits and two untracked paths reported in the decision brief were excluded from that commit.

## Canonical data ownership and compatibility

| Record | Current writer and authoritative identity | Read, replay and historical boundary |
| --- | --- | --- |
| Patient | Primary v6 patients.id, stable file_number. PatientRepository owns patient edits. SqliteRegistrationRepository coordinates eligible creation, counter, context, registration operation and audit atomically. | synthetic_patients is eligibility metadata. A search projection/file number is never a second identity. Preserve UNKNOWN provenance and unresolved identity reviews. |
| Appointment | For current training writes, SqliteSchedulingRepository, training_bookings.operation_id plus initial booking_doctors and highest booking_changes.revision. | Effective time, doctor and status derive from the latest change. Operation aliases and scheduling audit preserve replay. Legacy appointments remain independent historical records with no inferred doctor, duration or branch. |
| Visit | For isolated Windows encounters, ClinicalTrainingStore, encounters.booking with independently verified assignment, patient, organization and branch. | Arrival never starts a visit automatically. Historical visits.id and narrative titles stay in the primary store. Administrative closure has its own immutable receipt and never settles money. |
| Treatment | plans.id, plan_items.id, treatment_events and encounter content for performed findings. Clinical store validates the encounter scope. | Persist the plan origin and item key. A completed item links to the chart once. Chart descriptions and legacy visit titles cannot identify billable items. |
| Invoice | Isolated financial repository, invoices.item linked to a completed plan item. | Frozen amount and currency determine the charge. An estimate never establishes a receivable. |
| Payment | Isolated financial repository, ledger.id and referenced item/transaction, scoped to organization, branch and currency. | Reconcile payments and referenced adjustments in minor units. Keep original entries, receipts and refund references. Dashboard totals are projections. |

Keep application assembly in lib/app.dart and the isolated entry in training/main.dart. The separate usage database owns employee-session events only. Production clinical authorization remains subject to M3.2. Keep the accepted DESIGN-001/002 behavior, Standard Renderer, Arabic layout and existing Flutter/Cubit boundaries.

## Migration decision

Retain every existing table and identifier. Use the current read projection for scheduling; any future consolidation requires an explicit source-to-target mapping with row identity, provenance, currency and revision. Never join an old appointment to a visit by matching patient and date. Put ambiguous pairs into a review manifest without writing links. The legacy raw patient workflow and isolated clinical runner remain separate consumers.

Validate future cutover on disposable synthetic copies only. Inventory counts, source keys, financial totals per currency, orphan references and duplicate events before conversion. Exercise fresh create, each supported primary version, clinical sidecar versions, interrupted transactions and retry; compare foreign_key_check, integrity_check and cross-store relationships after reopening. Reconcile immutable operation IDs and account for every unmapped record. Restore a consistent backup to a separate directory, verify it independently, and retain the source installation. Require owner approval before any irreversible merge, deletion, new production data migration or change to authority. Existing historical schema upgrades retain their semantics.

## Owner UAT · Record build, device, actor, branch, expected and actual result

1. In a disposable synthetic installation register a manually entered patient. Start a separate registration with the same phone. Confirm the first file survives restart and the second request is held independently.
2. Find the original file, book it, reject outside-hours and overlapping slots, move it to an eligible doctor, mark arrived once and reopen the correct queue after restart.
3. In the isolated Windows clinical edition open the assigned arrival, save a note and finding, quit after acknowledgment, reopen as the assigned clinician and check the exact content. Try another clinician, patient and branch. Try leaving unsaved changes and cancelling the discard prompt.
4. With two authorized views of the same visit, save the first revision then attempt a stale edit. Confirm the original acknowledged content is preserved. End the session and verify all clinical details disappear.
5. Complete a procedure, invoice EGP 200, collect 75 then 125, print the receipt and verify zero outstanding. Verify administrative closure never changes that balance. Compare restricted and finance views.
6. Confirm a protected training backup, restore into a separate verification directory and reconcile visit, invoice and ledger. Record whether the active installation remained intact. Use synthetic records only.
7. On Toshiba and SM-T585 separately record startup, week switch, appointment details, resize/rotation, settled memory and restart behavior against the existing budgets. Log each pass, failure or unavailable device. Owner signs only the flows actually observed.

## Implemented foundation changes

- Fresh non-training SQLite creation starts with empty patient, visit, appointment, organization, branch and synthetic eligibility tables or records as applicable. The runtime eligibility row is initialized to zero. The patient counter starts at 1000 in an empty installation and at 1004 when the four approved training fixture patients are inserted. Tests cover empty reopen, failed training eligibility, training fixtures and historical migrations. This exercises a production-shaped database only. The production launcher and real-data approval remain open.
- The Windows clinical training editor binds its widget state and Cubit to the installation, employee session, branch, patient reference and booking. A partial note save retains other acknowledged fields. An explicit empty value clears the field. SQLite revision checks still reject stale saves, and unsubmitted input remains transient. The new tests cover partial persistence across store reopen and replacing an encounter in the same widget position.
- Scheduling selects bounded overlap candidates in SQLite and resolves their latest revisions before returning the effective day or week. Patient history and appointment lookup use bound identifiers. Schedule validation reuses one schedule per doctor inside each agenda transaction. The existing branch/start index serves the base range. The candidate arm for historical booking changes can still scan that table on v6. A new index or projection for large revision histories would require separate measurements and migration evidence.

## Repository benchmark on development Windows

Synthetic SQLite FFI fixture with seven visible bookings, five warm-ups and 50 timed calls per case. The measured boundary is the repository agenda call, including authorization and schedule lookup. No Flutter frames are measured. The initial focused before/after runs used one test worker and the same fixture. [Benchmark](../../../tool/foundation_agenda_profile_test.dart)

| Stored bookings | Median before → after | p95 before → after |
| ---: | ---: | ---: |
| 1,000 | 11.696 → 2.854 ms | 17.999 → 3.633 ms |
| 10,000 | 70.084 → 2.350 ms | 88.313 → 2.926 ms |

The fixture has no revision history and uses one doctor. The final full-suite run reproduced after p95 at 3.858 ms and 3.709 ms. EXPLAIN QUERY PLAN confirmed a branch/start range search via training_booking_interval and a scan via booking_change_latest for historical changes. The regression suite exercises revision, branch and conflict semantics separately. Dense rendering, production load, large revision histories, memory and Toshiba remain separate acceptance cases. PERF-001 remains open.

## Authorization and release gates

M3.2 retains the accepted independent verification authority, personal clinical PIN, Admin and Finance scopes, scope-bound grants, and rollback and recovery requirements. The existing training stores can exercise scoped reads and writes, session invalidation and deny-by-default behavior. Provider conformance, physical device key storage, external rollback protection and production credential recovery still need separate evidence. Normal daily clinical access remains protected. [Verification authority](../m3-2/verification-authority.md) · [Provider gate](../m3-2/openssl-provider-replacement.md)

The initial code baseline analysis was clean. The baseline full run loaded the newly added isolation regression while still running unchanged application code and reported 317 passes plus that expected failure. The isolated pre-fix run also reproduced the draft field loss. The first focused run of the fixes passed 46 tests, including protected backup and restore.

Final Flutter Analyze for lib, training, test and the benchmark reported zero issues. The full suite plus repository benchmark passed all 322 checks, including reception, clinical drafts and grants, financial ledger, Windows protected backup/restore and appointment replay. The three-document commit and all 145 stable parity IDs were checked. No feature was promoted to operational parity.

Windows x64 Release, the independent Windows clinical training bundle ct-e613e16e, and Android ARMv7 Debug built during foundation work. A Windows Debug smoke run used an isolated synthetic database and acknowledged hot restart in 601 ms. Android emitted an SDK XML reader warning, and ADB listed no attached devices. Physical-device and owner UAT remain open. The interactive 2D chart remains an approved future clinical enhancement.

[Historical evidence](../functional-mvp.md) · [Authorization requirements](../../../SECURITY_RULES.md) · [Performance budgets](../performance.md) · [Foundation backlog](roadmap.md)
