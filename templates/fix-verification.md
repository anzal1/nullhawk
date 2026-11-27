# Fix verification: {{TITLE}}

<!--
Defensive deliverable. The original proof, run again on the patched system, must now fail.
Fill every {{FIELD}}. Delete this comment. Evidence is masked.
-->

| | |
|---|---|
| Finding ID | {{NH-0000}} |
| System | {{NAME, ENVIRONMENT}} |
| Fix reference | {{COMMIT, PR, PATCH, CONFIG CHANGE}} |
| Fixed version or build | {{VERSION OR HASH}} |
| Verified by | {{WHO OR WHICH LANE}} |
| Date | {{YYYY-MM-DD}} |

## Original finding

{{One paragraph: what was broken and the impact. Link the original report.}}

## Before the fix

`{{PATH TO verify-proof.sh}}` against the unpatched system [tested]:

```
{{MASKED OUTPUT: baseline rejected, proof CONFIRMED}}
```

## After the fix

`{{PATH TO verify-proof.sh}} --expect-fixed` against the patched system [tested]:

```
{{MASKED OUTPUT: baseline rejected, proof no longer confirmed}}
```

Exit code: {{0 means the fix holds}}

## Variants and siblings

The fix could close one path and leave a sibling open. Checked:

| Variant | How tested | Result |
|---|---|---|
| {{SAME BUG IN A NEIGHBOURING ENDPOINT OR PARAMETER}} | {{COMMAND OR PROOF}} | {{closed / open}} |
| {{ENCODING OR CASE VARIANT OF THE ORIGINAL INPUT}} | {{COMMAND OR PROOF}} | {{closed / open}} |

## Regression check

{{Normal behavior that must still work, and the result.}}

## Verdict

{{FIXED / NOT FIXED / PARTIALLY FIXED}}. {{One or two sentences, plus anything left open and who owns it.}}
