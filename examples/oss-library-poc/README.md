# Example: open-source library proof

A bounty-shaped walkthrough that finds a real issue in an open-source library and ships a
self-contained runnable proof. The target is a public open-source package, so the work is a code
contribution and a coordinated disclosure, not a test against anyone's production. The walkthrough
will show: scoping an open-source library with no bounty program (the ask is implicit credit or a
CVE via a security advisory), running the supply-chain lane to trace a dangerous sink from the
exported public API to its effect, verifying the threat model so the proof uses only stock APIs
and pure wire input with no attacker-defined gadgets, building a self-contained test that invokes
only the exported API and that a maintainer can run and watch fail (baseline reject, then confirmed
finding), running the adversarial verify pass to dedup against the project's own issues and
advisories, and drafting the disclosure through a security advisory. It is the example that
demonstrates the library proof taxonomy and the "report what it does, not that it is present"
discipline, with every value masked at the boundary.
