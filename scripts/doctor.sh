#!/bin/sh
# doctor.sh: the health lane. Run it before a batch so a dead pipeline is caught early.
#
# Checks, each printed as PASS, WARN, FAIL, or SKIP:
#   1. python3 present (3.8 or newer)
#   2. output root writable
#   3. scope file present and valid
#   4. model registry present; each model's command resolves and its auth env vars are set
#      (set or unset only, values are never printed); at least one model is usable
#   5. sandbox reachable (sandbox/provision.sh status)
#   6. one live worker ping: a worker answers with a known token
#
# Usage:
#   doctor.sh [--offline] [--no-sandbox] [--model M] [--strict]
#     --offline     ping with the built-in mock model (no network, tests the plumbing only)
#     --no-sandbox  skip check 5 (host mode, or before you have a VM)
#     --model M     model or tier for the ping (default $NULLHAWK_DOCTOR_MODEL or cheap-bulk)
#     --strict      treat WARN as FAIL (also NULLHAWK_REQUIRE_ALL=1)
#
# Exit: 0 if no FAIL, 1 otherwise.

set -u

SELF_DIR=$(cd "$(dirname "$0")" && pwd)
ROOT=${NULLHAWK_ROOT:-$(cd "$SELF_DIR/.." && pwd)}
BASE=${NULLHAWK_OUT:-$ROOT/lanes}
REGISTRY=${NULLHAWK_REGISTRY:-$ROOT/registry/models.yml}
ADAPTER=${NULLHAWK_ADAPTER:-mcp-generic}
RUNNER=${NULLHAWK_RUNNER:-$SELF_DIR/runner.sh}

offline=0; nosandbox=0; model=${NULLHAWK_DOCTOR_MODEL:-cheap-bulk}
strict=0; [ "${NULLHAWK_REQUIRE_ALL:-}" = "1" ] && strict=1
while [ $# -gt 0 ]; do
  case "$1" in
    --offline) offline=1 ;;
    --no-sandbox) nosandbox=1 ;;
    --strict) strict=1 ;;
    --model) model=${2:-}; shift ;;
    -h|--help) sed -n '2,/^# Exit:/p' "$0" | sed 's/^# \{0,1\}//'; exit 0 ;;
    *) echo "doctor.sh: unknown option $1" >&2; exit 2 ;;
  esac
  shift
done
[ "$offline" -eq 1 ] && model=mock

fails=0; warns=0
pass() { printf 'PASS  %s\n' "$*"; }
skip() { printf 'SKIP  %s\n' "$*"; }
warn() { printf 'WARN  %s\n' "$*"; warns=$((warns + 1)); [ "$strict" -eq 1 ] && fails=$((fails + 1)); }
fail() { printf 'FAIL  %s\n' "$*"; fails=$((fails + 1)); }

# 1. python
if command -v python3 >/dev/null 2>&1 && python3 -I -c 'import sys; sys.exit(0 if sys.version_info >= (3, 8) else 1)'; then
  pass "python3 $(python3 -I -c 'import sys; print("%d.%d" % sys.version_info[:2])')"
else
  fail "python3 3.8 or newer not found (scope.py, mask.py, track.py need it)"
fi

# 2. output root
if mkdir -p "$BASE" 2>/dev/null && t=$(mktemp "$BASE/.doctor.XXXXXX" 2>/dev/null); then
  rm -f "$t"; pass "output root writable: $BASE"
else
  fail "output root not writable: $BASE (set NULLHAWK_OUT)"
fi

# 3. scope file
if out=$(python3 -I "$SELF_DIR/scope.py" check 2>&1); then
  pass "scope file valid ($(printf '%s' "$out" | tail -n 1))"
else
  case "$out" in
    *"no scope file"*) fail "no scope file. cp templates/scope.example.yml scope.yml and edit it" ;;
    *) fail "scope file problem: $(printf '%s' "$out" | tail -n 2 | tr '\n' ' ')" ;;
  esac
fi

# 4. registry, runners, auth
usable=0
if [ "$offline" -eq 1 ]; then
  skip "registry and auth (offline mode)"
elif [ ! -f "$REGISTRY" ]; then
  if [ -n "${NULLHAWK_RUNNER_CMD:-}" ]; then
    pass "no registry, using NULLHAWK_RUNNER_CMD"; usable=1
  else
    fail "no registry at $REGISTRY. cp registry/models.example.yml registry/models.yml and edit it"
  fi
else
  list=$(sh "$RUNNER" --list 2>/dev/null)
  if [ -z "$list" ]; then
    fail "registry has no models, or it could not be read"
  else
    tab=$(printf '\t')
    # shellcheck disable=SC2162
    while IFS="$tab" read id tiers auth cmd; do
      [ -n "$id" ] || continue
      bin=$(printf '%s' "$cmd" | awk '{print $1}')
      if [ -z "$cmd" ]; then
        warn "model $id: no invoke.$ADAPTER command"; continue
      fi
      if ! command -v "$bin" >/dev/null 2>&1; then
        warn "model $id: runner '$bin' not found on PATH"; continue
      fi
      missing=""
      [ "$auth" = "-" ] && auth=""
      for v in $(printf '%s' "$auth" | tr ',' ' '); do
        eval "val=\${$v:-}"
        [ -n "$val" ] || missing="$missing $v"
      done
      if [ -n "$missing" ]; then
        warn "model $id: auth env not set:$missing"
      else
        pass "model $id [$tiers] runner '$bin' found, auth present"
        usable=$((usable + 1))
      fi
    done <<EOF
$list
EOF
    [ "$usable" -gt 0 ] || fail "no model is usable (runner missing or auth unset)"
  fi
fi

# 5. sandbox
if [ "$nosandbox" -eq 1 ]; then
  skip "sandbox (--no-sandbox)"
elif [ ! -f "$ROOT/sandbox/provision.sh" ]; then
  fail "sandbox/provision.sh missing"
elif sh "$ROOT/sandbox/provision.sh" status >/dev/null 2>&1; then
  pass "sandbox VM is up"
  [ -n "${NULLHAWK_EXEC_PREFIX:-}" ] || warn "NULLHAWK_EXEC_PREFIX is empty: workers would run on the host"
else
  fail "sandbox VM is not up (sh sandbox/provision.sh up), or pass --no-sandbox"
fi

# 6. live worker ping
tok="NH-PING-$(date +%s)-$$"
if line=$(sh "$SELF_DIR/dispatch.sh" run doctor \
    "Reply with exactly this token and nothing else: $tok" \
    --model "$model" --id "doctor-$tok" --timeout 120 2>/dev/null); then
  out=$(printf '%s' "$line" | sed -n 's/.* out=\([^ ]*\) .*/\1/p')
  case "$out" in /*) ;; *) out="$ROOT/$out" ;; esac
  if [ -f "$out" ] && grep -q "$tok" "$out"; then
    pass "worker ping returned the token (model $model)"
  else
    fail "worker answered but not with the token (model $model): $line"
  fi
else
  fail "worker ping failed (model $model): ${line:-no receipt}. See $BASE/doctor/runs/doctor-$tok/err.log"
fi

echo "doctor: $fails failure(s), $warns warning(s)"
[ "$fails" -eq 0 ]
