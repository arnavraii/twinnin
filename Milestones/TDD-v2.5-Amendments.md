# TDD v2.5 — Amendment E (M5 architecture gate resolutions)

## Amendment E - M5 Architecture Gate Resolutions (v2.5)

> This amendment resolves the six conflicts between the approved architecture and the M5 architecture gate, recorded at the M5 conditional approval of 2026-10-15 and approved as CR-019. It is additive: requirements not named here are unchanged. Conflict references are to M5/M5-Architecture-Decision-Gate.md section 13.

### E1. Authoritative mutation boundary (amends 8, 12; resolves 13.2)

An authenticated server-side domain layer is mandatory. It is the only writer of authoritative domain state, and it validates every transition against the domain state machine before it is persisted.

| Operation class | Path | Basis |
|---|---|---|
| Profile, settings, interests, catalogue reads | Direct client read under RLS | Ownership predicates RLS expresses correctly |
| Discovery results | Domain layer | Eligibility is a computed ceiling intersection and requires server-side coarsening (E4) |
| Game session, round, answer, reveal | Domain layer only; no client write path | Transition legality is not expressible as a row predicate |
| Chemistry results | Domain layer only | Server decides presentation: numeric, qualitative or unavailable |
| Verification state, consent, entitlement | Domain layer only | Client-writable verification state is a critical defect |
| Jurisdiction policy | Read-only to clients; ops-only writes, audited | Policy is configuration, never user-writable |

- RLS is enabled on every table holding personal data and remains defence in depth. A table without a policy is a defect. RLS is never relied on as the sole control over an authoritative mutation.
- The service-role key is never present in a client bundle. Clients hold only the anonymous key.
### E2. Realtime is a transport for server-authored changes (amends 8; resolves 13.4)

The realtime channel distributes state authored by the domain layer. Clients subscribe and read; clients never write a row that another client consumes as game state.

- A client-to-client write pattern over the realtime channel is prohibited: it makes the datastore a message bus and each client a partial author of session state.
- Escalation responses are constant in shape and indistinguishable in timing between declined, not yet answered and never offered. No field, status code, payload size or latency difference may disclose a private consent decision. This is verified by test, not by inspection.
### E3. Region, residency and latency architecture (amends 6, 16; records 13.3)

The primary region is Canada (Central). Latency is measured from M5 for Canadian and United States users separately and segmented by user country. Mitigation may not replicate personal data outside Canada without an approved change request.

| Component | Required placement | Verified position |
|---|---|---|
| Primary database, Auth, object storage, backups | Canadian primary region | Confirmed in region per platform documentation |
| Functions handling personal data | Pinned to the primary region | Default execution is global and must be overridden by regional invocation |
| Operational logs and platform telemetry | Outside the primary region | Platform ingests and stores logs outside the region; register entry and the no-personal-data-in-logs control are mandatory |
| Object content delivery | Caching may occur outside the region | Configuration decision per bucket; personal media is not publicly cached |

- Read replicas serve read-only traffic and do not serve auth, storage or realtime traffic. A replica therefore cannot carry interactive game traffic, and replication is not a remedy for interactive latency.
- Latency mitigation is by region-pinned execution for read paths, local optimistic feedback with server confirmation for non-authoritative interface state, and protocol efficiency. No beat in any approved renderer rewards a participant for being faster than the other, which is what makes this tolerable.
- If measured latency fails an approved service level objective, the response is a change request against the objective or the architecture, not undocumented replication.
### E4. Location representation (amends 6; resolves 13.5)

Location is stored at the minimum precision each purpose requires, per FDD E2. Where a documented purpose requires a precise coordinate, precision is confined to that purpose and is never served.

- Coarsening and distance banding are performed server-side within the domain layer. A client that receives a precise coordinate has already received the data the control exists to withhold.
- Discovery queries are rate-limited per user, and repeated-query patterns characteristic of trilateration are detectable and logged as a safety signal.
- The representation decision is made before the first migration that touches location, because changing it afterwards is a data migration, an index rebuild and a rewrite of every discovery query.
- Location columns carry their purpose, retention class and lawful basis from the first migration that creates them.
### E5. Audit ledger (amends 12; resolves 13.6)

Audited events are rows in the primary database. For the event classes named in FDD E3 the audit row is written in the same transaction as the state change, and failure to write the audit row aborts the change.

- Audit tables are append-only: no application update or delete path, enforced at the database level.
- Audit retention is set by the retention policy and is independent of operational log retention, which is short.
- Operational logs never carry personal data. User identifiers only; never profile content, prompt text, answers or message content. This control is mandatory because platform logs are processed outside the primary region.
### E6. Policy resolution and cache invalidation (amends 7; resolves 13.8)

Jurisdiction policy is held in effective-dated, versioned tables, read through a single resolver, and cached under an explicit invalidation contract.

- Policy reads are cached with a short bounded lifetime. Every policy write advances a version token that invalidates the cache.
- The resolver returns the policy version alongside the resolved values, and the version is persisted on every decision record derived from it (FDD E4).
- The resolver is the only reader of policy tables. Scattered policy lookups are a defect.
- Per-pair resolution takes the stricter of the two jurisdictions: effective level is the minimum of each participant's ceiling and the mutually accepted level. This is implemented once, in the resolver, with tests.
- Policy rows are seeded by migration so that every environment holds reproducible policy.
### E7. Assurance artefact store (amends B4; resolves 13.7)

Assurance artefacts are excluded from the primary database and from its backup and point-in-time recovery set, per FDD E5.

- Artefacts are retained by the provider where the provider's contract and jurisdiction permit, or in a dedicated store with an independent lifecycle matched to the shortest applicable destruction schedule.
- The application database holds only the minimum verification result, its consent record and its audit trail.
- Point-in-time recovery retention on the primary database is set to the shortest window that meets the recovery objective, which also bounds the period during which any deleted personal data remains recoverable.
- Destruction is evidenced by a confirmable operation and an audit record. Recovery procedures are tested in a non-production environment during M5 and again at M11; an untested backup is not a backup.
