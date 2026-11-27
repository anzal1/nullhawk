# harden

Confirm a fix closes the hole, and run blue-team checks. This is the defensive mode's
deliverable. It uses the same proof the offense built, pointed at the patched system: re-run it
and show it now fails.

## Input

- A patched system or configuration, and the original proof (`verify-proof.sh`) that confirmed
  the finding.

## Output

- The original proof now failing against the patched system, with no regression and no
  symptom-only patch left behind.

## Steps

1. **Re-run the original proof against the patched system.** The same `verify-proof.sh` that
   exited zero on the vulnerable system must now fail. If it still passes, the fix did not close
   the hole, whatever the patch notes say.

2. **Confirm it is the root cause, not the symptom.** A patch that blocks the one payload in the
   proof but leaves the underlying weakness is a symptom-only fix. Vary the proof: a sibling
   input, a different encoding, an adjacent endpoint, the same class one layer over. If any
   variant still fires, the root cause is open.

3. **Check for regression.** Confirm the fix did not break a legitimate path. Run the baseline
   (pass 1) case from the original proof and confirm it still behaves correctly.

4. **Run the blue-team configuration checks.** Confirm the gate layer is enforced where it was
   missing, the secret is rotated if one leaked, the egress or access control is tightened, and
   the logging that would have caught the original finding is in place.

5. **Record the hardening change.** What was patched, what the new behavior is, and the proof run
   that demonstrates the hole is closed, filled into `templates/fix-verification.md`.

## The patch-and-re-scan loop

For code fixes, close the loop: run the patched code back through the same finder before a human
signs off. A fix that introduces a new weakness is caught by re-scanning the patch, not by
trusting the diff.

## Definition of done

The original proof fails against the patched system, every varied sibling of the proof also
fails, the baseline legitimate case still passes, the blue-team checks pass, and the hardening
change is recorded with the demonstrating run.

## Common failures

- **Trusting the patch notes.** "Fixed" is never trusted without the proof failing against the
  patched system. Re-run it.
- **A symptom-only patch waved through.** The one payload is blocked but the class is open. Vary
  the proof before you call it closed.
- **A fix that regresses a real path.** Confirm the legitimate baseline still works, or the
  hardening traded a security bug for an availability bug.
