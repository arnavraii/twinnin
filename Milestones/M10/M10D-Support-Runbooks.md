# M10-D — Support and escalation runbooks

**Status: DRAFT FOR APPROVAL (2026-11-18), DEV only.** Applies to the internal operations tool
(`Implementation/admin/`, Support view) and the in-app Help & support screen (M1 AC-13).
Owners are named as **roles**; the product owner assigns people before any non-DEV use.
Nothing here is legal advice: where a statute may apply, the runbook routes to the owner who
decides, and the step says so.

## 1. What support is, and is not

- **Is:** a person asking about **their own** account, in the product, answered in the product.
- **Is not:** an emergency service; a way to look anyone up (there is **no search** — an operator
  reaches a person only through a request that person opened); a way to act on someone else's
  account; a channel for moderation outcomes.
- **Never gated.** Help is a protected capability (`account.support`): no eligibility, entitlement,
  restriction or experiment flag may stand between a person and a human (CR-047 row 14,
  `flags_never_decide.sh`, `safety_never_paywalled.sh`).

## 2. Roles and permissions (server-enforced on every call)

| Role | Can |
|---|---|
| `support_agent` | read the queue and requests, take, reply, add internal notes, read **diagnostics**, show **safety resources**, escalate (with a reason), resolve non-escalated requests |
| `safety_lead` | everything above **plus act on escalated requests**: reply, return to the queue (reason), resolve |
| `moderator`, `product_lead` | **nothing in support** (least privilege) |

Every read of a request and of diagnostics is a durable audit row; escalation and de-escalation
record their reason. **No request text, note or reason is logged** (rule 50).

## 3. The lifecycle (a validated state machine — `policy.support_transitions`)

```
open ──reply & wait──▶ waiting_on_user ──person replies──▶ open
open / waiting_on_user ──escalate (reason)──▶ escalated   [safety lead only from here]
escalated ──return to queue (reason)──▶ open
open / waiting_on_user / escalated ──resolve (fixed resolution)──▶ resolved
resolved ──person replies──▶ open
```

The person sees three words only — *We're on it · Waiting for your reply · Resolved* — never
"escalated", never who is handling it. Replies are signed **"Twinnin support"**.

**First-response targets (PROVISIONAL, review 2027-05-18, `policy.support_targets`):** safety 4 h
· account access 24 h · data rights 72 h · technical 72 h · other 120 h. Targets are an
operational commitment, **not** a statement of any legal deadline. The queue sorts urgent first,
then overdue, then oldest.

## 4. Triage

1. **Read the request in full.** Reply in the person's locale (shown on the request). Never use
   machine translation on what they wrote (rule 9).
2. **Is anyone in danger now?** → §5.1 immediately, before anything else.
3. **Category** sets the route: account access §6 · data rights §7 · technical §8 · safety §5 ·
   other — answer or route.
4. **Need to know why something isn't working?** Use **Account diagnostics** (§9) — only for the
   requester, only for this request.
5. **Take** the request before replying so others don't duplicate work.

## 5. Safety escalation

### 5.1 Imminent danger (threat to life, someone with them now, self-harm)

- Reply at once: **contact emergency services now**; give the region's resources from **Safety
  resources for their region** (the same policy data as their SF-07 screen — rows are
  `cited_unverified` until Trust & Safety / Compliance verifies them).
- **Escalate** with a one-line reason. A safety lead takes over.
- Support **does not** contact emergency services, police or anyone else on the person's
  behalf, and does not use any location (none is held — rule 43). Whether Twinnin ever should is
  a policy decision for the **Trust & Safety / Compliance owner** with counsel; until then, the
  answer is: guide the person to emergency services.

### 5.2 Another user is harassing, threatening or pressuring them

- Tell them how to **report and block** that person from their profile (in-product, never
  paywalled). A report — not a support request — is what reaches the moderation queue with its
  context.
- **Escalate** if there is any threat of harm. The safety lead may review the related report in
  the moderation view.
- **Never** tell the person what happened to a report, or anything about the other account
  (CR-047 decision 2: acknowledgement only).

### 5.3 Possibly under 18 (them or someone else)

- About **someone else**: ask them to report the account with the *Possibly under 18* reason
  (it is prioritised in the moderation queue). Escalate.
- About **themselves**: escalate to a safety lead. Do not request ID or a birth certificate;
  age eligibility has its own server process (rule 63–67) and support never changes it.

### 5.4 Date-safety problems (check-in, trusted contact)

- Check-in timings are policy, not support's to change. Trusted-contact delivery is **not
  live in production** (fail-closed until C17 / provider approval) — never tell anyone a contact
  "was told". Escalate if the person is unsafe.

## 6. Account access

- Support **never** changes a sign-in email, password or identity on request, and never asks for
  a password, a card number or an ID document — impersonation is the attack this prevents.
- Point to the in-app sign-in and recovery flows. Diagnostics may show the account is not yet age
  eligible or not discoverable — explain what the person can do, in their own terms.

## 7. Data rights (access, correction, export, deletion, consent withdrawal)

- Route to the **in-app data-rights tools** and resolve as *Sent to the in-app data rights
  tools*. Consent withdrawal is never blocked (rule 57).
- If the person cannot use those tools, **escalate** to the **privacy officer** role. Statutory
  response deadlines (PIPEDA, Québec Law 25, US state law) are counsel's to state; the 72 h
  first-response target is not one of them.

## 8. Technical

- Use diagnostics to separate "account state" from "app fault" (e.g. no active device → push
  cannot arrive; quiet hours set → notifications are held, not lost).
- Never ask the person to send logs or screenshots containing other people's messages.

## 9. Diagnostics: what they contain, and how to use them

A fixed set of **states and counts** about the **requester's own** account: account-created day,
jurisdiction, locale, timezone, deletion requested, last-active day, age-eligibility **state**,
interactive, profile completeness counts, whether a coarse position is held, discoverable,
notification state and active device counts by platform, number of active connections,
entitlement keys, open support requests.

**Never:** birth date or age, location, photos, messages, game answers, who they are connected
to, blocks or reports made or received, moderation history, device tokens, email. Reading
diagnostics is **audited with the request as its purpose**; open them only when the request needs
them.

## 10. Requests support does not handle

| Request | Route |
|---|---|
| Law enforcement / legal process | **Legal owner** role. Support discloses nothing, confirms nothing, and records only that a request was routed. |
| Suspected privacy incident or breach | **Privacy officer** role, immediately. Do not investigate in the tool; preserve the request. |
| Media, partnerships | Out of scope; resolve as *Answered* with the public contact route once one exists. |
| Appeal of an enforcement decision | CR-047 (approved in principle, **not built**): in-app appeal, reviewed by a safety lead who did not make the decision. |

## 11. Must never

Ask for a password, card number or ID document · share anything about another person · reveal a
report's outcome or a reporter · promise an enforcement result · translate a person's words by
machine · contact a person off-platform · copy request text into chat tools, email, tickets or
logs outside the tool.

## 12. Production gates (carried, not done)

Operator SSO / separate IdP and production admin hosting · **C16** retention for support requests
and messages (no period is assumed; cascade on account deletion only) · **C17** before any
third-party help-desk, chat or analytics vendor · fr-CA human review of the tool and AC-13 copy
· named owners for privacy officer, legal and an on-call safety lead able to meet the 4 h safety
target · a notification to the person when support replies (today they see it on opening Help;
a new notification class is a separate change to the frozen M8-C set).
