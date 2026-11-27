# Nullhawk

A model-agnostic, multi-agent security hunting harness. You run it with your own coding agent and your own models. It does three jobs with one method: bug bounty hunting, authorized offensive testing, and defensive verification.

Nullhawk is a portable skill pack plus a small orchestration engine. It hosts nothing and it locks you to no single model. You bring the agent (Claude Code, OpenCode, Codex, or any MCP agent) and the models (hosted or open weight). Nullhawk supplies the method: recon, reproduce, adversarial verify, proof, report, and harden, with every finding validated in an isolated sandbox before it is written up.

## Why it exists

Single-tool scanners and single-agent pentest bots already exist. What did not exist is the glue: a model-agnostic orchestrator that drives a swarm of agents across the full lifecycle, keeps memory across runs, enforces a validate-before-report gate, stays inside an authorized scope by default, and improves its own rules on every miss.

Nullhawk is that glue. It is distilled from a real solo campaign that ran recon to paid across dozens of confirmed disclosures spanning fintech, dating, government, AI, and mobile. The harness is the discipline that made it repeatable.

## How it works

Three planes:

- The skill pack is what you drop into your agent. It is the portable method, one procedure per file.
- The control plane is an orchestrator backbone that plans, routes work across whatever models you plugged in, and verifies. A scope gate keeps work on authorized targets. A model router picks a model per task by skill, cost, and context.
- The work plane is a swarm of parallel lanes (recon, reproduce, verify, proof, report, harden, doctor) that run tools inside an isolated sandbox VM. Results are validated before anything is reported.

Memory, a tracker, and an evolve loop sit underneath and feed improvements back into the orchestrator.

## Quickstart

1. Clone the repo.
2. Point an adapter at your agent and add your own model keys. One thin adapter per host: Claude Code, Codex, OpenCode, or generic MCP.
3. Declare your scope: a bounty program's in-scope assets, a signed engagement, your own infrastructure, or a CTF.
4. Run a lane.

## Scope and authorization

Nullhawk runs only against targets you are authorized to test. The scope gate enforces it and defaults to read-only on anything that is not yours. This is operational, not a lecture: staying in scope is how you get paid and stay unbanned. See `SCOPE-AND-AUTHORIZATION.md`.

## Status

Early, and built in the open. Interfaces will move.

## License

MIT. See `LICENSE`.
