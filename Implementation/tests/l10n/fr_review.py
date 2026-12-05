"""fr_review.py — M11-D. The fr-CA human review: one inventory, one ledger, one gate.

    python -I tests/l10n/fr_review.py inventory   # rebuild l10n/fr-review/{inventory.json,workbook.csv}
                                                  #   (reads DEV for database content; needs .env)
    python -I tests/l10n/fr_review.py check       # CI: the ledger is honest (no network)
    python -I tests/l10n/fr_review.py exit-gate   # M11-D exit: everything reviewed, nothing stale

WHY. Every fr-CA string in Twinnin so far was DRAFTED (by Claude, rules 9 and 39 allow AI-assisted
drafting) and none has been through the professional Québécois reviewer approved under M0 D-f. Some
database rows even say `status = 'reviewed'` with `reviewed_by` = a fixture label such as
`authored-pending-fr-review` or `m7-wyr-fixture`: a label, not a person. M11-D closes that, and
needs one place that says, for every user-facing French string, whether a NAMED HUMAN reviewed
exactly the text that ships.

THE LEDGER (`l10n/fr-review/ledger.json`) is the only record of review:
  reviewers: { "<reviewer id>": { "name", "role", "appointed_by", "appointed_on" } }
  entries:   { "<item id>":     { "reviewer", "reviewed_on", "sha" } }
`sha` is SHA-256 over the English source and the French text together, so a review is of a
PAIR: change either side afterwards and the entry is STALE — the gate fails until it is reviewed
again. Claude never adds a reviewer or an entry on its own; entries come from the reviewer's
returned workbook. An entry naming an unregistered reviewer FAILS the check: there is no
"reviewed" without a person.

STATUSES: missing (no French at all — to AUTHOR) · unreviewed (a draft exists) · reviewed (a
current ledger entry) · stale (reviewed, then changed). `check` fails on stale or invalid
entries; it does not fail on the backlog, which is the work itself. `exit-gate` fails unless
every item is reviewed.

Nothing here translates anything. Game TITLES are not in the inventory as translatable items:
no approved fr-CA game names exist (product owner, 2026-11-19).
"""

import csv
from collections import Counter
import hashlib
import json
import os
import re
import subprocess
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
OUT = ROOT / "l10n" / "fr-review"
INVENTORY = OUT / "inventory.json"
LEDGER = OUT / "ledger.json"
WORKBOOK = OUT / "workbook.csv"
APP_EN = ROOT / "app" / "lib" / "l10n" / "app_en.arb"
APP_FR = ROOT / "app" / "lib" / "l10n" / "app_fr.arb"
ADMIN = ROOT / "admin" / "i18n.js"

# Found by the bilingual layout QA (screens_golden_test.dart in QA mode): French text that
# truncates at 100% text size where the English does not.
TRUNCATED_AT_100 = {"app:connectionsPlayToUnlock"}


def sha(en, fr):
    return hashlib.sha256(("%s\x1f%s" % (en or "", fr or "")).encode("utf-8")).hexdigest()


def item(id_, surface, context, en, fr, flags=()):
    return {"id": id_, "surface": surface, "context": context or "", "en": en or "",
            "fr": fr, "flags": list(flags)}


def translatable(items):
    # An item with no English has nothing to translate: notification BODIES are empty by design
    # for content-free classes (rule 50), and an empty French there is correct, not missing.
    return [i for i in items if i["en"].strip()]


# ------------------------------------------------------------------ file surfaces (no network)
def app_items():
    en = json.loads(APP_EN.read_text(encoding="utf-8"))
    fr = json.loads(APP_FR.read_text(encoding="utf-8"))
    out = []
    for k, v in en.items():
        if k.startswith("@"):
            continue
        desc = (en.get("@" + k) or {}).get("description", "")
        flags = ["truncates_at_100pct"] if "app:" + k in TRUNCATED_AT_100 else []
        out.append(item("app:" + k, "app", desc, v, fr.get(k), flags))
    return out


def admin_items():
    js = ("const window = {}; %s\nprocess.stdout.write(JSON.stringify(window.TWINNIN_ADMIN_STRINGS));"
          % ADMIN.read_text(encoding="utf-8"))
    # The script goes to node on STDIN, not `node -e`: the strings file outgrew Windows' 32 KB command-line limit
    # (WinError 206, 2026-11-27). What is read and checked is unchanged.
    data = json.loads(subprocess.run(["node", "-"], input=js, capture_output=True, text=True,
                                     encoding="utf-8", check=True).stdout)

    def flat(d, prefix=""):
        for k, v in d.items():
            if isinstance(v, dict):
                yield from flat(v, prefix + k + ".")
            else:
                yield prefix + k, v

    en, fr = dict(flat(data["en"])), dict(flat(data["fr"]))
    return [item("admin:" + k, "admin", "internal operations tool (operators, not consumers)",
                 v, fr.get(k)) for k, v in en.items()]


# ------------------------------------------------------------------ database surfaces (DEV)
def sql(statement):
    # Fail closed (2026-11-24): this used to read an EMPTY stdout as "no rows". When mgmt_sql.py could not run
    # (no SUPABASE_ACCESS_TOKEN in the environment) it crashed with nothing on stdout, and `inventory` silently
    # rewrote inventory.json WITHOUT the database surfaces, which `check` then reported as hundreds of orphaned
    # drafts. A helper that did not succeed is a failed read, never an empty catalogue.
    proc = subprocess.run([sys.executable, "-I", str(ROOT / "tests" / "hosted" / "mgmt_sql.py"), statement],
                          capture_output=True, text=True, encoding="utf-8")
    if proc.returncode != 0 or not proc.stdout.strip():
        raise SystemExit("database read failed (exit %d; load the DEV .env first) — inventory NOT written"
                         % proc.returncode)
    out = proc.stdout
    rows = json.loads(out)
    if isinstance(rows, dict):
        raise SystemExit("database read failed: %s" % str(rows)[:200])
    return rows


def _prompt_flags(r):
    flags = ["db_says_reviewed_by:%s" % r["reviewed_by"]] if r.get("status") == "reviewed" else []
    # Every prompt on DEV today was written for the M7 suites (`m7-*` labels). They are test
    # fixtures, not the beta catalogue, which the prompt-catalogue workstream has not produced.
    if str(r.get("reviewed_by") or "").startswith("m7-"):
        flags.append("dev_fixture_catalogue")
    return flags


def db_items():
    out = []
    for r in sql("""select e.class::text c, e.title et, e.body eb, f.title ft, f.body fb, f.status, f.reviewed_by
                     from app.notification_templates e
                     left join app.notification_templates f on f.class = e.class and f.locale = 'fr-CA'
                    where e.locale = 'en-CA' order by 1"""):
        flags = ["db_says_reviewed_by:%s" % r["reviewed_by"]] if r.get("status") == "reviewed" else []
        out.append(item("notif:%s:title" % r["c"], "push", "notification title — no content, ever (rule 50)",
                        r["et"], r["ft"], flags))
        out.append(item("notif:%s:body" % r["c"], "push", "notification body — no content, ever (rule 50)",
                        r["eb"], r["fb"], flags))
    for r in sql("""select e.kind k, e.text et, f.text ft from app.checkin_message_templates e
                     left join app.checkin_message_templates f on f.kind = e.kind and f.locale = 'fr-CA'
                    where e.locale = 'en-CA' order by 1"""):
        out.append(item("checkin:" + r["k"], "safety", "date safety check-in / trusted-contact message",
                        r["et"], r["ft"]))
    for r in sql("select code, category, label_en, label_fr from app.interest_tags order by sort_order, code"):
        out.append(item("interest:" + r["code"], "profile", "interest tag (%s)" % r["category"],
                        r["label_en"], r["label_fr"]))
    for r in sql("select code, display_name_en, display_name_fr from policy.jurisdictions order by code"):
        out.append(item("jurisdiction:" + r["code"], "policy", "jurisdiction name (policy.jurisdictions)",
                        r["display_name_en"], r["display_name_fr"]))
    for r in sql("select code, display_name_en, display_name_fr from policy.jurisdiction_names order by code"):
        out.append(item("jurisdiction-name:" + r["code"], "policy", "jurisdiction name (policy.jurisdiction_names)",
                        r["display_name_en"], r["display_name_fr"]))
    # The CURRENT version only — the one app.safety_resources_in() serves. The table is append-only, so
    # a corrected name is a new version and the old one is history, not a second item to review.
    for r in sql("""select * from (select distinct on (resource_key) resource_key, version, name_en, name_fr, state
                      from policy.safety_resources order by resource_key, version desc) c
                    where state = 'active' order by 1"""):
        out.append(item("safety-resource:%s:%s" % (r["resource_key"], r["version"]), "safety",
                        "safety resource name (cited_unverified; the reviewer checks the LANGUAGE, not the facts)",
                        r["name_en"], r["name_fr"]))
    for r in sql("""select e.source_id::text s, e.source_version v, e.prompt_text et, f.prompt_text ft,
                           f.status, f.reviewed_by
                      from app.prompt_renderings e
                      left join app.prompt_renderings f on f.source_id = e.source_id
                           and f.source_version = e.source_version and f.locale = 'fr-CA'
                     where e.locale = 'en-CA' order by 1, 2"""):
        flags = _prompt_flags(r)
        out.append(item("prompt:%s:%s" % (r["s"], r["v"]), "game", "game prompt (rule 35: per source version)",
                        r["et"], r["ft"], flags))
    for r in sql("""select e.source_id::text s, e.source_version v, e.slot_index i, e.label et, f.label ft,
                           f.status, f.reviewed_by
                      from app.prompt_option_renderings e
                      left join app.prompt_option_renderings f on f.source_id = e.source_id
                           and f.source_version = e.source_version and f.slot_index = e.slot_index
                           and f.locale = 'fr-CA'
                     where e.locale = 'en-CA' order by 1, 2, 3"""):
        flags = _prompt_flags(r)
        out.append(item("prompt-option:%s:%s:%s" % (r["s"], r["v"], r["i"]), "game", "game prompt option",
                        r["et"], r["ft"], flags))
    return out


# ------------------------------------------------------------------ ledger
def load_ledger():
    if not LEDGER.exists():
        return {"reviewers": {}, "entries": {}}
    return json.loads(LEDGER.read_text(encoding="utf-8"))


def classify(items, ledger):
    problems = []
    reviewers = ledger.get("reviewers", {})
    entries = ledger.get("entries", {})
    for rid, r in reviewers.items():
        for field in ("name", "role", "appointed_by", "appointed_on"):
            if not str(r.get(field, "")).strip():
                problems.append("reviewer %s has no %s" % (rid, field))
    by_id = {i["id"]: i for i in items}
    for iid, e in entries.items():
        if e.get("reviewer") not in reviewers:
            problems.append("%s: reviewed by an unregistered reviewer %r" % (iid, e.get("reviewer")))
        if iid not in by_id:
            problems.append("%s: ledger entry for an item that no longer exists" % iid)
    for i in items:
        e = entries.get(i["id"])
        if i["fr"] in (None, ""):
            i["status"] = "missing"
        elif e is None:
            i["status"] = "unreviewed"
        elif e.get("sha") != sha(i["en"], i["fr"]):
            i["status"] = "stale"
            problems.append("%s: STALE — the English or French changed after review" % i["id"])
        else:
            i["status"] = "reviewed"
    return problems


def counts(items):
    out = {}
    for i in items:
        s = out.setdefault(i["surface"], {"missing": 0, "unreviewed": 0, "reviewed": 0, "stale": 0})
        s[i["status"]] += 1
    return out


# ------------------------------------------------------------------ drafts (never shipped)
DRAFTS = OUT / "drafts.json"
_PLACEHOLDER = re.compile(r"\{(\w+)[,}]")


_PLURAL_SELECTOR = re.compile(r"(=\d+|zero|one|two|few|many|other)\s*$")


def placeholders(text):
    """The {name} tokens a string uses. A plural's inner `{count}` is the same token as its selector,
    and a one-word plural BRANCH (`=1{Une}`) is message text, not a placeholder."""
    # A `select` branch's text follows its KEY directly (`cinema{Cinemas}`), so a `{` preceded by a word
    # character opens message text, never a placeholder — found on the first returned review sheet,
    # where translated branch text read as two placeholder mismatches.
    text = text or ""
    return {m.group(1) for m in _PLACEHOLDER.finditer(text)
            if not _PLURAL_SELECTOR.search(text[:m.start()])
            and not (m.start() > 0 and re.match(r"\w", text[m.start() - 1]))}


def load_drafts():
    """M11-D decision 2: Claude pre-drafts the items with no French. A draft is UNREVIEWED and is read
    ONLY into the workbook — never into the arb files, the admin tool or the database — so it cannot
    reach a person before the named reviewer approves it and it is recorded in the ledger."""
    if not DRAFTS.exists():
        return {}, {}
    d = json.loads(DRAFTS.read_text(encoding="utf-8"))
    return d.get("drafts", {}), d.get("notes", {})


def check_drafts(items, drafts):
    problems = []
    by_id = {i["id"]: i for i in items}
    for iid, text in drafts.items():
        i = by_id.get(iid)
        if i is None:
            problems.append("%s: a draft for an item that does not exist" % iid)
        elif placeholders(text) != placeholders(i["en"]):
            problems.append("%s: draft placeholders %s differ from the English %s"
                            % (iid, sorted(placeholders(text)), sorted(placeholders(i["en"]))))
        elif i["fr"] == text and i.get("status") != "reviewed":
            # Called after classify(): the draft's exact text is in the product with no current review.
            problems.append("%s: an UNREVIEWED draft reached the product" % iid)
    return problems


# The 510 game items on DEV are M7 test fixtures, not the beta catalogue (product owner decision 3,
# 2026-11-19): they are excluded from M11-D's exit gate, and the REAL beta catalogue is reviewed when it
# exists. They stay in the inventory and the workbook so the exclusion is visible, never silent.
EXIT_GATE_EXCLUDED_FLAG = "dev_fixture_catalogue"


def write_workbook(items, drafts, notes):
    cols = ["id", "surface", "status", "context", "en", "fr_current", "fr_draft_UNREVIEWED", "draft_note",
            "en_chars", "fr_chars", "expansion_pct", "flags", "reviewer_id", "decision (approve|edit|author)",
            "fr_reviewed", "reviewer_note"]
    with WORKBOOK.open("w", encoding="utf-8-sig", newline="") as f:
        w = csv.writer(f)
        w.writerow(cols)
        for i in items:
            shown = i["fr"] or drafts.get(i["id"]) or ""
            en_n, fr_n = len(i["en"]), len(shown)
            pct = "" if not shown or not en_n else "%+d" % round(100 * (fr_n - en_n) / en_n)
            w.writerow([i["id"], i["surface"], i["status"], i["context"], i["en"], i["fr"] or "",
                        drafts.get(i["id"], ""), notes.get(i["id"], ""), en_n, fr_n if shown else "", pct,
                        " ".join(i["flags"]), "", "", "", ""])


PENDING = ROOT / "l10n" / "fr-review" / "PENDING-TRANSLATIONS.md"


def write_pending(ledger) -> int:
    """`python -I tests/l10n/fr_review.py pending` — the product owner's decision (2026-11-27): "no translations for
    now, we will do it at the end". Writes ONE register of every string still waiting for approved French, rebuilt
    from the live strings and the snapshot, so it can never drift. Approves nothing and changes no string.
    English-only strings (a recorded decision) and carried-forward items are listed separately, never as pending."""
    snapshot = json.loads(INVENTORY.read_text(encoding="utf-8"))["items"] if INVENTORY.exists() else []
    items = translatable(app_items() + admin_items()) + [i for i in snapshot if i["surface"] not in ("app", "admin")]
    classify(items, ledger)
    english_only = {k for k in ledger.get("english_only", {}) if not k.startswith("_")}
    carried = ledger.get("carried_forward", {})
    open_ = [i for i in items if i["status"] in ("missing", "unreviewed", "stale")
             and i["id"] not in english_only and i["id"] not in carried]
    games = [i for i in open_ if i["surface"] == "game"]
    rest = [i for i in open_ if i["surface"] != "game"]

    def cell(v):
        return (v or "").replace("|", "\\|").replace("\n", " ")

    out = ["# fr-CA translations PENDING (rebuilt by `python -I tests/l10n/fr_review.py pending`)", "",
           "**Product owner decision (2026-11-27):** \"no translations for now, we will do it at the end\". Every "
           "string below is waiting for French the owner approves. A French draft, where one exists, is shown for "
           "convenience; it is NOT approved and approves nothing. French is still required before launch (rule 9).",
           "", "## 1. App and admin copy: %d string(s)" % len(rest), "",
           "| # | Item | English | French draft (NOT approved) | Status |", "|---|---|---|---|---|"]
    for n, i in enumerate(sorted(rest, key=lambda x: x["id"]), 1):
        out.append("| %d | `%s` | %s | %s | %s |" % (n, i["id"], cell(i["en"]), cell(i.get("fr")), i["status"]))
    out += ["", "## 2. Game prompts: %d rendering(s)" % len(games), "",
            "Not listed one by one: the product owner will redesign game content (decision 2026-11-26), and the French "
            "follows that redesign.", "",
            "## 3. Carried forward to a named gate (not pending here)", ""]
    out += ["* `%s` -> %s (%s)" % (k, c.get("to"), c.get("decision")) for k, c in carried.items()] or ["* none"]
    out += ["", "## 4. English-only by decision (never translated)", "",
            "* %d admin string(s): the CR-062 Users tab (`ledger.json` -> `english_only`)." % len(english_only)]
    PENDING.write_text("\n".join(out) + "\n", encoding="utf-8")
    print("wrote %s: %d pending, %d game, %d carried, %d english-only"
          % (PENDING.name, len(rest), len(games), len(carried), len(english_only)))
    return 0


def main():
    mode = sys.argv[1] if len(sys.argv) > 1 else "check"
    ledger = load_ledger()
    drafts, notes = load_drafts()
    if mode == "pending":
        return write_pending(ledger)
    if mode == "inventory":
        OUT.mkdir(parents=True, exist_ok=True)
        items = translatable(app_items() + admin_items() + db_items())
        problems = classify(items, ledger) + check_drafts(items, drafts)
        INVENTORY.write_text(json.dumps({"items": items}, ensure_ascii=False, indent=1) + "\n",
                             encoding="utf-8")
        write_workbook(items, drafts, notes)
        if not LEDGER.exists():
            LEDGER.write_text(json.dumps({"reviewers": {}, "entries": {}}, indent=2) + "\n", encoding="utf-8")
    else:
        if not INVENTORY.exists():
            print("no inventory — run: python -I tests/l10n/fr_review.py inventory")
            return 1
        snapshot = json.loads(INVENTORY.read_text(encoding="utf-8"))["items"]
        # File surfaces are re-read LIVE, so a string edited after the snapshot is judged as it is now;
        # database surfaces come from the snapshot (CI has no database).
        items = translatable(app_items() + admin_items()) + [i for i in snapshot if i["surface"] not in ("app", "admin")]
        problems = classify(items, ledger) + check_drafts(items, drafts)
    print(json.dumps({"reviewers": len(ledger.get("reviewers", {})), "by_surface": counts(items),
                      "drafts_unreviewed": len(drafts)}, indent=1))
    for p in problems:
        print("PROBLEM: " + p)
    if problems:
        return 1
    if mode == "exit-gate":
        in_scope = [i for i in items if EXIT_GATE_EXCLUDED_FLAG not in i["flags"]]
        print("excluded from the exit gate (M7 DEV fixture prompts, decision 3): %d"
              % (len(items) - len(in_scope)))
        # Say WHAT KIND of approval the passes rest on, every run — product-owner editorial approval is
        # never presented as independent linguistic certification.
        kinds = Counter(ledger["reviewers"].get(e.get("reviewer"), {}).get("kind", "unspecified")
                        for e in ledger.get("entries", {}).values())
        print("approvals by kind: %s" % dict(kinds))
        for iid, b in ledger.get("blocked", {}).items():
            print("BLOCKED (not approved): %s — %s" % (iid, b.get("reason")))
        open_checks = Counter(ledger.get("specialist_checks_open", {}).values())
        print("specialist checks OPEN (not discharged by editorial approval): %s" % dict(open_checks))
        # CARRIED FORWARD: an unreviewed item the product owner has moved, by a recorded decision, to a
        # named later gate. It is never counted as reviewed and is printed on every run; an item may only
        # be carried if it is ALSO blocked (so the reason it is open is on record) and names its gate.
        carried = ledger.get("carried_forward", {})
        for iid, c in carried.items():
            if iid not in ledger.get("blocked", {}) or not c.get("to") or not c.get("decision"):
                print("PROBLEM: %s carried forward without a block, a destination gate or a decision" % iid)
                return 1
            print("CARRIED FORWARD (NOT reviewed): %s -> %s (%s)" % (iid, c["to"], c["decision"]))
        # ENGLISH-ONLY by a recorded product-owner decision (2026-11-27: the CR-062 admin Users tab). Admin surface
        # only, never consumer copy; never counted as reviewed; listed on every run so it cannot pass silently.
        english_only = {k: v for k, v in ledger.get("english_only", {}).items() if not k.startswith("_")}
        for iid, e in english_only.items():
            if not iid.startswith("admin:") or not e.get("decision"):
                print("PROBLEM: %s is English-only without a decision, or is not an admin string" % iid)
                return 1
        if english_only:
            print("ENGLISH-ONLY by decision (NOT reviewed, no French): %d admin string(s)" % len(english_only))
        open_ = [i["id"] for i in in_scope
                 if i["status"] != "reviewed" and i["id"] not in carried and i["id"] not in english_only]
        if open_ or not ledger.get("reviewers"):
            print("M11-D EXIT GATE: NOT MET — %d item(s) not reviewed; named reviewers: %d"
                  % (len(open_), len(ledger.get("reviewers", {}))))
            return 1
        print("M11-D EXIT GATE: MET%s" % (" — with %d item(s) CARRIED FORWARD, not reviewed" % len(carried)
                                          if carried else ""))
    return 0


if __name__ == "__main__":
    os.chdir(ROOT)
    sys.exit(main())
