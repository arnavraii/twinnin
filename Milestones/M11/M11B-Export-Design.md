# M11-B — Data access / export: architecture (DESIGN ONLY, 2026-11-19)

**Status:** design for approval. **Nothing built, nothing enabled, no production processing.** Decision 4
(product owner): **operator-executed export for verified requests first**, designed so self-service can be
added later **without rebuilding the export service**.

## 1. Shape — one service, two front doors

```
  data_rights support case (exists, M10-D)          [later] in-app "Download my data"
              │                                                    │
   operator: verify identity ──► request an export ◄── same call ──┘
                                        │
             app.request_data_export(subject, requested_by, verification_ref)   (domain function)
                                        │  creates a JOB row; audited in the same transaction (rule 44)
                                        ▼
                     export worker (Edge Function, pinned ca-central-1)
                     builds from privacy.table_inventory — never a hand-written list
                                        │
               private Storage object (export bucket, never public, never cached)
                                        │
              delivery: one-time signed URL, short expiry (policy row), to the VERIFIED requester only
```

The front door is the only thing that differs: today an operator acting on a verified `data_rights`
case; later the person themselves, already authenticated. **The service, the job, the builder, the
redaction and the delivery are the same code.**

## 2. Rules it must enforce

1. **Verified requester.** An operator export requires a recorded identity verification on the case
   (method decided with counsel — decision 5 of the scope check); the subject is the case's own account,
   never a search (M10-D: there is no search). Self-service later: the authenticated user only.
2. **Server-authoritative.** The job decides what is exported; no client or operator names tables or columns.
3. **Built from the inventory.** Every `privacy.table_inventory` row with `personal = true` is covered or
   explicitly excluded with a reason — a new personal table without an export rule fails a test (as 420 does
   for classification).
4. **Shared records are redacted, not copied.** A person receives their OWN contributions and what they
   were shown — never another participant's private data merely because it sits in a shared row:
   * messages: their own messages in full; the other person's as they appear in the conversation is a
     **counsel decision** (default proposed: own messages only, with conversation metadata);
   * game answers: their own answers; **never** the other player's answer for a round the requester did not
     see revealed, and never a private Keep Talking decision of the other person (rule 78);
   * discovery: their own likes/passes; **never** who liked or passed on them (a disclosure the product
     withholds by design);
   * safety: reports they made; **not** reports about them, reviewer notes or rationale (CR-047 — the
     rationale, operator and reporter never reach the person);
   * trusted contacts: what they entered; nothing the contact did beyond agree/decline.
5. **Auditable.** Request, verification reference, start, completion, delivery and expiry are audit rows
   (append-only). The operator who ran it is recorded; the export's CONTENT is never logged (rule 50).
6. **Secure, time-limited delivery.** Private object, encrypted at rest by the platform, one-time signed URL,
   short expiry from a policy row (no compiled-in duration), deleted after expiry by a job that fails closed.
7. **In-region.** Builder and storage in `ca-central-1`; the export is a cross-border event only if the
   person downloads it abroad, which is theirs to do.
8. **Format.** Machine-readable (JSON per category, with a README) — portability (Law 25) — plus a
   human-readable summary; exact format is decision 5 of the scope check.

## 3. Not decided here (owners)

Identity-verification method · whether counterparties' messages are included · response deadlines per
regime · export-link expiry · whether a deleted account can still request an export (retention exception).
Nothing in this design runs against real data before CR-049 and those decisions.
