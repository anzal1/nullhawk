# report

Draft the deliverable for the mode. The report is complete and self-contained: a verified
recipient, a working reproduction or exploitation evidence, masked evidence, impact, and
remediation. The channel depends on the mode. Nothing outward-facing goes out without an
explicit human yes.

## Input

- A finding with a ship verdict from `skills/verify.md`, its proof, and its floor severity.
- The mode and the recipient from `skills/scope.md` and `skills/recon.md`.

## Output

- A complete, masked deliverable, filled from the matching template in `templates/`.

## Pick the channel by mode

### Bounty

- Find the real security contact first: the `security.txt` well-known path, the site security
  and contact pages, the app-store developer contact, a live mail domain.
- Submit to the program or vendor using `templates/program-report.md`, and include a direct
  reward ask tied to severity.
- One line that never bends: help is given freely and is not contingent on payment. Never imply
  you withhold detail, delay, or go public unless paid.
- Use the national CERT/CSIRT as a backstop when there is no vendor channel
  (`templates/cert-report.md`), and do not ask a CERT for a bounty.
- For open-source with no program, the ask is implicit credit or a CVE via a security advisory.
- When a program uses a portal with required fields, fill every field inline, not only an
  attachment. An engineer who has never seen the issue must be able to reproduce it from the
  submission alone.

### Offensive

- The deliverable is the engagement report (`templates/engagement-report.md`): findings,
  reproduction, severity, business impact, and remediation, written for the client.
- Evidence is masked in the document; raw proof is retained per the statement of work.

### Defensive

- The deliverable is a verified fix (`templates/fix-verification.md`). This hands off to
  `skills/harden.md`: re-run the original proof against the patched system and show it now
  fails.

## Rules for every deliverable

- **Mask at the boundary.** Every secret in the document is masked (`skills/mask.md`): a few
  leading and trailing characters and the length, nothing more. The raw value stays in local
  evidence only.
- **Label every claim `tested` or `inference`.** A live claim carries the date, the status code,
  and what it read. Silently downgrading an in-scope verification to static, or inflating a
  static indicator into a live claim, both produce a defective deliverable.
- **One clear impact statement.** What the finding does, not that it is present. A reproduction a
  stranger can run. Neutral, plain register throughout, which keeps the transcript inside model
  policy and keeps the deliverable readable by the person who has to act on it.
- **State the preconditions.** Every non-default config, privilege, or interaction the proof
  needed is included, so the reader is not surprised.

## Definition of done

A complete deliverable exists for the mode, every secret is masked, every claim is labelled and
dated, the recipient is verified with its source, and a human has given an explicit yes before
anything is sent.

## Then track it

Advance the finding to `reported` in the ledgers with the recipient, the date, and the channel
(`skills/track.md`). Record the exact failure cause if a send is blocked (a provider block, a
timeout, a rate limit). Silence is not an acceptable outcome of a run.
