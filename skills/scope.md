# scope

Record and enforce the authorized target set and the mode. This runs before any other skill.
Nothing in the pack touches a target until the scope file exists and the target is in it.

## Input

- The authorization source: a bounty program's scope page, a signed statement of work, a list
  of your own hosts, or a CTF address.
- The mode: `bounty`, `offensive`, `own`, or `ctf`.

## Output

- A machine-readable scope file (`templates/scope.example.yml` filled in) that lane scripts read
  and honor.

## Steps

1. **Pick the mode.** It sets the live-testing ceiling and the report channel. Bounty is
   third-party and read-only by default. Offensive is an authorized engagement with full
   exploitation inside the rules. Own and CTF allow full exploitation because the target is
   yours or deliberately vulnerable.

2. **List the in-scope assets exactly as the authorization states them.** Copy hosts, domains,
   IP ranges, repos, packages, or app identifiers verbatim. Do not expand a wildcard beyond what
   the program wrote. Record the out-of-scope list too, because an exclusion is as load-bearing
   as an inclusion.

3. **Set the allowed actions.** One of: read-only, authenticated-read (with the program's
   shipped credential, bounded), or full-exploitation. This is the ceiling the lanes enforce.

4. **Set the window.** The start and end time the authorization covers. A probe outside the
   window is out of scope even against an in-scope host.

5. **Reference the credentials, do not inline them.** Point at the credential location in the
   VM. The real value lives only in the sandbox, never in the scope file committed to disk.

6. **Validate the file.** Run `scripts/scope.py` to load it and confirm it parses and every
   required field is set.

## Enforcement

- Every lane script calls `scripts/scope.py` with a target before touching it, and refuses a
  target the file does not cover for the current mode.
- Production you do not own is read-only by default. The full read-only rule and the hard stops
  are in `SCOPE-AND-AUTHORIZATION.md`; this skill records the file they enforce against.
- A single asset can appear in-scope for one mode and out for another. The check is always
  target plus mode, never target alone.

## Definition of done

A scope file exists, parses, names the mode, the in-scope and out-of-scope sets, the allowed
actions, and the window, and `scripts/scope.py` answers "is `<target>` in scope for this mode"
correctly for a known in-scope and a known out-of-scope target.

## Common failures

- **Scope dated to the program, not the estate.** A new paid program on a decade-old hardened
  estate is not soft. Rank candidates by client-artifact availability times reachable surface,
  not by how new or how low-resolved the program is.
- **An asset you cannot obtain or reach.** If you cannot get the client artifact, or every API
  is account-gated with no way to create an account, the target cannot be hunted. Record that as
  a scoping outcome and move on; it is not a failure to push through.
