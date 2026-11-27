# artifact-secrets lane

Finds confidential material shipped in a binary or bundle. It applies in bounty and offensive
modes. **Inputs**: a mobile app, a web bundle, a firmware image, or any shipped artifact, landed
in its own fresh directory and treated as hostile. It extracts manifests, config, strings, routes,
and native symbols with scripted parsing only, never reading raw binary or disassembly into the
reasoning context, and drives mobile analysis as a worker (MobSF, wrapped as a CLI because of its
copyleft license; see `docs/oss-landscape.md`). Every secret is classified as public-by-design,
confidential, or runtime-derived, and every confidential candidate runs the suppression triage
(cross-app hash, then cert subject, then who owns the namespace) before it is allowed toward a
report, because public certs, SDK truststores, and library fixtures over-fire the detectors.
**Receipt output**: a list on disk of confidential candidates with the file hash, the exact byte
offset, the masked value, and the traced consumer that gives it impact, each promoted to the
reproduce lane with one-line receipts. Presence without a traced sink is a zero.
