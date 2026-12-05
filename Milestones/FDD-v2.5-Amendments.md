# FDD v2.5 — Amendment E (M5 architecture gate resolutions)

## Amendment E - M5 Architecture Gate Resolutions (v2.5)

> This amendment resolves the six conflicts between the approved architecture and the M5 architecture gate, recorded at the M5 conditional approval of 2026-10-15 and approved as CR-019. It is additive: requirements not named here are unchanged. Conflict references are to M5/M5-Architecture-Decision-Gate.md section 13.

### E1. Authoritative state is authored only by the server (amends 12; resolves 13.2)

No client may author authoritative domain state. Every mutation of game session state, round state, answers, matching and pairing state, chemistry results, consent and escalation decisions, verification state, entitlement, release state and jurisdiction policy occurs through an authenticated server-side domain layer that validates the transition against the current state machine.

- Row-level authorization is defence in depth. It is never the sole control over an authoritative mutation, because it can express who may write a row but not whether a transition is legal given the current state of the round and both participants.
- No client write path exists to the tables holding the state named above. A client requests a transition; it never records one.
- Direct client reads under row-level authorization remain correct for profile, settings, interests and catalogue content.
### E2. Location data minimization by purpose (new 5.17; resolves 13.5)

Location precision and retention are determined per purpose, by data minimization, and not by a single product-wide rule. Persistent exact coordinates require a documented purpose that cannot be served by a coarsened representation; absent such a purpose, an appropriately coarsened representation is stored.

| Purpose | Minimum precision | Retention |
|---|---|---|
| Jurisdiction determination | Jurisdiction identifier only; no coordinate retained | Current value plus audited change history |
| Discovery and distance display | Coarsened cell, approx. 2-5 km; banded distance served | Current value only; replaced on update |
| Game Now availability | Coarsened cell, same representation as discovery | Ephemeral; session lifetime |
| Venue search | Transient query coordinate, not persisted to the user record | Not retained beyond the request and its audit entry |
| Safety and fraud | Only what an open report or investigation requires | Case lifetime under the retention policy, then destroyed |

- Served distance is banded, never a precise figure, and banding is applied by the server. A client is never given a counterparty coordinate or an unbanded distance.
- No surface, export, notification or API response discloses a coordinate belonging to another user at any precision.
- Each purpose above is recorded with its lawful basis and its retention class in the retention policy, per jurisdiction.
### E3. Audited events are durable records (amends 12; resolves 13.6)

An audited event is a durable database record, not an operational log line. Operational logs are diagnostic telemetry and are never the audit ledger.

- Where the audited event must be atomic with the state change it describes - verification state change, consent capture or withdrawal, biometric notice and consent, policy edit, release-state promotion or demotion, deletion or destruction execution, entitlement change - the audit record is written in the same database transaction as the change. If the audit write fails, the change does not occur.
- Audit records are append-only. No application path updates or deletes them.
- Audit records are retained under the retention policy, independently of and far longer than operational log retention.
- An audit record names the actor, the time, the before and after values, the reason where one is required, and the policy version in force (E4).
### E4. Every policy-derived decision records its policy version (amends 7; resolves 13.8)

Jurisdiction policy is effective-dated and versioned. Any decision derived from it records the policy identifier and version under which it was made.

- Decisions in scope include: age-assurance method requirement and outcome, content ceiling applied to a session, reachable ceiling for a pairing, discovery eligibility, drinking-age gating of a date type or venue, release-state checks, and retention class assignment.
- The product must be able to answer, for any past decision, which policy version produced it. A decision that cannot name its policy version is not auditable and is a defect.
- Policy is never stale at the point of decision. A cached policy read that cannot prove currency is not used to make a decision in scope.
### E5. Age-assurance artefacts are held outside the application datastore (amends 5.2, resolves 13.7)

Biometric templates, facial images, liveness captures, identity document images and any comparable assurance artefact are never stored in the primary application database or included in its ordinary backup set.

- The application datastore receives only the minimum verification result and metadata that approved policy requires: outcome, method class, jurisdiction, policy version, timestamps, provider reference and the consent record.
- The retained result is not reversible to the artefact and is not itself biometric data.
- Artefacts are held by the provider, or in a separate store whose lifecycle matches the applicable destruction schedule, so that destruction is genuine and cannot be undone by restoring the application database.
- Destruction is confirmable. A destruction obligation that cannot be evidenced is not satisfied.
### E6. Data location is a control, never a compliance claim (amends 11; records 13.3)

The Canadian primary region is retained for the system of record. Introducing replication of personal data outside Canada requires an approved change request and is never an optimisation.

- Where platform components process data outside the primary region - operational logs, telemetry, content delivery caching, function execution not pinned to the region - that processing is documented in the subprocessor and cross-border processing register independently of the primary region.
- Canadian primary storage is never represented as removing a privacy assessment or a transfer obligation.
