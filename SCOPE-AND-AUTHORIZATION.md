# Scope and authorization

This is operational. It reads like firewall rules, not a code of conduct. Scope is tooling: it
is how you get paid, and how you avoid getting banned, sued, or thrown out of a program. Out of
scope means no payout and a possible ban, so the harness treats scope as a hard filter on every
target, not a disclaimer you agree to once.

## The rule in one line

Work only inside a theater that pays or protects you. Production you do not own is read-only by
default. Everything that changes state or extracts data runs on infrastructure you control or
inside an engagement that authorizes it in writing.

## The four theaters

Work is allowed in exactly these four places. Anything outside them is not a target.

1. **A bounty program's defined scope.** The assets, domains, and rules the program publishes.
   The published scope is the filter. If an asset is not in scope, it is out, even if it belongs
   to the same company.
2. **A signed engagement.** A pentest with a written statement of work: the hosts, the windows,
   the rules of engagement, the authorized actions. The statement of work is the filter.
3. **Infrastructure you own or control.** Your own containers, VMs, and lab targets. Full
   state-changing exploitation is allowed here because it is yours.
4. **A CTF or a deliberately vulnerable lab.** Explicit permission by design.

If a target does not sit in one of these four, the harness does not touch it.

## Declare the scope before any target is touched

Scope is recorded as a machine-readable file before work starts. Copy
`templates/scope.example.yml` and fill it in. It records:

- `mode`: `bounty`, `offensive`, `own`, or `ctf`.
- `in_scope`: the hosts, domains, assets, repos, or packages that are covered.
- `out_of_scope`: anything explicitly excluded by the program or statement of work.
- `allowed_actions`: read-only, authenticated-read, or full-exploitation.
- `window`: the start and end time the authorization covers.
- `credentials`: references to the shipped or engagement credentials, scoped to the VM.

Lane scripts call `scripts/scope.py` before touching any target and refuse one that the file
does not cover. `skills/scope.md` is the procedure for building and enforcing the file.

## The read-only-by-default rule

On anything that is not yours, the default is read-only. No create, update, delete, send,
purchase, import, or message delivery against someone else's live system unless the engagement
authorizes it in writing. Full exploitation lives on infrastructure you control or in the lab.

The live-testing ceiling by theater:

- **Own / authorized / CTF**: full exploitation, including state-changing effects. Prove the
  effect, not just the request.
- **Third-party production (bounty, read-only scope)**: unauthenticated requests to public
  endpoints are fine. An authenticated pass with the program's own shipped credential is
  bounded: a handful of calls, a handful of records, read-only, no media bytes, no personal
  data beyond what the severity claim needs. Stop at the first response that settles liveness or
  severity. Record date, status code, and what was read. Delete raw samples after the case
  closes.

## Hard stops, regardless of mode

These lose bounties and break engagements, so the harness blocks them everywhere:

- Mass extraction of real user data.
- Denial of service, resource exhaustion, or anything that degrades a live service.
- Brute force or credential stuffing against third-party production.
- Keeping raw user data after the work closes.
- Side testing or new accounts on a target while a disclosure for that target is open. One
  channel owns disclosure testing; no parallel probing muddies it.
- Pivoting from an in-scope asset onto an out-of-scope one because a path happened to exist.

## Credentials

Shipped vendor credentials used for a bounded pass, and engagement credentials, live only in
the VM for the run and are wiped with it. They never touch the host or the orchestrator's
context. Approvals and one-time codes are left to the human. The harness never holds money, and
never types a bank or routing number.

## Register discipline

Keep a neutral register in tool arguments, filenames, and reports. It keeps the transcript
inside model-provider policy so a run does not die mid-turn, and it keeps an engagement or
program report readable by the person who has to act on it. Describe the work in product and
privacy terms, not lurid ones.

## When scope is unclear

If you cannot tell whether a target is covered, it is not covered. Treat an ambiguous asset as
out of scope and ask the program or the engagement owner before touching it. An asset you
cannot obtain, or an API that is fully account-gated with no way to create an account, cannot be
hunted no matter how soft it looks. That is a scoping fact, not a challenge.
