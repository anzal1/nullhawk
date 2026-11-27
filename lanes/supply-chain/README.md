# supply-chain lane

Scans for dangerous sinks and credential reuse across a package set or SDK. It applies in bounty
and defensive modes. **Inputs**: a package set, an SDK, or a dependency graph. It drives secret
and source-map scanners as workers (trufflehog, wrapped as a CLI because of its copyleft license;
see `docs/oss-landscape.md`), traces dangerous sinks from entry point to effect, and checks for
credential reuse across packages, where the same key material in more than one package demotes a
"leak" to a shared fixture and is caught by the cross-app hash check before anything is reported.
It verifies the threat model before building a proof: a sink crash reachable only through an entry
point the project's own security policy excludes, or one that needs attacker-defined gadgets, is
not a finding. **Receipt output**: a list on disk of reachable dangerous sinks and reused
credentials, each traced to its consumer and classified by impact, each labelled `tested` or
`inference`, promoted to the reproduce lane with one-line receipts.
