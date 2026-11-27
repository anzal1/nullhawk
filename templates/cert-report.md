# {{TITLE}}

<!--
National CERT / CSIRT backstop report, for when there is no vendor channel or the vendor did
not respond. No reward ask. Fill every {{FIELD}}. Delete this comment.
Rules: label claims [tested] or [inference]. Mask evidence. Floor severity only.
-->

| | |
|---|---|
| Finding ID | {{NH-0000}} |
| To | {{CERT / CSIRT NAME AND ADDRESS, verified}} |
| Affected product or service | {{NAME, VERSION, OPERATOR}} |
| Affected host or URL | {{HOST OR URL}} |
| Weakness class | {{CWE OR PLAIN NAME}} |
| Severity (floor) | {{SEVERITY}} |
| Date found | {{YYYY-MM-DD}} |

## Summary

{{TWO OR THREE SENTENCES: what is broken, who can do it, what they get.}}

## Why this is going to a CERT

{{No vendor security contact or program exists, or you tried these and heard nothing:}}

| Date | Channel | Address | Response |
|---|---|---|---|
| {{DATE}} | {{EMAIL / FORM / SOCIAL}} | {{ADDRESS}} | {{NONE / REPLY SUMMARY}} |

## Preconditions

{{What an attacker needs. Each one satisfied in the proof.}}

## Steps to reproduce

1. {{STEP}} [tested]
2. {{STEP}} [tested]

## Proof

Runnable proof: `{{PATH TO verify-proof.sh}}`.

- Step 1, baseline: {{control input and the rejection}} [tested]
- Step 2, proof: {{finding's input and the confirmed result}} [tested]

```
{{MASKED OUTPUT OF verify-proof.sh}}
```

## Impact

- {{WHAT AN ATTACKER GAINS}} [tested]
- {{WIDER CONSEQUENCE YOU DID NOT RUN}} [inference]

## What I did not do

{{The limits you stayed inside.}}

## Requested action

Please coordinate disclosure with the operator and track remediation. I will hold publication
until {{DATE OR CONDITION}}. Contact: {{YOUR CONTACT}}.
