# harden-verify lane

Confirms a fix closes the hole and runs blue-team configuration checks. It applies in defensive
mode. **Inputs**: a patched system or configuration and the original `verify-proof.sh` that
confirmed the finding. It re-runs the original proof against the patched system and requires it to
fail, varies the proof across siblings (a different input, a different encoding, an adjacent
endpoint) to confirm the fix closed the root cause and not just the one payload, runs the baseline
legitimate case to confirm no regression, and runs the blue-team checks (the gate enforced where
it was missing, the secret rotated if one leaked, egress and access tightened, the logging that
would have caught the finding in place). For code fixes it closes the loop by running the patched
code back through the finder before sign-off. **Receipt output**: a fix-verification record on disk
(`templates/fix-verification.md`) showing the original proof now failing, every sibling also
failing, the baseline still passing, and the recorded hardening change, plus a one-line receipt.
See `skills/harden.md`.
