"""fr_review_sheet.py — M11-D. The product owner's single fr-CA review sheet.

    python -I tests/l10n/fr_review_sheet.py      # writes l10n/fr-review/Twinnin-frCA-review.xlsx

One row per in-scope translation item: every English string with the French currently in the product
or, where there is none, the UNREVIEWED draft. The 510 M7 fixture game prompts are excluded (decision 3).

READ-ONLY with respect to the product: it reads the arb files and admin strings live and the database
items from the inventory snapshot; it writes ONLY the .xlsx. It changes no app file, no database row,
no French resource, no ledger entry and no review status. `key_or_id` is the inventory's stable id, so
the returned sheet is imported by id, never by matching text.

Written with the standard library (zipfile + SpreadsheetML) so no package is installed for it.
"""

import json
import re
import sys
import zipfile
from collections import Counter
from pathlib import Path
from xml.sax.saxutils import escape

sys.path.insert(0, str(Path(__file__).resolve().parent))
import fr_review as fr  # noqa: E402

OUT = fr.OUT / "Twinnin-frCA-review.xlsx"
COLUMNS = ["surface", "key_or_id", "english", "current_french", "status", "notes",
           "reviewed_french", "review_decision"]
WIDTHS = [11, 34, 48, 48, 18, 52, 48, 16]
BRANDED = {"app:twinninMutualOutcome", "app:buzzedOffDisclosedOutcome"}


def concerns(i, french, draft_note):
    """Existing review concerns, as short labels. Any concern makes the row `flagged`."""
    out = []
    if i["id"] in BRANDED:
        out.append("BRANDED wording (rule 75): tone, not literal translation; 'Twinnin' never translated")
    if i["id"] == "app:identityTwoSpirit":
        out.append("TWO-SPIRIT: Indigenous term — community usage decides")
    if i["id"].startswith("safety-resource:") and "988" in i["id"]:
        out.append("9-8-8 TERMINOLOGY: official service name; French name not checked against the operator")
    if "truncates_at_100pct" in i["flags"]:
        out.append("TRUNCATION: this French is cut off at 100% text in the layout QA (CN-01)")
    if "·" in (french or ""):
        out.append("INCLUSIVE WRITING: uses the point médian — convention to decide app-wide")
    if draft_note and any(w in draft_note for w in ("OQLF", "Québec usage", "common in Québec")):
        out.append("QUÉBEC / OQLF wording choice")
    return out


def rows():
    drafts, notes = fr.load_drafts()
    snapshot = json.loads(fr.INVENTORY.read_text(encoding="utf-8"))["items"]
    items = (fr.translatable(fr.app_items() + fr.admin_items())
             + [i for i in snapshot if i["surface"] not in ("app", "admin")])
    items = [i for i in items if fr.EXIT_GATE_EXCLUDED_FLAG not in i["flags"]]
    out = []
    for i in items:
        draft = drafts.get(i["id"])
        if i["fr"]:
            base, french = "existing_unreviewed", i["fr"]
        elif draft:
            base, french = "draft_unreviewed", draft
        else:
            base, french = "missing", ""
        flags = concerns(i, french, notes.get(i["id"], ""))
        parts = list(flags)
        if flags:
            parts.append("Underlying status: %s" % base)
        if notes.get(i["id"]):
            parts.append("Draft note: " + notes[i["id"]])
        labels = [f.split(":", 1)[1] for f in i["flags"] if f.startswith("db_says_reviewed_by:")]
        if labels:
            parts.append("The database labels this 'reviewed' by '%s' — a label, NOT a human review" % labels[0])
        if "Twinnin" in i["en"] and i["id"] not in BRANDED:
            parts.append("Contains the brand name 'Twinnin' — never translated")
        if i["context"]:
            parts.append("Context: " + i["context"])
        out.append([i["surface"], i["id"], i["en"], french, "flagged" if flags else base,
                    "\n".join(parts), "", ""])
    return out


# ------------------------------------------------------------------ minimal SpreadsheetML
_ILLEGAL = re.compile(r"[\x00-\x08\x0b\x0c\x0e-\x1f]")


def col(n):
    s = ""
    while n:
        n, r = divmod(n - 1, 26)
        s = chr(65 + r) + s
    return s


def cell(ref, value, style):
    text = escape(_ILLEGAL.sub("", str(value)))
    return '<c r="%s" s="%d" t="inlineStr"><is><t xml:space="preserve">%s</t></is></c>' % (ref, style, text)


def write(data):
    last = "%s%d" % (col(len(COLUMNS)), len(data) + 1)
    xml = ['<?xml version="1.0" encoding="UTF-8" standalone="yes"?>',
           '<worksheet xmlns="http://schemas.openxmlformats.org/spreadsheetml/2006/main" '
           'xmlns:r="http://schemas.openxmlformats.org/officeDocument/2006/relationships">',
           '<sheetViews><sheetView workbookViewId="0"><pane ySplit="1" topLeftCell="A2" activePane="bottomLeft" '
           'state="frozen"/><selection pane="bottomLeft" activeCell="A2" sqref="A2"/></sheetView></sheetViews>',
           '<sheetFormatPr defaultRowHeight="15"/><cols>']
    for n, w in enumerate(WIDTHS, 1):
        xml.append('<col min="%d" max="%d" width="%d" customWidth="1"/>' % (n, n, w))
    xml.append('</cols><sheetData>')
    xml.append('<row r="1">' + "".join(cell("%s1" % col(n), h, 1) for n, h in enumerate(COLUMNS, 1)) + '</row>')
    for r, row in enumerate(data, 2):
        xml.append('<row r="%d">' % r + "".join(cell("%s%d" % (col(n), r), v, 2) for n, v in enumerate(row, 1))
                   + '</row>')
    xml.append('</sheetData><autoFilter ref="A1:%s"/></worksheet>' % last)

    styles = ('<?xml version="1.0" encoding="UTF-8" standalone="yes"?>'
              '<styleSheet xmlns="http://schemas.openxmlformats.org/spreadsheetml/2006/main">'
              '<fonts count="2"><font><sz val="11"/><name val="Calibri"/></font>'
              '<font><b/><sz val="11"/><name val="Calibri"/></font></fonts>'
              '<fills count="3"><fill><patternFill patternType="none"/></fill>'
              '<fill><patternFill patternType="gray125"/></fill>'
              '<fill><patternFill patternType="solid"><fgColor rgb="FFE7E6E6"/><bgColor indexed="64"/></patternFill></fill></fills>'
              '<borders count="1"><border><left/><right/><top/><bottom/><diagonal/></border></borders>'
              '<cellStyleXfs count="1"><xf numFmtId="0" fontId="0" fillId="0" borderId="0"/></cellStyleXfs>'
              '<cellXfs count="3"><xf numFmtId="0" fontId="0" fillId="0" borderId="0" xfId="0"/>'
              '<xf numFmtId="0" fontId="1" fillId="2" borderId="0" xfId="0" applyFont="1" applyFill="1" applyAlignment="1">'
              '<alignment vertical="top" wrapText="1"/></xf>'
              '<xf numFmtId="0" fontId="0" fillId="0" borderId="0" xfId="0" applyAlignment="1">'
              '<alignment vertical="top" wrapText="1"/></xf></cellXfs>'
              '<cellStyles count="1"><cellStyle name="Normal" xfId="0" builtinId="0"/></cellStyles></styleSheet>')
    workbook = ('<?xml version="1.0" encoding="UTF-8" standalone="yes"?>'
                '<workbook xmlns="http://schemas.openxmlformats.org/spreadsheetml/2006/main" '
                'xmlns:r="http://schemas.openxmlformats.org/officeDocument/2006/relationships">'
                '<sheets><sheet name="fr-CA review" sheetId="1" r:id="rId1"/></sheets>'
                '<definedNames><definedName name="_xlnm._FilterDatabase" localSheetId="0" hidden="1">'
                "'fr-CA review'!$A$1:$%s$%d</definedName></definedNames></workbook>"
                % (col(len(COLUMNS)), len(data) + 1))
    files = {
        "[Content_Types].xml": (
            '<?xml version="1.0" encoding="UTF-8" standalone="yes"?>'
            '<Types xmlns="http://schemas.openxmlformats.org/package/2006/content-types">'
            '<Default Extension="rels" ContentType="application/vnd.openxmlformats-package.relationships+xml"/>'
            '<Default Extension="xml" ContentType="application/xml"/>'
            '<Override PartName="/xl/workbook.xml" '
            'ContentType="application/vnd.openxmlformats-officedocument.spreadsheetml.sheet.main+xml"/>'
            '<Override PartName="/xl/worksheets/sheet1.xml" '
            'ContentType="application/vnd.openxmlformats-officedocument.spreadsheetml.worksheet+xml"/>'
            '<Override PartName="/xl/styles.xml" '
            'ContentType="application/vnd.openxmlformats-officedocument.spreadsheetml.styles+xml"/></Types>'),
        "_rels/.rels": (
            '<?xml version="1.0" encoding="UTF-8" standalone="yes"?>'
            '<Relationships xmlns="http://schemas.openxmlformats.org/package/2006/relationships">'
            '<Relationship Id="rId1" '
            'Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/officeDocument" '
            'Target="xl/workbook.xml"/></Relationships>'),
        "xl/workbook.xml": workbook,
        "xl/_rels/workbook.xml.rels": (
            '<?xml version="1.0" encoding="UTF-8" standalone="yes"?>'
            '<Relationships xmlns="http://schemas.openxmlformats.org/package/2006/relationships">'
            '<Relationship Id="rId1" '
            'Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/worksheet" '
            'Target="worksheets/sheet1.xml"/>'
            '<Relationship Id="rId2" '
            'Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/styles" '
            'Target="styles.xml"/></Relationships>'),
        "xl/worksheets/sheet1.xml": "".join(xml),
        "xl/styles.xml": styles,
    }
    with zipfile.ZipFile(OUT, "w", zipfile.ZIP_DEFLATED) as z:
        for name, body in files.items():
            z.writestr(name, body.encode("utf-8"))


def main():
    data = rows()
    write(data)
    print(json.dumps({
        "file": str(OUT),
        "rows": len(data),
        "by_surface": dict(Counter(r[0] for r in data)),
        "by_status": dict(Counter(r[4] for r in data)),
        "flagged": sum(1 for r in data if r[4] == "flagged"),
        "flagged_underlying": dict(Counter(re.search(r"Underlying status: (\w+)", r[5]).group(1)
                                           for r in data if r[4] == "flagged")),
    }, ensure_ascii=False, indent=1))
    return 0


if __name__ == "__main__":
    sys.exit(main())
