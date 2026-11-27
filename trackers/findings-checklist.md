# Findings checklist

One row per finding, with its current stage. Advance rows with `scripts/track.py`, not by hand,
so this file, `progress-ledger.md`, and `payouts.md` stay consistent.

Stages, in order: `lead` -> `reproduced` -> `verified` -> `proven` -> `reported` -> `paid`.
A finding can also end as `dropped` (with a reason in Notes).

| Stage | Means | Advances on |
|---|---|---|
| lead | a suspicion or code reading | a reproduction attempt |
| reproduced | the bug fired end to end | a receipt or test output |
| verified | an adversarial second model could not kill it | the verify verdict (ship) |
| proven | a stranger can run `verify-proof.sh` and see baseline reject, proof confirm | the script output |
| reported | sent to the recipient, in the ledger | a filing id or sent confirmation |
| paid | payout settled, or closed with no payout | the payout record |

Add a finding: `python3 -I scripts/track.py add --title "..." --target "..." --mode bounty`
Move it:       `python3 -I scripts/track.py advance NH-0001 --evidence "<receipt path or result>"`

| ID | Title | Target | Mode | Severity | Stage | Updated | Evidence | Notes |
|---|---|---|---|---|---|---|---|---|
