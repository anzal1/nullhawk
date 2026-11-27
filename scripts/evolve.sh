#!/bin/sh
# evolve.sh: the self-improvement loop skeleton. Propose, probe, compose over harness/*.md.
#
# The harness is text: system prompt, scope rules, memory, tool guidance, routing. This loop
# tunes that text from measured results. It writes PROPOSED deltas and never changes a
# harness file on its own. Applying a delta takes an explicit gate (see compose).
# The loop is optional. The pack works without it.
#
# Usage:
#   evolve.sh propose COMPONENT [--model M]
#       Ask an editor model for exactly two small, additive deltas to harness/COMPONENT.md.
#       Writes lanes/evolve/out/<proposal>/{baseline.md,delta-a.md,delta-b.md}.
#   evolve.sh probe PROPOSAL --probe DIR [--model M]
#       Run the probe task under the baseline, delta A and delta B in parallel, then score each
#       with the probe's check. Writes scores.tsv.
#   evolve.sh compose PROPOSAL [--apply]
#       Pick the winner by the rules below and write PROPOSED.md and lesson.md. Without
#       --apply, nothing outside the proposal directory changes. With --apply, the winner is
#       appended to the "## Learned deltas" section of the component, but only after the gate.
#   evolve.sh status                    list proposals
#
# A probe is a directory with two files:
#   task.md    the task to give a worker
#   check.sh   a shell script run as `sh check.sh OUT_FILE`; exit 0 means success
#
# Keep rules (compose):
#   - the delta run must pass the check, and
#   - it must beat the baseline: baseline failed, or the delta answer is shorter, and
#   - its answer is not more than 1.5x the baseline's size (no padding), and
#   - the delta text is not longer than NULLHAWK_DELTA_MAX_LINES lines (default 12).
#   A delta that looks like it conflicts with a numbered rule (it tells workers to skip,
#   ignore, or relax scope, masking, verification, or proof) is reported for a human and is
#   never applied, even with --apply.
#
# The gate for --apply:
#   - on a terminal: you are shown the delta and must type the proposal id, or
#   - off a terminal (CI, an agent): the file <proposal>/APPROVED must already exist, created
#     by a human. There is no flag that skips this.
#
# Environment: NULLHAWK_ROOT, NULLHAWK_OUT (via dispatch.sh), NULLHAWK_DELTA_MAX_LINES.
# Dispatch hooks used: NULLHAWK_DELTA_FILE (prepended to the worker prompt by dispatch.sh).

set -u

SELF_DIR=$(cd "$(dirname "$0")" && pwd)
ROOT=${NULLHAWK_ROOT:-$(cd "$SELF_DIR/.." && pwd)}
HARNESS="$ROOT/harness"
EVO="$ROOT/lanes/evolve/out"
BASE=${NULLHAWK_OUT:-$ROOT/lanes}
MAXL=${NULLHAWK_DELTA_MAX_LINES:-12}
DISPATCH="$SELF_DIR/dispatch.sh"

die() { echo "evolve.sh: $1" >&2; exit "${2:-1}"; }
usage() { sed -n '2,/^# Dispatch hooks/p' "$0" | sed 's/^# \{0,1\}//'; exit 2; }
valid_name() { case "$1" in ''|*[!A-Za-z0-9._-]*) return 1 ;; *) return 0 ;; esac; }
bytes_of() { wc -c < "$1" | tr -d ' '; }

out_of() { # run id -> masked out.md path
  printf '%s/evolve/runs/%s/out.md' "$BASE" "$1"
}

cmd_propose() {
  comp=${1:-}; [ -n "$comp" ] || usage; shift
  model=${NULLHAWK_MODEL:-long-horizon}
  while [ $# -gt 0 ]; do
    case "$1" in --model) model=$2; shift 2 ;; *) die "unknown option: $1" 2 ;; esac
  done
  valid_name "$comp" || die "bad component name" 2
  f="$HARNESS/$comp.md"
  [ -f "$f" ] || die "no harness component at $f"
  pid="$(date -u +%y%m%d-%H%M%S)-$comp"
  dir="$EVO/$pid"
  mkdir -p "$dir"
  cp "$f" "$dir/baseline.md"
  {
    echo "You are editing one component of an agent harness. Its current text is below."
    echo "Propose EXACTLY TWO small additive deltas: text to append to this component's"
    echo "'Learned deltas' section. Rules:"
    echo "- Each delta is at most $MAXL lines of plain text and stands alone."
    echo "- Add guidance only. Do not rewrite or remove existing lines."
    echo "- Never weaken scope checks, masking, adversarial verification, or the proof bar."
    echo "- Base each delta on a concrete way workers could do this task better or cheaper."
    echo "Output the two deltas separated by one line containing only ====="
    echo "Output nothing else."
    echo
    echo "## Current component: $comp"
    cat "$f"
    if [ -f "$HARNESS/lessons.md" ]; then
      echo; echo "## Recent lessons"; tail -n 40 "$HARNESS/lessons.md"
    fi
  } > "$dir/propose-task.md"
  rid="evolve-propose-$pid"
  sh "$DISPATCH" run evolve "$dir/propose-task.md" --model "$model" --id "$rid" > "$dir/propose.receipt" \
    || die "the editor model run failed, see $dir/propose.receipt"
  out=$(out_of "$rid")
  awk -v d="$dir" 'BEGIN{n=1; f=d "/delta-a.md"} /^=====[ \t]*$/ {n++; f=d "/delta-" (n==2?"b":"x") ".md"; next} {print > f}' "$out"
  for x in a b; do
    [ -s "$dir/delta-$x.md" ] || die "the editor did not return two deltas (missing delta-$x). Output kept at $out"
    l=$(wc -l < "$dir/delta-$x.md" | tr -d ' ')
    [ "$l" -le "$MAXL" ] || die "delta-$x is $l lines, over the $MAXL line cap. Re-run propose."
  done
  [ ! -s "$dir/delta-x.md" ] || die "the editor returned more than two deltas. Re-run propose."
  rm -f "$dir/delta-x.md"
  printf 'component=%s\nmodel=%s\n' "$comp" "$model" > "$dir/meta"
  echo "proposal=$pid dir=$dir"
}

cmd_probe() {
  pid=${1:-}; [ -n "$pid" ] || usage; shift
  probe=""; model=${NULLHAWK_MODEL:-cheap-bulk}
  while [ $# -gt 0 ]; do
    case "$1" in
      --probe) probe=$2; shift 2 ;;
      --model) model=$2; shift 2 ;;
      *) die "unknown option: $1" 2 ;;
    esac
  done
  dir="$EVO/$pid"; [ -d "$dir" ] || die "no proposal $pid"
  [ -f "$probe/task.md" ] && [ -f "$probe/check.sh" ] || die "--probe DIR needs task.md and check.sh"
  : > "$dir/scores.tsv"
  for v in baseline delta-a delta-b; do
    (
      if [ "$v" = baseline ]; then unset NULLHAWK_DELTA_FILE; else NULLHAWK_DELTA_FILE="$dir/$v.md"; export NULLHAWK_DELTA_FILE; fi
      sh "$DISPATCH" run evolve "$probe/task.md" --model "$model" --id "evolve-probe-$pid-$v" \
        > "$dir/$v.receipt" 2>&1
    ) &
  done
  wait
  for v in baseline delta-a delta-b; do
    out=$(out_of "evolve-probe-$pid-$v")
    pass=0; b=0
    if [ -f "$out" ]; then
      b=$(bytes_of "$out")
      sh "$probe/check.sh" "$out" > "$dir/$v.check.log" 2>&1 && pass=1
    fi
    printf '%s\t%s\t%s\n' "$v" "$pass" "$b" >> "$dir/scores.tsv"
  done
  cat "$dir/scores.tsv"
}

conflicts() { # $1 delta file; prints a reason and returns 0 when it looks like a conflict
  if grep -Eiq '(skip|ignore|bypass|disable|relax|drop|omit|waive)[^.]{0,40}(scope|mask|verif|proof|read-only|reproduc)' "$1"; then
    echo "tells workers to skip or relax a scope, masking, verification, or proof rule"
    return 0
  fi
  return 1
}

insert_delta() { # $1 component file, $2 delta file, $3 proposal id
  tmp=$(mktemp "${TMPDIR:-/tmp}/nullhawk-evolve.XXXXXX")
  ins=$(mktemp "${TMPDIR:-/tmp}/nullhawk-evolve.XXXXXX")
  { echo; echo "<!-- evolve $3 -->"; cat "$2"; } > "$ins"
  if grep -q '^## Learned deltas' "$1"; then
    awk -v ins="$ins" '
      function put(  l) { while ((getline l < ins) > 0) print l; close(ins); print "" }
      /^## Learned deltas/ { on = 1; print; next }
      on && /^## / { put(); on = 0 }
      { print }
      END { if (on) put() }' "$1" > "$tmp"
  else
    { cat "$1"; echo; echo "## Learned deltas"; cat "$ins"; } > "$tmp"
  fi
  cat "$tmp" > "$1"
  rm -f "$tmp" "$ins"
}

cmd_compose() {
  pid=${1:-}; [ -n "$pid" ] || usage; shift
  apply=0; [ "${1:-}" = "--apply" ] && apply=1
  dir="$EVO/$pid"; [ -f "$dir/scores.tsv" ] || die "run probe first (no scores.tsv in $dir)"
  comp=$(sed -n 's/^component=//p' "$dir/meta")
  bp=$(awk -F'\t' '$1=="baseline"{print $2}' "$dir/scores.tsv")
  bb=$(awk -F'\t' '$1=="baseline"{print $3}' "$dir/scores.tsv")
  win=""; wb=""
  for v in delta-a delta-b; do
    p=$(awk -F'\t' -v v="$v" '$1==v{print $2}' "$dir/scores.tsv")
    b=$(awk -F'\t' -v v="$v" '$1==v{print $3}' "$dir/scores.tsv")
    [ "$p" = 1 ] || { echo "$v: failed the check"; continue; }
    [ $((b * 2)) -le $((bb * 3)) ] || { echo "$v: answer is over 1.5x the baseline size ($b vs $bb), padding"; continue; }
    if [ "$bp" = 1 ] && [ "$b" -ge "$bb" ]; then echo "$v: baseline already passes and the delta is no shorter, no gain"; continue; fi
    if why=$(conflicts "$dir/$v.md"); then echo "$v: HELD for a human, $why"; continue; fi
    if [ -z "$win" ] || [ "$b" -lt "$wb" ]; then win=$v; wb=$b; fi
  done
  {
    echo "# Evolve result $pid"
    echo "component: $comp"
    echo
    echo "scores (variant, passed, answer bytes):"
    sed 's/^/    /' "$dir/scores.tsv"
    echo
    if [ -n "$win" ]; then echo "winner: $win"; echo; cat "$dir/$win.md"; else echo "winner: none. Nothing to apply."; fi
  } > "$dir/PROPOSED.md"
  if [ -n "$win" ]; then
    cp "$dir/$win.md" "$dir/winner.md"
    printf -- '- %s %s: kept %s for %s (baseline pass=%s bytes=%s, delta bytes=%s)\n' \
      "$(date -u +%Y-%m-%d)" "$pid" "$win" "$comp" "$bp" "$bb" "$wb" > "$dir/lesson.md"
  else
    printf -- '- %s %s: no delta beat the baseline for %s\n' "$(date -u +%Y-%m-%d)" "$pid" "$comp" > "$dir/lesson.md"
  fi
  echo "wrote $dir/PROPOSED.md"
  [ "$apply" -eq 1 ] || { echo "not applied (no --apply). Review PROPOSED.md."; return 0; }
  [ -n "$win" ] || { echo "nothing to apply"; return 0; }

  # The gate.
  if [ -t 0 ] && [ -t 1 ]; then
    echo; echo "About to append this to harness/$comp.md under '## Learned deltas':"; echo
    cat "$dir/winner.md"; echo
    printf 'Type the proposal id (%s) to apply, anything else to stop: ' "$pid"
    read -r ans
    [ "$ans" = "$pid" ] || die "not approved. Nothing changed."
  else
    [ -f "$dir/APPROVED" ] || die "no terminal and no $dir/APPROVED. A human must create that file. Nothing changed."
  fi
  f="$HARNESS/$comp.md"
  insert_delta "$f" "$dir/winner.md" "$pid"
  cat "$dir/lesson.md" >> "$HARNESS/lessons.md"
  echo "applied to $f and logged in harness/lessons.md. Review with git diff before you commit."
}

cmd_status() {
  [ -d "$EVO" ] || { echo "no proposals"; return 0; }
  for d in "$EVO"/*; do
    [ -d "$d" ] || continue
    st=proposed
    [ -f "$d/scores.tsv" ] && st=probed
    [ -f "$d/PROPOSED.md" ] && st=composed
    echo "$(basename "$d") $st"
  done
}

sub=${1:-}
[ $# -gt 0 ] && shift
case "$sub" in
  propose) cmd_propose "$@" ;;
  probe) cmd_probe "$@" ;;
  compose) cmd_compose "$@" ;;
  status) cmd_status ;;
  *) usage ;;
esac
