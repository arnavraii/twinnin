#!/usr/bin/env bash
# calling_privacy.sh — the MVP calling defaults, enforced rather than remembered.
#
# The product owner's M8-D instruction lists seven defaults: recording OFF,
# transcription OFF, egress/recording storage OFF, biometric analysis NONE,
# call-content logging NONE, E2EE ON where supported, no automatic media
# retention — followed by "do not add recording/transcription UI or backend
# capability merely because LiveKit supports it."
#
# That last clause is the one a gate can hold. Every default above is one API
# call away: LiveKit's egress API records a room, its transcription API attaches
# an agent, and both are a few lines in a file nobody re-reads. The schema half
# of the control is in 0053 — there is no column a recording reference could go
# in, and tests/sql/290 §I asserts the absence. This is the code half.
#
# Five checks, each with its paired positive control (rule 74), because a gate
# that passed because the code moved would be indistinguishable from a gate that
# passed because the code is right:
#
#   1. No egress, recording, transcription or room-admin API is called anywhere.
#   2. The token grant still DENIES those capabilities explicitly.
#   3. The provider is named in exactly ONE code file (privacy-register literals listed explicitly).
#   4. The Flutter client holds no provider credential.
#   5. A token is minted only from a domain grant, never from a request body.
set -uo pipefail
# CALLING_PRIVACY_ROOT exists for calling_privacy_selftest.sh, which runs this gate against a copy of the tree with
# violations injected, to prove the gate still FAILS on them. Unset, the gate checks the repository.
cd "${CALLING_PRIVACY_ROOT:-$(dirname "$0")/../..}" || exit 1

FAILED=0

# ---------------------------------------------------------------- prose
# Comments explain these rules, so prose comes out before any search — or the
# only way to pass would be to delete the explanation. Same reasoning as
# strip_prose in notification_payload.sh and safety_never_paywalled.sh.
strip_prose() {
  sed -e 's@//.*@@' -e 's@--.*@@' "$1" |
    sed -e 's@^[[:space:]]*\*.*@@' -e 's@/\*.*@@' -e 's@.*\*/@@'
}

# ---------------------------------------------------------------- 1. positive controls
# file:must-contain. If any of these stops being true the gate FAILS, because
# every check below is a search over these files.
PATHS=(
  "supabase/functions/_shared/livekit.ts:mintJoinToken"
  "supabase/functions/_shared/calls.ts:app.call_join_grant"
  "supabase/functions/calls-start/index.ts:app.start_call"
  "supabase/functions/calls-accept/index.ts:app.accept_call"
  "supabase/functions/calls-token/index.ts:issueJoinToken"
  "supabase/migrations/0053_calls.sql:create table app.calls"
)

for entry in "${PATHS[@]}"; do
  file="${entry%%:*}"
  needle="${entry#*:}"
  if [ ! -f "$file" ]; then
    echo "FAIL: $file does not exist."
    echo "      The check cannot pass by looking at nothing (rule 74)."
    FAILED=1
    continue
  fi
  if ! grep -qF "$needle" "$file"; then
    echo "FAIL: $file no longer contains '$needle'."
    echo "      Either the calling path moved, in which case fix this gate, or"
    echo "      it was removed. Until then every check below is vacuous."
    FAILED=1
  fi
done

# ---------------------------------------------------------------- 2. no capability
# The provider APIs that would turn a default off. Searched across the WHOLE
# backend and client, not just the calling files: the point is that nothing
# anywhere acquires the capability.
#
# `roomRecord`, `canPublishData` and `screen_share` are deliberately absent from
# this list — they appear in livekit.ts set to false / omitted, which is check 3's
# business. This list is about CALLING an API or asking for an agent.
FORBIDDEN_API='StartRoomCompositeEgress|StartTrackEgress|StartParticipantEgress|StartWebEgress|EgressClient|egress/|StartRecording|stopRecording|room_composite|RoomAgentDispatch|startTranscription|transcriptionOptions|SpeechToText|/twirp/livekit\.Egress'

SEARCH_ROOTS=(supabase/functions supabase/migrations app/lib)

# RULE 58 (2026-12-11, CR-085/CR-086): this check matched the word `stopRecording` ANYWHERE, so it also caught the
# VIDEO-VERIFICATION capture, which records the person's OWN device camera (no audio) for its own consented purpose under
# CR-085/086 — not a call. The check is about CALLS, and it stays exactly as strict for them. ONE narrow allowance: the
# two capture files below may use device-camera recording (`startRecording`/`stopRecording` and the camera plugin's
# `*VideoRecording`). EVERY LiveKit egress, room-composite and transcription API stays forbidden there too, and any
# OTHER file using a recording word still fails. calling_privacy_selftest.sh injects both and proves each still fails.
CAMERA_CAPTURE_FILES=(
  "app/lib/features/verification/capture_backend.dart"
  "app/lib/features/verification/guided_capture_screen.dart"
)
FORBIDDEN_API_CAPTURE='StartRoomCompositeEgress|StartTrackEgress|StartParticipantEgress|StartWebEgress|EgressClient|egress/|room_composite|RoomAgentDispatch|startTranscription|transcriptionOptions|SpeechToText|/twirp/livekit\.Egress'

for root in "${SEARCH_ROOTS[@]}"; do
  [ -d "$root" ] || continue
  while IFS= read -r f; do
    pattern="$FORBIDDEN_API"
    for cf in "${CAMERA_CAPTURE_FILES[@]}"; do
      if [ "$f" = "$cf" ]; then pattern="$FORBIDDEN_API_CAPTURE"; fi
    done
    hits=$(strip_prose "$f" | grep -nE "$pattern" || true)
    if [ -n "$hits" ]; then
      echo "FAIL: $f reaches a recording, egress or transcription API:"
      printf '%s\n' "$hits" | sed 's/^/      /'
      echo "      Recording and transcription are OFF for MVP and there is"
      echo "      nowhere to store their output (0053). Turning one on is a"
      echo "      change request with a privacy assessment, not a commit."
      FAILED=1
    fi
  done < <(find "$root" -type f \( -name '*.ts' -o -name '*.dart' -o -name '*.sql' \))
done

# ---------------------------------------------------------------- 3. the grant denies
# The capabilities the token must explicitly NOT carry. Explicit rather than
# omitted, so they are readable as code instead of inferred from a default — and
# assertable here.
LK=supabase/functions/_shared/livekit.ts
# ON STRIPPED LINES, and that correction came from proving the gate can fail.
# The first version grepped the raw file, and `roomRecord: false` appears in
# livekit.ts's own doc comment explaining the default — so deleting the real
# grant line left the check passing on the PROSE THAT DESCRIBES IT. A gate
# satisfied by its own documentation is worse than no gate, because it reads as
# evidence.
LK_CODE=$(strip_prose "$LK")
for denied in "roomRecord: false" "canPublishData: false" "roomAdmin: false" \
              "roomCreate: false" "ingressAdmin: false" "canUpdateOwnMetadata: false"; do
  if ! printf '%s\n' "$LK_CODE" | grep -qF "$denied"; then
    echo "FAIL: the join grant no longer states '$denied'."
    echo "      Each of these is an MVP privacy default. A grant that omits one"
    echo "      may still be safe by LiveKit's default, but it stops being"
    echo "      readable — and stops being checkable here."
    FAILED=1
  fi
done

# SCREEN SHARE IS NEVER PUBLISHABLE, in either medium. Nothing in the product
# offers it, and a grant that permitted it would let a modified client share a
# screen into a dating call.
if strip_prose "$LK" | grep -qE 'screen_share'; then
  echo "FAIL: $LK permits a screen-share track source."
  FAILED=1
fi
# PAIRED: the medium restriction must still be there. Without it the check above
# passes against a grant that publishes anything at all.
if ! printf '%s\n' "$LK_CODE" | grep -qF "canPublishSources"; then
  echo "FAIL: $LK no longer restricts publishable track sources to the medium."
  echo "      Without it a voice call's token could publish a camera, and"
  echo "      'voice' becomes a client-side convention instead of a grant."
  FAILED=1
fi

# ---------------------------------------------------------------- 4. one file knows
# The provider is named in exactly one backend CODE file. If a second one learns the vendor's name, replacing the
# vendor stops being a one-file change — and, more to the point, a provider detail has leaked out of the layer that
# holds the decision.
#
# Searched on STRIPPED lines, with these exclusions, each for a reason:
#
#   * `_shared/livekit.ts` is the file that is allowed to know.
#   * an IMPORT PATH (`from "../_shared/livekit.ts"`) is a module reference, not the vendor leaking into logic.
#   * a `*_test.ts` that contains the name does so to assert it is DENIED (log_test.ts: `livekit_token` is refused by
#     the logging rule) — the opposite of a leak.
#
# NARROWED 2026-11-20 (product owner, M11-E verdict). The M11-B privacy inventory MUST name the processor: the C17
# register row X11 and the deletion planner's provider-side blocker tell counsel and the person WHO holds call data.
# Naming a processor in a privacy register is disclosure, not dependence — removing it would make the register
# wrong. So, in SQL:
#   * the name may NEVER appear in SQL CODE — identifiers, function bodies, columns, conditions (string literals
#     are removed before searching), in any migration, calling-domain functions included;
#   * inside a STRING LITERAL it is permitted ONLY where that exact literal, in that exact file, is listed in
#     REGISTER_LITERALS below with its reason. Any other literal fails — a new mention is a decision, not a drift.
#   * each listed literal must still exist (positive control): a stale entry fails rather than silently widening.
# TypeScript is unchanged: the name anywhere outside livekit.ts, imports and denial tests fails.
REGISTER_LITERALS=(
  # file | exact literal (without quotes) | reason
  "supabase/migrations/0090_privacy_inventory.sql|LiveKit (a–e: media, signalling, metadata, support access, subprocessors)|C17 register row X11 names the call processor (privacy inventory, M11-B)"
  "supabase/migrations/0091_deletion_lifecycle_and_retention.sql|LiveKit: provider-side call records per X11 terms|deletion planner tells the operator which processor still holds call records (M11-B)"
  "supabase/migrations/0092_storage_cleanup_and_operator_entry.sql|LiveKit: provider-side call records per X11 terms|the same blocker, carried into 0092's redefinition of the planner (M11-B)"
)

# SQL with every single-quoted literal removed ('' escapes included) and comments stripped.
sql_code() { strip_prose "$1" | sed -E "s/'([^']|'')*'/''/g"; }
# The single-quoted literals on each line that name the provider, one per line, quotes removed.
sql_vendor_literals() {
  strip_prose "$1" | grep -oE "'([^']|'')*'" | grep -iE 'livekit' | sed -E "s/^'//; s/'$//" || true
}

lk_files=""
while IFS= read -r f; do
  case "$f" in
    */_shared/livekit.ts|*_test.ts) continue ;;
  esac
  case "$f" in
    *.sql)
      if sql_code "$f" | grep -qiE 'livekit'; then
        lk_files="${lk_files}${f} (in SQL code)
"
      fi
      while IFS= read -r lit; do
        [ -n "$lit" ] || continue
        allowed=0
        for entry in "${REGISTER_LITERALS[@]}"; do
          ef="${entry%%|*}"; rest="${entry#*|}"; el="${rest%%|*}"
          if [ "$f" = "$ef" ] && [ "$lit" = "$el" ]; then allowed=1; fi
        done
        if [ "$allowed" -ne 1 ]; then
          lk_files="${lk_files}${f} (string literal not in REGISTER_LITERALS: '${lit}')
"
        fi
      done < <(sql_vendor_literals "$f")
      ;;
    *)
      if strip_prose "$f" | grep -viE 'from "[^"]*livekit\.ts"' | grep -qiE 'livekit'; then
        lk_files="${lk_files}${f}
"
      fi
      ;;
  esac
done < <(find supabase/functions supabase/migrations -type f \( -name '*.ts' -o -name '*.sql' \) 2>/dev/null)
lk_files=$(printf '%s' "$lk_files")
if [ -n "$lk_files" ]; then
  echo "FAIL: the provider is named outside _shared/livekit.ts:"
  printf '%s\n' "$lk_files" | sed 's/^/      /'
  echo "      app.call_eligibility and app.call_join_grant are deliberately"
  echo "      provider-independent: the provider receives a decision and never"
  echo "      makes one. A vendor name in the domain layer breaks that. A privacy-"
  echo "      register mention is permitted only as a listed REGISTER_LITERALS entry."
  FAILED=1
fi
# PAIRED: every permitted register literal still exists where it is listed.
for entry in "${REGISTER_LITERALS[@]}"; do
  ef="${entry%%|*}"; rest="${entry#*|}"; el="${rest%%|*}"
  if [ ! -f "$ef" ] || ! sql_vendor_literals "$ef" | grep -qxF "$el"; then
    echo "FAIL: REGISTER_LITERALS entry is stale — '$el' is not a literal in $ef."
    echo "      Remove or correct the entry; an allowance must point at something real."
    FAILED=1
  fi
done

# ---------------------------------------------------------------- 5. no client credential
# "No reusable/general LiveKit credentials in Flutter." The client receives a
# token minted for one room, one participant and a few minutes; it must never
# hold the signing secret or an API key.
if [ -d app/lib ]; then
  cred=$(grep -rniE 'LIVEKIT_API_SECRET|LIVEKIT_API_KEY|apiSecret|devkey' app/lib 2>/dev/null || true)
  if [ -n "$cred" ]; then
    echo "FAIL: the Flutter client references a provider credential:"
    printf '%s\n' "$cred" | sed 's/^/      /'
    FAILED=1
  fi
fi

# ---------------------------------------------------------------- 6. grant before mint
# THE ORDER IS THE SECURITY PROPERTY. mintJoinToken must be reachable only from
# the helper that calls app.call_join_grant first. Minting and then checking
# would create the credential before the refusal — which is how a leaked token
# gets issued by a function that returned 403.
# On STRIPPED lines. calls-token/index.ts explains in a doc comment that it does
# NOT mint directly but goes through the helper, and a gate that failed on that
# sentence would be demanding the explanation be deleted.
minters=""
while IFS= read -r f; do
  case "$f" in
    */_shared/livekit.ts|*/_shared/calls.ts) continue ;;
  esac
  if strip_prose "$f" | grep -q 'mintJoinToken'; then
    minters="${minters}${f}
"
  fi
done < <(find supabase/functions -type f -name '*.ts' 2>/dev/null)
minters=$(printf '%s' "$minters")
if [ -n "$minters" ]; then
  echo "FAIL: mintJoinToken is called outside _shared/calls.ts:"
  printf '%s\n' "$minters" | sed 's/^/      /'
  echo "      Every mint must run app.call_join_grant first, which re-reads"
  echo "      eligibility. A second call site is a second chance to skip it."
  FAILED=1
fi
# PAIRED: calls.ts must still do the grant-then-mint in that order.
if ! awk '/app.call_join_grant/{g=NR} /mintJoinToken/{if(g&&NR>g){ok=1}} END{exit !ok}' \
      supabase/functions/_shared/calls.ts; then
  echo "FAIL: _shared/calls.ts does not call app.call_join_grant BEFORE minting."
  FAILED=1
fi

# A room is never taken from a request body. A client that could name the room
# could mint itself a token into somebody else's call.
for f in supabase/functions/calls-*/index.ts; do
  [ -f "$f" ] || continue
  if strip_prose "$f" | grep -qE 'b\.room|body.*room_name|\.room_name'; then
    echo "FAIL: $f reads a room name from the request."
    echo "      The room comes from app.call_join_grant and nowhere else."
    FAILED=1
  fi
done

if [ "$FAILED" -ne 0 ]; then
  echo "FAIL: calling privacy defaults"
  exit 1
fi
echo "PASS: calling privacy defaults hold"
exit 0
