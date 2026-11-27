# {{TITLE}}

<!--
Bounty program or vendor submission. Fill every {{FIELD}}. Delete this comment.
Rules: every claim is labeled [tested] (you ran it, with a receipt) or [inference] (reasoned,
not run). Evidence is masked (scripts/mask.py). Severity is the floor the executed evidence
supports, never a hope. Send only to a verified recipient.
-->

| | |
|---|---|
| Finding ID | {{NH-0000}} |
| Program / vendor | {{PROGRAM}} |
| Recipient and channel | {{VERIFIED CONTACT OR PORTAL, and where you confirmed it}} |
| Affected target | {{HOST, URL, PRODUCT AND VERSION}} |
| Weakness class | {{CWE OR PLAIN NAME}} |
| Severity (floor) | {{SEVERITY}} {{CVSS VECTOR IF THE PROGRAM USES ONE}} |
| Date found | {{YYYY-MM-DD}} |

## Summary

{{TWO OR THREE SENTENCES: what is broken, who can do it, what they get.}}

## Preconditions

{{What an attacker needs: account type, network position, config, version. Each one satisfied in the proof.}}

## Steps to reproduce

1. {{STEP}} [tested]
2. {{STEP}} [tested]
3. {{STEP}} [tested]

## Proof

Runnable proof: `{{PATH TO verify-proof.sh}}`. A stranger can run it.

- Step 1, baseline: {{the control input and the rejection you saw}} [tested]
- Step 2, proof: {{the finding's input and the confirmed result}} [tested]

```
{{MASKED OUTPUT OF verify-proof.sh}}
```

Receipt: `{{lane=... id=... out=...}}`

## Impact

- {{WHAT AN ATTACKER GAINS, STATED NARROWLY}} [tested]
- {{WIDER CONSEQUENCE YOU DID NOT RUN}} [inference]

## What I did not do

{{State the limits you stayed inside: read-only, own test accounts, no data beyond what the proof needs.}}

## Suggested fix

{{CONCRETE FIX, one or two lines.}}

## Reward

{{Requesting the bounty for {{SEVERITY}} per the program's published reward table: {{LINK TO THE TABLE OR POLICY}}. Payment details are on file in the portal, or: {{HOW TO PAY}}.}}

## Disclosure

{{I will keep this private until you have fixed it or {{N}} days have passed, whichever the program's policy specifies. Please confirm receipt and tell me the report id.}}
