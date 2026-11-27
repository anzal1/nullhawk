# Memory

What persists between sessions, and the order a new session reloads it. State lives in files, not
in one chat, so a pause or a context reset costs nothing. This component tells a resuming agent
where to look and in what order.

## What persists

- **The scope file** (`templates/scope.example.yml`, filled in): the mode, the in-scope and
  out-of-scope sets, the allowed actions, the window. Nothing runs without it.
- **The ledgers** (`trackers/`): the findings checklist, the progress ledger, the payouts
  tracker, and the session-state handoff. The source of truth for what was found, reported, and
  paid. See `skills/track.md`.
- **The lessons log**: one append-only entry per task, superseded but never deleted. Observed (a
  real measurement) to Change (what was edited) to Lesson (the transferable rule). Corrections
  are dated additions, so the reasoning behind every rule stays auditable.
- **The persistent threat model** per target: the project's security goals and design, derived
  once and reused for every later step instead of re-deriving it per run.
- **The learned deltas** in `harness/system-prompt.md`: proven improvements the dispatcher
  prepends to every worker.
- **Local evidence**: `proofs/`, `raw.md`, fixtures. Unmasked, so a verifier can re-run. Deleted
  for third-party raw user data after a case closes.

## The resume order

A new session rejoins in this exact order, so it costs no context from the chat:

1. The harness rules (`harness/`): system prompt, scope rules, this file, tool guidance, worker
   routing.
2. `trackers/session-state.md`: what the last run did and what to pick up.
3. `trackers/progress-ledger.md`: what was reported where, to whom, when, with status.
4. The lessons log: the transferable rules proven so far.
5. `trackers/findings-checklist.md`: every finding and its stage.

## Rules

- **Check memory before investigating anything.** Dedup against the ledgers first, so nothing is
  re-worked or re-filed.
- **A summary is a projection, not a copy.** When you checkpoint, emit a small structured
  checkpoint (directives, outcomes, tool names, state pointers), masked, that points at files
  rather than pasting them. A lossy summary that re-dumps verbatim transcript re-poisons the next
  session and blows the token budget.
- **Advance a stage only on evidence.** Memory records what happened, never what should happen.
- **Keep raw volume out of the checkpoint.** Point at the file; do not paste it.
