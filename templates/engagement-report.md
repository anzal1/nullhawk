# {{ENGAGEMENT NAME}}: Security Assessment Report

<!--
Offensive engagement deliverable for a client. Fill every {{FIELD}}. Delete this comment.
Every finding links to a runnable proof. Evidence is masked. Label claims [tested] or [inference].
-->

| | |
|---|---|
| Client | {{CLIENT}} |
| Engagement id and RoE reference | {{ID, SIGNED DOCUMENT REFERENCE}} |
| Test window | {{START}} to {{END}} (UTC) |
| Assessors | {{NAMES}} |
| Report date | {{YYYY-MM-DD}} |
| Version | {{1.0}} |

## 1. Executive summary

{{Three to six sentences a non-technical reader can act on: what was tested, the worst realistic
outcome that was demonstrated, how many findings by severity, and the one thing to fix first.}}

| Severity | Count |
|---|---|
| Critical | {{N}} |
| High | {{N}} |
| Medium | {{N}} |
| Low | {{N}} |
| Informational | {{N}} |

## 2. Scope and rules of engagement

- In scope: {{TARGETS, from the scope file}}
- Out of scope: {{TARGETS}}
- Actions allowed: {{ACTIONS, from the scope file}}
- Constraints: {{RATE LIMITS, HOURS, DATA HANDLING}}

## 3. Method

{{Short paragraph: recon, reproduce, adversarial verify, proof. Tools and models used where relevant.}}

## 4. Findings

| ID | Title | Severity | Target | Status |
|---|---|---|---|---|
| {{NH-0000}} | {{TITLE}} | {{SEVERITY}} | {{TARGET}} | {{open / fixed / retest pending}} |

### {{NH-0000}}: {{TITLE}}

- Severity: {{SEVERITY}} {{CVSS VECTOR}}
- Affected: {{HOST, ENDPOINT, VERSION}}
- Weakness class: {{CWE OR PLAIN NAME}}

**Description.** {{WHAT IS BROKEN AND WHY}}

**Preconditions.** {{WHAT THE ATTACKER NEEDS}}

**Reproduction.** {{STEPS}} [tested]

**Proof.** `{{PATH TO verify-proof.sh}}`

```
{{MASKED OUTPUT}}
```

**Impact.** {{DEMONSTRATED IMPACT}} [tested]. {{WIDER CONSEQUENCE NOT RUN}} [inference]

**Remediation.** {{CONCRETE FIX}}

## 5. Remediation priorities

1. {{FIX FIRST}}
2. {{FIX NEXT}}

## 6. Retest

| ID | Fix reference | Retest date | Result |
|---|---|---|---|
| {{NH-0000}} | {{COMMIT / TICKET}} | {{DATE}} | {{closed / still open}} (see fix-verification) |

## Appendix A: what was not tested

{{Honest list of areas skipped and why.}}

## Appendix B: cleanup

{{Accounts, data, or artifacts created during testing and confirmation they were removed.}}
