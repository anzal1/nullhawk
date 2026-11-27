# Example: CTF web box

A full-loop walkthrough against a CTF web target, from recon to proof to write-up. The target is a
deliberately vulnerable lab (`mode: ctf`), so it demonstrates the whole offensive lifecycle
without pointing at anyone's production. The walkthrough will show: declaring the CTF scope file,
running the recon lane to map the box's surface and endpoints, promoting a lead into the reproduce
lane to fire the bug end to end with a baseline-reject-then-confirmed proof, running the
adversarial verify pass on a different model to dedup and score at the honest floor, and producing
a short write-up from the engagement template. It is the clearest demonstration of the orchestrate
dispatch pattern (parallel workers for breadth, one integrator for judgment) and of the receipt
discipline that keeps the reasoning context small. Every secret in the write-up is masked at the
boundary even though the target is a lab, so the example also teaches the masking contract.
