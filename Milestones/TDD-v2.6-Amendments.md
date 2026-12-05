# TDD v2.6 — Amendment F (M5 implemented deviations)

## Amendment F - M5 implemented deviations (v2.6)

> This amendment records deviations between the approved architecture and the architecture AS IMPLEMENTED during M5, approved as CR-021. Each is a consequence of an approved decision or a defect found and fixed during implementation. It is additive: requirements not named here are unchanged.

### F1. PostGIS is deferred until a demonstrated use case requires it (amends 6, E4)

PostGIS is NOT enabled. The approved location-minimization model means no persistent exact user coordinate exists, so there is no user geometry to index and no spatial query to plan. Discovery operates on integer cell indices, and distance is served as a band computed from those indices.

- The extension is introduced only when a demonstrated use case requires it - venue search at M9 is the candidate - and not before.
- PostGIS must NOT be introduced merely to conform to an earlier architectural assumption. An unused spatial extension on a table holding no coordinates is an invitation to store one.
- Any later introduction states the use case, the data it requires, and the precision and retention that purpose justifies under FDD E2.
### F2. Row-level security is enabled on the policy schema (amends 7, E6)

Every table in the policy schema has row-level security enabled with no policies. Client grants were revoked, which was sufficient but relied on no future migration adding one; with security enabled and no policies, a later grant denies by default.

- One reviewed exception: a view exposing jurisdiction codes and display names only, required during onboarding before a user record exists. It exposes no policy value and no release state.
### F3. Audit atomicity is structural (amends 12, E3, E5)

Atomicity for sensitive event classes is guaranteed by composite domain functions that perform the state change and the audit write in a single function body, sharing a transaction by construction. A caller cannot make the change without the audit record.

- A runtime check for an open transaction is NOT used: a function cannot reliably detect whether its caller opened an explicit transaction block, because every statement already runs in one.
- The guarantee is verified by inducing an audit write failure and asserting the state change rolled back with it.
### F4. Verification state is a validated state machine (amends E1)

Transitions of verification state are validated against an explicit table of legal edges, each naming the actor types permitted to cause it. A transition absent from the table is refused, so anything unanticipated defaults to refusal.

- Four transitions are deliberately absent: unverified to verified, unverified to rejected, rejected to verified, and verified to pending.
- A user may never cause their own verification. An unattended job may release an expired attempt and may revoke a verification, but may NEVER cause a transition into verified: nothing unattended grants access. This invariant is asserted at migration time.
- Revoking or overturning a verification requires a stated reason, recorded in the audit ledger.
### F5. In-flight assurance attempts carry an explicit provider mapping (amends E5)

Each assurance attempt records its provider reference against the specific user, and the reference is consumed exactly once, atomically. The provider reference is server-held and is never returned to a client.

- This replaces resolving the user from verification state, which under concurrency could attribute an outcome to the wrong user.
- An assurance callback never takes the outcome, the method class or the user from the request body. The outcome is read back from the provider by reference; the method class comes from the recorded attempt.
- Unknown, already-consumed and expired references produce identical responses.
- An attempt that expires without an outcome returns the user to unverified so they may retry, rather than leaving them stranded.
### F6. Consent withdrawal is never blocked (amends E5)

Withdrawal of assurance consent always succeeds. Whether withdrawal revokes an existing verification is jurisdictional policy; where that policy is undefined, the privacy-protective branch is taken and the verification is revoked.

- This is the one place where failing closed would mean failing the user: refusing a withdrawal because configuration is missing is worse than revoking a verification that might not have required revocation.
- Artefact destruction on withdrawal is UNCONDITIONAL and is brought forward to the withdrawal service level, whatever the artefact's original schedule.
### F7. Destruction is a workflow, not a flag (amends B4, E5, E7)

Artefact destruction progresses from requested to confirmed, with attempts counted and failures recorded as error CODES only. Destruction is requested as soon as the assurance decision is recorded, not at the due date: the artefact has served its purpose the moment the outcome exists.

- Confirmation occurs only on a confirmed provider response. Marking an artefact destroyed on an unconfirmed response would be a fabricated compliance record.
- Outstanding and overdue destruction are reported as counts, so the obligation is evidenced rather than asserted.
- A provider error message is refused; only a code is stored, because a provider payload can echo back an artefact or a credential.
### F8. Observability adds no new personal data (amends 16, E3)

The conversion guardrails are aggregate views over data that already exists. The latency table carries a country, an operation and a duration, and no user reference of any kind.

- Latency is segmented by user country so that the service level for United States users served from the Canadian primary region is measurable from M5, which is what the M11 validation requires.
- Telemetry retention is policy-driven and fails closed where the period is undefined, in the same way as application retention. Operational backup retention remains distinct from both.
### F9. Constant-shape responses and a timing floor (amends E2)

Responses covering states that must not be distinguishable are constant in payload length, status code and header set, are not cacheable, and collapse 'forbidden' and 'not found' to a single external code. A timing floor flattens branch cost.

- A branch exceeding the floor is reported rather than hidden: it is a defect to fix, not a floor to raise, because raising the floor slows every request to the worst case.
- Existence parity is verified at the data layer: a row that exists but is not the caller's, and a row that does not exist, are indistinguishable.
