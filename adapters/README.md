# Adapters

An adapter is the thin glue between Nullhawk and one agent host. The method lives in
`SKILL.md`, `skills/`, and `scripts/`. An adapter only maps four abstract operations onto the
host. **No method logic lives in an adapter.** If a behavior belongs in more than one adapter,
it belongs in the core.

| Adapter | Host | Workers are |
|---|---|---|
| `claude-code/` | Claude Code | sub-agents, or `claude -p` through the runner |
| `openai-codex/` | Codex CLI | `codex exec` runs, one thread per ongoing job |
| `opencode/` | OpenCode | `opencode run` against a chosen model |
| `mcp-generic/` | any agent that can run a shell command and read a file | plain CLI invocations |

`mcp-generic` is the proof the pack is agent-agnostic. If it works there, it works anywhere.

## Browser-driven workers

A model has no API key, or its API refuses authorized work its own web UI will still do. You
can still use it as a worker: drive its chat UI, paste the task in, and paste the answer back as
the worker's `out.md` plus a receipt. The runner contract does not care whether the answer came
from a CLI or a web session, so a browser-driven model slots in anywhere a tiered worker does
(recon, analysis, a second-opinion verify pass). This is the practical answer to a frontier
model's safety classifier blocking a legitimate scoped task on the API while the same provider's
consumer UI answers it: route that lane to a model that will do the work. Keep scope, masking,
and the receipt layout exactly as any other worker. Point `NULLHAWK_RUNNER` at a small override
script that relays to the UI (operated by a human, or by an agent with browser control) and
returns the reply on stdout.

## The four operations

### 1. load-skill

Make a skill's text available to the agent.

- Input: a skill name (`SKILL.md` or `skills/<name>.md`).
- Effect: the agent has the file's text in context, or can open it on demand.
- Guarantee: the text is delivered unchanged. Adapters may wrap it (frontmatter, a plugin
  manifest) but never edit the procedure.

### 2. spawn-worker

Run a sub-task on a named model and return a receipt.

- Input: lane, task text or file, model (a registry name or tier role).
- Core implementation: `sh scripts/dispatch.sh run|spawn|fan LANE TASK --model M`.
- Output: one receipt line on stdout and a run directory on disk:
  `lane=<lane> id=<id> status=<ok|err> exit=<code> dur=<s>s model=<model> out=<path> bytes=<n>`
- Guarantees the core gives you, so the adapter does not have to: the scope gate (`--target`),
  masking of the readable copy, an unmasked `raw.md` kept only for the verifier, and
  sandbox execution when `NULLHAWK_EXEC_PREFIX` is set.
- A host with native sub-agents may use them instead, but must still write `task.md`,
  `out.md` (masked), and a receipt in the same layout.

### 3. spawn-reviewer

Run the adversarial pass on a different model from the finder.

- Input: a finding id, the proof path, a model.
- Core implementation: `NULLHAWK_FINDER_MODEL=<finder> sh scripts/dispatch.sh run verify TASK --model <other>`.
  The dispatcher refuses a verify run on the finder's model.
- Output: a receipt, and a verdict file (ship, hold, or drop, with reasons) in the run's
  `out.md`.
- The reviewer reads `raw.md` only from inside a script that parses it and emits its own
  receipt, never into a reasoning context.

### 4. read-slice

Open a named slice of a worker's on-disk output.

- Input: a run id and a slice (last N lines, a heading, a line range).
- Core implementation: `sh scripts/dispatch.sh tail ID [out|err] -n N`, or open
  `lanes/<lane>/runs/<id>/out.md` with the host's file reader and a line range.
- Guarantee: only masked files are exposed. `raw.md` is never a valid target.

## What every adapter must hold to

1. Read `scope.yml` before touching a target (`python3 -I scripts/scope.py is TARGET --action A`).
2. Pass boundary text through `scripts/mask.py`.
3. Keep orchestrator context small: workers return receipts, the orchestrator reads slices.
4. Move findings with `scripts/track.py`, never by hand-editing trackers.
5. Run worker commands in the sandbox when the mode needs it.

## Writing a new adapter

1. Create `adapters/<host>/README.md` that maps the four operations to the host's real
   commands. Keep it small and concrete.
2. If the host's CLI needs a particular call shape, add an `invoke.<host>` line per model in
   `registry/models.example.yml`. That is usually all the code an adapter needs.
3. If the host cannot be driven through `scripts/runner.sh`, ship an override script that
   keeps the runner contract (`runner.sh MODEL [PROMPT_FILE|-]`, answer on stdout, non-zero on
   failure) and point `NULLHAWK_RUNNER` at it.
4. Run `sh scripts/doctor.sh` under `NULLHAWK_ADAPTER=<host>`. A passing worker ping is the
   conformance test.
