# M2.2 training scheduling handoff contract

Scope/version: owner-authorized training increment dated 2026-11-16, related to existing APT-01/02/03/05 and J-04; no new screen IDs or Penpot visual approval. Sources: SnowyDesignStudio SCHED-001–003, D-01/D-02/D-10, PI-001 and clinical-event boundaries. Preserve earlier approvals and the Penpot hold. Flutter -> Cubit -> repository -> SQLite, synthetic data only.

## Approved / provisional boundary

APPROVED direction: doctor-based scheduling (chair/resource deferred); weekly doctor/branch schedules with multiple intervals and date-specific leave/extra/override; separate explicitly granted cancel/reschedule capabilities for authorized staff, with reason/history/audit. Role labels grant nothing by themselves.

PROVISIONAL engineering fixtures: two fictional doctors, one shared across two training branches; Sun-Thu 09:00-12:00 and 13:00-17:00 potential windows deliberately permit cross-branch conflict exercises. Extra-day exception requires a regularly closed weekday; override replaces the date's hours, leave closes it, inherit restores weekly. Adjacent intervals merge, overlapping/overnight ranges reject. Bookings must fit one uninterrupted interval. Durations remain 1-480 minutes, years 2020-2100, minute precision. Cross-branch times use a shared floating wall clock, not verified timezone/DST/travel-time policy. Patient simultaneous bookings are also blocked conservatively; unassigned legacy overlaps in the same branch block new doctor bookings. No override.

No direct cancellation OR rescheduling of Arrived in this training increment; post-arrival correction is open. Cancelled is terminal for edit actions; repeating an original booking command does not reactivate it. No auto-cancel after leave; flag current schedule conflict for review. No automatic No-show, arrival or attendance. Past-start text is informational using device wall time. No penalties, clinical finalization or financial effects.

## Actors, permissions and data

Fixture grants are injected independently of role names and bound to a matching valid training actor/session and explicit branch set. Default grants deny. Reception fixture: agenda/book/cancel/reschedule, no schedule editing. Clinician fixture: agenda/reschedule only. Manager fixture: agenda/schedule-edit/cancel/reschedule. Same manager label without grants: denied. These are illustrative explicit grants, not final role assignments or production authentication. No clinical/financial/admin-profile permission is implied. Session loss clears data and invalidates stale responses.

The patient entry path still starts in the original M1 training branch/context with the existing four-field restricted search. Selection alone does not verify or book. Explicit booking request reuses exact M1 synthetic identity binding; doctor selection is mandatory. No new real identity evidence criteria. The booking UI reuses AppointmentScreen/Cubit through a doctor-aware adapter. Legacy doctorless M2.1 persistence remains available only through an explicit trusted compatibility flag; normal default writes deny without the new doctor workflow.

Agenda branch filters are explicit scheduling action scope within the supplied grant; they do not migrate patient identity/provenance or silently change M1 patient context. The repository supports both fictional branches and known local cross-branch conflicts. Patient booking entry remains the original branch; expanding the patient branch-navigation workflow is outside this increment. No cross-branch reschedule: preserve the appointment's original branch.

Agenda DTO/cards expose local patient reference, doctor/name, branch, wall time/duration, scheduling status/revision and conflict indicator only. No full Patient, name/phone/DOB/address, medical history or balances. History projects only known primitive scheduling snapshot fields plus actor/time/reason/operation. Reasons are administrative synthetic text, not clinical notes. M2.1 bookings show Unassigned without backfill; older appointments lacking branch remain outside coverage.

## Navigation, interactions and state

Training persona/context -> restricted selection -> explicit doctor booking. Independently granted agenda entry -> explicit branch -> daily or seven-day Monday-start training agenda -> optional doctor filter. Weekly groups adapt to one column on narrow widths and two on wide displays. Doctor schedule tab requires an explicit doctor; edit controls require the separate manage grant.

Loading/ready/empty/error/denied/conflict/unknown/saving and locally-saved confirmations are explicit. Conflict messages do not disclose the other patient or branch details. Doctor conflicts rechecked across all known local assignments, not assumed complete remotely. Cancellation/rescheduling use modal reason forms, with repository revalidation. Cancellation preserves originals/history; rescheduling checks membership, availability, conflicts and optimistic revision. No editing Cancelled into active or direct Arrived actions.

Every consequential command has an immutable UUID and canonical payload, actor/branch and read-only recovery. Same-ID changed payload fails. Book transport aliases persist without duplicate appointment/history events. Unknown outcome locks repeat commands, back and branch filters until stored-result reconciliation; restart reads actual committed state/history, never blindly resubmits. Before-commit interruption leaves no partial mutation. No unsent draft persistence or cloud outbox.

Dirty schedule text requires explicit discard/cancel before branch/tab/editor-context exit. Failed known commands retain editor inputs; revision conflicts require reloading current values. Session changes close active appointment-change dialogs (including nested pickers) and clear protected agenda/history. No automatic permission revival.

## Responsive, accessibility and evidence

Arabic RTL; scrollable forms, large-text support, bounded/wrapping mode control and explicit weekly-range text, LTR time ranges and selectable operation identifiers. Native date/time controls; administrative reason labels. Test widths 390/699/700/849/850/1100 at scales 1/2, actual SQLite workflow, denial/stale/unknown/branch cases, original-row/migration preservation and two-process restart. Previews are Flutter test renders, not native screenshots. Installed Android and Windows runtime remain unverified until actually executed. No clinically validated or production-security claim.

See implementation-report.md and android-manual-test.md for final executed evidence and remaining gates.
