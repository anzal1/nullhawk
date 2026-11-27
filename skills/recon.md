# recon

Map the attack surface and find the contact or recipient. Recon produces leads and a surface
map on disk; it does not produce findings. Every candidate it surfaces is node 1 of a graph, to
be reproduced and verified later, never the end.

## Input

- An in-scope target: a domain, an org, an app, a repo, or a package set (confirmed by
  `skills/scope.md`).

## Output

- A surface map on disk: reachable endpoints, assets, the auth model, and the program scope.
- A contact list on disk: the security contact or the engagement recipient, with its source.

## Steps

1. **Confirm scope first.** Pass the target through `scripts/scope.py`. If it is not in scope
   for the mode, stop.

2. **Acquire the artifact where there is one.** A mobile app, a web bundle, a firmware image, a
   repo. Record its hash, size, and version. The artifact lands in its own fresh directory in
   the sandbox and is treated as hostile; scripts live elsewhere and take its path as an
   argument.

3. **Map the surface in lanes, not in the reasoning context.** Drive mature OSS tools as workers
   (subdomain and asset discovery, liveness and fingerprinting, crawling and endpoint discovery;
   see `docs/oss-landscape.md`). Each worker writes bulk output to disk and returns a receipt.
   The orchestrator reads receipts and opens a slice only when it needs a specific endpoint.

4. **Extract the client model with scripted parsing only.** Base URLs, the route table, the gate
   layer, the token scheme, the identity provider. Get the real request schema out of the client
   bundle before any replay; a guessed field yields a schema error and burns the probe.

5. **Classify every secret you find** as public-by-design, confidential, or runtime-derived.
   Do not promote a key to a finding here. The suppression triage (cross-app hash, cert subject,
   namespace ownership) runs in `skills/verify.md` before any key hit is allowed into a report.

6. **Find the contact.** Check the `security.txt` well-known path, the site security and contact
   pages, the app-store developer contact, and a live mail domain. For an engagement, the
   recipient is named in the statement of work. For open-source with no program, the channel is
   a security advisory. Fan this out: parallel workers can check disclosure mailboxes for a whole
   batch at once.

## Context economy

Push all grep, dump, and decompile volume to workers and to disk. The cheapest token is the one
that never enters the context. A 400k-token surface makes every turn expensive and fragile;
keep the reasoning session reading receipts and slices.

## Definition of done

A surface map and a contact list exist on disk, every entry carries its source, and the
orchestrator has read only receipts and named slices, not bulk output.

## Common failures

- **A silent cap read as a clean result.** When a sweep reports "0 across N," confirm N is the
  real population, not a pagination cap or a `[:MAX]` slice in the source. The least-recently-
  touched slice is often the highest-value one a "recently updated" sample drops.
- **A dead artifact class read as clean targets.** When a purpose-built detector returns zero
  across two batches, suspect the artifact was deprecated out of the ecosystem, not that the
  targets are clean. Date the provider contract before adding more targets.
- **An SPA fallback shell misread as a real API hit.** Compare content-type, length, and hash
  against a known non-existent path before calling an endpoint real.
