# track

Move a finding through the lifecycle and keep the ledgers honest. State lives on disk, not in one
chat session, so a pause or a context reset costs nothing. A finding advances a stage only on
evidence, never on a "should work".

## The stages

A finding moves through fixed stages, and the stage is written down:

```
lead -> reproduced -> verified -> reported -> triaged -> resolved / paid / closed
```

- **lead**: recon or a lane surfaced a candidate.
- **reproduced**: `verify-proof.sh` fires end to end (`skills/reproduce.md`).
- **verified**: the adversarial pass returned a ship verdict (`skills/verify.md`).
- **reported**: the deliverable was sent to a verified recipient (`skills/report.md`).
- **triaged**: the program, client, or maintainer acknowledged it.
- **resolved / paid / closed**: the fix landed, the reward arrived, or the case was closed with a
  reason.

## The ledgers

A small set of durable files under `trackers/`:

- **`findings-checklist.md`**: every finding and its current stage.
- **`progress-ledger.md`**: the source of truth for what was reported where, to which recipient,
  on which date, through which channel, with the current status.
- **`payouts.md`**: which programs pay, amounts expected and received, and the engagement's open
  items.
- **`session-state.md`**: what the last run did and what the next run should pick up.

Use `scripts/track.py` to advance a stage and keep the files consistent. It is file-locked, so
parallel workers do not corrupt a ledger.

## Rules that keep the ledgers honest

- **Check the ledgers before investigating anything**, so nothing is re-worked or re-filed.
  This is also the first dedup pass in `skills/verify.md`.
- **A finding advances a stage only on evidence**: a receipt, a test result, a filing
  confirmation. Never on a prediction.
- **Record failures with their exact cause**: a provider block, a timeout, a rate limit, each
  named. Silence is not an acceptable outcome of a run.
- **Confirm an action happened before trusting the tool result.** A UI click timeout is not proof
  a send failed; verify via the Sent folder before retrying. Re-check which account or session a
  browser pane is bound to after any restart.

## The resume order

Any new session rejoins in this order, so a context reset costs nothing:

1. The harness rules (`harness/`).
2. `session-state.md`.
3. `progress-ledger.md`.
4. The lessons log.
5. `findings-checklist.md`.

## Definition of done

The ledgers reflect the finding's true stage, every advance is backed by evidence, every failure
is recorded with its named cause, and a new session can resume from the files alone with no
context from the chat.
