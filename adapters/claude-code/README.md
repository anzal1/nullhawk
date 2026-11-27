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
