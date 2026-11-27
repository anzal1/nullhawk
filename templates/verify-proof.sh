#!/bin/sh
# verify-proof.sh: per-finding verifier skeleton. Copy it next to the finding, fill in the TODOs.
#
# A proof a stranger can run and watch. Two passes, and the difference between them is the
# whole point:
#   step 1  BASELINE  a control input that a correct system must REJECT.
#   step 2  PROOF     the finding's input, which must be CONFIRMED (the impact shows up).
# If the baseline is accepted, the test proves nothing (the target accepts everything, or the
# check is wrong), so the script stops and exits non-zero. Never ship a proof that skips step 1.
#
# Usage:
#   verify-proof.sh                run both steps. Exit 0 only if baseline rejects and proof confirms.
#   verify-proof.sh --expect-fixed run against a patched system: baseline must still reject and the
#                                  proof must now FAIL. Exit 0 means the fix holds (fix-verification).
#   verify-proof.sh --baseline-only
#
# Exit codes:
#   0   confirmed (or, with --expect-fixed, fixed)
#   1   proof not confirmed (or, with --expect-fixed, still exploitable)
#   2   baseline unexpectedly passed: the control was accepted, the proof means nothing
#   3   target is out of scope for this mode and action
#   64  skeleton not filled in yet
#
# Rules for a good proof:
#   - State preconditions in PRECONDITIONS and satisfy them in the script. No hidden setup.
#   - Print evidence, then mask it. This script pipes everything through scripts/mask.py.
#   - Bounty mode is read-only on foreign production: GET/HEAD/OPTIONS, your own test account.
#     Anything that writes or exploits belongs in offensive or defensive mode on a target you own.
#   - Real secret values may sit in local fixtures. They never go in the printed output.

set -u

# --- fill in -----------------------------------------------------------------------------
FINDING_ID="NH-0000"
TARGET="app.example.com"                 # host or URL, checked against the scope file
ACTION="http_read"                       # scope action this proof needs (see scripts/scope.py)
PRECONDITIONS="TODO: accounts, versions, config the proof depends on"

# Return 0 if the system REJECTED the control input (this is the expected, correct behavior).
baseline_rejected() {
  # TODO: send an input a correct system refuses, for example a request without the
  # attacker-controlled element, or as an unauthorized user. Example shape:
  #   code=$(http_status "https://$TARGET/api/item/1" -H "Authorization: Bearer $LOW_PRIV_TOKEN")
  #   [ "$code" = "403" ]
  return 64
}

# Return 0 if the finding is CONFIRMED (the impact is visible in the response or state).
proof_confirmed() {
  # TODO: send the finding's input and assert on a specific observable, not on "no error".
  # Example shape:
  #   body=$(http_get "https://$TARGET/api/item/2" -H "Authorization: Bearer $LOW_PRIV_TOKEN")
  #   printf '%s' "$body" | grep -q '"owner":"someone-else"'
  return 64
}
# --- end fill in -------------------------------------------------------------------------

HERE=$(cd "$(dirname "$0")" && pwd)
# Find the repo's scripts/ whether this file sits in templates/ or in a finding directory.
for d in "$HERE/../scripts" "$HERE/../../scripts" "$HERE/../../../scripts" "${NULLHAWK_ROOT:-/nonexistent}/scripts"; do
  [ -f "$d/mask.py" ] && { SCRIPTS=$d; break; }
done
: "${SCRIPTS:=}"

say() { # print through the masker so evidence never leaks a secret
  if [ -n "$SCRIPTS" ]; then printf '%s\n' "$*" | python3 -I "$SCRIPTS/mask.py"; else printf '%s\n' "$*"; fi
}
http_status() { curl -sS -o /dev/null -w '%{http_code}' --max-time 20 "$@"; }
http_get() { curl -sS --max-time 20 "$@"; }

mode=full
case "${1:-}" in
  --expect-fixed) mode=fixed ;;
  --baseline-only) mode=baseline ;;
  '') ;;
  *) echo "usage: verify-proof.sh [--expect-fixed|--baseline-only]" >&2; exit 2 ;;
esac

say "finding: $FINDING_ID  target: $TARGET  mode: $mode"
say "preconditions: $PRECONDITIONS"

if [ -n "$SCRIPTS" ]; then
  python3 -I "$SCRIPTS/scope.py" is "$TARGET" --action "$ACTION" --quiet \
    || { say "OUT OF SCOPE: $TARGET for action $ACTION. Stopping."; exit 3; }
fi

baseline_rejected; rc=$?
if [ "$rc" -eq 64 ]; then say "skeleton not filled in: implement baseline_rejected and proof_confirmed"; exit 64; fi
if [ "$rc" -ne 0 ]; then
  say "step 1 BASELINE: control input was ACCEPTED. The proof proves nothing. Fix the control first."
  exit 2
fi
say "step 1 BASELINE: control input rejected, as a correct system must"
[ "$mode" = baseline ] && exit 0

proof_confirmed; rc=$?
if [ "$rc" -eq 64 ]; then say "skeleton not filled in: implement proof_confirmed"; exit 64; fi
if [ "$mode" = fixed ]; then
  if [ "$rc" -eq 0 ]; then say "step 2 PROOF: still CONFIRMED. The fix does not hold."; exit 1; fi
  say "step 2 PROOF: no longer confirmed. The fix holds."
  exit 0
fi
if [ "$rc" -eq 0 ]; then say "step 2 PROOF: CONFIRMED"; exit 0; fi
say "step 2 PROOF: not confirmed"
exit 1
