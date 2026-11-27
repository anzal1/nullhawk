#!/bin/sh
# dispatch.sh: the Nullhawk worker dispatcher. POSIX sh, plus awk, xargs, python3.
#
# One worker = one task in, one masked file and one receipt line out. The orchestrator reads
# the line, and opens the file only for a slice.
#
# Usage:
#   dispatch.sh run   LANE TASK [opts]     run one worker in the foreground
#   dispatch.sh spawn LANE TASK [opts]     run one worker in the background, print its id now
#   dispatch.sh fan   LANE TASK... [opts]  run many tasks, bounded concurrency (--jobs, default 2)
#   dispatch.sh tail  ID [out|err] [-n N]  last lines of a masked output (raw is never shown)
#   dispatch.sh list  [LANE] [-n N]        receipts, newest last
#   dispatch.sh doctor [doctor.sh opts]    health lane (see doctor.sh)
#   dispatch.sh clean [--older-than DAYS] [--lane L] [--raw-only]
#
# TASK is a file path, "-" for stdin, or literal text. For fan it is files or directories of *.md.
# Options (run, spawn, fan):
#   --model M        registry name, tier role, or "mock". Default $NULLHAWK_MODEL or cheap-bulk
#   --id ID          run id (run and spawn). Default: stamp plus task name plus pid
#   --target T       gate the run on scope.py first (repeatable). Exit 3 if out of scope
#   --action A       scope action to check with --target. Default http_read
#   --timeout SECS   kill the worker after SECS (needs `timeout` or `gtimeout`)
#   --jobs N         fan only: concurrent workers
#
# Receipt, one line per worker (also saved as <run dir>/receipt):
#   lane=<lane> id=<id> status=<ok|err> exit=<code> dur=<s>s model=<model> out=<path> bytes=<n>
#
# Run directory: <base>/<lane>/runs/<id>/ with
#   task.md    the brief          prompt.md  what the model saw (rules + deltas + brief)
#   raw.md     unmasked answer, for the verifier only. Never read it into a reasoning context.
#   out.md     masked answer, safe to read     err.log  masked stderr     receipt
#
# What goes into prompt.md, in order: harness/scope-rules.md, the "## Learned deltas" section of
# harness/system-prompt.md, $NULLHAWK_DELTA_FILE (used by evolve.sh probes), then the task.
#
# Environment:
#   NULLHAWK_ROOT      repo root (default: parent of scripts/)
#   NULLHAWK_OUT       base dir for lane output (default: <root>/lanes)
#   NULLHAWK_RUNNER    runner script (default: scripts/runner.sh). Adapters override this file.
#   NULLHAWK_EXEC_PREFIX  command that runs the runner inside the sandbox, e.g.
#                      "sh sandbox/provision.sh exec --". Empty means run on the host.
#   NULLHAWK_SCOPE     scope file for --target checks
#   NULLHAWK_MASK_TOKENS  file of known-sensitive literals for mask.py
#   NULLHAWK_FINDER_MODEL  if set, a verify lane refuses to run on this model
#   NULLHAWK_ALLOW_HOST=1  allow the exploit-lab lane to run with no sandbox prefix
#   NULLHAWK_JOBS      default for --jobs
#
# Exit: 0 worker ok, 1 worker failed, 2 usage error, 3 out of scope, 4 policy refusal.

set -u
umask 077

SELF_DIR=$(cd "$(dirname "$0")" && pwd)
ROOT=${NULLHAWK_ROOT:-$(cd "$SELF_DIR/.." && pwd)}
BASE=${NULLHAWK_OUT:-$ROOT/lanes}
RUNNER=${NULLHAWK_RUNNER:-$SELF_DIR/runner.sh}
PREFIX=${NULLHAWK_EXEC_PREFIX:-}
PY="python3 -I"

die() { echo "dispatch.sh: $1" >&2; exit "${2:-2}"; }
usage() { sed -n '2,/^# Exit:/p' "$0" | sed 's/^# \{0,1\}//'; exit 2; }
valid_name() { case "$1" in ''|*[!A-Za-z0-9._-]*) return 1 ;; *) return 0 ;; esac; }
rel() { case "$1" in "$ROOT"/*) printf '%s' "${1#"$ROOT"/}" ;; *) printf '%s' "$1" ;; esac; }
find_timeout() {
  if command -v timeout >/dev/null 2>&1; then echo timeout
  elif command -v gtimeout >/dev/null 2>&1; then echo gtimeout
  fi
}

# Resolve TASK (file, "-", or text) into the file $2.
materialize_task() {
  if [ "$1" = "-" ]; then cat > "$2"
  elif [ -f "$1" ]; then cat "$1" > "$2"
  else printf '%s\n' "$1" > "$2"
  fi
  [ -s "$2" ] || die "empty task"
}

build_prompt() { # $1 = run dir
  d=$1
  : > "$d/prompt.md"
  [ -f "$ROOT/harness/scope-rules.md" ] && { cat "$ROOT/harness/scope-rules.md"; printf '\n'; } >> "$d/prompt.md"
  if [ -f "$ROOT/harness/system-prompt.md" ]; then
    awk '/^## Learned deltas/ {on=1} on && /^## / && !/^## Learned deltas/ {on=0} on' \
      "$ROOT/harness/system-prompt.md" >> "$d/prompt.md"
    printf '\n' >> "$d/prompt.md"
  fi
  if [ -n "${NULLHAWK_DELTA_FILE:-}" ] && [ -f "$NULLHAWK_DELTA_FILE" ]; then
    { printf '## Probe delta\n'; cat "$NULLHAWK_DELTA_FILE"; printf '\n'; } >> "$d/prompt.md"
  fi
  { printf -- '---\n## Task\n'; cat "$d/task.md"; } >> "$d/prompt.md"
}

mask_file() { # $1 in, $2 out
  if [ -n "${NULLHAWK_MASK_TOKENS:-}" ] && [ -f "${NULLHAWK_MASK_TOKENS}" ]; then
    $PY "$SELF_DIR/mask.py" --known "$NULLHAWK_MASK_TOKENS" < "$1" > "$2"
  else
    $PY "$SELF_DIR/mask.py" < "$1" > "$2"
  fi
}

cmd_run() {
  lane=${1:-}; task=${2:-}
  [ -n "$lane" ] && [ -n "$task" ] || usage
  shift 2
  model=${NULLHAWK_MODEL:-cheap-bulk}; id=""; action=${NULLHAWK_ACTION:-http_read}
  targets=${NULLHAWK_TARGETS:-}; tmo=${NULLHAWK_TIMEOUT:-}
  while [ $# -gt 0 ]; do
    case "$1" in
      --model) model=$2; shift 2 ;;
      --id) id=$2; shift 2 ;;
      --target) targets="$targets
$2"; shift 2 ;;
      --action) action=$2; shift 2 ;;
      --timeout) tmo=$2; shift 2 ;;
      *) die "unknown option: $1" ;;
    esac
  done
  valid_name "$lane" || die "lane must match [A-Za-z0-9._-]+"

  # Policy gates before anything runs.
  if [ -n "$targets" ]; then
    printf '%s\n' "$targets" | while IFS= read -r t; do
      [ -n "$t" ] || continue
      $PY "$SELF_DIR/scope.py" is "$t" --action "$action" --quiet || {
        echo "dispatch.sh: $t is not in scope for action $action. Refusing." >&2; exit 3; }
    done || exit 3
  fi
  if [ "$lane" = "verify" ] && [ -n "${NULLHAWK_FINDER_MODEL:-}" ] && [ "$model" = "$NULLHAWK_FINDER_MODEL" ]; then
    die "the verify pass must use a different model than the finder ($model). Pick another." 4
  fi
  if [ "$lane" = "exploit-lab" ] && [ -z "$PREFIX" ] && [ "${NULLHAWK_ALLOW_HOST:-}" != "1" ]; then
    die "exploit-lab runs inside the sandbox. Set NULLHAWK_EXEC_PREFIX (see sandbox/README.md)." 4
  fi

  if [ -z "$id" ]; then
    nm=task
    [ -f "$task" ] && nm=$(basename "$task" | sed 's/\.[A-Za-z0-9]*$//; s/[^A-Za-z0-9._-]/_/g')
    id="$(date -u +%y%m%d-%H%M%S)-$nm-$$"
  fi
  valid_name "$id" || die "id must match [A-Za-z0-9._-]+"
  dir="$BASE/$lane/runs/$id"
  mkdir -p "$dir" || die "cannot create $dir"
  chmod 700 "$dir" 2>/dev/null || true
  if [ -f "$task" ] && [ "$(cd "$(dirname "$task")" && pwd)/$(basename "$task")" = "$dir/task.md" ]; then :
  else materialize_task "$task" "$dir/task.md"; fi
  build_prompt "$dir"
  printf 'lane=%s id=%s status=running exit=- dur=0s model=%s out=%s bytes=0\n' \
    "$lane" "$id" "$model" "$(rel "$dir/out.md")" > "$dir/receipt"

  start=$(date +%s)
  tcmd=""; [ -n "$tmo" ] && tcmd=$(find_timeout)
  ec=0
  if [ -n "$tcmd" ]; then
    $tcmd "$tmo" $PREFIX sh "$RUNNER" "$model" - < "$dir/prompt.md" > "$dir/raw.md" 2> "$dir/err.raw" || ec=$?
  else
    $PREFIX sh "$RUNNER" "$model" - < "$dir/prompt.md" > "$dir/raw.md" 2> "$dir/err.raw" || ec=$?
  fi
  dur=$(( $(date +%s) - start ))

  if ! mask_file "$dir/raw.md" "$dir/out.md"; then : > "$dir/out.md"; [ "$ec" -eq 0 ] && ec=1; fi
  mask_file "$dir/err.raw" "$dir/err.log" || : > "$dir/err.log"
  rm -f "$dir/err.raw"

  bytes=$(wc -c < "$dir/out.md" | tr -d ' ')
  status=ok
  { [ "$ec" -ne 0 ] || [ "$bytes" -eq 0 ]; } && status=err
  line=$(printf 'lane=%s id=%s status=%s exit=%s dur=%ss model=%s out=%s bytes=%s' \
    "$lane" "$id" "$status" "$ec" "$dur" "$model" "$(rel "$dir/out.md")" "$bytes")
  printf '%s\n' "$line" > "$dir/receipt"
  printf '%s\n' "$line"
  [ "$status" = ok ]
}

cmd_spawn() {
  lane=${1:-}; task=${2:-}
  [ -n "$lane" ] && [ -n "$task" ] || usage
  shift 2
  valid_name "$lane" || die "lane must match [A-Za-z0-9._-]+"
  id=""; model=${NULLHAWK_MODEL:-cheap-bulk}
  rest=""
  while [ $# -gt 0 ]; do
    case "$1" in
      --id) id=$2; shift 2 ;;
      --model) model=$2; shift 2 ;;
      *) break ;;
    esac
  done
  [ -z "$id" ] && id="$(date -u +%y%m%d-%H%M%S)-bg-$$"
  valid_name "$id" || die "id must match [A-Za-z0-9._-]+"
  dir="$BASE/$lane/runs/$id"
  mkdir -p "$dir" || die "cannot create $dir"
  materialize_task "$task" "$dir/task.src"
  printf 'lane=%s id=%s status=running exit=- dur=0s model=%s out=%s bytes=0\n' \
    "$lane" "$id" "$model" "$(rel "$dir/out.md")" | tee "$dir/receipt"
  nohup sh "$0" run "$lane" "$dir/task.src" --id "$id" --model "$model" "$@" \
    > /dev/null 2> "$dir/spawn.err" &
  echo $! > "$dir/pid"
}

cmd_fan() {
  lane=${1:-}; [ -n "$lane" ] || usage
  shift
  jobs=${NULLHAWK_JOBS:-2}; list=$(mktemp "${TMPDIR:-/tmp}/nullhawk-fan.XXXXXX")
  trap 'rm -f "$list"' EXIT INT TERM
  while [ $# -gt 0 ]; do
    case "$1" in
      --jobs) jobs=$2; shift 2 ;;
      --model) NULLHAWK_MODEL=$2; export NULLHAWK_MODEL; shift 2 ;;
      --target) NULLHAWK_TARGETS="${NULLHAWK_TARGETS:-}
$2"; export NULLHAWK_TARGETS; shift 2 ;;
      --action) NULLHAWK_ACTION=$2; export NULLHAWK_ACTION; shift 2 ;;
      --timeout) NULLHAWK_TIMEOUT=$2; export NULLHAWK_TIMEOUT; shift 2 ;;
      -*) die "unknown option: $1" ;;
      *)
        if [ -d "$1" ]; then find "$1" -maxdepth 1 -type f -name '*.md' | sort >> "$list"
        elif [ -f "$1" ]; then printf '%s\n' "$1" >> "$list"
        else die "no such task file or directory: $1"; fi
        shift ;;
    esac
  done
  [ -s "$list" ] || die "fan: no tasks"
  case "$jobs" in ''|*[!0-9]*|0) die "--jobs must be a positive integer" ;; esac
  n=$(wc -l < "$list" | tr -d ' ')
  echo "fan: $n task(s), $jobs at a time, lane=$lane" >&2
  rc=0
  xargs -P "$jobs" -I '{}' sh "$0" run "$lane" '{}' < "$list" || rc=$?
  [ "$rc" -eq 0 ] || echo "fan: some workers failed (see receipts above)" >&2
  [ "$rc" -eq 0 ]
}

find_run() { # $1 id -> prints run dir
  for d in "$BASE"/*/runs/"$1"; do [ -d "$d" ] && { printf '%s' "$d"; return 0; }; done
  return 1
}

cmd_tail() {
  id=${1:-}; [ -n "$id" ] || usage
  shift
  what=out; n=20
  while [ $# -gt 0 ]; do
    case "$1" in
      out|err) what=$1; shift ;;
      raw) die "raw output is never shown here. Open it only from a script that parses it." 4 ;;
      -n) n=$2; shift 2 ;;
      *) die "unknown option: $1" ;;
    esac
  done
  valid_name "$id" || die "bad id"
  d=$(find_run "$id") || die "no run with id $id"
  [ -f "$d/receipt" ] && cat "$d/receipt"
  f="$d/out.md"; [ "$what" = err ] && f="$d/err.log"
  [ -f "$f" ] && tail -n "$n" "$f"
  return 0
}

cmd_list() {
  lane=""; n=30
  while [ $# -gt 0 ]; do
    case "$1" in -n) n=$2; shift 2 ;; *) lane=$1; shift ;; esac
  done
  if [ -n "$lane" ]; then pat="$BASE/$lane/runs/*/receipt"; else pat="$BASE/*/runs/*/receipt"; fi
  # shellcheck disable=SC2086
  ls -1tr $pat 2>/dev/null | tail -n "$n" | while IFS= read -r f; do cat "$f"; done
  return 0
}

cmd_clean() {
  days=14; lane=""; rawonly=0
  while [ $# -gt 0 ]; do
    case "$1" in
      --older-than) days=$2; shift 2 ;;
      --lane) lane=$2; shift 2 ;;
      --raw-only) rawonly=1; shift ;;
      *) die "unknown option: $1" ;;
    esac
  done
  case "$days" in ''|*[!0-9]*) die "--older-than must be a number of days" ;; esac
  [ -n "$lane" ] && { valid_name "$lane" || die "bad lane"; }
  root="$BASE"; [ -n "$lane" ] && root="$BASE/$lane"
  count=0
  for d in "$root"/runs/* "$root"/*/runs/*; do
    [ -d "$d" ] || continue
    [ -f "$d/receipt" ] || continue
    [ -n "$(find "$d" -maxdepth 0 -mtime +"$days" 2>/dev/null)" ] || continue
    if [ "$rawonly" -eq 1 ]; then rm -f "$d/raw.md" "$d/prompt.md"; else rm -rf "$d"; fi
    count=$((count + 1))
  done
  what=removed; [ "$rawonly" -eq 1 ] && what="stripped of raw.md"
  echo "clean: $count run(s) $what, older than $days day(s)"
}

sub=${1:-}
[ $# -gt 0 ] && shift
case "$sub" in
  run) cmd_run "$@" ;;
  spawn) cmd_spawn "$@" ;;
  fan) cmd_fan "$@" ;;
  tail) cmd_tail "$@" ;;
  list) cmd_list "$@" ;;
  doctor) exec sh "$SELF_DIR/doctor.sh" "$@" ;;
  clean) cmd_clean "$@" ;;
  ''|-h|--help|help) usage ;;
  *) echo "dispatch.sh: unknown subcommand: $sub" >&2; usage ;;
esac
