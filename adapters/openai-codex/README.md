# OpenAI Codex adapter

Codex CLI as a worker host, and optionally as the orchestrator. Select it with
`NULLHAWK_ADAPTER=openai-codex`.

## Mapping

| Operation | In Codex |
|---|---|
| load-skill | Codex reads `AGENTS.md`. Add a short pointer there: "Read SKILL.md first, then the skill for the lane." The skill files stay as they are. |
| spawn-worker | `sh scripts/dispatch.sh run LANE TASK --model M`, which calls `codex exec` through the registry's `invoke.openai-codex` line. Keep one Codex thread per ongoing job when you drive it interactively, so history stays visible. |
| spawn-reviewer | Same call with `NULLHAWK_FINDER_MODEL` set. Review on a different model than the finder, from any provider. |
| read-slice | Open `lanes/<lane>/runs/<id>/out.md` with a line range, or `dispatch.sh tail`. |

## Example

```sh
export NULLHAWK_ADAPTER=openai-codex
sh scripts/doctor.sh --no-sandbox
sh scripts/dispatch.sh fan recon tasks/recon/ --model code --jobs 2
sh scripts/dispatch.sh list recon
```

Registry line used (an example, check `codex exec --help` for your version):

```yaml
openai-codex: "codex exec --model {model} -"
```

Codex runs with its own sandbox and approval settings. Nullhawk's sandbox is a second layer,
not a replacement: set `NULLHAWK_EXEC_PREFIX` so the Codex process itself runs in the VM.
