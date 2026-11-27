# Skills index

Where the reusable procedures live and when to load each. The orchestrator loads `SKILL.md`
first, then the matching sub-skill for the current stage. This index is the map.

## The lifecycle skills

| Skill | Load when | Produces |
|---|---|---|
| `skills/scope.md` | Before any target | A machine-readable scope file lane scripts honor |
| `skills/recon.md` | Mapping a new target | A surface map and a contact list on disk |
| `skills/reproduce.md` | A lead needs firing | A `verify-proof.sh` showing baseline reject then confirmed finding |
| `skills/verify.md` | A candidate is ready to promote | A verdict: ship / hold / drop, at the honest floor |
| `skills/report.md` | A ship verdict is in | A complete, masked deliverable with a verified recipient |
| `skills/harden.md` | Verifying a fix | The original proof now failing against the patched system |
| `skills/track.md` | At every milestone | The ledgers reflecting the finding's true stage |

## The cross-cutting skills

| Skill | Load when | Produces |
|---|---|---|
| `skills/orchestrate.md` | Planning and dispatching | Lane tasks dispatched across models, read as receipts |
| `skills/mask.md` | Any boundary write | Masked values at the boundary, raw value kept in local evidence |

## How they connect

```
scope -> recon -> reproduce -> verify -> report -> harden
                     (orchestrate dispatches every stage)
                     (mask applies to every boundary write)
                     (track records every stage on disk)
```

`orchestrate` runs underneath the whole lifecycle: it splits each stage into lanes and dispatches
workers. `mask` applies to every write that crosses a boundary. `track` records every stage on
disk so a new session resumes with zero context cost.

## Loading rule

Load `SKILL.md`, the scope file, and the harness components (`harness/`) first. Then load only
the sub-skill for the current stage. Do not load the whole pack into context at once; that
defeats the context economy the harness depends on.
