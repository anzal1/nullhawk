# Contributing

Nullhawk is a portable skill pack plus a small orchestration engine. Most contributions are one
of three shapes: a new lane, a new adapter, or a new model. Each has a contract. Two contracts
cut across all of them: the receipt and the mask. Hold those and your code drops in cleanly.

## Ground rules

- **The core names no model and no CLI.** Model choice and host choice are configuration, not
  code. If your change hardcodes a vendor, it belongs in an adapter or the model registry, not
  in `skills/`, `scripts/` (except `runner.sh`), or `lanes/`.
- **The method is text.** A skill is a Markdown procedure plus a few dependency-light scripts.
  Write it so a cheaper worker model can execute from the text alone: inputs, steps, a
  definition of done, and the scripts it calls.
- **Dependency-light.** Core scripts target a POSIX shell plus a standard-library scripting
  runtime, so they run with no install step inside a minimal VM image. Heavy tools are
  feature-detected and optional, never a hard requirement of the core.
- **Everything runs in the sandbox.** Code that touches a target, an artifact, or a model
  endpoint assumes it runs inside the disposable VM. Do not assume host tools or host paths.
- **Prose rules.** Plain words, no em dashes, no filler. User-facing text and commit messages
  are linted; stock AI phrasing fails the check.
- **Examples target only CTF, own infrastructure, or open-source libraries.** Never commit a
  walkthrough, fixture, or test that points at anyone's production. Never commit a real secret,
  even masked; use neutral placeholders (`<target>`, `<pkg>`, `<endpoint>`, `<credential>`).

## The receipt contract

Every worker and every lane script returns one line and writes bulk output to disk. The
orchestrator reads the line and opens the file only for a named slice.

```
lane=<lane> id=<task-id> status=<ok|err> exit=<code> dur=<seconds>s model=<model-id> out=<path> bytes=<n>
```

The worker's directory holds `task.md`, `out.md` (masked), `raw.md` (unmasked), `err.log`, and
the receipt. If your code prints bulk output into the stream instead of a file, it breaks the
context economy the whole harness depends on, and it will be rejected in review.

## The masking contract

Masking is applied at every boundary write: chat, tool stdout, `out.md`, reports, commit
messages, screenshots. The full value lives only in local evidence (`raw.md`, the proof
directory, fixtures). Call `scripts/mask.py` at the boundary; never reimplement masking inline.
If you add a new boundary (a new report channel, a new worker output path), route it through the
masker and add a note to `skills/mask.md`.

## Adding a lane

A lane is a directory under `lanes/` with small, dependency-light scripts plus a resumable
ledger. The contract: scripts in, ledger and receipts out.

1. Create `lanes/<name>/` with a `README.md` that states what the lane does, its inputs, and its
   receipt output (one paragraph, same shape as the existing lane READMEs).
2. Write the lane scripts so they call `scripts/scope.py` before touching a target, write full
   output to disk, mask the readable copy, and print a receipt.
3. Keep an append-only ledger so a paused run resumes without lost work.
4. State which modes the lane applies to (`bounty`, `offensive`, `defensive`, or `all`).
5. Add the lane to the table in `docs/methodology.md` and to `docs/oss-landscape.md` if it
   drives a mature OSS tool.

A new target class becomes a new lane with this same contract. Do not reimplement a solved layer
(recon, scanning, secret detection) inside a lane; drive the mature OSS tool as a worker and
spend the lane's code on the glue. See `docs/oss-landscape.md`.

## Adding an adapter

An adapter is thin per-agent glue under `adapters/<host>/`. It holds no method logic. It maps
four abstract operations onto the host:

1. `load-skill`: make a skill's text available to the agent.
2. `spawn-worker`: run a sub-task on a named model and return a receipt.
3. `spawn-reviewer`: run the adversarial pass on a different model.
4. `read-slice`: open a named slice of a worker's on-disk output.

The one file an adapter overrides is `scripts/runner.sh`: it takes a model id and a prompt and
executes one worker turn. Everything above it is runner-agnostic. If a behavior would belong in
more than one adapter, it belongs in the core, not the adapter. Add an `adapters/<host>/README.md`
that shows how the four ops map to the host and how a user points the adapter at their agent.

## Adding a model

Models are named roles resolved through the registry, never hardcoded vendors.

1. Add the model to `registry/models.example.yml` with its tier tag (`orchestrator`,
   `worker-cheap`, `worker-mid`, `reviewer-deep`) and the per-adapter command to invoke it.
2. Make sure the dispatcher can resolve `--model <role-or-id>` to it through the registry.
3. Do not change `worker-routing.md` defaults to force your model; routing stays by tier and
   cost. If your model is better for a tier, say so with evidence in the pull request.

The reviewer is always a different model from the finder. A model registered only as
`reviewer-deep` must never be the default worker, and the dispatcher enforces that the review
pass uses a different model id than the one that produced the finding.

## The evolve loop

The harness text in `harness/` is editable and tuned by `scripts/evolve.sh`. If you change a
`harness/` file by hand, keep the change additive and leave the `## Learned deltas` section in
`harness/system-prompt.md` for the loop to manage. A lesson that contradicts a numbered rule is
reported, not applied. See `docs/architecture.md`, section on the evolve loop.

## Pull request checklist

- The change names no model or CLI outside an adapter or the registry.
- New worker or lane output goes to disk and returns a receipt.
- Every new boundary write is masked.
- No real target, secret, or production fixture is committed.
- Prose passes the lint: plain words, no em dashes.
- `CHANGELOG.md` has an entry under `## Unreleased`.
