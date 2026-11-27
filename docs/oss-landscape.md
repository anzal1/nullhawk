# OSS landscape

Nullhawk orchestrates mature, battle-tested open-source tools for every solved layer and spends
its own code only on the unsolved glue. This document lists the tools to drive as lanes rather
than rebuild, and places the pack against the existing agentic security projects. Star counts and
license and maintenance fields were verified at source via the GitHub API on 2026-11-27. No tool
was run and no target was touched in compiling this.

## The composition rule

Everything above the glue line is a dependency. Everything below it is the product. Do not
reimplement a recon or scanning stack inside a lane; drive the mature tool as a worker and spend
the lane's code on the orchestration, the validation gate, and the tracker discipline.

## Solved layers to wrap, not rebuild

Drive each of these as a worker inside a lane. Watch the license column before bundling: AGPL and
GPL are copyleft, and wrapping the CLI as a separate process keeps the dependency and license
questions cleaner than linking a library.

| Layer | Tool | License | Note |
|---|---|---|---|
| Subdomain / asset discovery | `projectdiscovery/subfinder` | MIT | Fast, well-maintained |
| Asset discovery (deeper) | `owasp-amass/amass` | NOASSERTION | Check LICENSE before reuse |
| Liveness / fingerprinting | `projectdiscovery/httpx` | MIT | |
| Crawling / endpoint discovery | `projectdiscovery/katana` | MIT | |
| Vulnerability scanning + signatures | `projectdiscovery/nuclei` + `nuclei-templates` | MIT | Has AI template generation (`-ai`), HTTP-focused today |
| HTTP fuzzing | `ffuf/ffuf` | MIT | |
| Injection exploitation | `sqlmapproject/sqlmap` | NOASSERTION | Check LICENSE before reuse |
| Secret / source-map scanning | `trufflesecurity/trufflehog` | AGPL-3.0 | Copyleft; wrap the CLI, do not link |
| Mobile / APK analysis | `MobSF/Mobile-Security-Framework-MobSF` | GPL-3.0 | Copyleft; wrap the CLI, do not link |
| Tool-to-LLM bridge (optional) | `0x4m4/hexstrike-ai` | MIT | Exposes 150+ tools as MCP; wrap it or wrap the CLIs directly |

These map onto Nullhawk lanes directly: the recon and surface-audit lanes drive subfinder, amass,
httpx, katana, nuclei, and ffuf; the artifact-secrets lane drives trufflehog and MobSF; the
supply-chain lane drives secret and sink scanners across a package set. The lane owns the scope
check, the receipt, and the masking; the tool owns the scan.

## The unsolved glue (where Nullhawk's own code goes)

- **Model-agnostic orchestration layer**: route each sub-task to the right model (a strong
  planner and reviewer, cheaper and local workers) and keep the loop model-independent. No
  mainstream OSS harness is cleanly multi-provider at the orchestrator level.
- **Persistent threat model and finding memory** across runs and across targets: analyze the
  target once, reuse that context for every later step.
- **Validate-before-report sandbox gate**: a standard isolated environment and a standard "is
  this a real, reproducible proof" contract every finder must pass before anything is reported.
- **Scope and authorization guardrails** as a first-class, default-on object: in-scope asset
  lists, rate limits, "no side testing mid-disclosure", kill switches.
- **Lifecycle spine**: one pack that carries a finding from recon through validated proof through
  disclosure draft through fix verification, instead of stopping at "scanner found something".
- **Evolution and dedup layer**: learn which signatures and agent routes produce valid, novel
  findings and prune the rest.

## The field, and where Nullhawk sits against it

The two OSS projects that genuinely matter right now are both large, both actively maintained, and
both multi-agent:

- **Strix** (`usestrix/strix`, Apache-2.0). The OSS leader by stars and momentum. Autonomous
  agents that act like pentesters: run code dynamically, exploit, and validate findings with
  proofs to cut false positives. Web-app focused, model-agnostic at the worker level via a
  LiteLLM-style provider config. The main OSS reference to study.
- **PentAGI** (`vxcontrol/pentagi`, MIT). A fully autonomous multi-agent system under an
  orchestrator, running commands in isolated Docker, with PostgreSQL + pgvector memory and
  optional observability. The strongest reference for the orchestration plus isolated-execution
  plus observability stack.

Also worth knowing: **HexStrike-AI** (`0x4m4/hexstrike-ai`, MIT) is not an agent but an MCP server
exposing 150+ offensive tools, exactly the kind of layer to compose under the harness. **CAI**
(`aliasrobotics/cai`) is archived and frozen; useful for its agent-pattern taxonomy but a dead end
as a live dependency. A wave of 2026 entrants (BlacksmithAI, Zen-AI-Pentest, Guardian, and others)
is press-fresh and unproven; treat them as idea mines, not dependencies. **XBOW** is the closed
commercial quality bar the field measures against, not something to adopt.

### Borrowed loop shape

OpenAI's defensive agent (Aardvark, now folded into Codex Security) contributes a loop shape worth
copying: analyze the whole target once and build a persistent threat model, scan each change
against that model, validate each suspected bug in an isolated sandbox before reporting (the
single most reusable idea, and it matches the reproduce-first rule directly), then close the loop
with a patch that is re-scanned before a human sees it. Its public posts do not describe the
sandbox internals, so treat those as unspecified; borrow the loop, not a claimed VM design.

## Where Nullhawk is genuinely different

The whole field is single-target-session shaped: point one agent at one app and let it run. None
of the mainstream OSS projects is a portable, model-agnostic skill pack that drops into an
existing agent harness. Nullhawk's distinct contributions are the multi-model
orchestration-with-receipts pattern, the adversarial second-model verify gate as an enforced
contract, the on-disk lead-to-paid tracker discipline, the scope-enforcement mechanic as a
default-on object, the self-evolving harness loop, and one pack that spans offensive, defensive,
and bounty from the same core.

## Sources

Primary repos verified at source on 2026-11-27 via the GitHub API. Project posts and field guides
are cited in the source research. Star counts move; the license and maintenance status are the
load-bearing facts here, and the copyleft flags on trufflehog, MobSF, amass, and sqlmap are the
ones to respect before bundling.
