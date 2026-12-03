# Master feature parity matrix and acceptance criteria

**Unit of assessment:** a usable Snowy capability across its intended operational workflow. The evidence column points to the [implementation evidence key](README.md#snowy-implementation-evidence-key). Every row also inherits the security, migration, UI and device [testing gates](roadmap.md#engineering-gates-for-every-matrix-row). IDs remain stable if priority changes. Use the ID in the eventual issue, test evidence and decision record.

| Snowy classification | Evidence threshold |
| --- | --- |
| Verified | The stated scope ran through its normal entry point and has accepted evidence for the target environment. Historical training proofs are recorded separately. |
| Implemented but Unverified | All required operational paths are present in the intended runner, with current acceptance evidence outstanding. |
| Partial | Only part of the behavior or a synthetic-only equivalent exists. |
| Missing | No qualifying implementation identified in the inspected sources. |
| Blocked | A named prerequisite such as production authority, partner contract or external deployment approval prevents acceptance. |
| Unknown | Evidence does not establish the relevant capability or its required scope. |

Vendor source links describe advertised functionality. A question mark flags a narrower or unresolved claim. A Snowy test oracle is a proposed target, including safeguards and failure behavior chosen for Snowy. It does not certify equivalent vendor internals. T05/X19 require production authority and key custody. Connected rows require a separately approved deployment plus the applicable provider sandbox. Roadmap groups give default dependencies and exceptions.


## Patient records and reception · P · Priority 1

| ID | Requirement | Dentolize | Snowy | Local evidence | Acceptance scenario |
| --- | --- | --- | --- | --- | --- |
| P01 | Registration and file allocation | [Source](https://dentolize.com/patient-management/) | Partial | R | Enter two distinct synthetic patients manually and replay one save. Exactly two unique files and two audit commits survive restart. |
| P02 | Duplicate detection | [Source](https://dentolize.com/patient-management/) | Partial | R | Equivalent Arabic/Latin digits trigger review. A shared family phone never auto-merges two people. |
| P03 | Identity merge | [Source](https://dentolize.com/patient-management/) | Missing | N | Merge a reviewed pair with visits and balances. Both histories resolve to one identity and every original reference remains traceable. |
| P04 | Patient search | [Source](https://dentolize.com/patient-management/) | Partial | R | Find the same allowed file by supported identifiers and transliteration. Wrong-branch and revoked searches return zero identifiable results. |
| P05 | Administrative profile | [Source](https://dentolize.com/patient-profile/) | Partial | R | Compare reception and clinician projections of one file. Only authorized fields appear after restart and after switching branch. |
| P06 | Groups and tags | [Source](https://dentolize.com/patient-management/) | Missing | N | Tag three patients, remove one and filter the group. Exactly two remain. |
| P07 | Patient journey timeline | [Source](https://dentolize.com/patient-profile/) | Partial | R | Order a booking, encounter, receipt and message by timestamp with source references. A receptionist sees no clinical note. |
| P08 | Patient list export | [Source](https://dentolize.com/patient-management/) | Missing | N | An authorized filtered export has exactly the visible allowed rows and fields. Denied export creates no file. |
| P09 | Referral source | [Source](https://dentolize.com/patient-management/) | Missing | N | Register patients with two different sources and reconcile each cohort to the original registrations. |
| P10 | Patient language preference | [Source](https://dentolize.com/consent-forms/) | Partial | T | Switch operator language independently of patient language. A new message and consent use the patient preference. |
| P11 | Configurable registration fields | [Source](https://dentolize.com/patient-management/) | Missing | N | Mark one field required in clinic A. Empty submission is rejected there and allowed by clinic B under its own policy. |

## Scheduling and journey · A · Priority 1

| ID | Requirement | Dentolize | Snowy | Local evidence | Acceptance scenario |
| --- | --- | --- | --- | --- | --- |
| A01 | Book a doctor | [Source](https://dentolize.com/patient-journey/) | Partial | A | Two concurrent overlapping requests commit at most one booking. Adjacent slots pass and replay returns the original ID. |
| A02 | Doctor hours and exceptions | [Source](https://dentolize.com/patient-journey/) | Partial | A | Leave overrides weekly hours. Effective exception and branch are rechecked on save. |
| A03 | Day and week agenda | [Source](https://dentolize.com/patient-journey/) | Partial | A · [repository benchmark](foundation.md#repository-benchmark-on-development-windows) | Authorized day and week views agree at midnight boundaries and meet the week navigation budget. |
| A04 | Move appointment | [Source](https://dentolize.com/patient-journey/) | Partial | A | Move across eligible doctors once. Stale revision rejects and preserves both earlier and later appointment evidence. |
| A05 | Cancel appointment | [Source](https://dentolize.com/patient-journey/) | Partial | A | Cancel with reason. The slot reopens once and the original event remains retrievable. |
| A06 | Arrival and chair queue | [Source](https://dentolize.com/patient-journey/) | Partial | A | Check in one booking twice. One arrival appears only in the assigned branch queue after restart. |
| A07 | Vacancy waiting list | [Source](https://dentolize.com/patient-journey/) | Missing | N | Release a slot with two candidates. One accepted offer consumes it and the other expires without double booking. |
| A08 | Online reservation | [Source](https://dentolize.com/patient-journey/) | Blocked | A | Race a public request with a desk booking. One confirmation is issued and the public response contains no patient or roster identifiers. |
| A09 | Room calendar and drag reassignment | [Source](https://dentolize.com/patient-journey/) | Missing | N | Move a booking by pointer or keyboard. Occupied room or doctor rejects atomically. |
| A10 | No-show tracking | [Source](https://dentolize.com/patient-journey/) | Missing | N | Record one missed booking after its due time. It contributes once to the doctor and patient reports. |
| A11 | Appointment confirmation | [Source](https://dentolize.com/patient-journey/) | Missing | N | Confirm twice through an allowed channel. One transition is visible and cancellation invalidates the old action. |
| A12 | Chair utilization | [Source](https://dentolize.com/analytics/) | Missing | N | Given two chairs with distinct hours and one cancelled visit, derive occupied and available minutes per room. |

## Clinical record and documents · C · Priority 2

| ID | Requirement | Dentolize | Snowy | Local evidence | Acceptance scenario |
| --- | --- | --- | --- | --- | --- |
| C01 | Interactive dental chart | [Source](https://dentolize.com/medical-chart/) | Partial | C | Select tooth and surface by touch and keyboard, add a finding and reopen. The intended tooth alone changes. |
| C02 | FDI numbering | [Source](https://dentolize.com/medical-chart/) | Partial | C | Round-trip all 32 permanent and 20 deciduous identifiers. Reject impossible quadrant/position pairs. |
| C03 | Universal numbering | [Source](https://dentolize.com/medical-chart/) | Missing | C/N | Switch numbering and back for every supported tooth. Stored tooth IDs and previous procedures remain identical. |
| C04 | Mixed dentition | [Source](https://dentolize.com/medical-chart/) | Partial | C | Record primary and permanent teeth in one child, mark eruption per tooth and preserve earlier visits. |
| C05 | Periodontal chart | [Source](https://dentolize.com/medical-chart/) | Missing | C/N | Store six sites on a tooth with pocket depth and bleeding, reopen two dated exams and reproduce each site independently. |
| C06 | Procedure history | [Source](https://dentolize.com/medical-chart/) | Partial | C | Complete a procedure twice by retry. One performed entry remains with clinician, time and tooth. |
| C07 | Phased treatment plans | [Source](https://dentolize.com/medical-chart/) | Partial | C | Carry two plans across visits. Complete one item and cancel another. History and estimates reproduce exactly after restart. |
| C08 | Medical alerts and allergies | [Source](https://dentolize.com/patient-profile/) | Partial | C | An authorized clinician sees an active allergy before entry. Revocation clears details from the visible screen and cache. |
| C09 | Endodontic record | [Source](https://dentolize.com/medical-chart/) | Missing | C/N | Record canal count on two different teeth. Reopen and confirm each value independently. |
| C10 | Prescription | [Source](https://dentolize.com/medical-chart/) | Missing | C/N | Issue an Arabic prescription with clinician, patient, dose, route and duration. Reprint the signed version after a correction. |
| C11 | Tooth images and gallery | [Source](https://dentolize.com/medical-chart/) | Missing | C/N | Attach two images to different teeth, reopen and verify checksums and scope. Thumbnail scrolling stays within frame budget. |
| C12 | Patient documents | [Source](https://dentolize.com/) | Missing | C/N | Interrupt attachment import. Only complete, checksum-verified files appear and an unauthorized profile cannot open them. |
| C13 | Consent templates and answers | [Source](https://dentolize.com/consent-forms/) | Missing | C/N | Two template versions retain different mandatory questions. An incomplete answer set cannot be signed. |
| C14 | Electronic signature | [Source](https://dentolize.com/consent-forms/) | Missing | C/N | Bind signer, digest, version and UTC time to a consent. Changing any byte invalidates verification. |
| C15 | Treatment quotations | [Source](https://dentolize.com/treatment-quotations/) | Missing | C/N | Quote optional phases with expiry, patient and insurer portions. Approval of one phase carries exactly its quoted price. |
| C16 | Remote plan approval | [Source](https://dentolize.com/treatment-quotations/) | Blocked | C | Use an expiring single-patient link to accept selected lines once. Replayed or expired links create no plan. |
| C17 | Clinical notes and draft recovery | [Source](https://dentolize.com/mobile-app/) | Partial | C · [training draft regression evidence](foundation.md#implemented-foundation-changes) | Save a note, terminate the process and reauthorize. Recover only its acknowledged revision under the same patient and visit. |
| C18 | Administrative visit closure | [Scope?](https://dentolize.com/patient-journey/) | Partial | C/A | Close one completed visit twice with an unpaid balance. One closure remains and the balance is unchanged. |
| C19 | Custom procedure and condition catalogue | [Source](https://dentolize.com/clinic-settings/) | Missing | C/N | Retire a code after it is used. Historic tooth findings retain the original label and new entries use its replacement. |
| C20 | Chairside voice notes | [Source](https://dentolize.com/mobile-app/) | Missing | N | With microphone consent, record one note offline. Confirm playback only for the authorized visit and verify interruption and storage cleanup. |

## Egyptian accounts and cash control · F · Priority 3

| ID | Requirement | Dentolize | Snowy | Local evidence | Acceptance scenario |
| --- | --- | --- | --- | --- | --- |
| F01 | Procedure billing | [Source](https://dentolize.com/finance/) | Partial | F | Invoice one completed item once, preserving integer minor units, price snapshot, actor and branch on replay. |
| F02 | Partial payments | [Source](https://dentolize.com/online-payments/) | Partial | F | Collect EGP 75 then 125 on a 200 invoice. Balance is zero and replay changes neither balance nor receipts. |
| F03 | Refund and adjustment | [Source](https://dentolize.com/patient-profile/) | Partial | F | Reverse an eligible receipt by reference. Original stays immutable and cumulative refunds cannot exceed collection. |
| F04 | Payment receipt | [Source](https://dentolize.com/online-payments/) | Partial | F | Reprint a receipt after changing patient settings. Original amount, currency, reference and payer remain recoverable. |
| F05 | Treasury accounts | [Source](https://dentolize.com/treasury/) | Missing | F/N | Opening balance plus cash movements equals closing per account and branch. Two currencies never sum into one amount. |
| F06 | Treasury transfer | [Source](https://dentolize.com/treasury/) | Missing | F/N | Interrupt a transfer. Debit and credit appear together or neither appears. |
| F07 | Daily cash reconciliation | [Source](https://dentolize.com/treasury/) | Missing | F/N | Enter a counted amount differing by EGP 10. Close records the variance and actor, and a second close never doubles it. |
| F08 | Installment schedule | [Source](https://dentolize.com/egypt/) | Missing | F/N | Apply a deposit and staggered installments. Due dates, arrears and outstanding principal reconcile after partial collection. |
| F09 | Expense tracking | [Source](https://dentolize.com/finance/) | Missing | F/N | Post one supplier expense by branch and category. Its reversal corrects period totals once. |
| F10 | Recurring expense | [Source](https://dentolize.com/finance/) | Missing | F/N | Run a monthly rent schedule twice after downtime. Exactly one posting exists for each due month. |
| F11 | Commission rules | [Source](https://dentolize.com/payroll/) | Missing | F/N | Run invoiced and collected bases with lab deduction on a partial payment and refund. Each matches an independently calculated statement. |
| F12 | Payroll and payslips | [Source](https://dentolize.com/payroll/) | Missing | F/N | Reconcile base pay, overtime, leave, advances and earned commission for one period. Reopened payslip preserves inputs. |
| F13 | Forecasting | [Source](https://dentolize.com/) | Missing | F/N | Project branch inflows and expenses using dated assumptions. Editing assumptions leaves posted transactions unchanged. |
| F14 | Budget variance | [Source](https://dentolize.com/) | Missing | F/N | Freeze a monthly EGP budget, post actual expenses and reconcile the variance for each branch. |
| F15 | Revenue recognition | [Source](https://dentolize.com/egypt/) | Missing | F/N | Apply a deposit before a staged case. Recognized and deferred totals reconcile separately as each session is delivered. |
| F16 | Price lists | [Source](https://dentolize.com/clinic-settings/) | Partial | F | Version a procedure price and branch override. New invoices use the effective rate and historic invoices retain theirs. |
| F17 | Credit balances and ageing | [Source](https://dentolize.com/finance/) | Missing | F/N | Reconcile unapplied credit and overdue aging buckets at a fixed cutoff with the patient subledger. |
| F18 | Booking deposit | [Source](https://dentolize.com/online-payments/) | Missing | F/N | Apply one deposit to the final invoice after rebooking. Cancellation follows the approved refund rule exactly once. |
| F19 | Manual income | [Source](https://dentolize.com/updates/) | Missing | F/N | Record one non-treatment income item and reconcile it once to the branch period without creating a patient invoice. |
| F20 | Bulk expense settlement | [Source](https://dentolize.com/updates/) | Missing | F/N | Pay three selected open expenses. Retry retains exactly three settled references and leaves unselected items untouched. |
| F21 | Accountant export | [Source](https://dentolize.com/finance/) | Missing | F/N | Compare CSV and spreadsheet totals by period, payment and expense with the authorized ledger. |
| F22 | Treasury movement confirmation | [Source](https://dentolize.com/treasury/) | Missing | F/N | Attach a receipt to a pending movement. Only an authorized confirmer can change its state once. |

## Stock and laboratory · S · Priority 4

| ID | Requirement | Dentolize | Snowy | Local evidence | Acceptance scenario |
| --- | --- | --- | --- | --- | --- |
| S01 | Branch stock ledger | [Source](https://dentolize.com/inventory/) | Missing | N | Receive ten units and issue three manually. Reopen with seven on hand and a traceable movement pair. |
| S02 | Suppliers | [Source](https://dentolize.com/inventory/) | Missing | N | Two vendors supply one item at different prices. Outstanding balance and purchase history reconcile by vendor. |
| S03 | Purchase orders | [Source](https://dentolize.com/inventory/) | Missing | N | Receive a ten-unit order in two deliveries. Only received units enter stock and remaining quantity reaches zero. |
| S04 | Batch tracking | [Source](https://dentolize.com/inventory/) | Missing | N | Receive two lots of one item. Trace an issue to the original lot and supplier. |
| S05 | Expiry alerts | [Source](https://dentolize.com/inventory/) | Missing | N | At an agreed warning boundary, only qualifying lots appear. Prevent selection of an expired lot for clinical use. |
| S06 | Automatic material consumption | [Source](https://dentolize.com/inventory/) | Missing | N | Complete one procedure twice. Its bill of materials posts once and a reversal records compensating movements. |
| S07 | Reorder and stock projection | [Source](https://dentolize.com/inventory/) | Missing | N | Given fixed daily usage and threshold, verify the predicted exhaustion date and one reorder alert. |
| S08 | Interbranch transfer | [Source](https://dentolize.com/inventory/) | Missing | N | Dispatch and receive five units across two branches. Total including in-transit stock stays constant on retry. |
| S09 | Lab work order | [Source](https://dentolize.com/labs/) | Missing | N | Create a case with tooth, shade, material, due date and named lab. Lab output contains only authorized fields. |
| S10 | Lab case tracking | [Source](https://dentolize.com/labs/) | Missing | N | Move sent to received to fitted. Overdue cases surface exactly once and an unreceived case cannot be marked ready by inference. |
| S11 | Lab reconciliation | [Source](https://dentolize.com/labs/) | Missing | N | Match two received cases to a supplier statement. Flag a third unmatched charge and preserve links to procedure costs. |
| S12 | Lab exchange | [Source](https://dentolize.com/integrations/) | Blocked | N | Process a partner status acknowledgment twice. One transition occurs and unauthorized labs cannot see other cases. |
| S13 | Stock usage costing | [Source](https://dentolize.com/inventory/) | Missing | N | Reconcile the actual cost of a completed procedure to the issued lots and quantities. |
| S14 | Stocktake adjustments | [Source](https://dentolize.com/inventory/) | Missing | N | Count eight against ten recorded. Post one signed variance of minus two with actor, lot and reason. |
| S15 | Supplier returns | [Source](https://dentolize.com/inventory/) | Missing | N | Return two items to their original supplier and match one credit. Retry changes neither stock nor payable. |
| S16 | Stock valuation | [Source](https://dentolize.com/inventory/) | Missing | N | Reconcile branch valuation to its received, issued and returned lots under an owner-approved costing rule. |

## Patient communication · M · Priority 6

| ID | Requirement | Dentolize | Snowy | Local evidence | Acceptance scenario |
| --- | --- | --- | --- | --- | --- |
| M01 | Lead pipeline | [Source](https://dentolize.com/crm/) | Missing | N | Convert one assigned enquiry to one patient while retaining source, stage, score and contact history. |
| M02 | WhatsApp Business | [Source](https://dentolize.com/whatsapp-bot/) | Blocked | N | In a provider sandbox, match an opted-in conversation to one patient. A withdrawn consent stops outbound contact. |
| M03 | Event automation | [Source](https://dentolize.com/automation/) | Missing | N | Enable a bilingual branch rule and replay its input event. Exactly one pending action appears. |
| M04 | Appointment reminders | [Source](https://dentolize.com/whatsapp-bot/) | Missing | N | Reschedule before a reminder fires. Only the latest appointment time generates one permitted reminder. |
| M05 | Clinical recalls | [Source](https://dentolize.com/whatsapp-bot/) | Missing | N | A completed visit schedules its configured recall. A later visit or opt-out cancels obsolete contact. |
| M06 | Loyalty points | [Source](https://dentolize.com/loyalty-program/) | Missing | N | Earn, redeem and expire points with one reversal. Replayed events preserve the final balance. |
| M07 | Referral rewards | [Source](https://dentolize.com/loyalty-program/) | Missing | N | Credit one eligible referring patient per new referral. Duplicate or self-referral cannot increase credit. |
| M08 | Feedback | [Source](https://dentolize.com/patient-feedback/) | Missing | N | One invitation maps to one visit and score. A low score creates one scoped follow-up task. |
| M09 | Patient QR access | [Source](https://dentolize.com/qr-codes/) | Blocked | N | Scan a revoked document QR. No content is disclosed. A valid code reveals only its approved document. |
| M10 | QR self check-in | [Source](https://dentolize.com/qr-codes/) | Blocked | N | Scan twice at reception. One arrival enters the correct queue and its public display contains no names. |
| M11 | Patient maps | [Source](https://dentolize.com/patient-locations/) | Missing | N | Aggregate fixtures by district, period and branch. Suppress small cells at the approved threshold and never export exact homes. |
| M12 | Segmented campaigns | [Source](https://dentolize.com/whatsapp-bot/) | Blocked | N | Filter by tag and consent. Only the intersection receives one approved message in its language. |
| M13 | Aftercare delivery | [Source](https://dentolize.com/automation/) | Missing | N | Completion schedules a clinician-approved instruction version once. A cancelled procedure sends none. |
| M14 | CRM attribution | [Source](https://dentolize.com/crm/) | Missing | N | For three leads and one conversion, reproduce source conversion and acquisition cost from the underlying spend. |
| M15 | Messaging quiet hours | [Source](https://dentolize.com/automation/) | Missing | N | Schedule during a Cairo quiet interval. Delivery waits until the permitted local time and consent is checked again. |
| M16 | SMS delivery | [Source](https://dentolize.com/patient-feedback/) | Blocked | N | Send one opted-in synthetic feedback request through a test provider. A failed delivery and an unsubscribe each produce their correct terminal state. |
| M17 | Balance reminders | [Source](https://dentolize.com/automation/) | Missing | N | Pay an overdue installment after scheduling its reminder. Delivery is suppressed and message history records the reason. |

## Workforce and management · T · Priority 5

| ID | Requirement | Dentolize | Snowy | Local evidence | Acceptance scenario |
| --- | --- | --- | --- | --- | --- |
| T01 | Team roster | [Source](https://dentolize.com/team-management/) | Partial | T | Assign a worker to one branch with dates. Inactive workers cannot receive new work. |
| T02 | Attendance | [Source](https://dentolize.com/team-management/) | Missing | N | Clock in, cross midnight, clock out. Paid hours exclude breaks and duplicate clock-in creates no second shift. |
| T03 | Task board | [Source](https://dentolize.com/task-management/) | Missing | N | Assign a patient-linked task, change due date and complete. Each authorized team sees only its own board. |
| T04 | Automatic task assignment | [Source](https://dentolize.com/task-management/) | Missing | N | An overdue lab case routes once to the defined person or role and escalates once if still open. |
| T05 | Operational permissions | [Source](https://dentolize.com/data-security/) | Blocked | T · [continuing M3.2 gates](foundation.md#authorization-and-release-gates) | Run the accepted grant matrix over read/write/export, branch switch and revocation. Zero protected data survives invalid scope. |
| T06 | Multiple branches | [Source](https://dentolize.com/egypt/) | Partial | T | One patient attends two branches. One identity persists while local treasury, stock and staff scopes stay separate. |
| T07 | Role dashboards | [Source](https://dentolize.com/dynamic-dashboard/) | Partial | T | Reconcile each role tile to authorized source rows. A search-only profile sees zero clinical or financial totals. |
| T08 | Analytics and drill-down | [Source](https://dentolize.com/analytics/) | Missing | N | For a fixed period reconcile collection rate, utilization and doctor performance to their permitted detail rows. |
| T09 | Daily reports | [Source](https://dentolize.com/quick-reports/) | Missing | N | Close a synthetic local day and reproduce collection, attendance and stock exceptions in a branch-scoped handover. |
| T10 | Audit events | [Source](https://dentolize.com/logs/) | Partial | T | Reconstruct who changed a price or moved a booking, old/new value, outcome and branch. A revoked reader cannot query history. |
| T11 | Protected audit search/export | [Source](https://dentolize.com/logs/) | Blocked | T | Filter by actor, date and action. Export reproduces only the approved subset and itself leaves a trace. |
| T12 | Settings and inheritance | [Source](https://dentolize.com/clinic-settings/) | Partial | T/A | Override local hours while retaining shared procedure definitions. Other branches and historical prices remain unchanged. |
| T13 | Print templates | [Source](https://dentolize.com/clinic-settings/) | Missing | N | Generate Arabic and English invoice, lab and prescription fixtures. Required fields survive pagination and RTL layout. |
| T14 | Shortcuts | [Source](https://dentolize.com/) | Unknown | T | Invoke the same permitted action via shortcut and navigation. A revoked action fails through both routes. |
| T15 | Session revocation | [Source](https://dentolize.com/logs/) | Partial | T | Revoke one active session while another remains valid. The revoked session loses protected data on its next read. |
| T16 | Security activity history | [Source](https://dentolize.com/logs/) | Partial | T | Review failed verification, session termination and permission change by actor. Denied readers see no activity details. |
| T17 | Two-factor account status | [Source](https://dentolize.com/logs/) | Blocked | N | An authorized administrator can distinguish enrolled and unenrolled accounts. The report discloses no factor secret. |
| T18 | Branch numbering and tax defaults | [Source](https://dentolize.com/clinic-settings/) | Missing | N | Changing one branch default applies to future documents only. Historical identifiers and tax snapshots remain stable. |

## Insurance and jurisdiction · I · Priority 7

| ID | Requirement | Dentolize | Snowy | Local evidence | Acceptance scenario |
| --- | --- | --- | --- | --- | --- |
| I01 | Policy and fee schedules | [Source](https://dentolize.com/insurance-management/) | Missing | N | Apply insurer-specific limits, exclusions and copay. A known EGP fixture reconciles payer plus patient to total. |
| I02 | Eligibility | [Source](https://dentolize.com/insurance-management/) | Missing | N | Expired coverage at booking produces an explicit unresolved or denied outcome with timestamp and source. |
| I03 | Preauthorization | [Source](https://dentolize.com/insurance-management/) | Missing | N | Partial approval against a plan preserves the requested amount and limits claimable value. |
| I04 | Claims lifecycle | [Source](https://dentolize.com/insurance-management/) | Missing | N | Submit, reject, correct, resubmit and settle one claim. One receivable remains throughout and rejection reason is retained. |
| I05 | Egyptian ETA document flow | [Scope?](https://dentolize.com/egypt/) | Unknown | N | Determine applicable invoice/receipt type with clinic adviser, then validate acceptance, rejection and correction in the applicable official sandbox. |
| I06 | ZATCA Phase 2 | [Source](https://dentolize.com/zatca-e-invoicing/) | Blocked | N | In approved Saudi test environment reconcile standard clearance, simplified reporting, QR, UUID and referenced credit/debit notes. |
| I07 | NPHIES | [Source](https://dentolize.com/nphies-integration/) | Blocked | N | With authorized test credentials round-trip eligibility, partial preauthorization, rejected claim and remittance with matching references. |
| I08 | Insurer reconciliation | [Source](https://dentolize.com/nphies-integration/) | Missing | N | Reconcile one partial remittance to an approved claim and reproduce remaining aged receivables without changing the patient portion. |

## Platforms, continuity and integrations · X · Priority 8

| ID | Requirement | Dentolize | Snowy | Local evidence | Acceptance scenario |
| --- | --- | --- | --- | --- | --- |
| X01 | Windows desktop workflow | [Scope?](https://dentolize.com/) | Partial | X | Run reception to closure on a reference Windows install with offline restart and documented resource budgets. |
| X02 | Android | [Source](https://dentolize.com/mobile-app/) | Partial | X | Repeat the approved daily workflow on the SM-T585, including rotation and process death. Compare persisted results to Windows. |
| X03 | iOS | [Source](https://dentolize.com/mobile-app/) | Missing | N | On a supported physical iPhone complete the agreed chart and booking workflow, including offline restart. |
| X04 | Web workspace | [Scope?](https://dentolize.com/) | Blocked | X | In two supported browsers complete the scoped workflow, verify logout/revocation and absence of sensitive stale data. |
| X05 | Offline operation | [Source](https://dentolize.com/mobile-app/) | Partial | X | Disconnect during an authorized clinical edit. Acknowledged work survives restart and expired authority cannot approve it. |
| X06 | Cloud synchronization | [Source](https://dentolize.com/mobile-app/) | Blocked | X | Edit one record offline on two devices. Reconnect in both orders. No silent loss, duplicate posting or enlarged authority. |
| X07 | Backup and restore | [Source](https://dentolize.com/faq/) | Partial | X | Restore a consistent multi-store snapshot onto an approved recovery target. Verify hashes, keys, integrity and every patient link. |
| X08 | Data migration in | [Source](https://dentolize.com/faq/) | Missing | N | Dry-run a synthetic import with duplicates and invalid links. Accepted plus rejected counts equal input, rerun adds zero duplicates. |
| X09 | Data portability out | [Source](https://dentolize.com/) | Missing | N | Export a scoped synthetic practice and independently reconcile entity counts, links, documents and monetary totals. |
| X10 | Branch-local deployment | [Scope?](https://dentolize.com/faq/) | Unknown | X | During WAN loss two authorized LAN clients share one branch authority. Test partition/rejoin with no parallel issuance. |
| X11 | Google Calendar | [Source](https://dentolize.com/integrations/) | Blocked | X | Create clinic appointment and external doctor block, sync both directions, then revoke access. No loop or patient details in event titles. |
| X12 | Google Drive | [Source](https://dentolize.com/integrations/) | Blocked | X | Back up permitted documents and images, verify hashes, revoke token and confirm later attempts fail closed. |
| X13 | Payment gateway | [Source](https://dentolize.com/integrations/) | Blocked | X | Signed sandbox callbacks for success, failure, duplicate and refund settle the intended invoice exactly once. |
| X14 | X-ray acquisition | [Source](https://dentolize.com/integrations/) | Blocked | X | Using a vendor test device attach the acquisition to the intended patient/tooth. Reject unsupported format and wrong-patient context. |
| X15 | REST API | [Source](https://dentolize.com/integrations/) | Blocked | X | Contract-test permitted patient, booking, invoice and treatment resources with two integration identities. Revocation and rate limits work independently. |
| X16 | Webhooks | [Source](https://docs.dentolize.com/api-reference/introduction) | Blocked | X | Sign versioned synthetic events, verify origin and deduplicate replay. Expose failed delivery and documented retry policy. |
| X17 | Notifications | [Source](https://dentolize.com/mobile-app/) | Blocked | X | Route booking, payment and task events by role. Device lock screen and revoked subscriptions reveal no clinical details. |
| X18 | Huawei distribution | [Source](https://dentolize.com/mobile-app/) | Missing | N | Install an approved signed build from the intended channel and verify role-filtered alerts on target hardware. |
| X19 | At-rest protection | [Source](https://dentolize.com/data-security/) | Blocked | X | With the supported device locked, offline inspection of database, media, restore staging and temporary files discloses no patient fields. |
| X20 | Transport protection | [Source](https://dentolize.com/data-security/) | Blocked | X | Reject invalid certificates and scope every endpoint. Cross-tenant and revoked tokens yield zero disclosed rows. |
| X21 | Service availability monitoring | [Source](https://dentolize.com/faq/) | Missing | N | Simulate an outage and recovery. Status changes without exposing any tenant identifiers. |
