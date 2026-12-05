"""fr_review_test.py — M11-D. The ledger rules, on synthetic items (no files, no network).

Each refusal is paired with the positive control (rule 74): a properly registered reviewer and a
matching hash DO count as reviewed, so a ledger that rejected everything could not pass.
"""

import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import fr_review as fr  # noqa: E402

REVIEWER = {"name": "A. Réviseure", "role": "fr-CA reviewer", "appointed_by": "product owner",
            "appointed_on": "2026-11-20"}


def items():
    return [fr.item("app:a", "app", "", "Play", "Jouer"),
            fr.item("app:b", "app", "", "Leave", None)]


def ledger(entries, reviewers=None):
    return {"reviewers": {"r1": REVIEWER} if reviewers is None else reviewers, "entries": entries}


def run():
    # positive control: a named reviewer and the exact pair -> reviewed
    its = items()
    assert fr.classify(its, ledger({"app:a": {"reviewer": "r1", "reviewed_on": "2026-11-20",
                                              "sha": fr.sha("Play", "Jouer")}})) == []
    assert [i["status"] for i in its] == ["reviewed", "missing"]

    # no French at all is MISSING, never reviewed, even with an entry
    its = items()
    fr.classify(its, ledger({}))
    assert its[1]["status"] == "missing" and its[0]["status"] == "unreviewed"

    # the French changed after review -> STALE and a problem
    its = items()
    its[0]["fr"] = "Jouons"
    p = fr.classify(its, ledger({"app:a": {"reviewer": "r1", "sha": fr.sha("Play", "Jouer")}}))
    assert its[0]["status"] == "stale" and any("STALE" in x for x in p)

    # the ENGLISH changed after review -> also stale: a review is of the pair
    its = items()
    its[0]["en"] = "Play now"
    p = fr.classify(its, ledger({"app:a": {"reviewer": "r1", "sha": fr.sha("Play", "Jouer")}}))
    assert its[0]["status"] == "stale" and p

    # a label is not a person: an unregistered reviewer is refused
    its = items()
    p = fr.classify(its, ledger({"app:a": {"reviewer": "authored-pending-fr-review",
                                           "sha": fr.sha("Play", "Jouer")}}))
    assert any("unregistered" in x for x in p)

    # a reviewer without a name or appointment is refused
    its = items()
    p = fr.classify(its, ledger({}, reviewers={"r1": dict(REVIEWER, name="")}))
    assert any("has no name" in x for x in p)

    # an entry for an item that no longer exists is reported, not silently kept
    its = items()
    p = fr.classify(its, ledger({"app:gone": {"reviewer": "r1", "sha": "x"}}))
    assert any("no longer exists" in x for x in p)

    # an item with no English is not a translation item
    assert fr.translatable([fr.item("x", "push", "", "", "")]) == []

    # drafts (decision 2): placeholders must match the English exactly — positive control first
    its = [fr.item("app:w", "app", "", "Waiting for {name}", None)]
    fr.classify(its, ledger({}))
    assert fr.check_drafts(its, {"app:w": "En attente de {name}"}) == []
    assert fr.check_drafts(its, {"app:w": "En attente de {nom}"}), "a renamed placeholder is refused"
    assert fr.check_drafts(its, {"app:w": "En attente"}), "a dropped placeholder is refused"
    assert fr.check_drafts(its, {"app:gone": "x"}), "a draft for no item is refused"

    # a plural keeps one selector token: {count} inside and outside the ICU block is the same token
    assert fr.placeholders("{count, plural, =1{Une} other{{count} photos}}") == {"count"}
    # a select's branch text is message text: translating it changes no placeholder
    assert fr.placeholders("{c, select, cinema{Cinemas} other{Places}}") ==         fr.placeholders("{c, select, cinema{Cinémas} other{Endroits}}") == {"c"}

    # a draft must never reach the product unreviewed ...
    its = [fr.item("app:w", "app", "", "Waiting for {name}", "En attente de {name}")]
    fr.classify(its, ledger({}))
    assert any("UNREVIEWED draft reached" in x for x in
               fr.check_drafts(its, {"app:w": "En attente de {name}"}))
    # ... and once reviewed (the exact pair in the ledger) it may
    its = [fr.item("app:w", "app", "", "Waiting for {name}", "En attente de {name}")]
    fr.classify(its, ledger({"app:w": {"reviewer": "r1",
                                       "sha": fr.sha("Waiting for {name}", "En attente de {name}")}}))
    assert fr.check_drafts(its, {"app:w": "En attente de {name}"}) == []
    print("fr_review_test: 16 checks passed")


if __name__ == "__main__":
    run()
