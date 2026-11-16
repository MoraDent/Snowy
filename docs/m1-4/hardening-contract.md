# M1.4 hardening contract (training only)

This addendum preserves the M1.3 restricted administrative-profile contract and the approved D-01/D-02/PI-001 identity boundaries. It is implementation acceptance documentation, not approval of broader production policies or a new patient wireframe.

| Surface | Inputs and allowed output | State/transition rules |
|---|---|---|
| Training controls | In-process persona session, explicit original training org/branch; no patient object | Revoke admin-read, invalidate session or simulate lost/unsupported context. No regrant within session; original-context restoration only. Clearly TRAINING ONLY. |
| Restricted search | Existing query and four-field candidate DTOs, local-only coverage | Session/context change clears results and selection synchronously. Old async responses are ignored. Restore context then run a fresh explicit search. Selection does not verify identity or read a profile. |
| Administrative profile | Local reference; separate administrative permission; four-field DTO only | Loading clears content. Ready requires repository/session/identity checks. Denied, unresolved, not-found, unavailable and error contain no profile. Revocation clears immediately; stale completion cannot restore it. Direct entry gets identical repository checks. |
| Registration/review operations | Existing durable IDs, canonical fixture payload, branch/actor and minimal audit | Saving/unknown prevents blind resend. Reconciliation reads durable state. Interrupted pending is offered for same-ID explicit resume. Repeated review command is a no-op; changed payload at same revision fails. Context loss clears protected UI; no operation moves branch. |

No medical, financial, full-phone, address or full Patient objects are added to these contracts. Registration/review actor roles remain separate from admin-read; clinical grants do not exist. Legacy full-data screens remain unavailable in default composition. Multi-branch grants, linking/merging, emergency activation and real identity proof are unsupported.

Acceptance evidence: 31 new focused tests; full 141-test regression; live SQLite screenshots; separate-process restart probe. Logical widths 390/699/700/849/850/1100 and text scales 1/2 were tested with Arabic RTL. Native Android keyboard/rotation/runtime acceptance remains pending. See [implementation report](implementation-report.md) and [manual Android script](android-manual-test.md).
