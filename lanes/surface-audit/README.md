# surface-audit lane

Runs a full multi-category surface pass against one acquired target. It applies in bounty and
offensive modes. **Inputs**: one acquired artifact or target with a known surface map from the
recon lane (hash, size, version recorded). It sweeps every category against the target, driving
scanners and fuzzers as workers (nuclei with its templates, ffuf, sqlmap where in scope; see
`docs/oss-landscape.md`), probes the boundary live within the mode's ceiling, and maps the full
surface including the negatives and the gates that held, because a tested negative is a
deliverable. Every status is attributed to the layer that produced it (validator, auth gate,
handler, edge) before it is interpreted, and every differential test carries an invalid control.
**Receipt output**: a per-category surface map on disk with each finding labelled `tested` or
`inference`, candidate leads promoted to the reproduce lane, and one-line receipts to the
orchestrator. Coverage must be the whole population, not a silently capped sample.
