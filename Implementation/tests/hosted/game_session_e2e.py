#!/usr/bin/env python3
"""game_session_e2e.py — the M7 two-user game flow, against the hosted Canadian DEV project.

Three scenarios and a block of answer-privacy negatives, run over HTTP against the
deployed Edge Functions with real user JWTs from the hosted auth service. Nothing here
calls a database function directly: the whole point is to exercise

    Flutter-equivalent client -> authenticated domain API -> domain functions -> PostgreSQL

so that the hosted layers the local suites cannot reach — the gateway, JWT verification,
role mapping, function placement — are actually in the path (rule 60).

EVERY NEGATIVE IS PAIRED WITH A POSITIVE CONTROL (rule 74). M5's hosted verification
passed 35/35 against a project that could not serve a single domain endpoint, because an
unauthorized write is refused trivially when nothing is reachable. So each refusal here is
preceded by the same call succeeding for the caller who is entitled to make it, and the
summary records which boundary did the refusing.

Synthetic data only, on the reserved `.invalid` TLD, no biometric or document method, no
production credential (rule 59).
"""

import json
import os
import subprocess
import sys
import time
import urllib.error
import urllib.request

API = os.environ["TWINNIN_API_URL"].rstrip("/")
ANON = os.environ["TWINNIN_PUBLISHABLE_KEY"]
SERVICE = os.environ["E2E_SERVICE_KEY"]
DB_URL = os.environ["E2E_DB_URL"]
EVIDENCE = os.environ.get("EVIDENCE_DIR", "./hosted-evidence")

CHECKS = []
FAILED = []


def record(name, ok, detail=""):
    CHECKS.append((name, ok, detail))
    print(("PASS: " if ok else "FAIL: ") + name + (f" — {detail}" if detail else ""))
    if not ok:
        FAILED.append(name)


def expect(name, cond, detail=""):
    record(name, bool(cond), detail)
    if not cond:
        raise SystemExit(f"stopping: {name}")


# ---------------------------------------------------------------- transport
def http(method, url, headers=None, body=None):
    data = json.dumps(body).encode() if body is not None else None
    req = urllib.request.Request(url, data=data, method=method)
    req.add_header("content-type", "application/json")
    for k, v in (headers or {}).items():
        req.add_header(k, v)
    try:
        with urllib.request.urlopen(req, timeout=60) as r:
            raw = r.read().decode()
            return r.status, (json.loads(raw) if raw else {})
    except urllib.error.HTTPError as e:
        raw = e.read().decode()
        try:
            return e.code, json.loads(raw)
        except Exception:
            return e.code, {"raw": raw[:400]}


def fn(name, token, body=None):
    """Call a deployed Edge Function as a user."""
    return http(
        "POST",
        f"{API}/functions/v1/{name}",
        {"apikey": ANON, "authorization": f"Bearer {token}"},
        body if body is not None else {},
    )


def admin(path, body=None, method="POST"):
    return http(
        method,
        f"{API}{path}",
        {"apikey": SERVICE, "authorization": f"Bearer {SERVICE}"},
        body,
    )


def sql(statement, quiet=True):
    """psql against the hosted project, through docker (no local psql on this machine)."""
    # Explicit UTF-8 in both directions. The fr-CA fixtures carry accented characters, and
    # Python's default encoding on Windows is not UTF-8 — the first run of this script
    # sent `Lève-tôt` to the server as cp1252 and psql rejected the byte sequence.
    proc = subprocess.run(
        ["docker", "run", "--rm", "-i", "-e", "PGCLIENTENCODING=UTF8", "postgres:15",
         "psql", "-v", "ON_ERROR_STOP=1", "-qtA", DB_URL, "-f", "-"],
        input=statement, capture_output=True, text=True, encoding="utf-8",
    )
    if proc.returncode != 0:
        print(proc.stderr[-2000:])
        raise SystemExit("psql failed")
    out = proc.stdout.strip()
    if not quiet:
        print(out)
    return out


# ---------------------------------------------------------------- dev guard
if any(s in API for s in ("prod", "production", "live")):
    raise SystemExit(f"REFUSING: {API} does not look like the DEV project (rule 3).")

real = sql("select count(*) from auth.users where email is null or email not like '%.invalid';")
if real != "0":
    raise SystemExit(f"REFUSING: {real} non-synthetic user(s) present. DEV is synthetic only.")
record("the project holds no non-synthetic users", True)

# ---------------------------------------------------------------- users
# A FRESH PAIR EVERY RUN (M11-F, 2026-11-18). Chemistry evidence is PAIR-level and accumulates
# across every session a pair has played; the reused alice/bob accounts carried ~250 rounds from
# M7 renderer and device work, so "a dimension with no relevant prompt" was no longer true of them.
# New synthetic `.invalid` accounts each run make that premise hold; the assertion is unchanged.
RUN = time.strftime("%Y%m%d%H%M%S")
USERS = {
    # ISOLATION BY LOCALE COVERAGE (M11-F, 2026-11-18). Alice and Bob play in en-US, which ONLY
    # this suite's prompts render on DEV — so the server's own random choice among servable
    # prompts can only land on them. Nothing about selection or validation changes; the premise
    # is checked below rather than assumed.
    "alice": (f"alice.m7.{RUN}@twinnin-dev.invalid", "en-US"),
    "bob": (f"bob.m7.{RUN}@twinnin-dev.invalid", "en-US"),
    "chloe": (f"chloe.m7.{RUN}@twinnin-dev.invalid", "fr-CA"),
}
ids, tokens = {}, {}

for who, (email, _locale) in USERS.items():
    status, data = admin("/auth/v1/admin/users", {"email": email, "email_confirm": True})
    uid = data.get("id", "")
    if not uid:
        # TEST-ENVIRONMENT DEFECT, FIXED 2026-11-18 (M10 exit): the admin listing is PAGINATED
        # (first page only), and DEV now holds hundreds of synthetic accounts, so an existing
        # fixture account fell off the page and the suite stopped at setup. Exact lookup by the
        # fixture's own address instead — the synthetic-only guard above is unchanged.
        uid = sql(f"select id from auth.users where email = '{email}';", quiet=True)
    if not uid:
        raise SystemExit(f"could not create or find {email}")
    ids[who] = uid

expect("three synthetic users exist in the hosted auth service", len(set(ids.values())) == 3)

# ---------------------------------------------------------------- application rows
sql(f"""
do $$
declare v uuid; v_pol policy.resolved;
begin
  if not exists (select 1 from policy.versions where jurisdiction_code = 'CA-ON') then
    insert into policy.versions (jurisdiction_code, version, effective_from, published_at, published_by)
    values ('CA-ON', 1, now() - interval '1 day', now() - interval '1 day', 'e2e')
    returning id into v;
    insert into policy.age_content (version_id, age_floor, drinking_age, content_ceiling)
    values (v, 18, 19, 'flirty');
    insert into policy.av_methods (version_id, method_class, requirement)
    values (v, 'declared_dob', 'required');
  end if;

  insert into app.users (id, jurisdiction_code, locale, comfort_ceiling)
  values ('{ids["alice"]}', 'CA-ON', 'en-US', 'flirty'),
         ('{ids["bob"]}',   'CA-ON', 'en-US', 'flirty'),
         ('{ids["chloe"]}', 'CA-ON', 'fr-CA', 'flirty')
  on conflict (id) do update set locale = excluded.locale,
                                 comfort_ceiling = excluded.comfort_ceiling;

  perform app.mark_account_verified('{ids["alice"]}');
  perform app.mark_account_verified('{ids["bob"]}');
  perform app.mark_account_verified('{ids["chloe"]}');

  v_pol := policy.resolve('CA-ON');
  -- Two steps, because there is NO ineligible -> eligible edge: a block is cleared by
  -- passing a check, routed through `additional_required`, never by fiat (rule 67). A
  -- previous run that left an account ineligible therefore cannot be reset in one move,
  -- and the operator edge is the one that lifts a block.
  perform app.set_age_eligibility_state(
    p_user_id => u, p_new_state => 'additional_required',
    p_actor_type => 'operator'::audit.actor_type,
    p_policy_id => v_pol.policy_id, p_policy_version => v_pol.policy_version,
    p_reason => 'synthetic M7 e2e fixture: routed through step-up (rules 59, 67)')
  from unnest(array['{ids["alice"]}'::uuid, '{ids["bob"]}'::uuid, '{ids["chloe"]}'::uuid]) u
  where (select age_eligibility_state from app.users where id = u)
          not in ('eligible', 'additional_required');

  perform app.set_age_eligibility_state(
    p_user_id => u, p_new_state => 'eligible',
    p_actor_type => 'service'::audit.actor_type,
    p_policy_id => v_pol.policy_id, p_policy_version => v_pol.policy_version,
    p_reason => 'synthetic M7 e2e fixture (rule 59)')
  from unnest(array['{ids["alice"]}'::uuid, '{ids["bob"]}'::uuid, '{ids["chloe"]}'::uuid]) u
  where (select age_eligibility_state from app.users where id = u) <> 'eligible';

  insert into app.profiles (user_id, display_name, birth_date, gender_identity,
                            matching_category, bio)
  values ('{ids["alice"]}', 'Alice', date '1995-03-04', 'unspecified', 'cat_a', 'Synthetic.'),
         ('{ids["bob"]}',   'Bob',   date '1994-07-19', 'unspecified', 'cat_a', 'Synthetic.'),
         ('{ids["chloe"]}', 'Chloe', date '1996-01-22', 'unspecified', 'cat_a', 'Synthetic.')
  on conflict (user_id) do nothing;
end $$;
""")

eligible = sql(
    "select count(*) from app.users where id in ('%s','%s','%s') and age_eligibility_state='eligible';"
    % (ids["alice"], ids["bob"], ids["chloe"])
)
expect("all three accounts are age eligible through the state machine", eligible == "3")

# ---------------------------------------------------------------- catalogue
# Six prompts, full en-US + en-CA + fr-CA parity. Scenario C removes parity from one and puts it
# back, so the catalogue must start complete or C would prove nothing.
sql("""
do $$
declare s uuid; i integer;
begin
  delete from app.prompt_renderings where reviewed_by = 'm7-e2e';
  for i in 1..6 loop
    insert into app.prompt_sources
      (game_type, intensity_level, option_structure, safety_class, status, approved_at, approved_by)
    values ('would_you_rather', 'icebreaker', 'binary', 'general', 'approved', now(), 'm7-e2e')
    returning id into s;
    insert into app.prompt_option_slots (source_id, slot_index, option_key)
    values (s, 0, 'early'), (s, 1, 'late');
    insert into app.prompt_renderings
      (source_id, source_version, locale, prompt_text, status, reviewed_by, reviewed_at)
    values (s, 1, 'en-CA', 'E2E prompt ' || i || ': early or late?', 'reviewed', 'm7-e2e', now()),
           (s, 1, 'en-US', 'E2E prompt ' || i || ': early or late?', 'reviewed', 'm7-e2e', now()),
           (s, 1, 'fr-CA', 'Invite E2E ' || i || ' : tôt ou tard?', 'reviewed', 'm7-e2e', now());
    insert into app.prompt_option_renderings
      (source_id, source_version, slot_index, locale, label, status, reviewed_by, reviewed_at)
    values (s, 1, 0, 'en-CA', 'Early riser', 'reviewed', 'm7-e2e', now()),
           (s, 1, 1, 'en-CA', 'Night owl',   'reviewed', 'm7-e2e', now()),
           (s, 1, 0, 'en-US', 'Early riser', 'reviewed', 'm7-e2e', now()),
           (s, 1, 1, 'en-US', 'Night owl',   'reviewed', 'm7-e2e', now()),
           (s, 1, 0, 'fr-CA', 'Lève-tôt',    'reviewed', 'm7-e2e', now()),
           (s, 1, 1, 'fr-CA', 'Couche-tard', 'reviewed', 'm7-e2e', now());
    insert into app.prompt_dimension_relevance (source_id, dimension_code, weight)
    values (s, 'humour', 'high');
  end loop;
end $$;
""")
record("six parity-complete prompts seeded in the hosted catalogue", True)

# THE ISOLATION PREMISE, ESTABLISHED — not assumed. If another fixture ever renders en-US, the
# server could legitimately serve it here, and the scenarios below would prove nothing; the
# suite stops and says so instead of failing for a reason that is not the product.
others = sql("""
select count(distinct s.id) from app.prompt_sources s
  join app.prompt_renderings r on r.source_id = s.id
 where s.game_type = 'would_you_rather' and s.intensity_level = 'icebreaker'
   and s.status = 'approved' and r.locale = 'en-US' and r.status = 'reviewed'
   and coalesce(s.approved_by, '') <> 'm7-e2e';""")
if others != "0":
    raise SystemExit(f"NOT RUN: isolation premise broken — {others} other prompt(s) render en-US")
record("isolation premise: only this suite's prompts are servable to an en-US participant", True)


def make_match(a, b):
    """Create the live match if there is not one, then read its id back.

    Deliberately two statements. A single `insert ... returning` prints the command tag
    when the row already exists, and psql hands that back as the id — which is how the
    first run of this script tried to invite on a match called "INSERT 0 0".
    """
    sql(f"""
    with p as (select * from policy.pair_ceiling('CA-ON','CA-ON')),
         o as (select least('{a}'::uuid,'{b}'::uuid) lo, greatest('{a}'::uuid,'{b}'::uuid) hi)
    insert into app.matches (user_lo, user_hi, policy_a_id, policy_a_version,
                             policy_b_id, policy_b_version, effective_ceiling)
    select o.lo, o.hi, p.policy_a_id, p.policy_a_version, p.policy_b_id, p.policy_b_version,
           p.effective_ceiling
      from p, o
     where not exists (select 1 from app.matches m
                        where m.user_lo = o.lo and m.user_hi = o.hi and m.ended_at is null);
    """)
    return sql(f"""
    select id from app.matches
     where user_lo = least('{a}'::uuid,'{b}'::uuid)
       and user_hi = greatest('{a}'::uuid,'{b}'::uuid)
       and ended_at is null
     limit 1;""")


match_ab = make_match(ids["alice"], ids["bob"])
match_ac = make_match(ids["alice"], ids["chloe"])
# A re-run must start from a known state. Any session or invitation these three synthetic
# accounts left open is closed out — NOT deleted: the sessions, rounds and answers of
# earlier runs stay where they are, and nothing in audit.events is touched. Only the
# in-flight lifecycle rows for these fixture users are reset, so the script can be run
# twice without the second run tripping over "a session is already active".
sql(f"""
update app.game_sessions
   set status = 'abandoned'
 where status = 'active'
   and (user_lo in ('{ids["alice"]}','{ids["bob"]}','{ids["chloe"]}')
        or user_hi in ('{ids["alice"]}','{ids["bob"]}','{ids["chloe"]}'));
update app.game_invitations
   set status = 'withdrawn', responded_at = now()
 where status = 'pending'
   and (inviter_id in ('{ids["alice"]}','{ids["bob"]}','{ids["chloe"]}')
        or invitee_id in ('{ids["alice"]}','{ids["bob"]}','{ids["chloe"]}'));
""")
record("any lifecycle rows left open by a previous run are closed, none deleted", True)

expect("a live match exists for each pair", bool(match_ab) and bool(match_ac))

# ---------------------------------------------------------------- real user JWTs
for who, (email, _l) in USERS.items():
    _, link = admin("/auth/v1/admin/generate_link", {"type": "magiclink", "email": email})
    otp = link.get("email_otp", "")
    status, verified = http(
        "POST", f"{API}/auth/v1/verify", {"apikey": ANON},
        {"type": "magiclink", "email": email, "token": otp},
    )
    tokens[who] = verified.get("access_token", "")

expect("every user holds a real hosted access token", all(tokens.values()))

# An anonymous call must not reach a handler at all. Recorded first, because every later
# "A cannot do X" check assumes authentication is the outer gate.
status, _ = http("POST", f"{API}/functions/v1/games-round", {"apikey": ANON}, {})
record("anonymous: the gateway refuses before any handler runs", status in (401, 403),
       f"HTTP {status}")


# ================================================================ scenario A — en-US / en-US
def play_session(host, guest, match_id, label):
    status, inv = fn("games-invite", tokens[host], {"match_id": match_id,
                                                    "game_type": "would_you_rather"})
    expect(f"{label}: invite accepted by the API", status == 201 and inv.get("invitation_id"),
           f"HTTP {status} {inv}")
    status, resp = fn("games-invitation-respond", tokens[guest],
                      {"invitation_id": inv["invitation_id"], "accept": True})
    expect(f"{label}: acceptance created a session", status == 200 and resp.get("session_id"),
           f"HTTP {status} {resp}")
    return resp["session_id"]


print("\n--- Scenario A: en-US / en-US ---")
sess_a = play_session("alice", "bob", match_ab, "A")

# Rule 15, through the API rather than asserted: a new pairing starts at Icebreaker.
level = sql(f"select intensity_level || '/' || reachable_ceiling from app.game_sessions where id = '{sess_a}';")
record("A: the session starts at icebreaker below a higher reachable ceiling (rule 15)",
       level.startswith("icebreaker/") and not level.endswith("/icebreaker"), level)

# Readiness: a round must not be constructible before both are ready. The positive control
# follows immediately, so this is not passing because construction is broken.
status, body_ = fn("games-round", tokens["alice"], {"session_id": sess_a})
record("A: no round before both are ready", status == 409 and body_.get("error") == "participants_not_ready",
       f"HTTP {status} {body_}")

fn("games-ready", tokens["alice"], {"session_id": sess_a})
status, rdy = fn("games-ready", tokens["bob"], {"session_id": sess_a})
expect("A: both ready", status == 200 and rdy.get("both_ready") is True, f"{rdy}")

status, round_a = fn("games-round", tokens["alice"], {"session_id": sess_a})
expect("A: the server constructed and served a round", status == 200 and "source_id" in round_a,
       f"HTTP {status} {round_a}")

status, round_b = fn("games-round", tokens["bob"], {"session_id": sess_a})
record("A: the second participant receives the SAME round, not a new one",
       status == 200 and round_b.get("source_id") == round_a["source_id"]
       and round_b.get("round_index") == round_a["round_index"],
       f"{round_a.get('source_id')} / {round_b.get('source_id')}")

recorded = sql(f"select source_id from app.game_rounds where session_id='{sess_a}' and round_index=0;")
record("A: the prompt was recorded server-side before either participant read it",
       recorded == round_a["source_id"], recorded)

# A answers; B has not.
status, ans = fn("games-answer", tokens["alice"],
                 {"session_id": sess_a, "round_index": 0, "option_key": "early"})
expect("A: alice's answer accepted", status == 200 and ans.get("accepted") is True, f"{ans}")
record("A: one answer does not reveal", ans.get("revealed") is False, f"{ans}")

status, rev_before = fn("games-reveal", tokens["alice"], {"session_id": sess_a, "round_index": 0})
record("A: alice cannot obtain bob's answer before he has given one",
       status == 200 and rev_before.get("revealed") is False
       and rev_before.get("other_option_key") is None, f"{rev_before}")

# B answers. Reveal becomes available to BOTH at once.
status, ans_b = fn("games-answer", tokens["bob"],
                   {"session_id": sess_a, "round_index": 0, "option_key": "late"})
record("A: the second answer reports the round revealed", ans_b.get("revealed") is True, f"{ans_b}")

status, rev_a = fn("games-reveal", tokens["alice"], {"session_id": sess_a, "round_index": 0})
status2, rev_b = fn("games-reveal", tokens["bob"], {"session_id": sess_a, "round_index": 0})
record("A: both participants become eligible for reveal simultaneously",
       rev_a.get("revealed") is True and rev_b.get("revealed") is True, f"{rev_a} / {rev_b}")
record("A: each sees their own answer and the other's actual key",
       rev_a.get("own_option_key") == "early" and rev_a.get("other_option_key") == "late"
       and rev_b.get("own_option_key") == "late" and rev_b.get("other_option_key") == "early",
       f"{rev_a} / {rev_b}")
record("A: the response SHAPE is identical before and after reveal",
       sorted(rev_before.keys()) == sorted(rev_a.keys()), f"{sorted(rev_a.keys())}")
record("A: the reveal carries no counterparty timestamp and no verdict",
       not any(k for k in rev_a if k.endswith("_at") or k in
               ("correct", "match", "agreed", "score", "verdict")), f"{sorted(rev_a.keys())}")

# A second round, then completion.
status, round2 = fn("games-round", tokens["alice"], {"session_id": sess_a})
record("A: a next round is constructed once the previous one closed",
       status == 200 and round2.get("round_index") == 1, f"HTTP {status} {round2}")
record("A: the second round is a different prompt", round2.get("source_id") != round_a["source_id"])

# ADDED CHECKS (M11-F, 2026-11-18). These two answers were unchecked, so when one failed the run
# reported only the downstream `round_still_open` from games-complete and the cause was invisible
# (CR-052 evaluation: an intermittent failure under the transaction pooler). Stricter, not weaker.
status, ans = fn("games-answer", tokens["alice"], {"session_id": sess_a, "round_index": 1, "option_key": "early"})
record("A: alice's second-round answer is accepted", status == 200 and ans.get("accepted") is True,
       f"HTTP {status} {ans}")
status, ans = fn("games-answer", tokens["bob"], {"session_id": sess_a, "round_index": 1, "option_key": "early"})
record("A: bob's second-round answer is accepted and closes the round",
       status == 200 and ans.get("accepted") is True and ans.get("revealed") is True, f"HTTP {status} {ans}")

status, comp = fn("games-complete", tokens["bob"], {"session_id": sess_a})
record("A: the session completes with both rounds recorded",
       status == 200 and comp.get("status") == "complete" and comp.get("rounds_played") == 2,
       f"HTTP {status} {comp}")

# ---------------------------------------------------------------- the presentation gate
status, chem = fn("chemistry-summary", tokens["alice"], {"session_id": sess_a})
dims = chem.get("dimensions", [])
expect("A: the chemistry endpoint answers", status == 200 and len(dims) > 0, f"HTTP {status}")

# Every dimension is unavailable, and the REASONS differ — which is the distinction rule
# 77 exists for. `humour` was the dimension the seeded prompts were tagged relevant to, so
# it has evidence and is held back only because D-M4-12 has approved no rule. The others
# have no relevant prompt at all. Collapsing those two into one state is exactly the
# mistake of treating no evidence as zero compatibility.
reasons = {d["dimension_code"]: d["unavailable_reason"] for d in dims}
record("A: every dimension is unavailable — D-M4-12 is OPEN and no rule is approved",
       all(d["presentation"] == "unavailable" for d in dims),
       f"{[(d['dimension_code'], d['presentation']) for d in dims][:3]}")
record("A: the dimension WITH evidence is held back by the missing rule, not by evidence",
       reasons.get("humour") == "no_approved_rule", f"humour: {reasons.get('humour')}")
record("A: a dimension with no relevant prompt says insufficient_evidence, not zero",
       all(v == "insufficient_evidence" for k, v in reasons.items() if k != "humour"),
       f"{reasons}")

record("A: no numeral, no zero, no band is returned in the unavailable state",
       all(d.get("band") is None for d in dims)
       and not any(k in d for d in dims for k in ("score", "percent", "value", "numeric")),
       "no value field present")

record("A: the client is not given the evidence counts it could infer eligibility from",
       not any(k in d for d in dims for k in ("relevant_responses", "evidence_eligibility")),
       f"{sorted(dims[0].keys())}")

# ---------------------------------------------------------------- Keep Talking
status, kt_a = fn("games-keep-talking", tokens["alice"], {"session_id": sess_a, "keep": True})
record("A: the first yes reads as closed, not pending — the wait is not observable",
       status == 200 and kt_a.get("outcome") == "closed", f"HTTP {status} {kt_a}")
record("A: the Keep Talking response carries nothing about the counterparty",
       list(kt_a.keys()) == ["outcome"], f"{sorted(kt_a.keys())}")

status, kt_b = fn("games-keep-talking", tokens["bob"], {"session_id": sess_a, "keep": True})
record("A: both yes returns an AUTHORITATIVE mutual from the server",
       status == 200 and kt_b.get("outcome") == "mutual", f"HTTP {status} {kt_b}")

status, kt_a2 = fn("games-keep-talking", tokens["alice"], {"session_id": sess_a, "keep": False})
record("A: a recorded Keep Talking decision cannot be reversed",
       status == 409 and kt_a2.get("error") == "decision_final", f"HTTP {status} {kt_a2}")

# CHANGED AT M8-A, AND WHY (rule 58 — a test changes only with its reason in the
# file). Until M8 this asserted that `app.connections` was EMPTY: at M7 a mutual
# outcome deliberately created nothing, because connections and persistent
# conversations were a later milestone (rule 78). That was right then. The
# product owner authorized M8-A, and migration 0043 makes the mutual branch
# create the connection.
#
# The assertion is INVERTED rather than deleted, and narrowed to THIS PAIR: a
# global count is now meaningless on a shared DEV project, and a mutual outcome
# that quietly stopped creating a connection would otherwise pass in silence —
# two people told they are connected with no way to reach each other.
conns = sql(f"""
  select count(*) from app.connections
   where user_a = least('{ids["alice"]}'::uuid, '{ids["bob"]}'::uuid)
     and user_b = greatest('{ids["alice"]}'::uuid, '{ids["bob"]}'::uuid)
     and ended_at is null;
""")
record("A: the mutual outcome created the connection for this pair (M8-A)",
       conns == "1", conns)

# And the privacy of the decision survived it: the response shape did not change.
record("A: and the outcome still carries nothing about the counterparty",
       list(kt_b.keys()) == ["outcome"], f"{sorted(kt_b.keys())}")

# ================================================================ scenario B — en-US / fr-CA
print("\n--- Scenario B: en-US / fr-CA ---")
sess_b = play_session("alice", "chloe", match_ac, "B")
fn("games-ready", tokens["alice"], {"session_id": sess_b})
fn("games-ready", tokens["chloe"], {"session_id": sess_b})

status, en = fn("games-round", tokens["alice"], {"session_id": sess_b})
status2, fr = fn("games-round", tokens["chloe"], {"session_id": sess_b})
expect("B: both participants were served the round", status == 200 and status2 == 200,
       f"{status}/{status2}")

record("B: same prompt SOURCE for both participants", en["source_id"] == fr["source_id"],
       f"{en['source_id']} / {fr['source_id']}")
record("B: same prompt VERSION for both", en["source_version"] == fr["source_version"],
       f"{en['source_version']} / {fr['source_version']}")
record("B: each participant received their own locale",
       en["locale"] == "en-US" and fr["locale"] == "fr-CA", f"{en['locale']} / {fr['locale']}")
record("B: the renderings are genuinely different text", en["prompt_text"] != fr["prompt_text"],
       f"{en['prompt_text'][:28]!r} / {fr['prompt_text'][:28]!r}")
record("B: the OPTION KEYS are identical across locales",
       sorted(o["option_key"] for o in en["options"]) ==
       sorted(o["option_key"] for o in fr["options"]),
       f"{[o['option_key'] for o in en['options']]}")
record("B: the option LABELS differ, so the keys are not the labels",
       sorted(o["label"] for o in en["options"]) != sorted(o["label"] for o in fr["options"]))

# Answers compare across locales: both pick the SAME key from different labels.
fn("games-answer", tokens["alice"], {"session_id": sess_b, "round_index": 0, "option_key": "early"})
status, ans_fr = fn("games-answer", tokens["chloe"],
                    {"session_id": sess_b, "round_index": 0, "option_key": "early"})
status, rev_fr = fn("games-reveal", tokens["chloe"], {"session_id": sess_b, "round_index": 0})
record("B: answers given through different localized labels compare as the same key",
       rev_fr.get("own_option_key") == "early" and rev_fr.get("other_option_key") == "early",
       f"{rev_fr}")

# ================================================================ scenario C — parity negative
print("\n--- Scenario C: the parity negative control ---")
# Take fr-CA parity away from EVERY prompt this session could still be served. Naming one
# prompt would be a coin flip: the server picks at random among the servable ones.
# EVERY seeded prompt loses fr-CA review, not only the ones this session has not used.
# Narrowing it to the unused ones left the English-only control free to pick a prompt that
# still had parity, which would have proved nothing about parity at all.
unreviewed = sql("""
update app.prompt_renderings r
   set status = 'in_review'
 where r.locale = 'fr-CA'
   and r.status = 'reviewed'
   and r.reviewed_by = 'm7-e2e'
returning r.source_id;""")
expect("C: fr-CA parity removed from every prompt still available to the mixed session",
       len(unreviewed.splitlines()) > 0, f"{len(unreviewed.splitlines())} prompt(s)")

status, blocked = fn("games-round", tokens["alice"], {"session_id": sess_b})
record("C: the mixed en-US/fr-CA session can no longer be served — and does not fall back",
       status == 409 and blocked.get("error") == "no_servable_prompt",
       f"HTTP {status} {blocked}")

# The same prompts, an English-only pair. This is the half that makes the check meaningful:
# without it, "blocked" could just mean the catalogue ran out.
sess_c = play_session("alice", "bob", match_ab, "C")
fn("games-ready", tokens["alice"], {"session_id": sess_c})
fn("games-ready", tokens["bob"], {"session_id": sess_c})
status, en_only = fn("games-round", tokens["alice"], {"session_id": sess_c})
record("C: the SAME prompts remain servable to an English-only session",
       status == 200 and "source_id" in en_only, f"HTTP {status} {en_only}")
record("C: the prompt it was served is one of the very prompts the mixed session refused",
       en_only.get("source_id") in unreviewed.splitlines(),
       f"{en_only.get('source_id')} among {len(unreviewed.splitlines())} un-reviewed")

sql("update app.prompt_renderings set status = 'reviewed', reviewed_at = now() "
    "where locale = 'fr-CA' and status = 'in_review' and reviewed_by = 'm7-e2e';")
status, restored = fn("games-round", tokens["alice"], {"session_id": sess_b})
record("C: restoring the fr-CA review restores mixed-locale servability",
       status == 200 and "source_id" in restored, f"HTTP {status} {restored}")

# ================================================================ answer-privacy negatives
print("\n--- Answer-privacy negative controls ---")
# Working state: session C, round 0, with alice answered and bob not.
fn("games-answer", tokens["alice"], {"session_id": sess_c, "round_index": 0, "option_key": "early"})

# POSITIVE CONTROL for everything below: the legitimate caller's identical call works. A
# refusal only means something once the same request has been shown to succeed.
status, ok = fn("games-reveal", tokens["alice"], {"session_id": sess_c, "round_index": 0})
expect("control: the participant's own reveal call succeeds", status == 200, f"HTTP {status}")

# (1) A reading B's answer before reveal.
record("1. alice cannot obtain bob's unanswered round through the API",
       ok.get("other_option_key") is None and ok.get("revealed") is False, f"{ok}")

# ... and not through the Data API either. The refusal's REASON is recorded rather than
# assumed: `app` is not published, so PostgREST refuses before RLS is ever consulted, and
# the positive control below proves the Data API itself is live (rule 74).
st_rest, rest = http("GET", f"{API}/rest/v1/game_answers?select=*",
                     {"apikey": ANON, "authorization": f"Bearer {tokens['alice']}"})
# The liveness half. `public.jurisdiction_names` IS published, so a 200 here proves the
# Data API is up, reachable and honouring this token — which is what makes the 404 above
# mean "that table is not served" rather than "nothing is served". Without this pair, the
# refusal above is the M5 failure mode exactly: a negative that passes because its target
# is unreachable is indistinguishable from one that passes because authorization refused
# it (rule 74).
st_live, _live = http("GET", f"{API}/rest/v1/jurisdiction_names?select=code&limit=1",
                      {"apikey": ANON, "authorization": f"Bearer {tokens['alice']}"})
record("1b. the Data API is live and serving, and still serves no app.game_answers",
       st_rest in (404, 400, 401, 403) and st_live == 200,
       f"game_answers HTTP {st_rest} ({rest.get('message', rest.get('code', ''))}); "
       f"published table HTTP {st_live}")

# (2) A submitting for B. There is no user field; the attempt must answer as ALICE or not
# at all — never as bob.
fn("games-answer", tokens["alice"], {"session_id": sess_c, "round_index": 0,
                                     "option_key": "late", "user_id": ids["bob"],
                                     "p_user_id": ids["bob"], "on_behalf_of": ids["bob"]})
bob_rows = sql(f"select count(*) from app.game_answers where session_id='{sess_c}' "
               f"and round_index=0 and user_id='{ids['bob']}';")
record("2. alice cannot submit for bob — no answer exists for him", bob_rows == "0", bob_rows)

# (3) A changing a committed answer.
status, changed = fn("games-answer", tokens["alice"],
                     {"session_id": sess_c, "round_index": 0, "option_key": "late"})
record("3. a committed answer cannot be changed",
       status == 409 and changed.get("error") == "answer_locked", f"HTTP {status} {changed}")
status, same = fn("games-answer", tokens["alice"],
                  {"session_id": sess_c, "round_index": 0, "option_key": "early"})
record("3b. but an identical retry is idempotent, not an error",
       status == 200 and same.get("accepted") is True, f"HTTP {status} {same}")

# (4) an option not on the served prompt.
status, badopt = fn("games-answer", tokens["bob"],
                    {"session_id": sess_c, "round_index": 0, "option_key": "neither"})
record("4. an option key not on the served prompt is refused",
       status == 400 and badopt.get("error") == "invalid_option", f"HTTP {status} {badopt}")

# (5) supplying a prompt the server did not select.
served = sql(f"select source_id from app.game_rounds where session_id='{sess_c}' and round_index=0;")
status, forced = fn("games-round", tokens["bob"], {
    "session_id": sess_c, "source_id": "00000000-0000-0000-0000-000000000001",
    "p_source_id": "00000000-0000-0000-0000-000000000001", "source_version": 99,
    "prompt_id": "00000000-0000-0000-0000-000000000001"})
record("5. a client-supplied prompt is not honoured — the recorded round is unchanged",
       status == 200 and forced.get("source_id") == served and forced.get("source_version") == 1,
       f"served {served}, returned {forced.get('source_id')}")

# (6) supplying chemistry / scoring / relevance data.
fn("games-answer", tokens["bob"], {"session_id": sess_c, "round_index": 0, "option_key": "late",
                                   "score": 99, "chemistry": {"humour": 100},
                                   "relevance": "high", "dimension_code": "humour",
                                   "presentation": "numeric"})
fn("games-complete", tokens["alice"], {"session_id": sess_c})
status, chem2 = fn("chemistry-summary", tokens["bob"], {"session_id": sess_c})
record("6. client-supplied scoring changes nothing: every dimension is still unavailable",
       status == 200 and all(d["presentation"] == "unavailable"
                             for d in chem2.get("dimensions", [])),
       f"HTTP {status}")

# (7) an unrelated authenticated user. Chloe's token is known to work — she played
# scenario B with it — so a refusal here is authorization, not a broken token.
status, intruder = fn("games-reveal", tokens["chloe"], {"session_id": sess_c, "round_index": 0})
record("7. an unrelated authenticated user gets 404 on someone else's session",
       status == 404, f"HTTP {status} {intruder}")
status, intruder2 = fn("games-answer", tokens["chloe"],
                       {"session_id": sess_c, "round_index": 0, "option_key": "early"})
record("7b. and cannot answer in it either", status == 404, f"HTTP {status} {intruder2}")
status, chloe_ok = fn("games-reveal", tokens["chloe"], {"session_id": sess_b, "round_index": 0})
record("7c. control: the same token works on chloe's OWN session", status == 200, f"HTTP {status}")

# (8) anonymous, against an endpoint proven to work with a token.
status, anon = http("POST", f"{API}/functions/v1/games-reveal", {"apikey": ANON},
                    {"session_id": sess_c, "round_index": 0})
record("8. anonymous access is refused at the gateway", status in (401, 403), f"HTTP {status}")

# ================================================================ scenario D — the stranded
# round, and the exit from it
#
# Two different states are needed and they cannot coexist, so the scenario moves between
# them deliberately:
#   * NO open round + a participant inert  -> construction is refused;
#   * an OPEN round + a participant inert  -> nothing can close it, which is the dead end.
# `games-round` returns an open round rather than building one, so asserting the
# construction refusal while a round is open would have asserted nothing.
print("\n--- Scenario D: a session that can no longer be played ---")
sess_d = sess_b
round_d = restored

# Close the round scenario C left open.
fn("games-answer", tokens["alice"],
   {"session_id": sess_d, "round_index": round_d["round_index"], "option_key": "early"})
status, closed = fn("games-answer", tokens["chloe"],
                    {"session_id": sess_d, "round_index": round_d["round_index"],
                     "option_key": "late"})
expect("D: the round is closed, so the next call must CONSTRUCT",
       status == 200 and closed.get("revealed") is True, f"HTTP {status} {closed}")

sql(f"""
do $$
declare v_pol policy.resolved;
begin
  v_pol := policy.resolve('CA-ON');
  perform app.set_age_eligibility_state(
    p_user_id => '{ids["chloe"]}', p_new_state => 'ineligible',
    p_actor_type => 'service'::audit.actor_type,
    p_policy_id => v_pol.policy_id, p_policy_version => v_pol.policy_version,
    p_reason => 'synthetic M7 e2e: stranded-round scenario (rule 59)');
end $$;""")

# (1) with no open round, construction is refused — and the refusal does not say whether
# the cause was eligibility or a dropped ceiling.
status, no_round = fn("games-round", tokens["alice"], {"session_id": sess_d})
record("D: no further round is constructed, and the refusal names neither cause",
       status == 403 and no_round.get("error") == "session_not_permitted",
       f"HTTP {status} {no_round}")

status, chloe_gated = fn("games-answer", tokens["chloe"],
                         {"session_id": sess_d, "round_index": round_d["round_index"],
                          "option_key": "late"})
record("D: an account that is not age eligible cannot reach a game endpoint at all",
       status == 403 and chloe_gated.get("error") == "not_age_eligible",
       f"HTTP {status} {chloe_gated}")

# Restore eligibility through the state machine: ineligible -> additional_required is an
# OPERATOR edge, and additional_required -> eligible is the service's. There is no
# ineligible -> eligible edge at all — a block is cleared by passing a check, never by
# fiat (rule 67).
sql(f"""
do $$
declare v_pol policy.resolved;
begin
  v_pol := policy.resolve('CA-ON');
  perform app.set_age_eligibility_state(
    p_user_id => '{ids["chloe"]}', p_new_state => 'additional_required',
    p_actor_type => 'operator'::audit.actor_type,
    p_policy_id => v_pol.policy_id, p_policy_version => v_pol.policy_version,
    p_reason => 'synthetic M7 e2e: operator lifts the block, routed through step-up (rule 67)');
end $$;""")
sql(f"""
do $$
declare v_pol policy.resolved;
begin
  v_pol := policy.resolve('CA-ON');
  perform app.set_age_eligibility_state(
    p_user_id => '{ids["chloe"]}', p_new_state => 'eligible',
    p_actor_type => 'service'::audit.actor_type,
    p_policy_id => v_pol.policy_id, p_policy_version => v_pol.policy_version,
    p_reason => 'synthetic M7 e2e: restored after step-up (rule 59)');
end $$;""")

# (2) POSITIVE CONTROL for the exit: while the session can be played, it refuses. Without
# this, the success below would not distinguish "it resolved a dead end" from "it closes
# anything".
status, refused = fn("games-abandon", tokens["alice"], {"session_id": sess_d})
record("D: a session that can still be played cannot be abandoned",
       status == 409 and refused.get("error") == "session_can_continue",
       f"HTTP {status} {refused}")

# (3) build the dead end: a round alice has answered, then chloe goes inert.
status, open_round = fn("games-round", tokens["alice"], {"session_id": sess_d})
expect("D: a new round is constructed once eligibility is restored", status == 200,
       f"HTTP {status} {open_round}")
stranded_index = open_round["round_index"]
fn("games-answer", tokens["alice"],
   {"session_id": sess_d, "round_index": stranded_index, "option_key": "early"})
sql(f"""
do $$
declare v_pol policy.resolved;
begin
  v_pol := policy.resolve('CA-ON');
  perform app.set_age_eligibility_state(
    p_user_id => '{ids["chloe"]}', p_new_state => 'ineligible',
    p_actor_type => 'service'::audit.actor_type,
    p_policy_id => v_pol.policy_id, p_policy_version => v_pol.policy_version,
    p_reason => 'synthetic M7 e2e: stranded-round scenario (rule 59)');
end $$;""")

status, stuck = fn("games-complete", tokens["alice"], {"session_id": sess_d})
record("D: completion refuses, because the session was NOT completed",
       status == 409 and stuck.get("error") == "round_still_open", f"HTTP {status} {stuck}")

status, gone = fn("games-abandon", tokens["alice"], {"session_id": sess_d})
record("D: the still-eligible participant closes it as ABANDONED, not complete",
       status == 200 and gone.get("status") == "abandoned", f"HTTP {status} {gone}")

status, kt_abandoned = fn("games-keep-talking", tokens["alice"],
                          {"session_id": sess_d, "keep": True})
record("D: an abandoned session reaches no Keep Talking decision",
       status == 409 and kt_abandoned.get("error") == "session_not_complete",
       f"HTTP {status} {kt_abandoned}")

half = sql(f"select count(*) from app.game_answers "
           f"where session_id = '{sess_d}' and round_index = {stranded_index};")
record("D: the half-answered round is left exactly as it was — and was never evidence",
       half == "1", f"{half} answer(s) on the stranded round")

# (4) the pair is unblocked. This is the condition the function exists for: before it,
# alice could never have played chloe again.
sql(f"""
do $$
declare v_pol policy.resolved;
begin
  v_pol := policy.resolve('CA-ON');
  perform app.set_age_eligibility_state(
    p_user_id => '{ids["chloe"]}', p_new_state => 'additional_required',
    p_actor_type => 'operator'::audit.actor_type,
    p_policy_id => v_pol.policy_id, p_policy_version => v_pol.policy_version,
    p_reason => 'synthetic M7 e2e: operator lifts the block (rule 67)');
end $$;""")
sql(f"""
do $$
declare v_pol policy.resolved;
begin
  v_pol := policy.resolve('CA-ON');
  perform app.set_age_eligibility_state(
    p_user_id => '{ids["chloe"]}', p_new_state => 'eligible',
    p_actor_type => 'service'::audit.actor_type,
    p_policy_id => v_pol.policy_id, p_policy_version => v_pol.policy_version,
    p_reason => 'synthetic M7 e2e: restored (rule 59)');
end $$;""")
status, again = fn("games-invite", tokens["alice"],
                   {"match_id": match_ac, "game_type": "would_you_rather"})
record("D: the pair can play again — the dead end is gone", status == 201,
       f"HTTP {status} {again}")

# ---------------------------------------------------------------- no answer in the logs
# WHOLE WORDS (M11-F, 2026-11-18). The unanchored pattern matched "esca-LATE-d" in M10-D's
# support escalation rows — no answer was there. `\m…\M` matches the option keys as words.
leak = sql(r"""
select count(*) from audit.events
 where after_state::text ~* '\m(early|late)\M' or before_state::text ~* '\m(early|late)\M';""")
record("no game answer reached the audit ledger's state images", leak == "0", leak)

# ---------------------------------------------------------------- summary
os.makedirs(EVIDENCE, exist_ok=True)
with open(f"{EVIDENCE}/m7-game-e2e.txt", "w", encoding="utf-8") as f:
    for name, ok, detail in CHECKS:
        f.write(("PASS " if ok else "FAIL ") + name + (f" — {detail}" if detail else "") + "\n")
    f.write(f"\n{len(CHECKS) - len(FAILED)}/{len(CHECKS)} checks passed\n")

print(f"\n{len(CHECKS) - len(FAILED)}/{len(CHECKS)} checks passed")
if FAILED:
    print("FAILED:")
    for name in FAILED:
        print("  - " + name)
    sys.exit(1)
