# Modes

Nullhawk runs one method in three modes. The mode is set in the scope file and it decides three
things: how far live testing goes, where the report lands, and what "done" looks like. The lanes,
the roles, the verify gate, and the masking boundary are identical across all three. Only the
ceiling and the channel change.

## At a glance

| | Bounty | Offensive | Defensive |
|---|---|---|---|
| **Theater** | A program's published scope | A signed engagement, own infra, or CTF | A system you are hardening |
| **Live-testing ceiling** | Read-only, bounded | Full exploitation within the rules | Full, against the patched system you control |
| **Goal** | Confirm and report a bug for pay | Prove impact for a client | Prove a fix closes the hole |
| **Deliverable** | Program/vendor submission with a reward ask, CERT backstop | Engagement report | Verified fix |
| **Report channel** | `templates/program-report.md`, `templates/cert-report.md` | `templates/engagement-report.md` | `templates/fix-verification.md` |
| **Primary skill at the end** | `skills/report.md` | `skills/report.md` | `skills/harden.md` |

## Bounty

Third-party targets inside a published program scope. The estate is not yours, so the live-testing
ceiling is read-only by default: unauthenticated requests to public endpoints, and a bounded
authenticated pass with the program's own shipped credential (a handful of calls, a handful of
records, no writes, stop at the first response that settles liveness or severity). The deliverable
is a submission to the program or vendor with a direct reward ask tied to severity, or a national
CERT/CSIRT backstop when there is no vendor channel. One line that never bends: help is given
freely and is not contingent on payment. The outreach floor is strict here: stage only findings
that cross a concrete boundary.

## Offensive

Authorized engagements, your own systems, and CTF. The authorization (a statement of work, or the
fact that the target is yours or deliberately vulnerable) permits full exploitation, including
state-changing effects, within the rules of engagement. The goal is to prove impact, not theory:
the shell, the forged signature accepted, the cross-tenant record returned, captured as evidence.
The deliverable is the engagement report, written for the client, with evidence masked in the
document and raw proof retained per the statement of work.

## Defensive

The mirror of the offensive pack. The same finders run, then the patch-and-re-scan loop turns the
output into a hardening result. The deliverable is a verified fix: re-run the original proof
against the patched system and show it now fails, confirm no regression and no symptom-only patch,
and record the hardening change. A fix that still lets any sibling of the proof fire has not
closed the root cause. The procedure is `skills/harden.md`.

## What does not change between modes

- **The lanes.** Recon, surface-audit, patch-gap, supply-chain, artifact-secrets, exploit-lab,
  and harden-verify are the same code; the mode just sets which are in play and how far they go.
- **The verify gate.** Every candidate goes through the adversarial second-model pass regardless
  of mode. A hostile triager, a sharp blue-team lead, and a demanding client all close on first
  doubt.
- **The masking boundary.** Secrets are masked at every boundary in every mode. Engagement data
  and program data both stay out of third-party model logs.
- **Reproduce first.** No theoretical reports, no theoretical fixes. The bug is fired, the fix is
  proven against the patched system.
- **The tracker discipline.** Lead to paid, or lead to resolved, on disk, advancing only on
  evidence.

## Switching modes on one target

A target can carry more than one mode over its life: hunted under bounty, then hardened under
defensive once the fix lands. The scope file is re-declared for the new mode, and the verify gate
and the ledgers carry the history, so the hardening pass can re-run the exact proof that confirmed
the original finding.
