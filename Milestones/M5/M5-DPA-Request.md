# Data Residency and Subprocessor Request — Supabase

**Prepared for:** Supabase support / privacy team
**Prepared by:** Twinnin (working name)
**Project reference:** `xzscnstibtjcdgsygqlt` · region Canada (Central) `ca-central-1`
**Date:** 2026-10-31

Send via the dashboard support channel, or to the privacy contact named in the DPA.
Keep the reply: it becomes the evidence record for our cross-border processing register.

---

## Copy for sending

> **Subject:** Data residency confirmation and subprocessor list — project `xzscnstibtjcdgsygqlt` (ca-central-1)
>
> Hello,
>
> We are building a consumer application that will hold sensitive personal data, with a
> Canadian primary data region. We are documenting our cross-border processing position
> for Quebec Law 25 and PIPEDA purposes, and we need three points **confirmed in writing**
> rather than inferred from public documentation.
>
> Our project is `xzscnstibtjcdgsygqlt` in Canada (Central), `ca-central-1`.
>
> **1. Database and backup residency, stated separately**
>
> Please confirm, as two distinct statements:
>
> &nbsp;&nbsp;**(a)** The primary PostgreSQL database for this project resides in
> `ca-central-1`.
> &nbsp;&nbsp;**(b)** All automated backups, point-in-time-recovery data and any snapshot
> or archival copies of this project's database reside in `ca-central-1`.
>
> We ask for these separately because a Canadian database whose backups rest elsewhere
> would not satisfy our residency commitment. Please also confirm whether **any** replica,
> standby or copy of this project's application data is held outside Canada for any
> purpose, including disaster recovery or internal operations.
>
> **2. Realtime capacity and failover routing**
>
> &nbsp;&nbsp;**(a)** What are the concurrent-connection and message-throughput limits for
> the Realtime service on the Free and Pro plans?
> &nbsp;&nbsp;**(b)** Under failover or degraded conditions, can a Realtime connection for
> a `ca-central-1` project be routed to or served from infrastructure outside Canada? If
> so, under what circumstances?
>
> The second question is a residency question as much as a capacity one: an unanticipated
> cross-border failover would be an unregistered transfer for us.
>
> **3. Current subprocessor list and processing locations**
>
> Please provide the current subprocessor list with processing locations, and confirm how
> we will be notified of additions.
>
> We also ask you to confirm our understanding of three items from your public data
> residency documentation, as they apply to this project:
>
> &nbsp;&nbsp;**(a)** Operational **logs are ingested and stored in EU-based data
> centres**, and platform telemetry and service metadata are processed outside the
> project's region.
> &nbsp;&nbsp;**(b)** **Edge Functions execute globally by default**, and regional
> invocation must be configured explicitly to pin execution to `ca-central-1`.
> &nbsp;&nbsp;**(c)** Content served through the storage CDN **may be cached outside** the
> project's region depending on configuration and viewer location.
>
> If any of (a), (b) or (c) is inaccurate or has changed, please say so — we have designed
> controls around each, and we would rather correct our understanding than design around a
> stale document.
>
> Finally, please confirm the legal basis relied upon for transfers out of Canada under our
> DPA, and point us to the executed DPA for this account.
>
> We are happy to receive this as a support response, a signed letter, or a reference to
> existing contractual documentation — provided it is specific to this project's region and
> can be retained as evidence.
>
> Thank you,
> [name, role, Twinnin]

---

## Why each item is asked for — internal notes, not for sending

| Item | Why it matters |
|---|---|
| 1(a) + 1(b) separately | **M0 C8 / CR-004.** Public documentation says backups sit alongside the database; documentation is not a contractual commitment, and the entire residency position rests on it. Open item **O-1** |
| 1 "any copy outside Canada" | Closes the gap a narrow answer would leave |
| 2(a) capacity | Sizing live two-player sessions before beta. Open item **O-2** |
| 2(b) failover routing | A cross-border failover would be an **unregistered transfer** |
| 3 subprocessor list | **M0 C17**, blocking. Open item **O-3**; completes the register |
| 3(a) EU logs | Already accepted under **D-M5-04** with the no-personal-data-in-logs rule enforced in code and CI. Needs the written basis |
| 3(b) global functions | Drives **D-M5-06**: pin every function touching personal data |
| 3(c) CDN caching | Drives **D-M5-05**: personal media signed and non-cached |

**Expected outcome:** closes M5 exit criterion 10 and open items O-1 to O-3.
**Store the reply** with the M5 exit evidence and update `M5-C17-Register.md` from it.
