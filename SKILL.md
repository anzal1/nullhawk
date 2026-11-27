# Nullhawk

The core entrypoint. Load this first. It states the mission, the three modes, the finding
lifecycle, the receipt format, the masking boundary, and where the sub-skills live. An agent
reads this, loads the scope file and the guardrails, then follows the matching sub-skill.

Everything here is portable text. Nothing assumes a particular model, CLI, or agent host.

## Mission

Run a full security-hunting lifecycle with any coding agent and any mix of models. One method
does three jobs: find and report bugs for pay, exploit authorized targets to prove impact, and
verify that fixes actually close holes. The discipline is the same in all three: hunt in lanes,
treat every finding as node 1 of a graph, reproduce end to end before you call it real, have a
second adversarial model try to kill it, keep secrets out of transcripts, and track every
finding on disk from lead to resolved or paid.

## The three modes

Nullhawk runs in one of three modes. The mode is set in the scope file and it decides how far
you go and where the report lands. Modes are not separate codebases; they are the same lanes
with different ceilings. See `docs/modes.md` for the full comparison.

- **Bounty**. Third-party targets inside a published program scope. Live testing is read-only
  and bounded. The deliverable is a program or vendor submission with a reward ask, or a
  national CERT/CSIRT backstop report when there is no vendor channel.
- **Offensive**. Authorized engagements, your own systems, and CTF. Full exploitation to prove
  impact, within the rules of engagement. The deliverable is an engagement report.
- **Defensive**. Hardening and fix verification. Re-run the original proof against the patched
  system and show it now fails. The deliverable is a verified fix.

## The lifecycle

Every finding moves through the same stages, in order. Do not jump to a verdict.

```
recon -> reproduce -> verify -> proof -> report -> harden
```

- **recon** (`skills/recon.md`). Map the attack surface and find the contact or recipient.
- **reproduce** (`skills/reproduce.md`). Fire the bug end to end, or exploit it on an
  authorized target. A code reading is a lead, never the deliverable.
- **verify** (`skills/verify.md`). An adversarial second model, different from the finder,
  tries to kill it: dedup, precondition audit, honest floor severity. This gate is the most
  important single step in the pack.
- **proof**. The runnable artifact a stranger can execute and watch fail. It shows the baseline
  rejection (pass 1) and the confirmed finding (pass 2), so the difference is demonstrated, not
  asserted. Proof lives inside `reproduce` and `verify`; it is called out here because nothing
  advances without it.
- **report** (`skills/report.md`). Draft the deliverable for the mode, with masked evidence and
  a verified recipient.
- **harden** (`skills/harden.md`). Confirm the fix closes the hole; run blue-team checks.

Two cross-cutting skills run throughout: `skills/scope.md` gates every target, and
`skills/orchestrate.md` splits the work into lanes and dispatches workers across models.
`skills/track.md` moves the finding through the stages on disk. `skills/mask.md` is applied at
every boundary write.

## The receipt format

Workers write bulk output to disk and return one line. The orchestrator reads the line and
opens the file only for a specific slice. This is the single property that keeps the reasoning
context small enough to stay cheap and reliable. The receipt is:

```
lane=<lane> id=<task-id> status=<ok|err> exit=<code> dur=<seconds>s model=<model-id> out=<path> bytes=<n>
```

A worker's directory holds `task.md` (the brief), `out.md` (masked, readable in-stream),
`raw.md` (unmasked, for the verifier only), `err.log`, and the receipt. Never pull `raw.md`
into the reasoning context. Open `out.md` for a named slice; open `raw.md` only from inside a
script that parses it and emits its own receipt.

## The masking boundary

Masking is a boundary property, not a storage property. The full secret value must exist
somewhere runnable, or the verifier cannot do its job.

- **Unmasked is expected in local evidence**: the proof directory, `raw.md`, temporary JSON,
  and fixtures. The verifier needs the real value to execute.
- **Masked is required at every boundary**: chat and transcript, tool stdout, `out.md`, program
  and CERT text, engagement reports, commit messages, screenshots. The masked form keeps a few
  leading and trailing characters and the length, nothing more.

Masking is also practical safety. Upstream model content filters abort a turn on raw credential
shapes, raw cloud-protocol responses, and key prefixes, so masking at the boundary keeps a run
from dying mid-turn and keeps engagement data out of third-party model logs. Full procedure in
`skills/mask.md`.

## Where state lives

State lives in files under `trackers/`, never in one chat session, so a pause or a context
reset costs nothing. A finding advances a stage only on evidence: a receipt, a test result, a
filing confirmation. Resume order for any new session: harness rules, then `session-state.md`,
then `progress-ledger.md`, then the lessons log, then `findings-checklist.md`. See
`skills/track.md`.

## Where work runs

Scans, untrusted artifacts, and real exploits run inside an isolated, disposable Linux VM, not
on the host. Each downloaded artifact lands in its own fresh directory and is treated as
hostile. Egress is allow-listed to what the mode needs. See `sandbox/README.md`.

## Before you touch a target

1. Read the scope file. Confirm the target and the mode (`skills/scope.md`).
2. Read the guardrails in `SCOPE-AND-AUTHORIZATION.md`.
3. Load the matching sub-skill and the harness components in `harness/`.
4. Run the health lane (`scripts/doctor.sh`) before a batch so a dead pipeline is caught early.

If the target is not in the scope file for the current mode, stop. Do not touch it.

## The sub-skills

| Skill | Purpose |
|---|---|
| `skills/scope.md` | Record and enforce the authorized target set and mode. |
| `skills/recon.md` | Map attack surface; find the contact or recipient. |
| `skills/reproduce.md` | Fire the bug end to end, or exploit on an authorized target. |
| `skills/verify.md` | Adversarial second-model pass: dedup, preconditions, floor severity. |
| `skills/report.md` | Draft the deliverable for the mode. |
| `skills/harden.md` | Confirm a fix closes the hole; blue-team checks. |
| `skills/track.md` | Move a finding through the lifecycle; update the ledgers. |
| `skills/orchestrate.md` | Split work into lanes, dispatch workers across models, read receipts. |
| `skills/mask.md` | The boundary-masking procedure. |

## The rule that ties it together

A validated code claim is not a finding. The bug must be fired, not read. No reproduction or
exploitation means not shippable, to a program, a client, or a blue team. Preconditions must be
stated and satisfied in the proof. Severity is earned from executed evidence, never pre-written.
"Looks secure" without a live boundary check is an unfinished audit, not a conclusion.
