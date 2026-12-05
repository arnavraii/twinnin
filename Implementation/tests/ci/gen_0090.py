"""gen_0090.py — M11-B E1: generates migration 0090 (the personal-data inventory) from this file.

    python -I tests/ci/gen_0090.py > supabase/migrations/0090_privacy_inventory.sql   (needs .env: reads DEV)

THIS FILE IS THE REVIEWED SOURCE; the migration is its output. Every base table in `app`, `policy`, `audit`
and `privacy` is classified here — personal or not, whose data, which PROPOSED category (CR-054: categories
only, NO periods), and why it is held. What an account deletion does to each table today is NOT typed by
hand: the migration computes it with privacy.user_deletion_paths(), records it, and it is re-computed by
`tests/sql/420_privacy_inventory.sql` in CI — so a new cascade into, say, safety evidence fails CI until a
person updates this inventory on purpose.

Subjects: user (one person's own data) · shared (two users' interaction) · third_party (someone who never
signed up) · operator (staff acting in the internal tool) · aggregate (counts, no person) · none.
"""

import json
import os
import subprocess
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.join(HERE, "..", "..")

# table: (subject, proposed category, purpose)
PERSONAL = {
    "app.users": ("user", "account", "the account: jurisdiction, locale, eligibility state, lifecycle"),
    "app.profiles": ("user", "profile", "what others see before deciding to play"),
    "app.profile_preferences": ("user", "profile", "matching preferences"),
    "app.profile_interests": ("user", "profile", "chosen interests"),
    "app.profile_media": ("user", "profile_media", "profile photos (bytes in Storage) and their review state"),
    "app.user_location_cells": ("user", "location_cell", "coarse cell for discovery; no history, no coordinate"),
    "app.age_eligibility_evidence": ("user", "age_eligibility", "append-only evidence of the eligibility decision"),
    "app.platform_age_signals": ("user", "platform_age_signal", "platform age signal as an eligibility input (rule 66)"),
    "app.assurance_attempts": ("user", "assurance_result", "step-up assurance attempts (stub only on DEV)"),
    "app.assurance_consents": ("user", "assurance_consent", "consent records for assurance methods"),
    "app.assurance_results": ("user", "assurance_result", "minimum non-reversible assurance outcome"),
    "app.discovery_decisions": ("shared", "discovery_activity", "likes and passes; one person about another"),
    "app.matches": ("shared", "match_and_game", "a mutual like between two people"),
    "app.game_invitations": ("shared", "match_and_game", "an invitation to play"),
    "app.game_sessions": ("shared", "match_and_game", "a game between two people"),
    "app.game_rounds": ("shared", "match_and_game", "rounds of a session"),
    "app.game_answers": ("shared", "game_answers", "each player's answers — intimate content"),
    "app.keep_talking_decisions": ("shared", "match_and_game", "private mutual-consent decision"),
    "app.connections": ("shared", "connection", "two people who chose to keep talking"),
    "app.conversations": ("shared", "messages", "the conversation container"),
    "app.conversation_participants": ("shared", "messages", "who is in a conversation"),
    "app.messages": ("shared", "messages", "private messages — content"),
    "app.calls": ("shared", "call_metadata", "call lifecycle metadata; no media, no content"),
    "app.date_plans": ("shared", "date_planning", "a plan between two people"),
    "app.date_plan_options": ("shared", "date_planning", "proposed options (venue, time)"),
    "app.date_plan_option_votes": ("shared", "date_planning", "each person's votes"),
    "app.date_option_acknowledgements": ("shared", "date_planning", "cross-border notice acknowledgements"),
    "app.date_bookings": ("shared", "date_planning", "booking state (provider-independent)"),
    "app.date_feedback": ("user", "date_safety", "private post-date feedback"),
    "app.date_checkins": ("third_party", "date_safety", "safety check-in; holds the trusted contact's details"),
    "app.trusted_contacts": ("third_party", "trusted_contact", "a person who never signed up, until they agree"),
    "app.notifications": ("user", "notification_delivery", "queued notifications (content-free)"),
    "app.device_tokens": ("user", "notification_delivery", "push tokens (also held by FCM)"),
    "app.notification_preferences": ("user", "notification_delivery", "notification settings"),
    "app.user_reports": ("shared", "safety_case", "reports about another person — safety evidence"),
    "app.report_reviews": ("shared", "safety_case", "moderator decisions on a report"),
    "app.user_report_additions": ("shared", "safety_case", "further statements on an open report"),
    "app.user_blocks": ("shared", "safety_case", "one person blocking another"),
    "app.account_restrictions": ("user", "safety_case", "CR-047 restrictions and appeals"),
    "app.support_cases": ("user", "support_case", "Help & support requests"),
    "app.support_messages": ("user", "support_case", "the request thread"),
    "app.entitlement_grants": ("user", "entitlement", "audited entitlement grants"),
    "app.rate_counters": ("user", "operational", "throttling windows, pruned when they end"),
    "app.operators": ("operator", "operator_account", "internal staff accounts for the admin tool"),
    "audit.events": ("user", "audit_event", "append-only audit ledger; carries user and operator ids"),
}

# Not a person's data, with the reason. Everything else in the schemas is policy, catalogue or config.
NOT_PERSONAL_NOTES = {
    "app.metric_daily": "aggregate counts by jurisdiction and locale; small cells suppressed",
    "app.metric_rollups": "aggregate counts; no per-person rows",
    "app.latency_samples": "operational timings; no user id",
    "app.location_resolution_validations": "aggregate privacy study counts; no user id",
    "app.venues": "venue catalogue (fixtures and provider ids); not about a person",
    "app.search_areas": "area catalogue",
}

# Operator ids in otherwise non-personal records (who approved a rule, reviewed a prompt). Staff data.
OPERATOR_REFERENCES = {
    "app.chemistry_rules", "app.prompt_sources", "app.prompt_renderings", "app.prompt_option_renderings",
    "app.notification_templates", "policy.versions", "policy.flags", "policy.drinking_age",
    "policy.safety_resources",
}


def sql(statement):
    out = subprocess.run([sys.executable, "-I", os.path.join(ROOT, "tests", "hosted", "mgmt_sql.py"), statement],
                         capture_output=True, text=True, encoding="utf-8").stdout
    rows = json.loads(out or "[]")
    if isinstance(rows, dict):
        raise SystemExit("DEV read failed: %s" % str(rows)[:300])
    return rows


def q(s):
    return "null" if s is None else "'" + str(s).replace("'", "''") + "'"


def main():
    # UTF-8 regardless of the console code page: -I ignores PYTHONIOENCODING, and a cp1252 em dash
    # (0x97) in a migration is refused by PostgreSQL.
    sys.stdout.reconfigure(encoding="utf-8")
    tables = [r["t"] for r in sql("""select n.nspname||'.'||c.relname t from pg_class c join pg_namespace n
                                      on n.oid=c.relnamespace where n.nspname in ('app','policy','audit')
                                      and c.relkind='r' order by 1""")]
    unknown = sorted(set(PERSONAL) - set(tables))
    if unknown:
        raise SystemExit("classified tables that do not exist: %s" % unknown)
    rows = []
    for t in tables + ["privacy.table_inventory", "privacy.storage_inventory", "privacy.processor_inventory"]:
        if t in PERSONAL:
            subj, cat, purpose = PERSONAL[t]
            rows.append((t, True, subj, cat, purpose, "pending_policy"))
        elif t in OPERATOR_REFERENCES:
            rows.append((t, True, "operator", "operator_reference", "configuration that names the operator who "
                         "approved or reviewed it", "pending_policy"))
        else:
            rows.append((t, False, "aggregate" if "metric" in t else "none", None,
                         NOT_PERSONAL_NOTES.get(t, "configuration, catalogue or policy data; holds no person's data"),
                         "not_applicable"))
    print("-- 0090 — M11-B E1: the personal-data inventory, as data (2026-11-19).")
    print("-- GENERATED by tests/ci/gen_0090.py from its reviewed classification. Categories are PROPOSED")
    print("-- (CR-054) and carry NO retention period. `on_user_delete` is what deleting an app.users row does")
    print("-- to the table TODAY, computed from the schema; tests/sql/420 recomputes it in CI.")
    print("-- The schema is internal: no grant to anon or authenticated (rule 73).")
    print("begin;\n")
    print(open(os.path.join(HERE, "0090_head.sql"), encoding="utf-8").read())
    print("insert into privacy.table_inventory (table_name, personal, subject, data_category, purpose, disposition)"
          " values")
    print(",\n".join("  (%s, %s, %s, %s, %s, %s)" % (q(t), "true" if p else "false", q(s), q(c), q(pu), q(d))
                     for t, p, s, c, pu, d in rows) + ";\n")
    print(open(os.path.join(HERE, "0090_tail.sql"), encoding="utf-8").read())
    print("commit;")


if __name__ == "__main__":
    sys.exit(main())
