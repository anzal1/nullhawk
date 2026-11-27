# Progress ledger

Source of truth for what moved, when, and who it went to. Append-only: `scripts/track.py` adds
a row for every finding move. Never edit or delete past rows. A correction is a new row.

Rows for `reported` carry the recipient and channel, so "what did I report where, to whom, and
when" is one search away. Evidence is a path or id, never a raw secret.

| Time (UTC) | Finding | Move | Recipient | Channel | Evidence | Note |
|---|---|---|---|---|---|---|
