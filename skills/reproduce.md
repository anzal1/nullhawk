# reproduce

Fire the bug end to end, or exploit it for real on an authorized target. This is the hardest-won
rule in the pack: a finding that reads correct but was never fired is not a finding. Static
analysis is a lead that points at where to reproduce, never the deliverable.

## Input

- A lead from recon or a lane: an endpoint, a sink, an extracted artifact, a suspected primitive.

## Output

- A `verify-proof.sh` style script (skeleton in `templates/verify-proof.sh`) that shows the
  baseline rejection (pass 1) and the confirmed finding (pass 2), runnable by a stranger.
- The captured wrong outcome: the request/response pair, the shell, the overwritten token, the
  forged signature accepted, the cross-tenant record returned, the exit state.

## Steps

1. **Stand up the real target where you can.** For a self-hosted app or container, run a live
   local instance in the sandbox. For an authorized engagement, exploit it live within the rules
   of engagement. Capture the real wrong outcome, not a description of it.

2. **For logic and source bugs, ship a self-contained runnable proof.** A test, a script, or a
   built binary with steps that a third party can run and watch fail. A mocked test that stubs
   out the very check under test does not count. For an open-source library, the proof invokes
   only the exported public API, with stock input and no attacker-defined classes, callbacks, or
   gadgets in a language with no sandbox.

3. **Show both passes.** Pass 1 is the baseline rejection: the control that should fail does
   fail. Pass 2 is the confirmed finding: the exploit succeeds. The difference is demonstrated,
   not asserted. Put both in the one script.

4. **Run a deliberately invalid control in every differential test.** Send a bogus `client_id`,
   tenant, or key alongside the real one. If the surface cannot tell them apart, the result is
   undecidable: report "I could not distinguish accepted from rejected," never "the server
   ignores X." A pre-auth endpoint makes no decisions, so "no differential" there proves nothing.

5. **Attribute every status to the layer that produced it before interpreting it.** Validator
   (`400` plus a field list) to auth gate (`401`/`403`) to handler (`2xx` plus a dynamic effect)
   to edge or proxy. A `400` schema error is an oracle, never proof that auth is present or
   absent. A `2xx` is "handler executed" only when the body is dynamic route output, not a
   static error envelope or an SPA fallback.

6. **Stay inside the live-testing ceiling for the mode.** Full exploitation on own, authorized,
   and CTF. On third-party production, a bounded read-only pass: a handful of calls, a handful of
   records, no writes, stop at the first response that settles liveness or severity. Record date,
   status, and what was read. Delete raw samples after the case closes.

## Proof taxonomy by target class

1. Self-hosted app or container: end-to-end reproduction against a live local instance.
2. Open-source library or SDK: a self-contained test invoking only the exported API.
3. Secret in a shipped binary: offline validation (file hash, exact byte offset, a crypto or
   signature math check, the decompiled call site) plus passive zero-auth checks.
4. Secret in a public web bundle: a read-only fetch reporting status, date, byte offset, and the
   masked value.
5. Running web app or plugin: a real running server, or a real handler wired to in-memory fakes.
   Mocking the authorization check itself is disallowed as a primary proof.

## Definition of done

A `verify-proof.sh` exists, runs against the raw artifact or the live target, exits zero only
when the finding is confirmed, and shows the baseline reject before the confirmed finding. Every
link in the claim is labelled `tested` or `inference`, and each `inference` names the exact
replay that would falsify it.

## Common failures

- **A static hit written up with line numbers and no running proof.** It reads as an admission
  the bug was never fired and gets closed as not-applicable.
- **The threat model unverified.** A real sanitizer crash is still rejected if the entry point
  is excluded by the project's own security policy, or if the proof needs attacker-defined
  gadgets. Verify the threat model before building the proof.
- **Presence reported instead of effect.** Trace the extracted artifact to its sink and classify
  impact (transport gate versus request-signing versus client-signed identity assertion versus
  decrypt). Presence without a traced consumer is a zero.
- **Proof fired against a copy, not the shipped entry point.** A script that imports a pasted
  copy of the code proves the sink runs, not that an attacker can reach it the way the target
  actually exposes it. Drive the finding through the real documented interface (the CLI, the
  route, the public API call) as well, so the proof demonstrates reachability, not just the sink.
