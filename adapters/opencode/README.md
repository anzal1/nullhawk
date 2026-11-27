# OpenCode adapter

OpenCode as a worker host against any model it can reach, hosted or open weight. Select it
with `NULLHAWK_ADAPTER=opencode`.

## Mapping

| Operation | In OpenCode |
|---|---|
| load-skill | Point OpenCode's instructions at the pack: add `SKILL.md` (and the lane's skill file) to the `instructions` list in `opencode.json`, or reference them from `AGENTS.md`. |
| spawn-worker | `sh scripts/dispatch.sh run LANE TASK --model M`, which calls `opencode run` through the registry's `invoke.opencode` line. OpenCode model ids are `provider/model`. |
| spawn-reviewer | Same call with `NULLHAWK_FINDER_MODEL` set, on a different model. |
| read-slice | Open `lanes/<lane>/runs/<id>/out.md` with a line range, or `dispatch.sh tail`. |

## Example

```sh
export NULLHAWK_ADAPTER=opencode
sh scripts/doctor.sh --no-sandbox --offline        # plumbing check, no model call
sh scripts/dispatch.sh run recon tasks/recon.md --model cheap-bulk
```

Registry line used (an example, check `opencode run --help` for your version; the prompt is
passed as an argument here, so the template uses `{prompt_file}`):

```yaml
opencode: 'opencode run --model provider-b/{model} "$(cat {prompt_file})"'
```

If OpenCode refuses to start because of its own config, `dispatch.sh` records the error in the
run's `err.log` and the receipt shows `status=err`. Fix the host config; nothing in Nullhawk
changes.
