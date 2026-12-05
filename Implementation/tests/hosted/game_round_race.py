"""game_round_race.py — M11-F: do two players asking for the next round at the SAME moment both get it?

    set -a; . ./.env; set +a
    TWINNIN_API_URL=$SUPABASE_URL TWINNIN_PUBLISHABLE_KEY=$SUPABASE_ANON_KEY \
    E2E_SERVICE_KEY=$SUPABASE_SERVICE_ROLE_KEY E2E_DB_URL=$SUPABASE_DB_URL \
      python -I tests/hosted/game_round_race.py

WHY. `games-round` returns an OPEN round to the second caller and constructs one only when none is open, and
`app.construct_game_round` takes no lock on the session. Read sequentially (as game_session_e2e does), that is
correct. In the app both players poll for the next round after a reveal, so the two calls can overlap: both may
see "no open round", both construct, and the loser collides on the (session_id, round_index) key. This probe makes
the overlap happen on purpose and records what each player receives. It FIXES nothing; it measures.

Runs game_session_e2e.py first (its own isolated catalogue, synthetic users and pairing), then plays a fresh
session in which every round is requested by both players behind a barrier.
"""

import runpy
import sys
import threading

sys.stdout.reconfigure(encoding="utf-8")

ROUNDS_PER_SESSION = 5   # the suite's catalogue holds six prompts
SESSIONS = 3

g = runpy.run_path("tests/hosted/game_session_e2e.py", run_name="game_session_e2e_setup")
fn, sql, tokens, ids, match_ab = g["fn"], g["sql"], g["tokens"], g["ids"], g["match_ab"]

results = []   # (session, round, alice status, alice error, bob status, bob error, same_round)


def race(session_id):
    out = {}
    barrier = threading.Barrier(2)

    def go(who):
        barrier.wait()
        out[who] = fn("games-round", tokens[who], {"session_id": session_id})

    ts = [threading.Thread(target=go, args=(w,)) for w in ("alice", "bob")]
    for t in ts:
        t.start()
    for t in ts:
        t.join()
    return out["alice"], out["bob"]


for s in range(SESSIONS):
    sql(f"""update app.game_sessions set status = 'abandoned' where status = 'active'
             and (user_lo in ('{ids["alice"]}','{ids["bob"]}') or user_hi in ('{ids["alice"]}','{ids["bob"]}'));""")
    _, inv = fn("games-invite", tokens["alice"], {"match_id": match_ab, "game_type": "would_you_rather"})
    _, resp = fn("games-invitation-respond", tokens["bob"], {"invitation_id": inv["invitation_id"], "accept": True})
    sess = resp["session_id"]
    fn("games-ready", tokens["alice"], {"session_id": sess})
    fn("games-ready", tokens["bob"], {"session_id": sess})
    for r in range(ROUNDS_PER_SESSION):
        (sa, ba), (sb, bb) = race(sess)
        same = sa == 200 and sb == 200 and ba.get("round_index") == bb.get("round_index")
        results.append((s, r, sa, "%s idx=%s" % (ba.get("error"), ba.get("round_index")), sb, "%s idx=%s" % (bb.get("error"), bb.get("round_index")), same))
        # Whoever got no round asks again, sequentially — what the app's next poll would do.
        idx = ba.get("round_index") if sa == 200 else bb.get("round_index")
        if not same:
            for who, st in (("alice", sa), ("bob", sb)):
                if st != 200:
                    st2, b2 = fn("games-round", tokens[who], {"session_id": sess})
                    results[-1] = results[-1] + ("retry %s=%s idx=%s" % (who, st2, b2.get("round_index")),)
        for who in ("alice", "bob"):
            fn("games-answer", tokens[who], {"session_id": sess, "round_index": idx, "option_key": "early"})
    rounds = sql(f"select count(*) from app.game_rounds where session_id = '{sess}';")
    print("session %d: %s rounds stored" % (s, rounds))

print("\n=== concurrent next-round requests")
clean = sum(1 for x in results if x[6])
for x in results:
    if not x[6]:
        print("  session %d round %d: alice %s %s / bob %s %s %s" % (x[0], x[1], x[2], x[3], x[4], x[5],
                                                                     x[7] if len(x) > 7 else ""))
print("RACE RESULT: %d of %d simultaneous requests gave BOTH players the same round" % (clean, len(results)))
sys.exit(0 if clean == len(results) else 1)
