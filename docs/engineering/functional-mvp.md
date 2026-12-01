# Functional MVP v0.1

## Waiting patients and the clinical authorization gate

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
