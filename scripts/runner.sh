#!/bin/sh
# runner.sh: the model-invocation shim. The one file an adapter overrides.
#
# Contract (this is all dispatch.sh relies on):
#   runner.sh MODEL [PROMPT_FILE|-]
#     MODEL        a registry model id or a tier role (orchestrator, long-horizon, code,
#                  cheap-bulk), or the built-in id "mock"
#     PROMPT_FILE  path to the prompt, or "-" (default) to read it from stdin
#   stdout   the model's answer as plain text, nothing else
#   stderr   diagnostics
#   exit     0 on success, non-zero on any failure (including an empty answer)
#
#   runner.sh --list    print the registry as TSV: id, tiers, auth_env, command for the
#                       active adapter. An empty tiers or auth_env prints as "-".
#                       doctor.sh uses this.
#
# How the default resolves a model, in order:
#   1. MODEL is "mock": print a canned answer (offline smoke tests, CI).
#   2. $NULLHAWK_RUNNER_CMD is set: use it as the command template.
#   3. Look MODEL up in registry/models.yml (or $NULLHAWK_REGISTRY). A tier role picks the
#      first model carrying that tag. The command is the model's invoke.<adapter> entry,
#      where <adapter> is $NULLHAWK_ADAPTER (default: mcp-generic).
#
# A command template is run with `sh -c`, prompt on stdin, and these placeholders filled in:
#   {model}        the resolved model id, restricted to [A-Za-z0-9._:/-]
#   {prompt_file}  path to a 0600 temp copy of the prompt, removed on exit
# Examples:
#   claude -p --model {model}
#   codex exec --model {model} -
#   opencode run --model {model} "$(cat {prompt_file})"
#   ollama run {model}
#
# TO OVERRIDE: either set NULLHAWK_RUNNER_CMD, add an invoke.<adapter> line in your
# registry, or point dispatch.sh at your own script with NULLHAWK_RUNNER=/path/to/runner.
# A custom runner keeps this contract and holds no method logic: no prompts, no routing,
# no scope checks. Those live in the core. This file only turns (model, prompt) into text.
#
# Nothing here jailbreaks or alters a model. It runs the command you configured.
# Secrets: runner.sh reads credentials from the environment your CLI already uses. It never
# prints them and never writes them to disk.

set -eu

SELF_DIR=$(cd "$(dirname "$0")" && pwd)
ROOT=${NULLHAWK_ROOT:-$(cd "$SELF_DIR/.." && pwd)}
REGISTRY=${NULLHAWK_REGISTRY:-$ROOT/registry/models.yml}
ADAPTER=${NULLHAWK_ADAPTER:-mcp-generic}

# Registry reader. Reads the layout in registry/models.example.yml: models at indent 2,
# fields at indent 4, invoke entries at indent 6, full-line comments only.
#   mode=list    -> id TAB tiers TAB auth_env TAB command
#   mode=resolve -> id TAB command   (want = id or tier role)
registry_awk() {
  awk -v mode="$1" -v want="${2:-}" -v adapter="$ADAPTER" '
    function trim(s) { sub(/^[ \t]+/, "", s); sub(/[ \t\r]+$/, "", s); return s }
    function unq(s,   c) {
      s = trim(s); c = substr(s, 1, 1)
      if ((c == "\"" || c == sprintf("%c", 39)) && length(s) > 1 && substr(s, length(s), 1) == c)
        s = substr(s, 2, length(s) - 2)
      return s
    }
    function norm(s) { gsub(/[\[\] \t]/, "", s); return s }
    /^[ \t]*#/ || /^[ \t]*$/ { next }
    {
      line = $0; sub(/\r$/, "", line)
      match(line, /[^ ]/); ind = RSTART - 1
      text = trim(line)
      if (ind == 0) { inm = (text == "models:"); next }
      if (!inm) next
      if (ind == 2 && text ~ /:$/) { cur = unq(substr(text, 1, length(text) - 1)); ids[++n] = cur; sect = ""; next }
      c = index(text, ":"); key = trim(substr(text, 1, c - 1)); val = trim(substr(text, c + 1))
      if (ind == 4) {
        sect = ""
        if (key == "tier") tier[cur] = norm(val)
        else if (key == "id") mid[cur] = unq(val)
        else if (key == "auth_env") auth[cur] = norm(val)
        else if (key == "invoke") sect = "invoke"
      } else if (ind == 6 && sect == "invoke") {
        inv[cur, key] = unq(val)
      }
    }
    END {
      if (mode == "list") {
        for (i = 1; i <= n; i++) {
          m = ids[i]
          printf "%s\t%s\t%s\t%s\n", (mid[m] != "" ? mid[m] : m), (tier[m] != "" ? tier[m] : "-"), (auth[m] != "" ? auth[m] : "-"), inv[m, adapter]
        }
        exit 0
      }
      found = ""
      for (i = 1; i <= n && found == ""; i++) if (ids[i] == want || mid[ids[i]] == want) found = ids[i]
      for (i = 1; i <= n && found == ""; i++)
        if (index("," tier[ids[i]] ",", "," want ",") > 0) found = ids[i]
      if (found == "") exit 3
      printf "%s\t%s\n", (mid[found] != "" ? mid[found] : found), inv[found, adapter]
    }' "$REGISTRY"
}

if [ "${1:-}" = "--list" ]; then
  [ -f "$REGISTRY" ] || { echo "runner.sh: no registry at $REGISTRY" >&2; exit 2; }
  registry_awk list
  exit 0
fi

MODEL=${1:-}
PROMPT=${2:--}
[ -n "$MODEL" ] || { echo "usage: runner.sh MODEL [PROMPT_FILE|-]" >&2; exit 2; }

TMP=$(mktemp "${TMPDIR:-/tmp}/nullhawk-prompt.XXXXXX")
trap 'rm -f "$TMP"' EXIT INT TERM
chmod 600 "$TMP"
if [ "$PROMPT" = "-" ]; then cat > "$TMP"; else cat "$PROMPT" > "$TMP"; fi
[ -s "$TMP" ] || { echo "runner.sh: empty prompt" >&2; exit 2; }

# 1. Built-in mock: no model, no network. Echoes any ping token so doctor can pass offline.
if [ "$MODEL" = "mock" ]; then
  tok=$(grep -o 'NH-PING-[A-Za-z0-9-]*' "$TMP" | tail -n 1 || true)
  echo "mock answer. ${tok:-no token in prompt}"
  exit 0
fi

# 2 and 3. Pick the command template.
if [ -n "${NULLHAWK_RUNNER_CMD:-}" ]; then
  MID=$MODEL
  TMPL=$NULLHAWK_RUNNER_CMD
else
  [ -f "$REGISTRY" ] || {
    echo "runner.sh: no model registry at $REGISTRY." >&2
    echo "  cp registry/models.example.yml registry/models.yml and edit it," >&2
    echo "  or set NULLHAWK_RUNNER_CMD='your-cli --model {model}'." >&2
    exit 2
  }
  res=$(registry_awk resolve "$MODEL") || {
    echo "runner.sh: no model or tier named '$MODEL' in $REGISTRY" >&2
    exit 3
  }
  MID=$(printf '%s' "$res" | cut -f1)
  TMPL=$(printf '%s' "$res" | cut -f2-)
  [ -n "$TMPL" ] || {
    echo "runner.sh: '$MODEL' has no invoke.$ADAPTER entry in $REGISTRY" >&2
    exit 3
  }
fi

case "$MID" in
  *[!A-Za-z0-9._:/-]*) echo "runner.sh: model id has unsafe characters" >&2; exit 2 ;;
esac

CMD=$(printf '%s' "$TMPL" | sed -e "s|{model}|$MID|g" -e "s|{prompt_file}|$TMP|g")
OUT=$(mktemp "${TMPDIR:-/tmp}/nullhawk-answer.XXXXXX")
trap 'rm -f "$TMP" "$OUT"' EXIT INT TERM
rc=0
sh -c "$CMD" < "$TMP" > "$OUT" || rc=$?
if [ "$rc" -ne 0 ]; then
  echo "runner.sh: command for '$MID' exited $rc" >&2
  exit "$rc"
fi
[ -s "$OUT" ] || { echo "runner.sh: '$MID' returned an empty answer" >&2; exit 4; }
cat "$OUT"
