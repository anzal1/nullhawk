# Worker routing

The model-role tiers and when to spawn which. Models are named roles resolved through the
registry (`registry/models.example.yml`), never hardcoded vendors. The dispatcher takes a
`--model <role-or-id>` and resolves it through the registry, so one run can fan a batch across
several worker models at once and route the review to a deep model.

## The tiers

- **orchestrator**: a strong reasoning model, one per run. Plans, splits work, dispatches,
  adjudicates. Reads only receipts and slices. Never does high-volume grunt work.
- **worker-cheap**: the lowest-cost capable model for mechanical, high-volume work: scans,
  sweeps, availability and collision checks, reading decompiled code at volume. Fanned out many
  at a time under a concurrency cap.
- **worker-mid**: multi-step delegated slices that need more than a mechanical pass but not deep
  judgment.
- **reviewer-deep**: the adversarial verify pass. Always a different model than the one that
  produced the finding. The dispatcher enforces that the review uses a different model id.

## When to spawn which

| Job | Tier |
|---|---|
| Plan, split into lanes, adjudicate results | orchestrator |
| Grep, availability, collisions, address lookups | worker-cheap, fanned out |
| Read decompiled code / raw configs at volume | worker-cheap (a local open-weights model fits) |
| Multi-step delegated slice | worker-mid |
| Deep call-graph and sink tracing on a candidate | worker-mid or a frontier reasoner |
| Adversarial verify / self-kill gate on a lead | reviewer-deep, different model from finder |

## Rules

- **Route by cost.** The cheapest capable model for mechanical work, a mid model for multi-step
  slices, a deep model only where judgment is needed. Do not send a grep to a frontier reasoner.
- **Mix models on purpose.** A second model catches what the first anchored on, which is exactly
  what the adversarial verify role needs. Mixing GPT, Gemini, and local workers in one run is a
  feature, not a fallback.
- **The reviewer is never the finder.** If only one model is configured, the verify pass still
  runs, but flag in the verdict that the finder and reviewer shared a model, because the
  independence that the pass depends on is weaker.
- **Cheap worker for existence checks is wrong.** A local model is for reading at volume; plain
  grep beats it for "does this string exist".
- **Cap concurrency and budget.** A concurrency cap keeps the machine responsive; a per-lane USD
  budget cap with a ledger keeps an unattended run from silently burning money.

## Changing defaults

Do not edit these defaults to force a favorite model. Routing stays by tier and cost. A model
that is genuinely better for a tier earns its place with evidence in the pull request, through
the registry, not by hand-editing this file.
