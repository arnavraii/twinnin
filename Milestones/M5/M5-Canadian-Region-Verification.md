# M5 — Canadian Primary Region Capability Verification

| Version | Status | Date | Audience |
|---|---|---|---|
| 1.0 | **COMPLETE — 6 PASS · 1 PARTIAL · 1 FAIL · 2 require written vendor confirmation** | 2026-10-15 | Product owner / Engineering / Privacy |

Required before M5 implementation begins. Blocking per **M0 C8 / CR-004** and the standing **D-b**
condition. Written evidence for all eight required capabilities, **with database residency and
backup residency answered separately** as instructed.

> **Nothing has been provisioned.** No project, database, bucket or paid plan exists. This
> verification was performed against the vendor's published documentation and legal resources.
> **Two items can only be closed by written vendor confirmation** — identified in §3 — and the
> gate records them as open rather than treating documentation as a contractual commitment.

**Headline: D-b holds for the system of record. One assumption in the gate document was wrong —
operational logs do not stay in Canada.** That is a C17 register item and a hard control
requirement, not a region change. Details in §2.7.

---

## 1. Verdict table

| # | Capability | Verdict | Consequence |
|---|---|---|---|
| 1 | PostGIS availability | **PASS** | Version confirmed on the project at first migration |
| 2 | Point-in-time recovery in region, on the intended plan | **PASS, with a material cost finding** | **PITR is a paid add-on at roughly US$100–400/month, not a plan inclusion.** Corrects the gate's cost estimate |
| 3 | Read replicas in region | **PASS on availability — but they cannot do the job §13.3 wanted** | Replicas serve read-only REST traffic only; **not auth, storage or realtime.** Replication is not a latency remedy for interactive play |
| 4 | Function availability and regional behaviour | **PASS, conditional on explicit pinning** | **Default execution is global.** Functions touching personal data must be pinned to `ca-central-1`; pinning also removes the latency benefit for US users |
| 5 | Realtime availability, capacity and regional routing | **PARTIAL** | Service is in-region; **capacity limits and routing require written vendor confirmation** |
| 6 | Object storage with a Canadian bucket location | **PASS, with a configuration condition** | Objects are in-region; **CDN caching can serve copies outside the region** — a per-bucket decision |
| 7 | Log and metric retention location | **FAIL as assumed** | **Logs are ingested and stored outside the primary region (EU data centres); platform telemetry is processed outside the region.** See §2.7 |
| 8 | **Backup storage location, separately from the database location** | **PASS** | Backups are hosted in the selected region alongside the database, per the vendor's residency resource. **Confirm in writing under the DPA** |

**6 PASS · 1 PARTIAL · 1 FAIL.** No failure defeats the Canadian primary region for the system of
record, so **no CR against D-b is required.** Two items need written vendor confirmation and one
needs a decision from you (§4).

---

## 2. Evidence, item by item

### 2.1 PostGIS — PASS

PostGIS is available as a Postgres extension and is enabled per project
(`create extension if not exists postgis;`), providing both the `geography` and `geometry` types.
The extension is managed from the project's extension list.

**Note the interaction with the modified §13.5 / FDD E2.** Under data minimization, most purposes
no longer need a precise coordinate at all, so PostGIS is needed for less than the TDD originally
implied — venue search and any documented precise purpose, not for storing every user's exact
position. **The exact PostGIS version is confirmed against the project at the first migration**,
because index-type support is version-dependent.

### 2.2 Point-in-time recovery — PASS, with a cost finding that changes the budget

Published position:

- Daily backups by plan: **Pro 7 days, Team 14 days, Enterprise up to 30 days.** The free tier has
  **no automatic backups** — manual export only.
- **PITR is an add-on**, available on Pro, Team and Enterprise, and requires **at least a Small
  compute add-on.**
- PITR retention and list price: **7 days ≈ US$100/month · 14 days ≈ US$200/month · 28 days ≈
  US$400/month.**

**This corrects the gate document.** §14 estimated a floor "well under US$250/month"; with PITR
and the required compute add-on on production, the realistic production-inclusive figure is
**roughly US$250–400/month**, and the §1 note that PITR "may force a higher plan tier" understated
it — it is a direct line item, not a tier effect.

**A convergence worth taking advantage of:** FDD E5 / TDD E7 require the **shortest** PITR window
that meets the recovery objective, because the window bounds how long deleted personal data stays
recoverable. The shortest window is also the cheapest. **7-day PITR is simultaneously the
best-priced and the most defensible option**, and it reduces the destruction-recoverability window
from the 30 days assumed in §13.7 to 7.

### 2.3 Read replicas — PASS on availability, and a finding that settles §13.3

`ca-central-1` is a supported replica region, and replicas can be created from project settings;
replica count is bounded by the compute add-on size.

**The finding that matters is a limitation, not availability.** Per the vendor documentation:

- "You can only read data from a Read Replica" — select operations only.
- Replicas work with **GET requests through the REST API** only.
- **"Requests to other Supabase products, such as Auth, Storage, and Realtime, aren't able to use
  a Read Replica."**

**Therefore a US read replica could not carry interactive game traffic at all.** Game sessions run
through authenticated domain-layer writes and the realtime channel — exactly the three services a
replica cannot serve. Option B in §13.3 would have **incurred the full privacy cost of replicating
Canadian personal data into the United States while delivering almost none of the latency benefit
it was proposed for.**

This is independent confirmation of your §13.3 decision from the platform's own constraints, and
it is worth recording because "add a US read replica" is the mitigation someone will propose again
at M11 when latency measurements arrive.

### 2.4 Functions — PASS, conditional on explicit pinning

Edge Functions are **deployed globally by default**, close to end users, rather than to a single
region. **Regional invocation** is supported to pin execution near the database, and the supported
regions include **`ca-central-1`**.

Two consequences, and they pull in opposite directions:

1. **Residency:** a function that handles personal data and is *not* pinned may execute outside
   Canada. **Pinning to `ca-central-1` is therefore mandatory for any function touching personal
   data** — recorded in TDD E3. The default is the unsafe one, which makes this a CI/review item
   rather than a one-time setting.
2. **Latency:** pinning is exactly what removes the benefit global deployment would have given US
   users. The §13.3 mitigation "regional edge functions for read paths" is **weaker than the gate
   document implied** — we can pin *to Canada* for residency, but we cannot run personal-data logic
   near a Texas user without moving personal data. Latency mitigation therefore rests on protocol
   efficiency, local optimistic feedback, and the fact that no approved renderer rewards speed.

### 2.5 Realtime — PARTIAL

The vendor's residency resource confirms the database, Auth and Storage are hosted in the selected
region, and realtime is part of the project's regional footprint. **What is not published** is
concurrent-connection capacity, message-throughput limits by plan, and whether routing can place a
connection outside the region under failover.

**For a two-player live game this is a capacity question, not only a residency one.** Left open and
assigned as a written vendor question (§3).

### 2.6 Object storage — PASS, with a configuration condition

"Your PostgreSQL database, as well as Auth service and Storage objects are hosted in that region,
alongside backups." So a Canadian bucket location is satisfied — bytes rest in region.

**The condition:** content served through a global CDN "may be cached or served through a global
CDN outside your region, depending on your configuration and end-user locations." Profile
photographs are personal data. **Personal media must not be publicly cached**; it is served through
signed, non-cached paths, with CDN caching reserved for non-personal assets. Per-bucket
configuration decision, recorded in TDD E3.

### 2.7 Log and metric retention location — FAIL as assumed

The vendor's residency resource states plainly:

- **"Logs are ingested and stored at EU-based data centers."**
- **"Telemetry, logs, and service metadata are processed outside your region to operate and secure
  the platform."**
- Transfers to Singapore and the US occur "under the Standard Contractual Clauses (SCCs), as
  incorporated in our DPA."

**The gate document (§8) asserted application logs "must stay in the Canadian region." That
requirement cannot be met on this platform.** The assertion was wrong, and this is the one
verification item that changed a recommendation rather than confirming it.

**What it does and does not mean:**

- It does **not** defeat D-b. D-b governs the **primary data region for the system of record**, and
  the database, Auth, Storage and backups are all in region.
- It **is** cross-border processing, and **M0 C17 already requires exactly this to be documented
  independently of the primary region.** This becomes a register entry, not a surprise.
- It makes the **"no personal data in logs" control load-bearing rather than hygienic.** A log line
  containing an answer or a message is now also an international transfer of intimate personal
  data. TDD E5 states the control; it needs enforcement, not just documentation.
- **C8a applies directly:** Canadian storage must never be represented as removing a transfer
  obligation. Quebec Law 25's obligation attaches to transfer out of Quebec, and these logs leave
  Canada entirely.

**A decision is required** on whether EU log storage is acceptable with the SCC/DPA basis plus the
no-personal-data control, or whether in-region self-hosted logging is warranted. Recommendation in
§4, D-M5-04.

### 2.8 Backup storage location — PASS

Answered **separately from the database**, as instructed. The vendor's residency resource states
the database, Auth and Storage objects are hosted in the selected region **"alongside backups."**

So the failure mode the gate document warned about — a Canadian database whose backups rest
elsewhere — **does not apply here on the published position.** Two caveats:

1. Project deletion removes "all associated data, including any backups stored in S3", which
   confirms backups live in object storage; the residency statement places that storage in region.
2. Backup **retention** varies by plan (§2.2), which is a different question from location.

**This is the single most important item to obtain in writing under the DPA**, because the whole
C8/C16 position rests on it and because documentation can change without notice.

---

## 3. Items requiring written vendor confirmation

Neither is a blocker to beginning implementation; both must be closed before a jurisdiction reaches
`public`, and the DPA request should be sent now because response time is not controllable.

| # | Question | Why it must be in writing |
|---|---|---|
| V-1 | **Confirm database and backup residency in `ca-central-1`, stated separately, and confirm that no backup copy or replica of application data rests outside Canada** | The C8/C16/Law 25 position depends on it. Published documentation is not a contractual commitment |
| V-2 | Realtime concurrent-connection and throughput limits by plan, and whether connections may be routed or failed over outside the region | Capacity sizing for live two-player sessions, and a residency gap if failover crosses the border |

Also to be obtained with them, since it is the same request: the **current subprocessor list and
processing locations**, which populates the C17 register directly.

---

## 4. D-M5 decisions arising from verification

These are the decisions this verification forces. They sit in `M5-Gate-Resolution.md` §4 with the
rest of the D-M5 set; they are summarised here because they come from this evidence.

| # | Decision | Recommendation |
|---|---|---|
| D-M5-03 | PITR retention window | **7 days.** Cheapest *and* the shortest deleted-data recoverability window. Longer windows cost more and weaken the C16 position for no recovery benefit this product needs |
| D-M5-04 | Operational log residency | **Accept EU log storage under the DPA/SCC basis, with the no-personal-data-in-logs control enforced in code review and CI, and a C17 register entry.** Self-hosting logging in region is disproportionate for diagnostics that must contain no personal data by rule — but the rule becomes mandatory rather than advisory |
| D-M5-05 | CDN caching of personal media | **No public caching of personal media.** Signed, non-cached delivery; CDN for non-personal assets only |
| D-M5-06 | Function region pinning | **Pin every function touching personal data to `ca-central-1`**, and treat an unpinned function handling personal data as a CI-detectable defect, since the platform default is global |

---

## 5. Conclusion

**The Canadian primary region is verified as viable for the system of record, and D-b is
satisfied.** The database, Auth, object storage and backups are all in `ca-central-1`; PostGIS,
PITR, replicas, functions and realtime are all available there.

**No change request against D-b is required.** The standing condition — no workaround, no silent
region change — is not triggered, because no required capability is unavailable in the Canadian
region.

**Three things changed as a result of looking:**

1. **PITR is a US$100–400/month add-on**, not a plan inclusion. The gate's cost estimate was low.
2. **A US read replica could not have served game traffic anyway** — it does not serve auth,
   storage or realtime. The §13.3 decision is confirmed by the platform's own limits.
3. **Operational logs leave Canada**, which the gate document asserted they would not. It is a C17
   register item and it makes the no-personal-data-in-logs rule load-bearing.

**Written vendor confirmation of V-1 and V-2 remains open** and should be requested now.

---

## Sources

- [Supabase — Available regions](https://supabase.com/docs/guides/platform/regions.md)
- [Supabase — Read Replicas](https://supabase.com/docs/guides/platform/read-replicas)
- [Supabase — Backups (daily backups and PITR by plan, retention pricing)](https://supabase.com/docs/guides/platform/backups)
- [Supabase — Edge Functions regional invocation / global deployments](https://supabase.com/docs/guides/functions/global-deployments)
- [Supabase — Postgres extensions (PostGIS)](https://supabase.com/docs/guides/database/extensions)
- [Supabase — Data Residency and Transfers FAQ](https://supabase.com/legal/privacy-resources/data-residency-and-transfers-faq)
- [Supabase — GDPR compliance guide](https://supabase.com/docs/guides/security/gdpr-compliance.md)
