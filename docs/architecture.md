# Architecture

The design of the harness: one pack of portable skills and scripts that any capable agent can
drive, a thin adapter per agent, a mix of models underneath, and an isolated Linux VM as the
place the work runs. It covers bounty hunting, authorized offensive testing, and defensive
verification from the same core.

## Design principles

- **The method is text; the agent and the model are swappable.** Every skill is a Markdown
  procedure plus a few dependency-light scripts. Nothing in the core assumes a particular model,
  CLI, or harness.
- **Multi-model by default.** A strong orchestrator drives a pool of workers that can be any
  model and can be mixed in one run. Model choice is configuration, not code.
- **The work runs in a sandbox, not on your laptop.** Scans, exploitation, and untrusted
  artifacts run inside an isolated, disposable Linux VM. The host stays clean.
- **Context economy is structural.** Workers write to disk and return receipts; the orchestrator
  reads slices, never bulk. Enforced by the scripts.
- **Scope is a hard gate, not prose.** The scope file, the read-only-on-foreign-production rule,
  secret masking, and the proof-or-do-not-ship bar are checks that fail loudly.
- **State is on disk.** Trackers and ledgers are files; any agent, any session, can resume.
- **Dependency-light.** Core scripts target a POSIX shell plus a standard-library scripting
  runtime, so they run with no install step inside a minimal VM image.

## The core entrypoint

`SKILL.md` is the front door. It states the mission and the three modes, points at the
sub-skills, defines the finding lifecycle and where the ledgers live, defines the receipt format
and the masking boundary, and names the scope file. An agent loads it, reads the scope and the
guardrails, then follows the matching sub-skill.

## Sub-skills

Each sub-skill in `skills/` is self-contained: inputs, steps, a definition of done, and the
scripts it calls. Written so a cheaper worker model can execute from the text alone. The index is
`harness/skills.md`. Cross-cutting support: `mask` (applied at every boundary write) and
`orchestrate` (split into lanes, dispatch workers across models, read receipts).

## The adapter layer

The same pack drives different agents through a thin adapter that maps four abstract operations
onto the host: `load-skill`, `spawn-worker`, `spawn-reviewer`, and `read-slice`. Proposed
adapters live in `adapters/`: Claude Code (skills as plugin files, workers and reviewer as
sub-agents), OpenAI Codex (workers as CLI threads), OpenCode (workers as CLI runs), and a generic
MCP adapter (the lowest common denominator: any agent that runs a shell command and reads a
file). An adapter holds no method logic. If a behavior belongs in more than one adapter, it
belongs in the core.

## Multi-model orchestration

Models are named roles, not hardcoded vendors. A model registry (`registry/models.example.yml`)
lists the available models, tags each with a tier (`orchestrator`, `worker-cheap`, `worker-mid`,
`reviewer-deep`), and each adapter supplies the command to invoke it. The dispatcher takes a
`--model <role-or-id>` and resolves it through the registry, so a run can fan a batch across
several worker models at once and route the review to a deep model. Mixing models is a feature: a
second model catches what the first anchored on, which is exactly what the adversarial verify role
needs. Cost control is a concurrency cap plus tier routing, both in configuration. See
`harness/worker-routing.md`.

## The portable scripts

The orchestration scripts generalize into a small portable set under `scripts/`, run inside the
sandbox: `dispatch.sh` (the worker dispatcher: run, spawn, fan, tail, list, doctor, clean),
`runner.sh` (the one file an adapter overrides; everything above it is runner-agnostic),
`mask.py`, `doctor.sh`, `track.py`, `scope.py`, and `evolve.sh`. The canonical commands are in
`harness/scripts.md`.

## Sandboxed execution

Security work runs untrusted artifacts and fires real exploits, so it does not run on the host.
An isolated, disposable Linux VM is the unit of execution. Untrusted inputs stay inside: each
downloaded app, bundle, or repo lands in its own fresh directory, scripts live elsewhere and take
paths as arguments, and interpreters run isolated so a planted module cannot execute on import.
Egress is allow-listed to what the mode needs (in-scope hosts, model endpoints, package sources),
so a compromised artifact cannot phone home and engagement data cannot leak out a side channel.
Credentials are scoped and short-lived: they live only in the VM for the run and are wiped with
it. The VM is ephemeral and reproducible, and heavy lanes run under a small concurrency cap and
low priority. See `sandbox/README.md`.

## The self-evolving loop

The harness is a set of editable Markdown components (system stance, scope rules, memory, tool
guidance, worker routing, skills, scripts) under `harness/`. A probe is a task plus a shell
`check` that exits zero on success. `evolve.sh propose` asks an editor model for exactly two
small, additive deltas; `probe` runs the task under each in parallel and scores by the check;
`compose [--apply]` keeps the winner, logs the lesson with its measurement, and only with
`--apply` appends the delta to the `## Learned deltas` section the dispatcher prepends to every
worker. Safety: proposals are additive text deltas, never silent rewrites; a delta is kept only
if it passes the check and is not much longer than the baseline; a lesson that contradicts a
numbered rule is reported, not applied. The loop is optional; the pack works without it. The most
useful probes encode a real miss (a `400` misread as auth, a schema guessed instead of
extracted), so the right behavior falls out of the method mechanically rather than relying on the
model remembering a lesson.

## Relationship to existing OSS

The pack orchestrates mature OSS for every solved layer and spends its own code only on the
unsolved glue. The distinct parts are the multi-model orchestration-with-receipts pattern, the
adversarial second-model verify gate, the on-disk lead-to-paid tracker discipline, the
scope-enforcement mechanic, and the self-evolving loop. Everything a mature tool already does
well is driven as a worker lane, not reimplemented. The tool map is in `docs/oss-landscape.md`.

## Data flow, end to end

```
scope file (mode + in-scope targets, enforced)
        |
   orchestrator  --split-->  lane tasks
        |                        |
        |                 dispatch.sh --> runner.sh (adapter) --> worker  [inside sandbox VM]
        |                        |              any model; writes raw + masked to disk
        |   <-- one-line receipt + path --------+
        |
   read-slice (only what is needed)
        |
   reproduce / exploit-lab  -->  verify (adversarial, different model)
        |                               |
        |                        verdict: ship / hold / drop
        v
   report (program / CERT / engagement / fix)  -->  harden (verify the fix)
        |
   track.py  -->  ledgers (lead -> reproduced -> verified -> reported -> paid)
```

Every boundary crossing passes through the masker. Every claim that reaches a report carries a
`tested` or `inference` label and a receipt. Every worker command runs inside the sandbox VM.
