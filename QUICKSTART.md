# Quickstart

Sixty seconds from clone to a first lane. You need `git` and `python3` (3.8 or newer). Nothing is installed system-wide and nothing phones home.

## The generic path

```bash
git clone https://github.com/anzal1/nullhawk.git && cd nullhawk
./install.sh                         # makes registry/models.yml and scope.yml, never overwrites
$EDITOR registry/models.yml scope.yml   # your models, your authorized targets
bin/nullhawk doctor                  # PASS on everything that matters
bin/nullhawk hunt recon "Map the public surface of app.example.com" --target app.example.com
```

No keys or sandbox VM yet? Prove the plumbing first, offline:

```bash
bin/nullhawk doctor --offline --no-sandbox
bin/nullhawk hunt recon "hello" --model mock
```

The hunt prints one receipt line. The masked answer is the `out=` file. Read it with `bin/nullhawk tail ID`.

Useful next commands: `bin/nullhawk list`, `bin/nullhawk scope show`, `bin/nullhawk track list`, `bin/nullhawk help`.

Only list targets in `scope.yml` that you are authorized to test. See `SCOPE-AND-AUTHORIZATION.md`.

## Pick your agent

Run the generic block first. Then point your agent at the pack. The agent follows `SKILL.md`, and workers run through `bin/nullhawk hunt`, which calls your registry's command for the chosen adapter.

### Claude Code

```bash
export NULLHAWK_ADAPTER=claude-code
mkdir -p .claude/skills && ln -s "$PWD" .claude/skills/nullhawk   # run from the folder you work in
claude
```

Then ask: `Read .claude/skills/nullhawk/SKILL.md and run the recon lane against the targets in scope.yml.` Exact steps and notes: `adapters/claude-code/README.md`.

### Codex

```bash
export NULLHAWK_ADAPTER=openai-codex
cd nullhawk && codex
```

Then ask: `Read SKILL.md and skills/recon.md, then run: bin/nullhawk hunt recon "<task>" --target <in-scope host>`. Details: `adapters/openai-codex/README.md`.

### OpenCode

```bash
export NULLHAWK_ADAPTER=opencode
cd nullhawk && opencode
```

Add `SKILL.md` to the `instructions` list in `opencode.json` (or reference it from `AGENTS.md`), then ask it to run the recon lane. Model ids are `provider/model`. Details: `adapters/opencode/README.md`.

### Any other agent (generic MCP)

Any agent that can run a shell command and read a file works.

```bash
export NULLHAWK_ADAPTER=mcp-generic     # the default
```

Tell the agent: read `SKILL.md`, then run `bin/nullhawk hunt recon "<task>" --target <host>` from the repo root and read only the `out=` file in the receipt. Details: `adapters/mcp-generic/README.md`.

## Stuck

- `doctor` says no model is usable: set the env var named in `auth_env` for at least one model in `registry/models.yml`, and check its `invoke` command exists on your PATH.
- `hunt` says a target is not in scope: that is the gate working. Fix `scope.yml` only if you are authorized.
- Full usage of any piece: `bin/nullhawk help dispatch` (or `doctor`, `scope`, `track`, `evolve`).
