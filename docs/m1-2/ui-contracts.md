# M1.2 engineering UI contracts

Revision 1, 2026-11-16. Author: Codex. Reviewer: owner, review pending. The owner explicitly authorized implementation of the bounded M1.2 training increment; this is not production UI, legal/clinical validation, or final approval of historical PAT-01/PAT-02 visual specifications. No new baseline screen IDs. References: SnowyDesignStudio PAT-01/PAT-02, PI-001/002/006/007/008, D-01/D-02 and the mandatory screen contract. Penpot/recovery/design source files remain untouched.

## Role simulation and startup

| Contract field | Implemented scope and evidence |
|---|---|
| Identity/purpose | Local engineering role simulator plus existing training-context startup; selects a fixture persona, not an authenticated employee. |
| Requirements | Explicit synthetic organization/branch, local persistence, independent action capabilities, unknown legacy classification. |
| Roles/permissions | Fixture reception: search/register/own-operation resume; reviewer and equal alternate: search/routine-review; observer: search only; untrusted/unknown: deny. No persona can use the default legacy full-patient repository. |
| Navigation/context | Simulator -> bootstrap -> search. Role changes require leaving the session; unsent form edits require discard/continue. Saving/unknown registration blocks form exit. Captured operations retain original actor/org/branch. |
| UI states | Opening, choose-branch, ready, failure/retry; missing marker/invalid scope denies. No silent database reset or recertification. Production login, revocation/session expiry and connectivity claims are N/A: no authentication or transport is implemented. |
| Interactions | Select fixture persona, choose the one fixture branch if no saved selection; reopen restores valid selected context. No in-editor branch switch. |
| Responsive/accessibility | Arabic RTL, scrolling role choices/context messages and text controls. New registration layout tests cover six widths and two text scales. Native platform validation remains separate. |
| Dependencies | Fresh synthetic database marker plus synthetic-patient allowlist, TrainingCubit/TrainingRepository; no central directory. |
| Scenarios | Fresh database -> explicit selection; unknown persona -> no patient read; existing v3 database -> additive migration but runtime denied. |
| Acceptance | Given an unknown or untrusted persona, direct repository access fails. Given existing v3 data, filename/constructor flags do not certify it. No patient data is read before the guarded context succeeds. |
| Approval/limits | Engineering scope authorized by M1.2 prompt; production grants and final design approval unresolved. |

## Registration and own-operation recovery (PAT-02 engineering subset)

| Contract field | Implemented scope and evidence |
|---|---|
| Identity/purpose | Persist a synthetic registration intent, hold possible duplicates, reconcile outcome, and save an eligible local training patient exactly once. |
| Requirements | PI-001 result allowlist; PI-002 no reception bypass; PI-006 no checkbox/display-field-as-proof; D-02 stable original operation/context; no central identity claim. |
| Roles/permissions | Reception fixture has create plus own-operation read/resume. Review/search alone grant no create capability; repository rechecks context and action. |
| Entry/exits | Guarded search -> registration. Existing shared PatientForm is reused; fixture-prefilled input remains a new registration, not an identity edit. Before durable submission, dirty exit requires discard/continue. Saving/unknown blocks exit and new submission. Durable held/committed operations remain recoverable after leaving the screen or process. |
| Fields/validation | Existing engineering validation retained: name 2–120 characters; phone/DOB/gender/address optional; existing phone/calendar/address checks. These are not approved production mandatory fields, evidence criteria, legal-age rules or new matching thresholds. Empty optional strings canonicalize to NULL-equivalent input. |
| Evidence | A versioned deterministic catalog of exact synthetic cases; two distinct fixture source references are not real documents. Modified/unconfigured/dependent/high-risk cases hold/escalate. No arbitrary data can acquire sufficient-evidence status merely by selecting a label. |
| UI states | Empty/prefilled, invalid, saving, locally committed, held/pending/escalated/rejected/reviewed, unknown/reconcile and read-error/retry. Unknown disables controls without an endless saving indicator. Final local status is explicitly not centrally registered. |
| Interactions | Submit persists immutable intent before completion; retry/resume uses its ID. Exact repeated fixture intents with new transport IDs resolve to the original operation. Candidate recheck occurs transactionally before creation. Selected candidate never opens a full record. |
| Responsive/accessibility | RTL; shared labelled fields/date picker; keyboard focus cleared after outcome, state scrolled into view; no reliance on color alone. Tested at 390/699/700/849/850/1100 and scale 1/2. Native keyboard/screen reader/rotation not established. |
| Dependencies | RegistrationCubit -> RegistrationRepository -> SQLite; additive v4 tables, existing patient schema/counter/provenance. No HTTP/auth/cloud/identity engine. |
| Scenarios | New independent synthetic case -> local save; shared-phone case -> pending review; lost acknowledgement -> reconcile same operation; audit failure -> atomic rollback; process restart -> recover. |
| Acceptance | Given a possible duplicate, no new patient exists until a scoped justified synthetic review is sufficient and the creator resumes. Given pending/unknown/concurrent retries, one patient/counter allocation/commit audit occurs. Missing evidence or changed candidates invalidates clearance. |
| N/A/limits | Existing-identity editing/correction, linking, merging, emergency activation, clinical/financial/inventory operations, export/print and real independent evidence are unsupported. |
| Approval | Bounded engineering implementation approved; production identity policy and final UI review remain open. |

## Routine review queue and audit (PAT-01 engineering subset)

| Contract field | Implemented scope and evidence |
|---|---|
| Identity/purpose | Review durable local potential-duplicate requests with minimal identity disclosure, reasons, evidence references, operation context and audit. |
| Requirements | PI-001/002/007/008. Routine reviewer does not acquire correction/linking/emergency or create rights. |
| Roles/scope | Reviewer and equal alternate fixtures, one explicitly scoped training organization/branch. Reception and observer cannot call review actions. No production job title or administrator bypass. |
| Navigation | Search -> queue; refresh updates current revisions. Decisions run through Cubit and repository. Back is blocked while a decision is being submitted; known durable queue state can be revisited. |
| Data/disclosure | Proposed and candidate identity: name/reference/birth year/last four only. Operational metadata: request/operation IDs, requesting actor/branch, decision version/state, reason code, synthetic evidence references. No full phone, DOB, address, Patient, visits or finances in the review DTO. |
| States/transitions | pending -> reviewed/rejected/escalated; unavailable reviewer may be taken by the equally authorized alternate. Disagreement stays held/escalated because resolution policy is unconfigured. Rejected requests cannot create. Reviewed is separate from patient creation and never means real identity verification. |
| Interactions/concurrency | Explicit decision/reason pairs used by the fixture UI; optimistic revision rejects stale decisions. Creator completion rechecks policy version, exact bound input, scope and candidate snapshot. A changed candidate set returns to pending and invalidates previous clearance. |
| Audit | Reads minimal operation-specific local event records. Mandatory state-changing events share their transaction; an audit insertion failure rolls back protected writes. Unknown actors' action denials are recorded without patient payload. Local timestamps/storage are not tamper-proof server audit. |
| Responsive/accessibility | RTL scrollable cards/actions, textual states, no hover-only action. Automated width/text-scale tests plus reviewed SQLite-backed screenshots; native assistive technology not established. |
| Scenarios/acceptance | Unauthorized direct review -> deny/no decision; alternate -> same scoped routine authority; decision -> no patient creation; stale revision/disagreement/insufficient evidence -> hold; permitted creator resumes exactly once. |
| N/A/approval | No real reviewer staffing/availability routing/SLA, production authentication, independence credentialing or high-risk review. Engineering M1.2 authorized; unresolved identity/security policies remain open. |
