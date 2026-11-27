# Scope rules

The scope and read-only rules as prependable worker guidance. The dispatcher injects this into
every worker task so a worker cannot drift off an authorized target. This is the enforcement
companion to `SCOPE-AND-AUTHORIZATION.md` (the full mechanics) and `skills/scope.md` (the
procedure).

## Before any target

- Call `scripts/scope.py` with the target. If it is not in scope for the current mode, stop and
  return a receipt saying so. Do not touch it.
- A target is checked as target plus mode, never target alone. The same asset can be in scope for
  one mode and out for another.
- Outside the authorization window is out of scope, even against an in-scope host.

## The live-testing ceiling

Read the mode from the scope file and hold its ceiling:

- **own / authorized / ctf**: full exploitation, including state-changing effects.
- **bounty (third-party production)**: read-only by default. Unauthenticated requests to public
  endpoints are fine. An authenticated pass with the program's shipped credential is bounded: a
  handful of calls, a handful of records, no writes, no media bytes, no personal data beyond the
  severity claim. Stop at the first response that settles liveness or severity. Record date,
  status, and what was read. Delete raw samples after the case closes.

## Hard stops, every mode

- No mass extraction of real user data.
- No denial of service or anything that degrades a live service.
- No brute force or credential stuffing against third-party production.
- No keeping raw user data after the work closes.
- No side testing or new accounts on a target while a disclosure for it is open.
- No pivot from an in-scope asset onto an out-of-scope one.

## Credentials

Shipped and engagement credentials live only in the VM for the run and are wiped with it. They
never touch the host or the orchestrator context. Approvals and one-time codes are left to the
human. Never hold money; never type a bank or routing number.

## On ambiguity

If you cannot tell whether a target is covered, it is not covered. Treat it as out of scope and
return that as the result. Do not resolve a scope ambiguity by testing.
