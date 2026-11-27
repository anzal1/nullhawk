# Example: own-container RCE

A full offensive-then-defensive loop against a self-hosted container you own (`mode: own`), so
full state-changing exploitation is allowed because the target is yours. The walkthrough will
show: declaring the own-infrastructure scope file, standing up the vulnerable container in the
sandbox VM, reproducing a remote code execution end to end against the live local instance with a
`verify-proof.sh` that shows the baseline rejection then the confirmed shell, running the
adversarial verify pass, and then switching the same target to defensive mode to patch the
container, re-run the exact proof against the patched build, and show it now fails with no
regression and no symptom-only fix. It is the example that demonstrates the exploit-lab lane and
the harden-verify lane back to back on one target, and the mode switch (own to defensive) that
reuses the same proof. Nothing here points outside your own infrastructure.
