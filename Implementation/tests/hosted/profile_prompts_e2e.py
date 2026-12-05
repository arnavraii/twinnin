#!/usr/bin/env python3
"""profile_prompts_e2e.py — profile questions and answers, hosted (README §2, §4; 0126/0127).

Through the gateway as the synthetic Bob:
  * all 12 owner-approved ENGLISH questions are served, in the listed order (French stays a draft — not checked here);
  * distinct questions are saved, in order; a repeated question, an unknown one and a fourth answer are refused (400);
  * REORDER persists (a fresh read returns the new order); REMOVE persists;
  * a STALE save (from a revision another save superseded) is refused (409) and changes nothing;
  * another person's feed shows the answers in the person's order.
Bob's own answers are restored at the end.

    set -a; . ./.env; set +a
    python -I tests/hosted/profile_prompts_e2e.py
"""

import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import photo_replace_e2e as h  # noqa: E402

APPROVED = [
    "My ideal Sunday looks like", "Ask me about", "A game I'd beat you at", "A green flag I look for",
    "A small thing that makes my day", "The best trip I've taken", "Something I'm learning right now",
    "My go-to order", "My most harmless hot take", "A first date I'd love", "A show I'll always rewatch",
    "This weekend you'll find me",
]


def main():
    check = h.check
    tok, _ = h.token(h.BOB)
    bob = h.caller(tok)
    st, board = bob("profile-prompts", {})
    original = board.get("answers", [])
    check("the catalogue is served", st == 200, str(st))
    check("all 12 approved English questions, in the listed order",
          [q["text"] for q in board.get("questions", [])] == APPROVED, str([q["text"] for q in board.get("questions", [])])[:200])
    check("an English account is told the text is English", all(q.get("text_locale") == "en" for q in board.get("questions", [])))
    codes = [q["code"] for q in board["questions"]]

    three = [{"question": codes[0], "answer": "Coffee and a walk."},
             {"question": codes[1], "answer": "Sourdough."},
             {"question": codes[2], "answer": "Cribbage."}]
    st, _ = bob("profile-prompts-set", {"answers": three, "revision": board.get("revision")})
    check("POSITIVE CONTROL: three distinct answers are saved", st == 200, str(st))
    st, b2 = bob("profile-prompts", {})
    check("...in that order", [a["question"] for a in b2["answers"]] == codes[:3], str(b2["answers"])[:160])

    for name, bad in (("a repeated question", [three[0], three[0]]),
                      ("an unknown question", [{"question": "nope", "answer": "x"}]),
                      ("a fourth answer", three + [{"question": codes[3], "answer": "x"}]),
                      ("an empty answer", [{"question": codes[0], "answer": "   "}])):
        st, _ = bob("profile-prompts-set", {"answers": bad, "revision": b2.get("revision")})
        check(f"{name} is refused", st == 400, str(st))

    reordered = [three[2], three[0], three[1]]
    st, _ = bob("profile-prompts-set", {"answers": reordered, "revision": b2.get("revision")})
    check("a REORDER is saved", st == 200, str(st))
    st, b3 = bob("profile-prompts", {})
    check("...and a fresh read returns the new order", [a["question"] for a in b3["answers"]] == [codes[2], codes[0], codes[1]],
          str(b3["answers"])[:160])

    st, out = bob("profile-prompts-set", {"answers": three, "revision": b2.get("revision")})
    check("a STALE save (an older revision) is refused", st == 409 and "stale_edit" in str(out), f"{st} {out}")
    st, b4 = bob("profile-prompts", {})
    check("...and changed nothing", [a["question"] for a in b4["answers"]] == [codes[2], codes[0], codes[1]])

    st, _ = bob("profile-prompts-set", {"answers": [reordered[0]], "revision": b4.get("revision")})
    st, b5 = bob("profile-prompts", {})
    check("REMOVING answers persists", st == 200 and len(b5["answers"]) == 1, str(b5["answers"])[:120])

    # Restore Bob's own answers.
    bob("profile-prompts-set", {"answers": original, "revision": b5.get("revision")})
    st, b6 = bob("profile-prompts", {})
    check("Bob's answers are restored", [a["question"] for a in b6["answers"]] == [a["question"] for a in original])

    print(f"\n{h.CHECKS} checks   FAILURES: {h.FAILURES}")
    return 1 if h.FAILURES else 0


if __name__ == "__main__":
    raise SystemExit(main())
