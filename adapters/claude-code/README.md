# Claude Code adapter

Claude Code is both a possible orchestrator and a worker host. Select it with
`NULLHAWK_ADAPTER=claude-code`.

## Mapping

| Operation | In Claude Code |
|---|---|
| load-skill | Package `SKILL.md` and `skills/` as a Claude Code skill or plugin. A skill file needs `name` and `description` frontmatter, so add it in the packaging step, not in the core text. For a quick start, symlink the repo into `.claude/skills/nullhawk` or tell the agent to read `SKILL.md`. |
| spawn-worker | Headless: `sh scripts/dispatch.sh run LANE TASK --model M`, which calls `claude -p` through the registry's `invoke.claude-code` line. In-host: a sub-agent whose brief is the task file, writing its answer to `out.md` and returning only a receipt. |
| spawn-reviewer | Same call with `NULLHAWK_FINDER_MODEL` set, on a different model than the finder. |
| read-slice | The Read tool on `lanes/<lane>/runs/<id>/out.md` with `offset` and `limit`, or `dispatch.sh tail`. |

## Drop in, step by step

Do this once per project you want to hunt from. Needs `git` and `python3`.

```sh
# 1. Get the pack and set it up (makes registry/models.yml and scope.yml, never overwrites)
git clone https://github.com/anzal1/nullhawk.git ~/nullhawk
cd ~/nullhawk && ./install.sh

# 2. Select this adapter. Add it to your shell profile to keep it.
export NULLHAWK_ADAPTER=claude-code

# 3. Fill in registry/models.yml and scope.yml, then check the wiring
~/nullhawk/bin/nullhawk doctor
```

Make the pack visible to Claude Code. Pick one:

```sh
# Per project: symlink into the project you run claude from
mkdir -p .claude/skills && ln -s ~/nullhawk .claude/skills/nullhawk

# Or for every project: symlink into your user skills folder
mkdir -p ~/.claude/skills && ln -s ~/nullhawk ~/.claude/skills/nullhawk
```

Then start `claude` and say: `Read .claude/skills/nullhawk/SKILL.md, then run the recon lane against the targets in scope.yml.` The agent follows `SKILL.md`, loads the matching file in `skills/`, and runs workers with `bin/nullhawk hunt LANE TASK --target HOST`.

Notes:

- The pack's `SKILL.md` has no `name` and `description` frontmatter on purpose (the core stays host-neutral). Claude Code may not auto-list it as a skill from the symlink alone, so name the file in your first message as above, or put one line in your project's `CLAUDE.md`: `Security hunting: read .claude/skills/nullhawk/SKILL.md first.`
- Workers run headless through `claude -p` using the `invoke.claude-code` line in `registry/models.yml`. Run `claude` once and sign in before the first hunt.
- No plugin manifest ships yet. Claude Code plugins expose skills as `skills/<name>/SKILL.md` with frontmatter, and this pack keeps flat files under `skills/`. Packaging is a separate step, so use the symlink path above.

## Example

```sh
export NULLHAWK_ADAPTER=claude-code
export NULLHAWK_EXEC_PREFIX="sh $PWD/sandbox/provision.sh exec --"   # run inside the VM
cp registry/models.example.yml registry/models.yml                   # then edit ids and auth_env

sh scripts/doctor.sh
sh scripts/dispatch.sh run recon tasks/recon.md --model cheap-bulk --target app.example.com
NULLHAWK_FINDER_MODEL=example-coder \
  sh scripts/dispatch.sh run verify tasks/verify-NH-0001.md --model long-horizon
```

Registry line used (flags are an example, check `claude --help` for your version):

```yaml
claude-code: "claude -p --model {model}"
```
