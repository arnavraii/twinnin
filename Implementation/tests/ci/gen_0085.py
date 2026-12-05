"""gen_0085.py — builds 0085_account_restrictions.sql (M11-A, CR-047). Run once; kept for review.

The existing gates are RE-CREATED FROM THEIR CURRENT TEXT with exact, counted substitutions, so
nothing in them changes except the restriction check — a reviewer can diff each function
against its source migration. Hand-written parts live in 0085_head.sql / 0085_tail.sql.

    python -I tests/ci/gen_0085.py
"""

import re
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
MIG = ROOT / "supabase" / "migrations"


def latest(name: str) -> tuple[str, str]:
    pat = re.compile(r"^create or replace function app\.%s\(" % re.escape(name), re.M)
    files = [f for f in sorted(MIG.glob("0*.sql")) if pat.search(f.read_text(encoding="utf-8"))
             and f.name < "0085"]
    src = files[-1]
    text = src.read_text(encoding="utf-8")
    starts = [m.start() for m in pat.finditer(text)]
    start = starts[-1]
    end_m = re.compile(r"^\$[a-z]*\$;[ \t]*$", re.M).search(text, start)
    return src.name, text[start:end_m.end()]


def sub(body: str, pairs, name):
    for a, b in pairs:
        n = body.count(a)
        if n != 1:
            sys.exit("%s: expected 1 occurrence, found %d of %r" % (name, n, a[:70]))
        body = body.replace(a, b, 1)
    return body


out = []


def emit(name, pairs, note, revoke):
    src, body = latest(name)
    body = sub(body, pairs, name)
    out.append("-- ---------------------------------------------------------------- %s\n"
               "-- Re-created from %s. %s\n%s\n\n%s\n" % (name, src, note, body, revoke))


# The pre-restriction chat gate, kept under a new name: READ and SAFETY paths use it.
src, body = latest("conversation_send_eligibility")
access = sub(body, [("create or replace function app.conversation_send_eligibility(",
                     "create or replace function app.conversation_access(")], "conversation_access")
out.append("-- ---------------------------------------------------------------- conversation_access\n"
           "-- A COPY of conversation_send_eligibility as it stood in %s, renamed: the participant,\n"
           "-- persistence, connection, eligibility and block checks with NO restriction. Read and\n"
           "-- safety paths use it so a restriction never takes away history or a check-in.\n%s\n\n"
           "revoke all on function app.conversation_access(uuid, uuid) from public, anon, authenticated;\n"
           % (src, access))

emit("call_eligibility", [
    ("""  if not app.is_interactive(v_other) then""",
     """  -- M11-A (CR-047). The caller's own restriction is named to the caller (their notice says
  -- so); the counterparty's is collapsed into `unavailable`, like every other reason.
  if app.restricted_for(p_user, 'call.participate') then
    return query select false, 'account_restricted';
    return;
  end if;

  if not app.is_interactive(v_other) or app.restricted_for(v_other, 'call.participate') then"""),
], "Adds the restriction check on both sides (behaviour A).",
    "revoke all on function app.call_eligibility(uuid, uuid) from public, anon, authenticated;")

emit("pair_discoverable", [
    ("""  if a.deleted_at is not null or b.deleted_at is not null then
    return false;
  end if;""",
     """  if a.deleted_at is not null or b.deleted_at is not null then
    return false;
  end if;

  -- M11-A (CR-047). A restricted person neither sees a feed nor appears in one. The SAME
  -- false as a block or an ineligible account: nothing here says which.
  if app.restricted_for(p_a, 'discovery.participate') or app.restricted_for(p_b, 'discovery.visible') then
    return false;
  end if;"""),
], "Restricted on either side -> not discoverable, indistinguishable from any other reason.",
    "revoke all on function app.pair_discoverable(uuid, uuid, timestamptz) from public, anon, authenticated;")

emit("invite_to_game", [
    ("""  if not app.is_interactive(p_actor_id) or not app.is_interactive(v_other) then""",
     """  if not app.is_interactive(p_actor_id) or not app.is_interactive(v_other)
     or app.restricted_for(p_actor_id, 'play.participate')
     or app.restricted_for(v_other, 'play.participate') then"""),
], "Adds the restriction check on both sides.", "")

emit("respond_to_game_invitation", [
    ("""  if not app.is_interactive(v_inv.inviter_id) or not app.is_interactive(v_inv.invitee_id) then""",
     """  if not app.is_interactive(v_inv.inviter_id) or not app.is_interactive(v_inv.invitee_id)
     or app.restricted_for(v_inv.inviter_id, 'play.participate')
     or app.restricted_for(v_inv.invitee_id, 'play.participate') then"""),
], "Adds the restriction check on both sides.", "")

emit("construct_game_round", [
    ("""  if not app.is_interactive(v_session.user_lo)
     or not app.is_interactive(v_session.user_hi) then""",
     """  if not app.is_interactive(v_session.user_lo)
     or not app.is_interactive(v_session.user_hi)
     or app.restricted_for(v_session.user_lo, 'play.participate')
     or app.restricted_for(v_session.user_hi, 'play.participate') then"""),
], "A round is never built while either participant is restricted.", "")

emit("abandon_unplayable_session", [
    ("""  v_playable :=
    app.is_interactive(v_session.user_lo)
    and app.is_interactive(v_session.user_hi)""",
     """  v_playable :=
    app.is_interactive(v_session.user_lo)
    and app.is_interactive(v_session.user_hi)
    and not app.restricted_for(v_session.user_lo, 'play.participate')
    and not app.restricted_for(v_session.user_hi, 'play.participate')"""),
], "A session with a restricted participant cannot continue, so it may be abandoned.", "")

emit("notification_permitted", [
    ("""    if not app.is_interactive(p_actor) then return false; end if;""",
     """    if not app.is_interactive(p_actor) then return false; end if;
    -- M11-A. Nothing a restricted person did reaches anyone, including what was queued
    -- before the restriction (this is re-checked at delivery).
    if app.is_restricted(p_actor) then return false; end if;"""),
], "Suppresses anything a restricted ACTOR caused; a restricted recipient still gets their own "
   "check-in and support replies.",
    "revoke all on function app.notification_permitted(uuid, uuid, uuid, uuid) from public, anon, authenticated;")

# READ and SAFETY date paths keep today's semantics: they move to the unrestricted access gate.
for fn in ("date_plan_view", "current_date_plan", "booking_status", "cancel_date_plan", "schedule_checkin",
           "option_venue_ref"):
    src, body = latest(fn)
    n = body.count("app.date_plan_eligibility(")
    if n < 1:
        sys.exit("%s: no date_plan_eligibility call" % fn)
    body = body.replace("app.date_plan_eligibility(", "app.date_plan_access(")
    out.append("-- ---------------------------------------------------------------- %s\n"
               "-- Re-created from %s with date_plan_eligibility -> date_plan_access (%d call). A READ,\n"
               "-- a CANCEL or the SAFETY check-in: never taken away by a restriction (matrix rows 8, 11).\n%s\n"
               % (fn, src, n, body))

emit("support_resolve", [
    ("""  c := app.support_require_case(p_operator, p_case, 'support.handle');""",
     """  c := app.support_require_case(p_operator, p_case, 'support.handle');
  -- M11-A. An appeal is decided through app.decide_appeal, which lifts or upholds the
  -- restriction it concerns; the generic resolve cannot close one without that decision,
  -- and the appeal resolutions cannot be used for anything else.
  if c.category = 'appeal' then
    raise exception 'use_appeal_decision' using errcode = 'invalid_parameter_value';
  end if;
  if p_resolution in ('restriction_upheld', 'restriction_lifted') then
    raise exception 'resolution_invalid' using errcode = 'invalid_parameter_value';
  end if;"""),
], "Appeals are decided only through decide_appeal.",
    "revoke all on function app.support_resolve(uuid, uuid, app.support_resolution) from public, anon, authenticated;")

emit("support_case", [
    ("""    'assigned_to', (select display_name from app.operators where id = c.assigned_operator),""",
     """    'assigned_to', (select display_name from app.operators where id = c.assigned_operator),
    -- M11-A. An appeal shows the restriction it concerns — to OPERATORS only.
    'restriction', (select jsonb_build_object(
                       'restriction_id', r.id, 'kind', r.kind, 'category', r.category,
                       'effective_from', r.effective_from, 'expires_at', r.expires_at,
                       'lifted_at', r.lifted_at, 'rationale', r.internal_rationale,
                       'applied_by', (select display_name from app.operators where id = r.applied_by))
                      from app.account_restrictions r where r.id = c.restriction_id),"""),
], "Adds the appealed restriction to the operator's view of an appeal case.",
    "revoke all on function app.support_case(uuid, uuid) from public, anon, authenticated;")

head = (ROOT / "tests" / "ci" / "0085_head.sql").read_text(encoding="utf-8")
tail = (ROOT / "tests" / "ci" / "0085_tail.sql").read_text(encoding="utf-8")
(MIG / "0085_account_restrictions.sql").write_text(
    head + "\n" + "\n".join(out) + "\n" + tail, encoding="utf-8")
print("wrote 0085_account_restrictions.sql")
