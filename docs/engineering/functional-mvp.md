# Functional MVP v0.1

## Daily reception correction — 2 December 2026

The owner authorized registration of manually entered synthetic patients after explicit confirmation in the isolated Windows training application. A candidate match holds registration. Legacy held requests retain their original policy and can be inspected without creating a patient. The patient file allocation, binding and audit commit together. Reception may move a booked appointment to another eligible doctor or time in its active branch. The scheduling transaction rechecks the revision, working hours, doctor and patient conflicts, records old and new values, and supports replay. Existing cancellation, arrival, clinical and finance boundaries still apply. Final personal acceptance remains open.

## Manual acceptance failure — Windows v0.1

The owner rejected acceptance of registration, saving and booking in the delivered `mvp-v01-closure` bundle. The tested original Dart payload SHA-256 was `01703FC4BE93CB0799113F6E50238D8210F9DCA9C5802F4AFEFD27ED29CC8077`. Its program files and the user's training databases were preserved.

Using the original executable and an empty isolated training directory, Reception entered a synthetic name in the normal form and selected Save. SQLite retained a held registration request with reason `evidence_unavailable`. The patient had no file number and could not be selected for booking. On reopening Registration, recovery selected the held request and the form offered no way to begin an independent registration. In a compatible existing synthetic installation, Reception selected an existing patient through search and successfully saved a new doctor appointment through the rendered date, time and booking controls. The original missing-doctor validation incorrectly asked only for branch, date and time. The existing authorization matrix denies rescheduling in daily employee sessions.

The earlier 306 tests and seven-process verification exercised evidence-bound inputs and submitted some actions through feature Cubits. Those checks did not establish acceptance of manually entered patient identities or daily rescheduling. User acceptance remains open.

The corrective Windows bundle is `build/clinical-training/ct-da8efe9e/SnowyClinicalTraining.exe`, Dart payload SHA-256 `6BD8E7B3CCBB219823433576FD3866E9A4C98A89293F391B21C6247B8C142068`. A held or committed registration now permits an explicit separate registration with a new operation ID. Uncertain submissions still require reconciliation. A missing booking field now identifies the actual required selection. Flutter Analyze reported no issues and all 308 tests passed.

On both a fresh installation and a compatible training database carrying the original held request, the packaged app's mouse and keyboard controls were used to select the independent synthetic scenario, save file SN-1005, search, open the card, book the doctor, open the appointment in Agenda and record arrival. After the process exited, the new doctor session displayed the same patient in the waiting queue. Read-only checks found one committed registration and the arrived booking on both installations, with the original held request preserved on the existing database. The installed user's training database was inspected read-only for aggregate status and schema only. Free-entry registration and reception rescheduling remain open acceptance conditions.

[Original held request](evidence/uat-registration-booking/after-save.png) · [Recovered request](evidence/uat-registration-booking/held-recovery.png) · [Registration saved](evidence/uat-registration-booking/registered.png) · [Booking validation](evidence/uat-registration-booking/doctor-validation.png) · [Booking saved](evidence/uat-registration-booking/booked.png) · [Doctor queue after restart](evidence/uat-registration-booking/restarted-doctor.png)

## Integrated Windows training release

The local review bundle is `build/clinical-training/mvp-v01-closure/SnowyClinicalTraining.exe`. Keep the executable with its DLLs and data directory. The packaged application was launched with a synthetic Windows profile. Using its rendered controls, the reviewer selected the primary branch and financial manager, opened the financial workspace, created a backup and restored it to a fresh verification directory.

Flutter Analyze reported no issues across lib, training and test. All 306 Flutter tests passed in the final full run with two concurrent workers. An earlier run during the Windows build timed out in the process-based normal-runner isolation test. The focused suite and the final full run passed without changing its timeout or assertions.

Seven separate instrumented Windows Release processes using the same application composition verified registration, booking, arrival, clinical draft and FDI entry, treatment completion, invoicing, payment, clinical completion, reception closure, dashboard totals, restart and backup/restore. The probe used rendered controls and feature Cubits. The fixture for file SN-1005 estimated EGP 180, invoiced EGP 200 and collected EGP 75 followed by EGP 125. A read-only SQLite comparison found the same completed visit, administrative closure, completed procedure, EGP 200 invoiced and EGP 200 paid in the live fixture and the isolated restore. Both clinical databases passed integrity and foreign-key checks.

[Employee selection](evidence/functional-mvp-v01/acceptance-profiles.png) · [Packaged finance workspace](evidence/functional-mvp-v01/acceptance-ledger.png) · [Backup confirmation](evidence/functional-mvp-v01/acceptance-confirm.png) · [Treatment plan](evidence/functional-mvp-v01/training-treatment-plan.png) · [Partial payment](evidence/functional-mvp-v01/training-partial-payment.png) · [Administrative closure](evidence/functional-mvp-v01/training-administrative-closure.png) · [Clinical dashboard](evidence/functional-mvp-v01/training-clinical-dashboard.png)

## Reception administrative closure

After the doctor completes an encounter, Reception can open the arrived appointment in the same training branch and select **Close visit administratively**. The receipt of this action is one immutable SQLite row keyed by appointment, with the employee and UTC timestamp. Repeated submissions return the existing closure. The operation does not read or change balances, change the appointment status or modify the clinical record. A balance can remain outstanding after closure.

The isolated clinical sidecar migrates from version 3 to 4 by adding the closure table and its immutability triggers. The patient database stays at version 6. The restore verifier accepts clinical snapshots at versions 3 and 4 and checks that each version 4 closure refers to a completed encounter.

## Treatment plans in the Windows clinical training edition

Treatment checkpoint `541e5c4`: Flutter Analyze found no issues, all 301 tests passed, and the packaged Release process created its SQLite database under an isolated temporary Windows profile.

In an open visit, the assigned training clinician can create multiple patient plans, add a procedure with an optional tooth and surface, record an estimated cost, and mark the procedure ongoing, completed or cancelled. A completed tooth procedure also appends a performed entry to the encounter chart. Plans carry forward across visits for the same patient, doctor, organization and branch. Estimates use integer minor units and do not create invoices.

The treatment checkpoint upgraded the clinical sidecar from version 1 to 2. Six focused checks passed, covering preservation of the encounter and audit event, foreign keys, reopening multiple plans, and retrying a completion without duplicating the chart entry. The integrated release evidence above covers the subsequent clinical and financial workflow.

## Windows clinical training edition

### Windows training backups

In the primary branch, select the financial manager, confirm finance access and expand **Training backup and restore**. Each backup and restore requires a separate confirmation. Save the returned backup ID. For restoration, enter the ID and confirm. Snowy first saves the current installation, checks the selected snapshot and publishes the restored data in a new verification directory beside the active database.

The backup contains committed SQLite snapshots of the patient, clinical/financial and employee usage databases plus the training device identifier. Reserved write locks keep snapshots consistent. A versioned manifest records SHA-256 digests, the snapshot ID and the training application name. Windows DPAPI protects the manifest and members for the current Windows user. Restore checks the installation identifier, SQLite integrity, foreign keys and cross-store relationships. The active databases stay in place. The separately restored verification directory and transient staging files contain plaintext synthetic data. An interrupted process can leave unpublished staging directories behind. This local drill does not establish production recovery, off-device key custody or protection against rollback by the Windows account holder.

### Branch dashboard

In the isolated training workspace, use the dashboard icon as Reception or the assigned clinician. Reception sees today's appointments and registrations and the arrived queue. The clinician sees assigned appointments, waiting patients, active encounters, today's completions and pending treatment items. Starting a visit removes it from the dashboard waiting count. The financial manager sees net collections for the current local day and outstanding amounts per currency inside confirmed finance access. Search-only employees receive no dashboard access.

### Financial manager in the isolated training runner

Select the synthetic financial manager in the same branch and explicitly confirm training finance access. A completed treatment appears under procedures ready to invoice. Enter the actual price or select a saved procedure price before creating the invoice. Enter a payment and check the remaining amount. In the transaction history, select a payment to print its receipt or record a referenced refund. Discounts, downward charge corrections and refunds require a reason and a separate confirmation. Charge, payment and adjustment entries retain their original amounts. Branch currency settings apply to new entries. Ledger totals remain separated by currency.

The training clinical sidecar advances to version 3. The primary patient database remains at version 6. Finance simulation is composed only by the isolated Windows training entry point. The financial manager has no clinical grant.

Build the isolated application with `tool/build-clinical-training.ps1`. The script uses the local Flutter SDK, offline dependencies and the existing lockfile. It prints the packaged executable path under `build/clinical-training`. Launch `SnowyClinicalTraining.exe` from its bundle. The distinct Windows AppUserModelID is `Snowy.ClinicalTraining`; the application displays **TRAINING — NOT FOR REAL PATIENT DATA**. Its dedicated directory is `%LOCALAPPDATA%/SnowyClinicalTraining`.

1. Confirm the primary branch and select Reception. Register the independent synthetic fixture, book it with **Dr. Salma (doctor-a)** in her working hours, then record arrival.
2. Switch to the synthetic doctor profile in the same branch. Open the arrived appointment on its scheduled date and choose **Start / open training visit**.
3. Enter medical and dental history, allergies, alerts, complaint, examination, diagnosis and notes. In the FDI chart, select a permanent tooth, surface, classification and description. Saving appends that chart entry and saves the draft. Additional saves can add more entries.
4. Restart the training app, select the same branch and doctor, and reopen the appointment. Review the restored clinical data and complete the encounter. Completed visit history is limited to this synthetic patient, branch and assigned doctor. Completion leaves the appointment and finances independent.

The training-only source lives outside `lib`. The normal Windows runner checks Dart source dependencies during its build. The ordinary app provides no clinical action or runtime provider selector. The simulation checks the employee session, revision, operation, branch, institution, installation, patient reference and booking against the persisted assigned-doctor arrival. Grants expire and are single use. The SQLite sidecar has its own v1 schema; the patient schema stays at v6. The booking key prevents duplicate encounters and revision checks prevent stale saves. Visit changes and their audit events commit in one transaction.

The simulation does not establish a doctor's verified identity. The production PIN, authority, provider acceptance and production patient-data gates remain open. The Agenda arrival list retains arrived appointments for re-entry. The dashboard waiting count excludes appointments with a started encounter. Physical receipt printing and Android and Toshiba hardware verification remain open for this release.

### Verification on Windows x64

The packaged Release executable launched with the Snowy Clinical Training window title. A separate instrumented Release run exercised the same application composition and persistent SQLite stores in three Windows processes. Reception registered, booked and recorded arrival; the doctor saved all eight clinical fields plus a performed procedure on FDI 16, surface O; a new process restored the draft, completed it and retrieved the procedure in history. The normal runner rejected the clinical entry point during a negative build and subsequently built successfully with its ordinary entry point. Flutter Analyze passed and the full suite passed 299 tests. No Android or Toshiba hardware validation was performed for this edition. Implementation checkpoint: `cb8bd13`.

[Clinical examination](evidence/clinical-training/training-examination.png) · [FDI procedure](evidence/clinical-training/training-fdi.png) · [Completed history](evidence/clinical-training/training-history.png)

OpenSSL's official downloads listed 3.5.9 during the review and the official 3.5.10 release tag returned 404. The November 24 advisory scheduled a release for December 1. The candidate still needs a published signed source package, verified cleanup, failure and memory tests and acceptance measurements. [Downloads](https://openssl-library.org/source/) · [Advisory](https://openssl-library.org/news/secadv/20261124.txt)

## Normal application — waiting patients and the clinical authorization gate

In daily training, Reception records arrival against the appointment. The doctor can expand **Waiting patients / المرضى في الانتظار** in Agenda and select an arrived appointment to review its scheduling details. The queue uses the authorized branch, date range and doctor filter. It shows the scheduled time and does not measure waiting time. Appointment, visit and financial state remain separate.

The owner has approved start and completion by the assigned or explicitly authorized doctor. The daily doctor profile is a generic unverified employee profile. No integrated authority currently verifies a personal Clinical PIN or issues a clinical grant bound to the doctor, patient and visit. [Authorization policy](m3-2/authorization-policy.md) · [Provider gate](m3-2/openssl-provider-replacement.md)

The clinical acceptance gate remains open. Protected history, allergies, examination, diagnosis, notes, draft persistence, completion and retrieval require that authority. A valid scope must be checked at the repository for reads and writes, including resumption after a restart. Administrative closure and financial settlement are independent. The arrival list uses the existing persisted appointment state and introduces no schema migration.

Windows x64 Release evidence: one isolated process registered a synthetic patient, booked the appointment and recorded arrival. A second process confirmed the branch, selected the doctor profile, loaded the same appointment from SQLite and opened its scheduling details from the queue. Flutter Analyze was clean and all 295 Flutter tests passed. These checks do not exercise clinical data entry or approval.

[Waiting patients](evidence/waiting-queue/doctor-waiting.png) · [Appointment details](evidence/waiting-queue/doctor-appointment.png)

## Windows training gate — patient to Agenda

The daily workspace uses the primary training branch and Reception profile. Registration, duplicate checks, limited patient search and doctor booking use the existing SQLite repositories. Search results now open a limited patient card. The card uses the search projection and the existing independently authorized booking action. Losing the session clears the selection. The administrative patient profile and clinical record remain protected.

### Try the workflow

1. Start the normal Windows application, confirm the primary local training branch and choose Reception.
2. Open Registration and select the independent synthetic evidence scenario. Save the supplied synthetic patient. The evidence is bound to these fields. On an installation where this case was previously registered, use the saved patient.
3. Use Patient search to find هنا مصطفى تدريب by name, file number or phone. Open the name, then the appointment action. Confirm the branch and pick a doctor, working date, start time and duration. Check the saved result.
4. Return to Agenda and select the same day. End the employee session, close Snowy, relaunch and select the same scope. Search for the file and inspect the appointment again.

### Coverage and remaining decisions

- Patient edits and broader demographic disclosure need operation-specific authorization. Editing the identity fields invalidates the current binding to independent synthetic evidence. An editable form alone cannot preserve that binding.
- Approved and implemented for training: Reception may record arrival once against a booked appointment in its active branch. Select the appointment in Agenda and choose Record arrival / تسجيل الوصول. The existing revision and audit event commit together. Clinical visits, fees and arrival correction remain separate operations.
- Cancel/reschedule remain governed by the existing protected operation rules. Clinical, dental chart, treatment plan, finance, dashboard disclosures and secure backup/restore remain pending. No production patient data is authorized.
- M3.2 provider validation, Android physical verification, Toshiba, PERF-001 and Arabic font selection stay open. Prior M3.4 evidence remains in [the workspace review](m3-4/application-workspace.md).
- No schema change or new dependency. Existing registration and appointment identifiers, branch scope and operation recovery are retained.

### Verification

Flutter Analyze reported no issues. All 293 Flutter tests passed on Windows, including the new daily patient card selection, return, restricted action and session revocation check. The full suite includes a real SQLite identity selection, doctor booking, agenda and restart workflow. Physical-device tests are separate.

The ordinary Windows x64 Release build from lib/main.dart succeeded and opened a native Snowy window. A separate Windows Debug verification executable mounted SnowyApp against a fresh, isolated training file. In two independent processes it selected the primary branch and Reception, used the mounted registration and booking Cubits, selected the actual patient search tile and booking control, and checked the loaded agenda. The second process recovered the same patient reference and appointment ID. Both processes verified a repository denial after session end. This runtime check invoked Cubits for form submission; the full widget suite separately exercised form interactions. The initial Profile probe timed out while switching away from the loading agenda. The corrected Debug probe waited for agenda readiness. These runs provide functional evidence only.

Arrival verification: Flutter Analyze clean and 294 Flutter tests passed. The SQLite regression covered wrong branch, observer, missing grant, command replay, duplicate transition and before/after audit. A Windows Debug runtime check opened the appointment, activated Record arrival, checked the refreshed agenda, then restored the same arrived appointment in a second Windows process. Regular Windows Release and Debug builds succeeded. No migration was necessary. The subsequent owner decision on doctor authorization is recorded above.

### 3 December 2026 — Windows release verification

Bundle `ct-3f670dab` passed static analysis and the full suite of 309 tests. Native mouse and keyboard input in that release created SN-1005 in a fresh training installation and SN-1006 in an isolated copy with an earlier held request. Each file was retrieved after restart, booked with doctor-b, reassigned to doctor-a by Reception and marked arrived. Separate doctor sessions reopened the queue. SQLite showed the new appointments at revision 1 booked and revision 2 arrived. The existing installation retained its earlier held operation. [Windows UI evidence](evidence/uat-daily-reception/). Owner acceptance is pending.
On both installations the UI rejected 08:00 outside working hours and 09:05 overlapping an arrived patient. A second name with the same phone produced a held review. Searching the secondary branch for the primary file returned no appointment. Read-only audit inspection confirmed the original booking ID, branch and 09:00 start were preserved across the doctor change.
