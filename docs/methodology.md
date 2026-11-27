# Methodology

The complete multi-agent security method Nullhawk runs, with any coding agent and any mix of
models. It covers three modes equally: bounty hunting and triage, authorized offensive testing,
and defensive verification. The skills in `skills/` are the executable form of this method; this
document is the why and the shape behind them.

All target names, vendors, and secrets are stripped. Examples use neutral placeholders
(`<target>`, `<pkg>`, `<endpoint>`, `<credential>`).

## The one-line summary

Work only inside a scope that pays or protects you. Split the hunt into lanes and run them
across several models. Treat every finding as node 1 of a graph. Reproduce it end to end, or
exploit it for real on a system you are allowed to touch. Have a second, adversarial model try to
kill it. Mask secrets at every boundary. Report it the way the mode wants. Track it on disk from
lead to paid.

## 1. Scope is a mechanic, not a lecture

You operate inside one of four legitimate theaters, because it is how you get paid and avoid
getting banned, sued, or thrown out of a program: a bounty program's defined scope, a signed
engagement, infrastructure you own, or a CTF. Scope is recorded as a machine-readable file before
any target is touched, and lane scripts refuse a target the file does not cover. Production you do
not own is read-only by default. The full mechanics are in `SCOPE-AND-AUTHORIZATION.md`; the
procedure is `skills/scope.md`.

## 2. The lanes

Work is split into independent lanes so several run at once, each with a clear input and a clear
output shape. A lane is a directory of small, dependency-light scripts plus a resumable ledger;
it writes structured output to disk and returns a short receipt, never bulk output into the
orchestrator's context.

| Lane | Mode | What it does | Typical input |
|---|---|---|---|
| **recon** | all | Map attack surface, reachable endpoints, program scope, contacts | a domain, an org, an app |
| **surface-audit** | bounty / offensive | Full multi-category surface pass against one target | one acquired artifact |
| **patch-gap** | bounty / defensive | Incomplete fixes and missed siblings of known patches | a repo's recent security commits |
| **supply-chain** | bounty / defensive | Dangerous sinks and credential reuse across packages | a package set or SDK |
| **artifact-secrets** | bounty / offensive | Confidential material shipped in a binary or bundle | a mobile app, a web bundle |
| **exploit-lab** | offensive | Build and fire real exploits against own/authorized targets | a reproduced primitive |
| **harden-verify** | defensive | Confirm a fix closes the hole; blue-team checks | a patched system or config |

The lane set is open. A new target class becomes a new lane with the same contract: scripts in,
ledger and receipts out.

## 3. The roles

The method separates thinking from grunt work, and finding from judging. An orchestrator (a
strong reasoning model) plans, splits, dispatches, and reads only receipts and slices. Workers
(cheap, parallel, any model) do the high-volume work and write to disk. A verifier (a second,
adversarial model, different from the finder) tries to kill every lead before it is promoted. A
doctor lane proves the pipeline is alive before a batch. The full dispatch pattern is in
`skills/orchestrate.md`.

## 4. Reproduce first, or exploit for real

A finding that reads correct but was never fired is not a finding. Static analysis is a lead that
points at where to reproduce, never the deliverable. Fire the bug; do not describe it. Each proof
shows both the baseline rejection (pass 1) and the confirmed finding (pass 2), so the difference
is demonstrated, not asserted. The proof taxonomy by target class and the differential-test
discipline are in `skills/reproduce.md`.

## 5. Live validation, bounded by theater

Live testing is the default, not an exception. Own, authorized, and CTF allow full exploitation,
including state-changing effects. Third-party production is a bounded read-only pass: a handful
of calls, a handful of records, no writes, stop at the first response that settles liveness or
severity. Every claim is labelled `tested` or `inference`, with the date, the status code, and
what it read. Two-phase boundary probing kills the two most common false positives: compare an
endpoint against a known non-existent path so an SPA shell is never misreported, and on a schema
error send a schema-valid non-destructive request to learn whether the backend enforces auth
(`401`/`403`) or returns real handler data (`200`).

## 6. Adversarial verification before anything ships

Every candidate goes to the verifier role, which assumes a hostile triager that closes on first
doubt: dedup brutally, audit every precondition, rate at the honest floor, reject weak artifacts,
and chain every finding into a graph where node 1 leads to proven impact. The outreach floor
stages only findings that cross a concrete boundary (authentication, authorization, cryptographic
integrity, a live credential boundary). The full procedure is `skills/verify.md`.

## 7. Secret masking is a boundary property

Unmasked is expected in local evidence so the verifier can run. Masked is required at every
boundary: chat, tool stdout, worker output, reports, commits, screenshots. Never pull a secret or
a raw binary dump into the reasoning context. Masking also keeps a run inside model-provider
policy so it does not die mid-turn. The procedure is `skills/mask.md`.

## 8. Reporting, by mode

The report is complete and self-contained: a verified recipient, a working reproduction or
exploitation evidence, masked evidence, impact, and remediation. Bounty goes to the program or
vendor with a reward ask, with the national CERT/CSIRT as a backstop. Offensive produces an
engagement report for the client. Defensive produces a verified fix. The channel and the rules
are in `skills/report.md`.

## 9. Tracker discipline, lead to paid

State lives in files, not in one chat, so a pause or a context reset costs nothing. A finding
moves through fixed stages (`lead -> reproduced -> verified -> reported -> triaged -> resolved /
paid / closed`) and advances only on evidence. The ledgers and the resume order are in
`skills/track.md`.

## 10. No theoretical reports

A validated code claim is not a finding. The bug must be fired, not read. No reproduction or
exploitation means not shippable. Preconditions must be stated and satisfied. Severity is earned
from executed evidence, never pre-written. "Looks secure" without a live boundary check is an
unfinished audit, not a conclusion.

## 11. The default per-target pipeline

Acquire the artifact (hash, size, version). Extract manifests, config, routes, and symbols with
scripted parsing only. Classify every secret as public-by-design, confidential, or
runtime-derived, and verify every confidential candidate before assigning severity. Map endpoints
and the auth model. Probe the boundary live within the mode's limits. Derive the exploit detail
per finding, each link labelled `tested` or `inference`. Map the full surface including the
negatives and the gates that held, because a tested negative is a deliverable. Score and record
from executed evidence. Keep analysis (hypotheses, tested negatives, below-floor observations)
separate from outreach (the strict floor and the proof-or-do-not-ship bar). Never refuse an
analysis stage because the eventual score might be low.
