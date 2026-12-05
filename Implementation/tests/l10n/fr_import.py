"""fr_import.py — M11-D. Imports the product owner's approved fr-CA sheet, by stable id.

    python -I tests/l10n/fr_import.py plan  <sheet.xlsx>   # validate + print what would change (writes nothing)
    python -I tests/l10n/fr_import.py apply <sheet.xlsx>   # write arb, admin, migration, ledger

THE APPROVAL (product owner, M11-D final decision, 2026-11-19): the French in the returned sheet, with
`vous` as the default consumer voice and the meaning, game-metaphor and terminology fixes identified when
the sheet was checked (CORRECTIONS below, each with its reason). It is recorded as PRODUCT-OWNER
EDITORIAL APPROVAL — never as independent linguistic certification, and under a role, never an invented
person or qualification.

MATCHED BY `key_or_id`, never by text. Every one of the issued ids must be present exactly once and
nothing else; the English in the sheet must equal the English in the product; the placeholders of every
approved French string must equal its English.

DESTINATIONS (verified from the repository and schema, not assumed):
  app:*                 -> app/lib/l10n/app_fr.arb (Flutter gen-l10n)
  admin:*               -> admin/i18n.js `fr` object (only values that change are rewritten)
  notif:*, checkin:*, interest:*, jurisdiction*:*, safety-resource:*
                        -> a NEW forward-only migration (rule 53); safety resources are append-only, so a
                           change is a new VERSION row, never an update.
  prompt:* (M7 DEV fixtures) -> nothing: excluded from the review and never imported as content.

NOT IMPORTED, and recorded as blocked rather than approved: anything in BLOCKED.
"""

import json
import re
import sys
import zipfile
import xml.etree.ElementTree as ET
from datetime import date
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
import fr_review as fr  # noqa: E402

ROOT = fr.ROOT
TODAY = date(2026, 11, 19).isoformat()
REVIEWER_ID = "product-owner-editorial"
REVIEWER = {
    "name": "Product owner (role — no individual named)",
    "role": "product-owner editorial approval — NOT independent linguistic certification",
    "appointed_by": "product owner, M11-D final localization decision",
    "appointed_on": TODAY,
    "kind": "product_owner_editorial",
}
MIGRATION = ROOT / "supabase" / "migrations" / "0088_fr_ca_editorial_approval.sql"

# The fixes identified when the returned sheet was checked, applied under the product owner's decision.
CORRECTIONS = {
    # `vous` is the consumer voice; the sheet switched these five to `tu`.
    "app:connectionsPlayToUnlock": "Jouez pour commencer à discuter",
    "app:wyrLockWhenSure": "Confirmez votre choix",
    "app:guessMeA11yRoleSubject": "Celle-ci vous concerne. {name} devine votre réponse. Choisissez une option, "
                                  "puis laissez-la là.",
    "app:connectionReportDetail": "Dites-nous ce qui s'est passé. Vous pouvez aussi bloquer cette personne.",
    # `vous` AND the game metaphor: Who Is More Likely is weight on a beam, never a token.
    "app:wimlA11yPlaced": "Vous avez nommé {name}. Déposez votre poids, ou reprenez-le pour choisir de nouveau.",
    # MEANING: shown while waiting on the OTHER player, so it must not say "you are still thinking".
    "app:gameStillThinking": "Réflexion en cours…",
    # TERMINOLOGY: the tab is "Liens"; a connection is a "lien", not a "connexion" or "en contact".
    "app:connectionsEmptyBody": "Vos matchs apparaîtront ici. Jouez ensemble pour transformer un match en lien.",
    "notif:connection.created:title": "Vous avez maintenant un lien avec {name}",
    # TERMINOLOGY: the trusted-contact family says "rendez-vous" (its approved confirmation texts do).
    "checkin:alert": "{sender} a demandé à Twinnin de faire un suivi après un rendez-vous prévu et n'a pas "
                     "encore confirmé que tout va bien.",
    "checkin:alert_when": "Le rendez-vous était prévu pour {when}.",
}

BLOCKED = {
    # 0073 left this null on purpose: "The official French name was not confirmed from the source."
    # The official site served a bot-verification page to an automated check on 2026-11-19, and that is
    # never bypassed. Stays null (the English name renders) until the name is confirmed from the source.
    "safety-resource:ca-988:1": "official French name not confirmed from the operator's source",
}

# Specialist checks the editorial approval does NOT discharge (existing release rules). Recorded as OPEN.
SPECIALIST_CHECKS = {
    "app:identityTwoSpirit": "indigenous_terminology",
    "checkin:alert": "privacy_legal_consent", "checkin:alert_when": "privacy_legal_consent",
    "checkin:alert_venue": "privacy_legal_consent", "checkin:resolution": "privacy_legal_consent",
    "checkin:confirm_request": "privacy_legal_consent", "checkin:confirm_page": "privacy_legal_consent",
}

DECISIONS = {"proposed_keep", "proposed_change", "editorial_approved_ai", "APPROVE", "EDIT"}


# ------------------------------------------------------------------ the sheet
_M = "{http://schemas.openxmlformats.org/spreadsheetml/2006/main}"
_R = "{http://schemas.openxmlformats.org/officeDocument/2006/relationships}"


def read_sheet(path, name="fr-CA review"):
    z = zipfile.ZipFile(path)
    shared = []
    if "xl/sharedStrings.xml" in z.namelist():
        shared = ["".join(t.text or "" for t in si.iter(_M + "t"))
                  for si in ET.fromstring(z.read("xl/sharedStrings.xml")).findall(_M + "si")]
    rels = {r.get("Id"): r.get("Target") for r in ET.fromstring(z.read("xl/_rels/workbook.xml.rels"))}
    sheet = next(s for s in ET.fromstring(z.read("xl/workbook.xml")).find(_M + "sheets") if s.get("name") == name)
    target = rels[sheet.get(_R + "id")].lstrip("/")
    target = target if target.startswith("xl/") else "xl/" + target
    rows = []
    for row in ET.fromstring(z.read(target)).iter(_M + "row"):
        cells = {}
        for c in row.findall(_M + "c"):
            if c.get("t") == "inlineStr":
                v = "".join(x.text or "" for x in c.iter(_M + "t"))
            else:
                ve = c.find(_M + "v")
                v = "" if ve is None else (ve.text or "")
                if c.get("t") == "s":
                    v = shared[int(v)]
            n = 0
            for ch in re.match(r"[A-Z]+", c.get("r")).group(0):
                n = n * 26 + ord(ch) - 64
            cells[n - 1] = v
        rows.append([cells.get(i, "") for i in range(8)])
    header, body = rows[0], rows[1:]
    return header, body


def normalise(text):
    # House style (app_fr.arb): straight apostrophes. The sheet mixed ’ and '.
    return text.replace("’", "'")


# ------------------------------------------------------------------ plan
def plan(sheet_path):
    header, body = read_sheet(sheet_path)
    errors = []
    if header != ["surface", "key_or_id", "english", "current_french", "status", "notes", "reviewed_french",
                  "review_decision"]:
        errors.append("unexpected header: %s" % header)
    ids = [r[1] for r in body]
    dupes = sorted({i for i in ids if ids.count(i) > 1})
    snapshot = json.loads(fr.INVENTORY.read_text(encoding="utf-8"))["items"]
    product = {i["id"]: i for i in fr.translatable(fr.app_items() + fr.admin_items())
               + [i for i in snapshot if i["surface"] not in ("app", "admin")]
               if fr.EXIT_GATE_EXCLUDED_FLAG not in i["flags"]}
    missing, extra = sorted(set(product) - set(ids)), sorted(set(ids) - set(product))
    if dupes:
        errors.append("duplicate ids: %s" % dupes[:10])
    if missing:
        errors.append("ids missing from the sheet: %s" % missing[:10])
    if extra:
        errors.append("ids not in the product: %s" % extra[:10])

    final = {}
    for surface, iid, en, cur, status, notes, reviewed, decision in body:
        if iid not in product:
            continue
        if product[iid]["en"] != en:
            errors.append("%s: English in the sheet differs from the product" % iid)
        if decision not in DECISIONS:
            errors.append("%s: decision %r is not an approval" % (iid, decision))
            continue
        text = normalise(CORRECTIONS.get(iid, reviewed))
        if not text.strip():
            errors.append("%s: approved but empty" % iid)
        if fr.placeholders(text) != fr.placeholders(en):
            errors.append("%s: placeholders %s vs English %s"
                          % (iid, sorted(fr.placeholders(text)), sorted(fr.placeholders(en))))
        if re.search(r"\b(tu|toi|ton|ta|tes)\b|\bt'|\bte\b", text, re.I) and surface != "admin":
            errors.append("%s: `tu` form in consumer copy: %s" % (iid, text[:60]))
        final[iid] = text
    return product, final, errors


# ------------------------------------------------------------------ apply
def write_arb(final, product):
    path = fr.APP_FR
    data = json.loads(path.read_text(encoding="utf-8"))
    en = json.loads(fr.APP_EN.read_text(encoding="utf-8"))
    out, changed = {}, 0
    for k in ("@@locale", "_comment"):
        if k in data:
            out[k] = data[k]
    out["_comment"] = ("Français canadien (règle 9). Approbation éditoriale du propriétaire du produit, "
                       "2026-11-19 (M11-D) — ce n'est PAS une certification linguistique indépendante. "
                       "Registre : l10n/fr-review/ledger.json.")
    for k in en:
        if k.startswith("@") or k in ("@@locale",):
            if k.startswith("@") and k in data and k != "@@locale":
                out[k] = data[k]
            continue
        iid = "app:" + k
        if iid in final:
            changed += final[iid] != data.get(k)
            out[k] = final[iid]
        elif k in data:
            out[k] = data[k]
    path.write_text(json.dumps(out, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
    return changed


def write_admin(final, product):
    src = fr.ADMIN.read_text(encoding="utf-8")
    start = src.index("\n  fr: {")
    head, tail = src[:start], src[start:]
    changed = 0
    for iid, text in final.items():
        if not iid.startswith("admin:") or product[iid]["fr"] == text:
            continue
        leaf = iid.split(".")[-1].split(":", 1)[-1]
        old = product[iid]["fr"]
        pattern = re.compile(r'(\b%s:\s*)"%s"' % (re.escape(leaf), re.escape(old.replace('"', '\\"'))))
        tail, n = pattern.subn(lambda m: m.group(1) + json.dumps(text, ensure_ascii=False), tail, count=1)
        if n != 1:
            raise SystemExit("admin: could not place %s" % iid)
        changed += 1
    tail = tail.replace("Ébauches EN ATTENTE DE RÉVISION HUMAINE (règle 9).",
                        "Approbation éditoriale du propriétaire du produit, 2026-11-19 (M11-D).")
    head = head.replace("The fr strings are authored drafts PENDING HUMAN REVIEW (rule 9).",
                        "The fr strings carry PRODUCT-OWNER EDITORIAL APPROVAL (M11-D, 2026-11-19) —\n"
                        "// not independent linguistic certification; see l10n/fr-review/ledger.json.")
    fr.ADMIN.write_text(head + tail, encoding="utf-8")
    return changed


def q(text):
    return "'" + text.replace("'", "''") + "'"


def write_migration(final, product):
    sql = ["-- 0088 — M11-D: fr-CA product-owner EDITORIAL approval (2026-11-19).",
           "-- Generated by tests/l10n/fr_import.py from the approved review sheet, matched by stable id.",
           "-- PRODUCT-OWNER EDITORIAL APPROVAL — NOT independent linguistic certification. Specialist checks",
           "-- (official crisis-resource verification, Indigenous terminology, privacy/legal consent) stay OPEN.",
           "-- Forward-only (rule 53). policy.safety_resources is append-only: a change is a new version.",
           "begin;", ""]
    counts = {}

    # notification templates: every fr-CA row is approved; the label-only `reviewed_by` is replaced by the
    # role that actually approved it.
    classes = sorted({i.split(":")[1] for i in final if i.startswith("notif:")})
    for c in classes:
        sets = []
        for part in ("title", "body"):
            iid = "notif:%s:%s" % (c, part)
            if iid in final and final[iid] != product[iid]["fr"]:
                sets.append("%s = %s" % (part, q(final[iid])))
        sets += ["status = 'reviewed'", "reviewed_by = %s" % q(REVIEWER_ID), "reviewed_at = '%s'" % TODAY]
        sql.append("update app.notification_templates set %s\n where class = %s and locale = 'fr-CA';"
                   % (", ".join(sets), q(c)))
        counts["notification classes"] = counts.get("notification classes", 0) + 1
    sql.append("")

    for iid, text in sorted(final.items()):
        kind, _, key = iid.partition(":")
        if text == (product[iid]["fr"] or None):
            continue
        if kind == "checkin":
            sql.append("update app.checkin_message_templates set text = %s where kind = %s and locale = 'fr-CA';"
                       % (q(text), q(key)))
        elif kind == "interest":
            sql.append("update app.interest_tags set label_fr = %s where code = %s;" % (q(text), q(key)))
        elif kind == "jurisdiction":
            sql.append("update policy.jurisdictions set display_name_fr = %s where code = %s;" % (q(text), q(key)))
        elif kind == "jurisdiction-name":
            sql.append("update policy.jurisdiction_names set display_name_fr = %s where code = %s;"
                       % (q(text), q(key)))
        elif kind == "safety-resource":
            rkey, version = key.rsplit(":", 1)
            sql.append(
                "insert into policy.safety_resources\n"
                "  (resource_key, version, jurisdiction_code, resource_type, name_en, name_fr, phone, sms, url,\n"
                "   languages, source_url, source_checked_on, status, effective_from, review_due, state)\n"
                "select resource_key, version + 1, jurisdiction_code, resource_type, name_en, %s, phone, sms, url,\n"
                "       languages, source_url, source_checked_on, status, effective_from, review_due, state\n"
                "  from policy.safety_resources where resource_key = %s and version = %s;"
                % (q(text), q(rkey), version))
        else:
            continue
        counts[kind] = counts.get(kind, 0) + 1
    sql += ["", "commit;", ""]
    MIGRATION.write_text("\n".join(sql), encoding="utf-8")
    return counts


def write_ledger(final, product):
    ledger = fr.load_ledger()
    ledger.setdefault("reviewers", {})[REVIEWER_ID] = REVIEWER
    entries = ledger.setdefault("entries", {})
    for iid, text in final.items():
        en = product[iid]["en"]
        entries[iid] = {"reviewer": REVIEWER_ID, "reviewed_on": TODAY, "sha": fr.sha(en, text),
                        "approval": "product_owner_editorial"}
    ledger["blocked"] = {iid: {"reason": r, "since": TODAY} for iid, r in BLOCKED.items()}
    ledger["specialist_checks_open"] = {iid: c for iid, c in SPECIALIST_CHECKS.items()}
    ledger["specialist_checks_open"].update({iid: "official_source_verification" for iid in product
                                             if iid.startswith("safety-resource:")})
    fr.LEDGER.write_text(json.dumps(ledger, ensure_ascii=False, indent=1) + "\n", encoding="utf-8")


def main():
    mode, path = sys.argv[1], sys.argv[2]
    product, final, errors = plan(path)
    for iid in BLOCKED:
        final.pop(iid, None)
    changes = {iid for iid, t in final.items() if t != (product[iid]["fr"] or None)}
    print(json.dumps({"ids_in_scope": len(product), "approved": len(final), "blocked": sorted(BLOCKED),
                      "would_change": len(changes),
                      "would_change_by_prefix": {p: sum(1 for i in changes if i.startswith(p + ":"))
                                                 for p in sorted({i.split(":")[0] for i in changes})},
                      "corrections_applied": len(CORRECTIONS)}, ensure_ascii=False, indent=1))
    for e in errors:
        print("ERROR: " + e)
    if errors:
        return 1
    if mode == "apply":
        print("arb values changed:", write_arb(final, product))
        print("admin values changed:", write_admin(final, product))
        print("migration statements:", write_migration(final, product))
        write_ledger(final, product)
        print("ledger written:", len(final), "entries, kind product_owner_editorial")
    return 0


if __name__ == "__main__":
    sys.exit(main())
