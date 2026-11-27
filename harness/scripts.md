# Scripts index

The canonical commands: services, checks, and receipts. The scripts live in `scripts/` and are
maintained by the scripts worker; this component is the reference the orchestrator and workers
call against. Every script targets a POSIX shell plus a standard-library scripting runtime, so it
runs with no install step inside a minimal VM image, and it runs inside the sandbox.

## The dispatcher

`scripts/dispatch.sh` is the worker dispatcher. It takes a `lane`, a `task`, and a `--model`,
writes the task, runs it through a pluggable runner, keeps an unmasked raw copy, masks the
readable copy, and prints a one-line receipt.

| Command | What it does |
|---|---|
| `dispatch.sh run <lane> <task> --model <role>` | Run one worker task, print a receipt |
| `dispatch.sh spawn <lane> <task> --model <role>` | Run a worker in the background |
| `dispatch.sh fan <lane> <tasks> --model <role>` | Bounded-concurrency batch |
| `dispatch.sh tail <id>` | Follow a running worker's output |
| `dispatch.sh list` | List workers and their receipts |
| `dispatch.sh doctor` | Health check (delegates to `doctor.sh`) |
| `dispatch.sh clean` | Remove finished worker directories |

## The runner

`scripts/runner.sh` is the one file an adapter overrides. It takes a model id and a prompt and
executes one worker turn. Everything above it is runner-agnostic. An adapter maps its host's
worker-spawn onto this file; nothing else in the core names a CLI.

## The checks and ledgers

| Script | What it does |
|---|---|
| `scripts/scope.py` | Load the scope file; answer "is `<target>` in scope for this mode". Called before any target. |
| `scripts/mask.py` | The boundary masker. Pure function, standard library only. Called at every boundary write. |
| `scripts/doctor.sh` | The health lane: runners reachable and authenticated, output root writable, sandbox VM up, a live worker returns a known token. Run before a batch. |
| `scripts/track.py` | The ledger tool: advance a finding's stage, keep the trackers consistent. Standard library, file-locked. |
| `scripts/evolve.sh` | The self-improvement loop: `propose`, `probe`, `compose [--apply]` over the harness text. |

## The receipt format

Every worker and lane script returns one line:

```
lane=<lane> id=<task-id> status=<ok|err> exit=<code> dur=<seconds>s model=<model-id> out=<path> bytes=<n>
```

The orchestrator reads the line and opens the output file only for a named slice.

## Script rules

- POSIX shell plus a standard-library scripting runtime; no third-party install in the core.
- No network calls in the core except what a worker explicitly does.
- Every long-running script keeps a resumable, append-only ledger and a time-to-live disk cache.
- Every boundary write goes through `mask.py`; every target touch goes through `scope.py`.
