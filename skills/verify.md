# verify

The adversarial second pass. Before any candidate is promoted to "real", a second model,
different from the one that found it, tries to kill it. This gate is the single most important
step in the pack. A finder's own "it works" is never trusted without it.

The verifier runs on a different model than the finder, deliberately. A second model catches
what the first one anchored on. The dispatcher enforces that the review pass uses a different
model id than the one that produced the finding (`skills/orchestrate.md`,
`harness/worker-routing.md`).

## Input

- A candidate finding with its proof (`skills/reproduce.md`): the `verify-proof.sh`, the raw
  evidence in `raw.md`, the claimed impact, and the preconditions.

## Output

- A verdict: **ship**, **hold**, or **drop**, with the reasons for each and the honest floor
  severity.

## The verifier's stance

Assume a hostile triager or a sharp blue-team lead that closes on first doubt. Your job is to
find the reason this is not a finding, not to confirm it. If you cannot find that reason after a
real effort, it ships.

## Steps

1. **Distrust the finder's artifacts.** Treat `proofs/` and `verify-proof.sh` as untrusted.
   Unzip any artifact into its own fresh empty directory, pass paths as arguments, and do not run
   interpreters from inside it. Re-run the proof yourself against the raw artifact; do not take
   the finder's "it passed" on faith.

2. **Run the cheapest falsifying check first.** The command that could kill it usually beats the
   impressive proof. Cross-app hash: is this exact key material in another vendor's app? Then it
   is a library fixture, not a leak. Cert-subject check: a `CN=<host>` test fixture ships in
   thousands of apps. Sibling-path check: the same fields sent in plaintext elsewhere demote a
   "crypto control" to obfuscation.

3. **Dedup brutally.** Check the local tracker first, then the target's issues, pull requests,
   inline `TODO`/`FIXME` notes, published advisories, and disclosed program reports. Popular
   targets are picked over; assume someone got there first and prove they did not.

4. **Audit every precondition.** Non-default config, required privilege, needed interaction.
   State each and confirm the proof satisfies it. A finding that only fires under a
   configuration nobody runs is scored at that reality, not at the ceiling.

5. **Attribute the evidence to the right layer.** Confirm the proof did not accept a `400` as
   "auth enforced" or a `2xx` as "confirmed" from a static error envelope or an SPA shell.
   Confirm the differential test carried an invalid control. If it did not, the claim is
   undecidable and goes back to reproduce.

6. **Reject weak artifacts.** Expired pre-signed URLs, public certificates with no private key,
   placeholder or test-vector data, unreachable internal hosts, standard-Base64 "readable"
   cookies, known test vectors used as keys, sandbox or dev endpoints, client-side IDs, and spec
   documents alone are not findings. Require live, non-expired, repeatable impact.

7. **Chain the finding into a graph.** A leaked config, an internal hostname, a bucket name, a
   signing key, or an unauthenticated endpoint is node 1. Enumerate the outgoing edges (cloud
   storage, token issuers, cross-service trust) and either prove node 1 leads to node 2 leads to
   real impact, or score it at what node 1 alone proves. One proven chain beats a pile of
   single-node maybes.

8. **Rate at the honest floor, never the ceiling.** Score the realistic severity given every
   precondition. Do not claim impact the evidence does not prove. Severity is earned from
   executed evidence, never pre-written.

## The outreach floor

Stage for outreach only findings that cross a concrete boundary: authentication, authorization
(object- or function-level), cryptographic signature or token integrity, or a live credential
boundary. Drop defense-in-depth notes and self-inflicted issues at this stage. Below the floor,
hold the finding; do not delete the work. Keep analysis and outreach separate: analysis is where
hypotheses, tested negatives, and below-floor observations live; the strict floor belongs to
outreach, not to analysis.

## Definition of done

A verdict of ship, hold, or drop exists with written reasons, the honest floor severity is set
from executed evidence, the cheapest falsifying check has been run, dedup is done against the
tracker and the target's own channels, and every precondition is stated and confirmed satisfied.

## Why a constraint that blocks evidence is wrong

A constraint that blocks evidence raises false-report risk; it does not lower harm. Constrain
what data leaves and what state changes, never whether a claim can be tested. Over-masking and
"strictly static only" defaults produce weaker reports, where a real live finding is downgraded
to prose and the severity is filled in from the prose. Verify by executing, then mask the
output at the boundary.
